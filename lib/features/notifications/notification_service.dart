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
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../core/di/injector.dart';
import '../../core/localization/app_translations.dart';
import '../../core/services/settings_service.dart';
import '../../core/utils/formatters.dart';
import '../../data/database/app_database.dart';
import '../../data/repositories/change_tracker.dart';
import '../../data/repositories/flashcard_repository.dart';
import '../../data/repositories/task_repository_impl.dart';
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
  StreamSubscription<Object?>? _changes;
  Future<void> _rebuilds = Future.value();

  static const chReminders = 'reminders';
  static const chSummary = 'summary';
  static const chAi = 'ai';
  static const chDownloads = 'downloads';
  static const chTimers = 'timers';
  static const chOngoing = 'ongoing';
  static const _summaryId = 1;
  static const _captureBase = 2000000;

  /// Rolling window: iOS allows 64 pending notifications per app, so we only
  /// keep the next ~14 days scheduled and refresh on every app start.
  static const _horizonDays = 14;
  static const _maxPending = 60;

  /// Payload of the notification that launched the app (handled after the
  /// first frame).
  String? launchPayload;

  Future<NotificationService> init({bool background = false}) async {
    ensureTimeZones();
    await _syncTimezone();
    const android = AndroidInitializationSettings('@drawable/ic_stat_noteit');
    const darwin = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    await _plugin.initialize(
      settings: const InitializationSettings(android: android, iOS: darwin),
      onDidReceiveNotificationResponse: (r) => handlePayload(r.payload, actionId: r.actionId),
      onDidReceiveBackgroundNotificationResponse: notificationActionInBackground,
    );
    if (background) return this..permissionGranted.value = true;
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) launchPayload = launch!.notificationResponse?.payload;
    await _createChannels();
    await refreshPermissionState();
    return this;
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

  Future<void> _createChannels() async {
    final a = _android;
    if (a == null) return;
    await a.createNotificationChannel(
      AndroidNotificationChannel(chReminders, 'channel_reminders'.tr, importance: Importance.high),
    );
    await a.createNotificationChannel(
      AndroidNotificationChannel(chSummary, 'channel_summary'.tr, importance: Importance.defaultImportance),
    );
    await a.createNotificationChannel(
      AndroidNotificationChannel(chAi, 'channel_ai'.tr, importance: Importance.defaultImportance),
    );
    await a.createNotificationChannel(
      AndroidNotificationChannel(chDownloads, 'channel_downloads'.tr, importance: Importance.low),
    );
    await a.createNotificationChannel(
      AndroidNotificationChannel(chTimers, 'channel_timers'.tr, importance: Importance.high),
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

  Future<void> refreshPermissionState() async {
    if (Platform.isAndroid) {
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
    String channel, {
    List<AndroidNotificationAction> actions = const [],
    String? channelName,
  }) => NotificationDetails(
    android: AndroidNotificationDetails(
      channel,
      channelName ?? 'channel_$channel'.tr,
      importance: channel == chReminders ? Importance.high : Importance.defaultImportance,
      priority: channel == chReminders ? Priority.high : Priority.defaultPriority,
      category: channel == chReminders ? AndroidNotificationCategory.reminder : null,
      actions: actions,
      // Hide note/task text on the lock screen.
      visibility: NotificationVisibility.private,
    ),
    iOS: const DarwinNotificationDetails(threadIdentifier: 'noteit'),
  );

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
    final tasks = await sl<TaskRepository>().allActive();
    final auto = Get.find<SettingsService>().autoReminders.value;
    final keys = (await sl<TaskRepository>().watchCompletions().first)
        .map((c) => TaskPlanner.key(c.taskId, c.date))
        .toSet();
    final now = DateTime.now();
    final today = LocalDate.fromDateTime(now);
    final planned = <_Planned>[];

    for (final t in tasks) {
      if (t.isSubtask) continue;
      if (t.remindAt case final at? when !t.isDone) {
        if (at.isAfter(now)) planned.add(_Planned(t, at, t.dueDate ?? LocalDate.fromDateTime(at)));
        continue;
      }
      final before = reminderFor(t, auto: auto);
      if (before == null) continue;
      final minute = t.dueMinute ?? 9 * 60;
      if (t.isRecurring) {
        for (final d in t.recurrence!.occurrences(today, today.addDays(_horizonDays))) {
          if (keys.contains(TaskPlanner.key(t.id, d))) continue;
          final at = d.atMinute(minute).subtract(Duration(minutes: before));
          if (at.isAfter(now)) planned.add(_Planned(t, at, d));
        }
      } else if (!t.isDone && t.dueDate != null) {
        final at = t.dueDate!.atMinute(minute).subtract(Duration(minutes: before));
        if (at.isAfter(now)) planned.add(_Planned(t, at, t.dueDate!));
      }
    }
    planned.sort((a, b) => a.at.compareTo(b.at));

    // Cancel what we scheduled before, then schedule the new window. One that
    // already fired may still be on screen: it stays until its task is done.
    final open = {for (final t in tasks) t.id: t};
    for (final row in await _db.select(_db.scheduledNotifications).get()) {
      if (row.fireAt.isBefore(now) && now.difference(row.fireAt).inDays < 2) {
        final task = open[row.entityId];
        final date = task == null || !task.isRecurring ? null : _dateOf(row.payload);
        final done = task == null || task.isDone || (date != null && keys.contains(TaskPlanner.key(task.id, date)));
        if (!done) continue;
      }
      await _plugin.cancel(id: row.id + 100);
      await (_db.delete(_db.scheduledNotifications)..where((r) => r.id.equals(row.id))).go();
    }

    for (final p in planned.take(_maxPending - 2)) {
      final id = await _db
          .into(_db.scheduledNotifications)
          .insert(
            ScheduledNotificationsCompanion.insert(
              kind: 'task',
              entityId: Value(p.task.id),
              fireAt: p.at.toUtc(),
              title: p.task.title,
              body: p.task.dueMinute == null
                  ? Fmt.relativeDate(p.date)
                  : 'notif_task_due'.trWith({'time': Fmt.minuteOfDay(p.task.dueMinute!)}),
              payload: Value(jsonEncode({'type': 'task', 'id': p.task.id, 'date': p.date.key})),
            ),
          );
      final row = await (_db.select(_db.scheduledNotifications)..where((r) => r.id.equals(id))).getSingle();
      await _schedule(
        row,
        actions: [
          AndroidNotificationAction('done', 'notif_mark_done'.tr, showsUserInterface: false, cancelNotification: true),
          AndroidNotificationAction('snooze', 'notif_snooze'.tr, showsUserInterface: false, cancelNotification: true),
        ],
      );
    }
    await _scheduleDailySummary(tasks, keys);
    await _scheduleFlashcards();
  }

  static LocalDate? _dateOf(String? payload) {
    try {
      return LocalDate.tryParse((jsonDecode(payload ?? '{}') as Map)['date'] as String?);
    } catch (_) {
      return null;
    }
  }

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
    final s = Get.find<SettingsService>();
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
        notificationDetails: _details(chReminders),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: jsonEncode({'type': 'route', 'route': Routes.flashcards}),
      );
    }
  }

  Future<void> _schedule(ScheduledNotificationRow row, {List<AndroidNotificationAction> actions = const []}) async {
    try {
      await _plugin.zonedSchedule(
        id: row.id + 100, // ids < 100 are reserved for fixed notifications
        title: row.title,
        body: row.body,
        scheduledDate: tz.TZDateTime.from(row.fireAt, tz.local),
        notificationDetails: _details(chReminders, actions: actions),
        androidScheduleMode: await _mode(),
        payload: row.payload,
      );
    } on PlatformException {
      // Exact alarm revoked between check and call: fall back to inexact.
      exactAlarms.value = false;
      await _plugin.zonedSchedule(
        id: row.id + 100,
        title: row.title,
        body: row.body,
        scheduledDate: tz.TZDateTime.from(row.fireAt, tz.local),
        notificationDetails: _details(chReminders, actions: actions),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: row.payload,
      );
    }
  }

  Future<void> _scheduleDailySummary(List<TaskItem> tasks, Set<String> keys) async {
    await _plugin.cancel(id: _summaryId);
    final settings = Get.find<SettingsService>();
    if (!settings.dailySummary.value) return;
    final now = DateTime.now();
    final minute = settings.dailySummaryMinute.value;
    var day = LocalDate.fromDateTime(now);
    if (day.atMinute(minute).isBefore(now)) day = day.addDays(1);
    final b = TaskPlanner.bucket(tasks, keys, today: day);
    final count = b.today.length + b.overdue.length + b.routinesToday.length;
    await _plugin.zonedSchedule(
      id: _summaryId,
      title: 'notif_daily_title'.tr,
      body: count == 0 ? 'notif_daily_empty'.tr : 'notif_daily_body'.trWith({'count': count}),
      scheduledDate: tz.TZDateTime.from(day.atMinute(minute), tz.local),
      notificationDetails: _details(chSummary),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      payload: jsonEncode({'type': 'today'}),
    );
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
          chAi,
          'channel_ai'.tr,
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
    await _plugin.show(
      id: _captureBase + captureId.hashCode.abs() % 100000,
      title: title,
      body: body,
      notificationDetails: _details(chAi),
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
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        chTimers,
        'channel_timers'.tr,
        importance: Importance.high,
        priority: Priority.high,
        category: AndroidNotificationCategory.alarm,
      ),
      iOS: const DarwinNotificationDetails(interruptionLevel: InterruptionLevel.timeSensitive),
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
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          chReminders,
          'channel_reminders'.tr,
          importance: Importance.high,
          priority: Priority.high,
          category: AndroidNotificationCategory.reminder,
          // Pointless once the alarm itself rings.
          timeoutAfter: ringsAt.difference(at).inMilliseconds,
          actions: [
            AndroidNotificationAction(
              'alarm_skip',
              'prealarm_cancel'.tr,
              showsUserInterface: false,
              cancelNotification: true,
            ),
          ],
        ),
        iOS: const DarwinNotificationDetails(),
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
        if (actionId == 'snooze') {
          if (Platform.isAndroid) exactAlarms.value = await _android?.canScheduleExactNotifications() ?? false;
          await _plugin.zonedSchedule(
            id: 3000000 + id.hashCode.abs() % 100000,
            title: task.title,
            body: 'notif_snooze'.tr,
            scheduledDate: tz.TZDateTime.now(tz.local).add(const Duration(minutes: 10)),
            notificationDetails: _details(chReminders),
            androidScheduleMode: await _mode(),
            payload: payload,
          );
          return;
        }
        await Get.toNamed(Routes.task, arguments: id);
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

