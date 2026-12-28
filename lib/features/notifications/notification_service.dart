import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:drift/drift.dart' show ComparableExpr, OrderingTerm, TableUpdateQuery, Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:get/get.dart' hide Value;
import 'package:path_provider/path_provider.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../core/di/injector.dart';
import '../../core/localization/app_translations.dart';
import '../../core/services/notify_kind.dart';
import '../../core/services/settings_service.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart' show firstLine;
import '../../data/database/app_database.dart';
import '../../data/repositories/flashcard_repository.dart';
import '../../domain/entities/entities.dart';
import '../../domain/repositories/repositories.dart';
import '../../domain/services/task_planner.dart';
import '../../routes/app_routes.dart';
import '../clock/clock_actions.dart';
import 'system_access.dart';

/// Local (offline) notifications: task reminders, recurring reminders, the
/// daily summary and voice-capture results.
///
/// Every scheduled notification is mirrored in the `scheduled_notifications`
/// table so the whole set can be rebuilt deterministically after a reboot,
/// timezone change, permission grant, backup restore or sync.
class NotificationService extends GetxService {
  final _plugin = FlutterLocalNotificationsPlugin();
  final AppDatabase _db = sl<AppDatabase>();

  final permissionGranted = RxnBool();
  final exactAlarms = true.obs;
  String _tzName = 'UTC';
  Timer? _rescheduleDebounce;
  StreamSubscription<Object?>? _changes, _noteReminders;
  Future<void> _rebuilds = Future.value();

  static const chDownloads = 'downloads';
  static const chOngoing = 'ongoing';
  static const _captureBase = 2000000;

  /// Rolling window: iOS allows 64 pending notifications per app, so we only
  /// keep the next ~14 days scheduled and refresh on every app start.
  static const _horizonDays = 14;
  static const _maxPending = 48; // leaves room for summaries, cards and alarms

  /// Payload of the notification that launched the app (handled after the
  /// first frame).
  String? launchPayload;