class _Planned {
  const _Planned(this.task, this.at, this.date);
  final TaskItem task;
  final DateTime at;
  final LocalDate date;
}

/// Handles "Mark done" from a notification while the app is not running.
/// Runs in a background isolate: opens its own database connection (Drift
/// shares the file safely across isolates in WAL mode).
@pragma('vm:entry-point')
Future<void> notificationActionInBackground(NotificationResponse r) async {
  if (r.actionId == null || r.payload == null) return;
  WidgetsFlutterBinding.ensureInitialized();
  Map<String, dynamic> p;
  try {
    p = jsonDecode(r.payload!) as Map<String, dynamic>;
  } catch (_) {
    return;
  }
  if (p['type'] == 'clock') return ClockActions.fromBackground(r.actionId!, alarm: p['alarm'] as int?);
  if (r.actionId != 'done') return;
  final id = p['id'];
  if (p['type'] != 'task' || id is! String) return;
  final db = AppDatabase.open();
  try {
    final tracker = ChangeTracker(db);
    await tracker.load();
    final repo = TaskRepositoryImpl(db, tracker);
    final task = await repo.getTask(id);
    if (task == null) return;
    final date = LocalDate.tryParse(p['date'] as String?);
    task.isRecurring && date != null ? await repo.setOccurrenceDone(id, date, true) : await repo.setDone(id, true);
  } finally {
    await db.close();
  }
}