  Future<NotificationService> init({bool background = false}) async {
    ensureTimeZones();
    await _syncTimezone();
    await _register();
    if (background) return this..permissionGranted.value = true;
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) launchPayload = launch!.notificationResponse?.payload;
    await _createChannels();
    await refreshPermissionState();
    return this;
  }

  static const _buttonLabels = {'done': 'notif_mark_done', 'snooze': 'notif_snooze', 'alarm_skip': 'prealarm_cancel'};

  /// The language the buttons on iOS were last named in.
  Locale? _named;

  /// Android takes the buttons with each notification. iOS wants every set
  /// named up front, so this runs again when the language changes.
  Future<void> _register() async {
    _named = Get.locale;
    await _plugin.initialize(
      settings: InitializationSettings(
        android: const AndroidInitializationSettings('@drawable/ic_stat_nauta'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
          notificationCategories: [
            for (final b in Buttons.values)
              DarwinNotificationCategory(
                b.name,
                actions: [for (final a in b.actions) DarwinNotificationAction.plain(a, _buttonLabels[a]!.tr)],
              ),
          ],
        ),
      ),
      onDidReceiveNotificationResponse: (r) => handlePayload(r.payload, actionId: r.actionId),
      onDidReceiveBackgroundNotificationResponse: notificationActionInBackground,
    );
  }

  static bool _tzReady = false;

  /// Loads the time-zone database once, on first use (it's large). The full
  /// one: smaller editions leave out places that share a neighbour's rules,
  /// such as Kuwait, and a phone set to those would have been read as UTC.
  static void ensureTimeZones() {
    if (_tzReady) return;
    tzdata.initializeTimeZones();
    _tzReady = true;
  }

  Future<void> _syncTimezone() async {
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      _tzName = info.identifier;
      tz.setLocalLocation(tz.getLocation(_tzName));
    } catch (_) {
      tz.setLocalLocation(tz.UTC);
    }
  }

  /// Called on resume: if the device timezone changed, floating reminders
  /// ("09:00 local") must be re-anchored.
  Future<void> checkTimezoneChange() async {
    final before = _tzName;
    await _syncTimezone();
    if (before != _tzName) await rescheduleAll();
  }

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
  IOSFlutterLocalNotificationsPlugin? get _ios =>
      _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();

  SettingsService get _settings => Get.find<SettingsService>();

  String channelOf(NotifyKind k) => '${k.channel}.${_settings.soundOf(k)}';

  static Importance _importance(NotifyKind k) => switch (k) {
    NotifyKind.summary || NotifyKind.captures => Importance.defaultImportance,
    _ => Importance.high,
  };

  /// Kinds the person turned off in the phone's own settings. Only they can
  /// turn those back on, there.
  final blocked = <NotifyKind>{}.obs;

  /// Gives every kind a channel with its chosen sound. Android fixes a
  /// channel's sound when it is made, so a new sound means a new channel; what
  /// was set for the old one in the phone's settings moves along.
  Future<void> _createChannels() async {
    final a = _android;
    if (a == null) return;
    final have = {for (final c in await a.getNotificationChannels() ?? const <AndroidNotificationChannel>[]) c.id: c};
    for (final k in NotifyKind.values) {
      final id = channelOf(k), sound = _settings.soundOf(k);
      final before = [
        for (final c in have.values)
          if (c.id != id && (c.id == k.channel || c.id.startsWith('${k.channel}.'))) c,
      ];
      final lowered = before.where((c) => c.importance.value < Importance.defaultImportance.value).firstOrNull;
      await a.createNotificationChannel(
        AndroidNotificationChannel(
          id,
          'notify_${k.name}'.tr,
          importance: have.containsKey(id) ? _importance(k) : lowered?.importance ?? _importance(k),
          playSound: sound != NotifySound.silent,
          sound: _androidSound(sound),
        ),
      );
      for (final c in before) {
        await a.deleteNotificationChannel(channelId: c.id);
      }
    }
    await a.createNotificationChannel(
      AndroidNotificationChannel(chDownloads, 'channel_downloads'.tr, importance: Importance.low),
    );
    // Silent: running timers and stopwatches update in place.
    await a.createNotificationChannel(
      AndroidNotificationChannel(
        chOngoing,
        'channel_ongoing'.tr,
        importance: Importance.low,
        playSound: false,
        enableVibration: false,
        showBadge: false,
      ),
    );
  }

  static AndroidNotificationSound? _androidSound(String sound) =>
      NotifySound.own.contains(sound) ? RawResourceAndroidNotificationSound('notify_$sound') : null;

  /// iOS plays an app's own sounds from its Library/Sounds folder.
  Future<void> installSounds() async {
    if (!Platform.isIOS) return;
    final dir = Directory('${(await getLibraryDirectory()).path}/Sounds');
    await dir.create(recursive: true);
    for (final s in NotifySound.own) {
      final data = await rootBundle.load(NotifySound.asset(s));
      final file = File('${dir.path}/notify_$s.wav');
      if (await file.exists() && await file.length() == data.lengthInBytes) continue;
      await file.writeAsBytes(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
    }
  }

  /// A kind's sound or switch changed: what is already scheduled follows.
  Future<void> applySettings() async {
    await _createChannels();
    await rescheduleAll();
  }

  /// Shows one now, exactly as the real ones will be.
  Future<void> showSample(NotifyKind k) =>
      _plugin.show(id: 2, title: 'notify_${k.name}'.tr, body: 'notif_sample_body'.tr, notificationDetails: _details(k));

  Future<void> refreshPermissionState() async {
    if (Platform.isAndroid) {
      final channels = await _android?.getNotificationChannels() ?? const <AndroidNotificationChannel>[];
      final off = {
        for (final c in channels)
          if (c.importance == Importance.none) c.id,
      };
      blocked.assignAll({
        for (final k in NotifyKind.values)
          if (off.contains(channelOf(k))) k,
      });
      permissionGranted.value = await _android?.areNotificationsEnabled();
      exactAlarms.value = await _android?.canScheduleExactNotifications() ?? false;
      fullScreenAlarms.value = await SystemAccess.canShowFullScreen();
      batteryUnrestricted.value = await SystemAccess.isBatteryUnrestricted();
    } else if (Platform.isIOS) {
      final s = await _ios?.checkPermissions();
      permissionGranted.value = s?.isEnabled;
    }
  }

  /// Asks only when the user does something that needs notifications.
  Future<bool> requestPermission() async {
    bool? granted;
    if (Platform.isAndroid) {
      granted = await _android?.requestNotificationsPermission();
    } else if (Platform.isIOS) {
      granted = await _ios?.requestPermissions(alert: true, badge: true, sound: true);
    }
    await refreshPermissionState();
    if (granted ?? false) await rescheduleAll();
    return granted ?? false;
  }

  Future<void> requestExactAlarms() async {
    await _android?.requestExactAlarmsPermission();
    await refreshPermissionState();
    await rescheduleAll();
  }

  /// Android 14+: may the alarm screen open over the lock screen?
  final fullScreenAlarms = true.obs;

  /// Battery saver exemption, which some phones need for on-time alarms.
  final batteryUnrestricted = true.obs;

  /// How to ask Android for a notification at a set minute. ColorOS (Oppo,
  /// Realme, OnePlus) gives every ordinary exact alarm a one-hour window; only
  /// an alarm-clock request keeps its minute there. Elsewhere that would just
  /// put an alarm icon in the status bar for every reminder.
  @visibleForTesting
  static AndroidScheduleMode modeFor({required bool exact, required String maker}) => !exact
      ? AndroidScheduleMode.inexactAllowWhileIdle
      : const {'oppo', 'realme', 'oneplus'}.contains(maker.toLowerCase())
      ? AndroidScheduleMode.alarmClock
      : AndroidScheduleMode.exactAllowWhileIdle;

  static String? _maker;

  Future<AndroidScheduleMode> _mode({bool? exact}) async {
    if (_maker == null) {
      try {
        _maker = Platform.isAndroid ? (await DeviceInfoPlugin().androidInfo).manufacturer : '';
      } catch (_) {
        _maker = '';
      }
    }
    return modeFor(exact: exact ?? exactAlarms.value, maker: _maker!);
  }

  NotificationDetails _details(
    NotifyKind kind, {
    Buttons? buttons,
    AndroidNotificationCategory? category,
    int? timeoutAfter,
    InterruptionLevel? level,
  }) {
    final sound = _settings.soundOf(kind);
    final own = NotifySound.own.contains(sound);
    return NotificationDetails(
      android: AndroidNotificationDetails(
        channelOf(kind),
        'notify_${kind.name}'.tr,
        importance: _importance(kind),
        priority: _importance(kind) == Importance.high ? Priority.high : Priority.defaultPriority,
        playSound: sound != NotifySound.silent,
        sound: _androidSound(sound),
        category: category,
        actions: [
          for (final a in buttons?.actions ?? const <String>[])
            AndroidNotificationAction(a, _buttonLabels[a]!.tr, showsUserInterface: false, cancelNotification: true),
        ],
        timeoutAfter: timeoutAfter,
        // Hide note/task text on the lock screen.
        visibility: NotificationVisibility.private,
      ),
      iOS: DarwinNotificationDetails(
        threadIdentifier: kind.name,
        categoryIdentifier: buttons?.name,
        presentSound: sound != NotifySound.silent,
        sound: own ? 'notify_$sound.wav' : null,
        interruptionLevel: level,
      ),
    );
  }

  static const settle = Duration(seconds: 1);

  /// Debounced full rebuild, triggered by data changes.
  void scheduleRefresh() {
    _rescheduleDebounce?.cancel();
    _rescheduleDebounce = Timer(settle, rescheduleAll);
  }

  /// Keeps reminders in step with tasks and cards no matter which screen,
  /// widget or notification button changed them.
  void follow() {
    _changes ??= _db
        .tableUpdates(TableUpdateQuery.onAllTables([_db.tasks, _db.taskCompletions, _db.cards]))
        .listen((_) => scheduleRefresh());
    // Notes are saved with every pause in typing; only this part matters here.
    _noteReminders ??= sl<NoteRepository>()
        .watchReminders()
        .map((notes) => [for (final n in notes) '${n.id} ${n.remindAt} ${n.lock.index} ${n.title}'].join('\n'))
        .distinct()
        .skip(1)
        .listen((_) => scheduleRefresh());
  }

  /// Finishes a waiting rebuild now: the app may be closed any moment.
  Future<void> flush() async {
    if (!(_rescheduleDebounce?.isActive ?? false)) return;
    _rescheduleDebounce!.cancel();
    await rescheduleAll();
  }

  @override
  void onClose() {
    _rescheduleDebounce?.cancel();
    _changes?.cancel();
    _noteReminders?.cancel();
    super.onClose();
  }

  /// Rebuilds every reminder from the database (source of truth). One at a
  /// time: two at once could each leave a copy of the same reminder.
  Future<void> rescheduleAll() {
    final run = _rebuilds.then((_) => _rescheduleAll());
    _rebuilds = run.catchError((_) {});
    return run;
  }

  Future<void> _rescheduleAll() async {
    if (permissionGranted.value == false) return;
    if (Platform.isIOS && _named != Get.locale) await _register();
    final tasks = await sl<TaskRepository>().allActive();
    final notes = await sl<NoteRepository>().watchReminders().first;
    final auto = _settings.autoReminders.value;
    final keys = (await sl<TaskRepository>().watchCompletions().first)
        .map((c) => TaskPlanner.key(c.taskId, c.date))
        .toSet();
    final now = DateTime.now();
    final today = LocalDate.fromDateTime(now);
    final planned = <_Planned>[];

    if (_settings.notifies(NotifyKind.tasks)) {
      for (final t in tasks) {
        if (t.isSubtask) continue;
        if (t.remindAt case final at? when !t.isDone) {
          if (at.isAfter(now)) planned.add(_Planned.task(t, at, t.dueDate ?? LocalDate.fromDateTime(at)));
          continue;
        }
        final before = reminderFor(t, auto: auto);
        if (before == null) continue;
        final minute = t.dueMinute ?? 9 * 60;
        if (t.isRecurring) {
          for (final d in t.recurrence!.occurrences(today, today.addDays(_horizonDays))) {
            if (keys.contains(TaskPlanner.key(t.id, d))) continue;
            final at = d.atMinute(minute).subtract(Duration(minutes: before));
            if (at.isAfter(now)) planned.add(_Planned.task(t, at, d));
          }
        } else if (!t.isDone && t.dueDate != null) {
          final at = t.dueDate!.atMinute(minute).subtract(Duration(minutes: before));
          if (at.isAfter(now)) planned.add(_Planned.task(t, at, t.dueDate!));
        }
      }
    }
    if (_settings.notifies(NotifyKind.notes)) {
      for (final n in notes) {
        if (n.remindAt!.isAfter(now)) planned.add(_Planned.note(n, n.remindAt!));
      }
    }
    planned.sort((a, b) => a.at.compareTo(b.at));

    // Cancel what we scheduled before, then schedule the new window. One that
    // already fired may still be on screen, and one put off comes back: they
    // stay until their task is done.
    final open = {for (final t in tasks) t.id: t};
    final noteIds = {for (final n in notes) n.id};
    for (final row in await _db.select(_db.scheduledNotifications).get()) {
      final fired = row.fireAt.isBefore(now) && now.difference(row.fireAt).inDays < 2;
      if (fired || (row.kind == _snoozed && row.fireAt.isAfter(now))) {
        final bool done;
        if (_field(row.payload, 'type') == 'note') {
          done = !noteIds.contains(row.entityId);
        } else {
          final task = open[row.entityId];
          final date = task == null || !task.isRecurring ? null : _dateOf(row.payload);
          done = task == null || task.isDone || (date != null && keys.contains(TaskPlanner.key(task.id, date)));
        }
        if (!done) continue;
      }
      await _plugin.cancel(id: row.id + 100);
      await (_db.delete(_db.scheduledNotifications)..where((r) => r.id.equals(row.id))).go();
    }

    for (final p in planned.take(_maxPending)) {
      await _add(p);
    }
    await _scheduleDailySummary(tasks, keys);
    await _scheduleFlashcards();
  }

  static const _snoozed = 'snooze';

  Future<void> _add(_Planned p, {bool snoozed = false}) async {
    final row = await _db
        .into(_db.scheduledNotifications)
        .insertReturning(
          ScheduledNotificationsCompanion.insert(
            kind: snoozed ? _snoozed : p.kind.name,
            entityId: Value(p.id),
            fireAt: p.at.toUtc(),
            title: p.title,
            body: p.body,
            payload: Value(p.payload),
          ),
        );
    final details = _details(
      p.kind,
      category: AndroidNotificationCategory.reminder,
      buttons: p.kind == NotifyKind.tasks ? Buttons.task : Buttons.note,
    );
    Future<void> set(AndroidScheduleMode mode) => _plugin.zonedSchedule(
      id: row.id + 100, // ids < 100 are reserved for fixed notifications
      title: row.title,
      body: row.body,
      scheduledDate: tz.TZDateTime.from(row.fireAt, tz.local),
      notificationDetails: details,
      androidScheduleMode: mode,
      payload: row.payload,
    );
    try {
      await set(await _mode());
    } on PlatformException {
      // Exact alarm revoked between check and call: fall back to inexact.
      exactAlarms.value = false;
      await set(AndroidScheduleMode.inexactAllowWhileIdle);
    }
  }

  static String? _field(String? payload, String name) {
    try {
      return (jsonDecode(payload ?? '{}') as Map)[name] as String?;
    } catch (_) {
      return null;
    }
  }

  static LocalDate? _dateOf(String? payload) => LocalDate.tryParse(_field(payload, 'date'));

  /// Minutes before the due time to remind, or null for none. An explicit
  /// choice always wins. With automatic reminders on, things due at a set
  /// time get a 10-minute heads-up and important dated ones a 9:00 reminder.
  static int? reminderFor(TaskItem t, {required bool auto}) {
    final chosen = t.reminderMinutesBefore;
    if (chosen != null) return chosen < 0 ? null : chosen;
    if (!auto || (t.dueDate == null && !t.isRecurring)) return null;
    if (t.dueMinute != null) return 10;
    return t.priority == TaskPriority.high ? 0 : null;
  }

  static const _flashBase = 40; // 40–46: one per day of the coming week

  /// Daily "cards are waiting" reminder, only on days when cards are due.
  Future<void> _scheduleFlashcards() async {
    for (var i = 0; i < 7; i++) {
      await _plugin.cancel(id: _flashBase + i);
    }
    final s = _settings;
    if (!s.flashcardReminder.value) return;
    final repo = sl<FlashcardRepository>();
    if (await repo.countCards() == 0) return;
    final due = await repo.forecast();
    final now = DateTime.now();
    final today = LocalDate.fromDateTime(now);
    // Cards left over from earlier days are still waiting today.
    var waiting = 0;
    for (var i = 0; i < due.length; i++) {
      waiting += due[i];
      final at = today.addDays(i).atMinute(s.flashcardReminderMinute.value);
      if (waiting == 0 || !at.isAfter(now)) continue;
      await _plugin.zonedSchedule(
        id: _flashBase + i,
        title: 'notif_flash_title'.tr,
        body: 'cards_to_review'.trCount(waiting),
        scheduledDate: tz.TZDateTime.from(at, tz.local),
        notificationDetails: _details(NotifyKind.cards),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: jsonEncode({'type': 'route', 'route': Routes.flashcards}),
      );
    }
  }

  static const _summaryBase = 50; // 50-56: one per day of the coming week

  /// One for each day of the coming week, so mornings keep coming when the
  /// app isn't opened in between. Rebuilt with fresh counts on every change.
  Future<void> _scheduleDailySummary(List<TaskItem> tasks, Set<String> keys) async {
    await _plugin.cancel(id: 1); // earlier versions
    for (var i = 0; i < 7; i++) {
      await _plugin.cancel(id: _summaryBase + i);
    }
    if (!_settings.dailySummary.value) return;
    final now = DateTime.now();
    final today = LocalDate.fromDateTime(now);
    for (var i = 0; i < 7; i++) {
      final day = today.addDays(i), at = day.atMinute(_settings.dailySummaryMinute.value);
      if (!at.isAfter(now)) continue;
      final b = TaskPlanner.bucket(tasks, keys, today: day);
      final count = b.today.length + b.overdue.length + b.routinesToday.length;
      await _plugin.zonedSchedule(
        id: _summaryBase + i,
        title: 'notif_daily_title'.tr,
        body: count == 0 ? 'notif_daily_empty'.tr : 'notif_daily_body'.trWith({'count': count}),
        scheduledDate: tz.TZDateTime.from(at, tz.local),
        notificationDetails: _details(NotifyKind.summary),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: jsonEncode({'type': 'today'}),
      );
    }
  }

  static const _processingId = 4;

  /// Ongoing, silent notification while a capture is transcribed/analyzed,
  /// so the person knows they can leave the app.
  Future<void> showProcessing(String captureId, String stage) async {
    await _plugin.show(
      id: _processingId,
      title: stage,
      body: 'processing_background_hint'.tr,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          chOngoing,
          'channel_ongoing'.tr,
          importance: Importance.low,
          priority: Priority.low,
          ongoing: true,
          onlyAlertOnce: true,
          showProgress: true,
          indeterminate: true,
          playSound: false,
          enableVibration: false,
        ),
        iOS: const DarwinNotificationDetails(presentSound: false, presentBanner: false, presentList: true),
      ),
      payload: jsonEncode({'type': 'capture', 'id': captureId}),
    );
  }

  Future<void> clearProcessing() => _plugin.cancel(id: _processingId);

  Future<void> showCaptureResult(String captureId, {required String title, required String body}) async {
    if (!_settings.notifies(NotifyKind.captures)) return;
    await _plugin.show(
      id: _captureBase + captureId.hashCode.abs() % 100000,
      title: title,
      body: body,
      notificationDetails: _details(NotifyKind.captures),
      payload: jsonEncode({'type': 'capture', 'id': captureId}),
    );
  }

  /// One-off alert for clock tools (Pomodoro phase end, etc.). Fixed ids
  /// 10–99 are reserved for these.
  Future<void> scheduleAlert({
    required int id,
    required DateTime at,
    required String title,
    required String body,
    String? route,
  }) async {
    final details = _details(
      NotifyKind.focus,
      category: AndroidNotificationCategory.alarm,
      level: InterruptionLevel.timeSensitive,
    );
    final payload = route == null ? null : jsonEncode({'type': 'route', 'route': route});
    final when = tz.TZDateTime.from(at, tz.local);
    try {
      // Timer-like alerts are useless if late: always try exact first.
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: when,
        notificationDetails: details,
        androidScheduleMode: await _mode(exact: true),
        payload: payload,
      );
    } on PlatformException {
      exactAlarms.value = false;
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: when,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: payload,
      );
    }
  }

  Future<void> cancelAlert(int id) => _plugin.cancel(id: id);

  // ------------------------------------------------- live clock notifications

  static const timerId = 11, stopwatchId = 12, pomodoroId = 13;

  /// Pinned notification for a running clock tool. The system draws the
  /// ticking time itself from [anchor], so the app posts an update only when
  /// something changes (start, pause, finish) - never once per second.
  Future<void> showOngoing({
    required int id,
    required String title,
    required String body,
    required String route,
    required List<(String, String)> actions,
    int? tab,
    DateTime? anchor,
    bool countDown = false,
    Duration? removeAfter,
  }) async {
    if (!Platform.isAndroid || permissionGranted.value == false) return;
    try {
      await _plugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            chOngoing,
            'channel_ongoing'.tr,
            importance: Importance.low,
            priority: Priority.low,
            ongoing: true,
            autoCancel: false,
            onlyAlertOnce: true,
            playSound: false,
            enableVibration: false,
            category: AndroidNotificationCategory.stopwatch,
            visibility: NotificationVisibility.public,
            showWhen: anchor != null,
            when: anchor?.millisecondsSinceEpoch,
            usesChronometer: anchor != null,
            chronometerCountDown: countDown,
            timeoutAfter: removeAfter?.inMilliseconds,
            actions: [
              for (final (action, label) in actions)
                AndroidNotificationAction(action, label.tr, showsUserInterface: false, cancelNotification: false),
            ],
          ),
        ),
        payload: jsonEncode({'type': 'clock', 'route': route, 'tab': ?tab}),
      );
    } on PlatformException catch (e) {
      debugPrint('ongoing notification: ${e.code}');
    }
  }

  static int preAlarmId(int nativeId) => 5000000 + nativeId;

  Future<void> schedulePreAlarm({
    required int nativeId,
    required DateTime at,
    required DateTime ringsAt,
    required String label,
  }) async {
    ensureTimeZones();
    await _plugin.zonedSchedule(
      id: preAlarmId(nativeId),
      title: 'prealarm_title'.trWith({'time': Fmt.time(ringsAt)}),
      body: label.isEmpty ? 'prealarm_body'.tr : label,
      scheduledDate: tz.TZDateTime.from(at, tz.local),
      notificationDetails: _details(
        NotifyKind.alarms,
        category: AndroidNotificationCategory.reminder,
        // Pointless once the alarm itself rings.
        timeoutAfter: ringsAt.difference(at).inMilliseconds,
        buttons: Buttons.alarm,
      ),
      androidScheduleMode: await _mode(),
      payload: jsonEncode({'type': 'clock', 'route': Routes.clock, 'alarm': nativeId}),
    );
  }

  /// Upcoming reminders for the in-app reminders screen.
  Future<List<ScheduledNotificationRow>> upcoming() =>
      (_db.select(_db.scheduledNotifications)
            ..where((r) => r.fireAt.isBiggerThanValue(DateTime.now()))
            ..orderBy([(r) => OrderingTerm.asc(r.fireAt)]))
          .get();

  static DateTime _later() => DateTime.now().add(const Duration(minutes: 10));

  /// Kept with the other reminders, so a rebuild neither loses it nor lets
  /// it ring for something done in the meantime.
  Future<void> _snooze(_Planned p) async {
    if (Platform.isAndroid) exactAlarms.value = await _android?.canScheduleExactNotifications() ?? false;
    await _add(p, snoozed: true);
  }

  /// Routes a notification tap or action. Payloads are app-generated JSON
  /// and are still parsed defensively.
  Future<void> handlePayload(String? payload, {String? actionId}) async {
    if (payload == null) return;
    Map<String, dynamic> p;
    try {
      final d = jsonDecode(payload);
      if (d is! Map<String, dynamic>) return;
      p = d;
    } catch (_) {
      return;
    }
    final id = p['id'];
    switch (p['type']) {
      case 'task' when id is String:
        final repo = sl<TaskRepository>();
        final task = await repo.getTask(id);
        if (task == null) return;
        if (actionId == 'done') {
          final date = LocalDate.tryParse(p['date'] as String?);
          task.isRecurring && date != null
              ? await repo.setOccurrenceDone(id, date, true)
              : await repo.setDone(id, true);
          return;
        }
        if (actionId == 'snooze') return _snooze(_Planned.task(task, _later(), _dateOf(payload) ?? LocalDate.today()));
        await Get.toNamed(Routes.task, arguments: id);
      case 'note' when id is String:
        final note = await sl<NoteRepository>().getNote(id);
        if (note == null) return;
        if (actionId == 'snooze') return _snooze(_Planned.note(note, _later()));
        await Get.toNamed(Routes.note, arguments: id);
      case 'capture' when id is String:
        await Get.toNamed(Routes.captureResult, arguments: id);
      case 'clock':
        if (actionId != null) return ClockActions.run(actionId, alarm: p['alarm'] as int?);
        final route = p['route'];
        if (route is String && route.startsWith('/') && Get.currentRoute != route) {
          await Get.toNamed(route, arguments: p['tab'] is int ? p['tab'] : null);
        }
      case 'models':
        await Get.toNamed(Routes.models);
      case 'route' when p['route'] is String && (p['route'] as String).startsWith('/'):
        await Get.toNamed(p['route'] as String);
      case 'today':
        Get.until((r) => r.settings.name == Routes.home || r.isFirst);
    }
  }
}

/// The sets of buttons a notification can carry.
enum Buttons {
  task(['done', 'snooze']),
  note(['snooze']),
  alarm(['alarm_skip']);

  const Buttons(this.actions);
  final List<String> actions;
}

class _Planned {
  _Planned.task(TaskItem t, this.at, LocalDate date)
    : kind = NotifyKind.tasks,
      id = t.id,
      title = t.title,
      body = t.dueMinute == null
          ? Fmt.relativeDate(date)
          : 'notif_task_due'.trWith({'time': Fmt.minuteOfDay(t.dueMinute!)}),
      payload = jsonEncode({'type': 'task', 'id': t.id, 'date': date.key});

  /// What a private note is called stays private.
  _Planned.note(Note n, this.at)
    : kind = NotifyKind.notes,
      id = n.id,
      title = n.isLocked || n.isEmpty
          ? 'notif_note_title'.tr
          : (n.title.trim().isEmpty ? firstLine(n.plainText) : n.title.trim()),
      body = 'notif_note_body'.tr,
      payload = jsonEncode({'type': 'note', 'id': n.id});

  final NotifyKind kind;
  final String id, title, body, payload;
  final DateTime at;
}

/// A button on a notification, pressed while the app may not be running.
/// Runs in a background isolate and passes it on to whoever can act on it.
@pragma('vm:entry-point')
Future<void> notificationActionInBackground(NotificationResponse r) async {
  if (r.actionId == null || r.payload == null) return;
  WidgetsFlutterBinding.ensureInitialized();
  await ClockActions.fromBackground(r.actionId!, r.payload!);
}
