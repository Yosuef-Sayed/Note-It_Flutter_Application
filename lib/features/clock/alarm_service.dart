import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:alarm/alarm.dart';
import 'package:alarm/utils/alarm_set.dart';
import 'package:drift/drift.dart' show OrderingTerm, Value;
import 'package:flutter/foundation.dart';
import 'package:get/get.dart' hide Value;

import '../../core/di/injector.dart';
import '../../core/services/notify_kind.dart';
import '../../core/services/settings_service.dart';
import '../../data/database/app_database.dart';
import '../../domain/services/clock_math.dart';
import '../../routes/app_routes.dart';
import '../notifications/notification_service.dart';

/// A user alarm (local only; alarms are per-device by nature).
@immutable
class AlarmEntry {
  const AlarmEntry({
    required this.id,
    required this.minute,
    this.label = '',
    this.weekdays = const {},
    this.enabled = true,
    this.sound = 'dawn',
    this.vibrate = true,
    this.snoozeMinutes = 10,
    this.gradualVolume = true,
  });

  final int id;
  final String label;

  /// Minutes after midnight (local time).
  final int minute;

  /// ISO weekdays; empty = rings once.
  final Set<int> weekdays;
  final bool enabled;
  final String sound;
  final bool vibrate;
  final int snoozeMinutes;
  final bool gradualVolume;

  bool get repeats => weekdays.isNotEmpty;
  DateTime next(DateTime now) => ClockMath.nextAlarm(minute, weekdays, now);

  /// Native alarm id for one of this alarm's slots: 0 = one-shot, 1–7 = the
  /// weekday it rings on.
  int nativeId(int slot) => id * 10 + slot;
  static int rowId(int nativeId) => nativeId ~/ 10;

  /// Everything that must be armed natively so the alarm keeps ringing for a
  /// week even if the app is never opened: one entry per repeat day. (Arming
  /// only the next ring meant a repeating alarm stopped from its
  /// notification never rang again until the app ran.)
  ///
  /// [skip] holds native id → the occurrence the person cancelled.
  Map<int, DateTime> plan(DateTime now, {Map<int, int> skip = const {}}) {
    if (!enabled) return const {};
    DateTime occurrence(int slot, Set<int> days) {
      final at = ClockMath.nextAlarm(minute, days, now);
      return skip[nativeId(slot)] == at.millisecondsSinceEpoch ? ClockMath.nextAlarm(minute, days, at) : at;
    }

    if (!repeats) return {nativeId(0): occurrence(0, const {})};
    return {
      for (final d in weekdays) nativeId(d): occurrence(d, {d}),
    };
  }

  AlarmEntry copyWith({
    String? label,
    int? minute,
    Set<int>? weekdays,
    bool? enabled,
    String? sound,
    bool? vibrate,
    int? snoozeMinutes,
    bool? gradualVolume,
  }) => AlarmEntry(
    id: id,
    label: label ?? this.label,
    minute: minute ?? this.minute,
    weekdays: weekdays ?? this.weekdays,
    enabled: enabled ?? this.enabled,
    sound: sound ?? this.sound,
    vibrate: vibrate ?? this.vibrate,
    snoozeMinutes: snoozeMinutes ?? this.snoozeMinutes,
    gradualVolume: gradualVolume ?? this.gradualVolume,
  );

  static AlarmEntry of(AlarmRow r) => AlarmEntry(
    id: r.id,
    label: r.label,
    minute: r.minute,
    weekdays: {for (final d in (jsonDecode(r.weekdays) as List)) d as int},
    enabled: r.enabled,
    sound: r.sound,
    vibrate: r.vibrate,
    snoozeMinutes: r.snoozeMinutes,
    gradualVolume: r.gradualVolume,
  );
}

/// Original tones shipped in assets/sounds (see tool/make_sounds.py).
const alarmSounds = ['dawn', 'chime', 'bloom', 'oasis', 'lighthouse', 'pulse'];

/// Alarm ids reserved for the timer (user alarms are small autoincrement ids).
const kTimerAlarmId = 900001;

/// Schedules alarms through the `alarm` plugin: Android's AlarmManager
/// alarm-clock API (rings even when the app is closed) and, on iOS, a
/// background audio session (rings while the app is alive in the background
/// - iOS does not let third-party apps ring after being force-quit, so a
/// warning notification is shown if that happens).
class AlarmService extends GetxService {
  final AppDatabase _db = sl<AppDatabase>();
  final alarms = <AlarmEntry>[].obs;
  final ringing = Rxn<AlarmSettings>();
  StreamSubscription<List<AlarmRow>>? _dbSub;
  StreamSubscription<AlarmSet>? _ringSub;
  static const _kScheduled = 'alarms.scheduled';
  static const _kSkip = 'alarms.skip';
  static const preAlarm = Duration(minutes: 10);

  /// Called when an alarm starts ringing (the app shows the ring screen).
  void Function(AlarmSettings)? onRing;
  bool _ready = false;

  Future<AlarmService> init() async {
    try {
      await Alarm.init();
      _ready = true;
    } catch (e) {
      // Plugin unavailable (tests / unsupported platform): alarms stay stored.
      debugPrint('Alarm init failed: ${e.runtimeType}');
      return this;
    }
    _dbSub = (_db.select(_db.alarms)..orderBy([(a) => OrderingTerm.asc(a.minute)])).watch().listen(
      (rows) => alarms.assignAll(rows.map(AlarmEntry.of)),
    );
    var previous = <int>{};
    _ringSub = Alarm.ringing.listen((set) {
      final ids = {for (final a in set.alarms) a.id};
      for (final a in set.alarms) {
        if (!previous.contains(a.id)) {
          ringing.value = a;
          onRing?.call(a);
        }
      }
      // An alarm stopped ringing (stopped from the notification, the ring
      // screen or snoozed): re-arm repeating ones, retire one-shots.
      for (final gone in previous.difference(ids)) {
        unawaited(_afterRing(gone));
      }
      if (ids.isEmpty) ringing.value = null;
      previous = ids;
    });
    await resync();
    return this;
  }

  @override
  void onClose() {
    _dbSub?.cancel();
    _ringSub?.cancel();
    super.onClose();
  }

  Future<Map<int, int>> _map(String key) async {
    final raw = await _db.getKv(key);
    if (raw == null) return {};
    try {
      return {for (final e in (jsonDecode(raw) as Map<String, dynamic>).entries) int.parse(e.key): e.value as int};
    } catch (_) {
      return {};
    }
  }

  Future<void> _store(String key, Map<int, int> m) =>
      _db.setKv(key, jsonEncode({for (final e in m.entries) '${e.key}': e.value}));

  final _snoozing = <int>{};
  Future<void>? _syncing;

  /// Makes the native schedule match the table (app start, edits, time-zone
  /// change). Runs one at a time.
  Future<void> resync() async {
    while (_syncing != null) {
      await _syncing;
    }
    final job = _resync();
    _syncing = job;
    try {
      await job;
    } finally {
      _syncing = null;
    }
  }

  Future<void> _resync() async {
    if (!_ready) return;
    final now = DateTime.now();
    final last = await _map(_kScheduled);
    final skip = (await _map(_kSkip))..removeWhere((_, ms) => ms < now.millisecondsSinceEpoch);
    final pending = {for (final a in await Alarm.getAlarms()) a.id: a};
    final ringingIds = {for (final a in Alarm.ringing.value.alarms) a.id};
    final want = <int, (AlarmEntry, DateTime)>{};
    final armed = <int, int>{};

    for (var a in (await _db.select(_db.alarms).get()).map(AlarmEntry.of)) {
      final id = a.nativeId(0);
      final rangAt = last[id];
      if (a.enabled && !a.repeats && rangAt != null && rangAt <= now.millisecondsSinceEpoch) {
        final snoozed = pending[id]?.dateTime.isAfter(now) ?? false;
        if (!snoozed && !ringingIds.contains(id)) {
          // A one-time alarm that already rang is done.
          a = a.copyWith(enabled: false);
          await _write(a);
        }
      }
      a.plan(now, skip: skip).forEach((k, at) => want[k] = (a, at));
    }

    for (final id in pending.keys) {
      if (!want.containsKey(id) && id != kTimerAlarmId && !ringingIds.contains(id)) await Alarm.stop(id);
    }
    for (final MapEntry(key: id, value: (a, at)) in want.entries) {
      if (ringingIds.contains(id)) {
        if (last[id] != null) armed[id] = last[id]!;
        continue;
      }
      final p = pending[id];
      // Keep a snooze that's still ahead; replace anything out of date.
      final snoozed = p != null && last[id] != null && p.dateTime.isAfter(now) && p.dateTime.isBefore(at);
      if (snoozed && p.dateTime.difference(now) <= const Duration(hours: 1)) {
        armed[id] = p.dateTime.millisecondsSinceEpoch;
        continue;
      }
      armed[id] = at.millisecondsSinceEpoch;
      if (p == null || p.dateTime != at || p.assetAudioPath != _asset(a.sound)) await _arm(a, id, at);
    }
    await _store(_kSkip, skip);
    await _store(_kScheduled, armed);
    await _schedulePreAlarms(want, last.keys.toSet());
  }

  /// "Alarm in 10 minutes" with a one-tap way to cancel that ring.
  Future<void> _schedulePreAlarms(Map<int, (AlarmEntry, DateTime)> want, Set<int> previous) async {
    if (!Get.isRegistered<NotificationService>()) return;
    final ns = Get.find<NotificationService>();
    final now = DateTime.now();
    for (final id in previous.difference(want.keys.toSet())) {
      await ns.cancelAlert(NotificationService.preAlarmId(id));
    }
    final wanted = Get.find<SettingsService>().notifies(NotifyKind.alarms);
    for (final MapEntry(key: id, value: (a, at)) in want.entries) {
      final when = at.subtract(preAlarm);
      if (wanted && when.isAfter(now)) {
        await ns.schedulePreAlarm(nativeId: id, at: when, ringsAt: at, label: a.label);
      } else {
        await ns.cancelAlert(NotificationService.preAlarmId(id));
      }
    }
  }

  /// Cancels only the coming ring: a one-time alarm is switched off, a
  /// repeating one skips this occurrence and rings again next time.
  Future<void> skipNext(int nativeId) async {
    final row = await (_db.select(_db.alarms)..where((a) => a.id.equals(AlarmEntry.rowId(nativeId)))).getSingleOrNull();
    if (row == null) return;
    final a = AlarmEntry.of(row);
    if (!a.repeats) {
      await _write(a.copyWith(enabled: false));
    } else {
      final at = a.plan(DateTime.now())[nativeId];
      if (at == null) return;
      await _store(_kSkip, {...await _map(_kSkip), nativeId: at.millisecondsSinceEpoch});
    }
    await resync();
  }

  Future<void> _afterRing(int nativeId) async {
    if (nativeId == kTimerAlarmId || _snoozing.contains(nativeId)) return;
    // A snooze re-registers the same id in the future; leave it alone.
    final pending = await Alarm.getAlarm(nativeId);
    if (pending != null && pending.dateTime.isAfter(DateTime.now())) return;
    await resync();
  }

  static String _asset(String sound) => 'assets/sounds/${alarmSounds.contains(sound) ? sound : 'dawn'}.wav';

  AlarmSettings _settings(AlarmEntry a, int nativeId, DateTime at) => AlarmSettings(
    id: nativeId,
    dateTime: at,
    // PCM loops without a gap; compressed audio stutters at every repeat.
    assetAudioPath: _asset(a.sound),
    loopAudio: true,
    // Swiping the app away must not silence a ringing alarm.
    androidStopAlarmOnTermination: false,
    vibrate: a.vibrate,
    volumeSettings: a.gradualVolume
        ? VolumeSettings.fade(fadeDuration: Duration(seconds: 30), volume: 0.9)
        : VolumeSettings.fixed(volume: 0.9),
    notificationSettings: NotificationSettings(
      title: a.label.isEmpty ? 'alarm'.tr : a.label,
      body: 'alarm_ringing_body'.tr,
      stopButton: 'stop'.tr,
      androidSnoozeButton: 'snooze'.tr,
      icon: 'ic_stat_noteit',
      // A stray swipe must not silence an alarm; Stop and Snooze do.
      androidStopAlarmOnDismiss: false,
    ),
    androidSnoozeDuration: Duration(minutes: a.snoozeMinutes.clamp(1, 60)),
    warningNotificationOnKill: Platform.isIOS,
    androidFullScreenIntent: true,
    payload: jsonEncode({'type': 'route', 'route': Routes.clock}),
  );

  Future<void> _arm(AlarmEntry a, int nativeId, DateTime at) async {
    if (Platform.isIOS) {
      await Alarm.setWarningNotificationOnKill('alarm_kill_title'.tr, 'alarm_kill_body'.tr);
    }
    await Alarm.set(alarmSettings: _settings(a, nativeId, at));
  }

  Future<void> _write(AlarmEntry a) => (_db.update(_db.alarms)..where((x) => x.id.equals(a.id))).write(
    AlarmsCompanion(
      label: Value(a.label.trim()),
      minute: Value(a.minute),
      weekdays: Value(jsonEncode(a.weekdays.toList()..sort())),
      enabled: Value(a.enabled),
      sound: Value(a.sound),
      vibrate: Value(a.vibrate),
      snoozeMinutes: Value(a.snoozeMinutes),
      gradualVolume: Value(a.gradualVolume),
    ),
  );

  Future<AlarmEntry> create(AlarmEntry draft) async {
    final id = await _db
        .into(_db.alarms)
        .insert(
          AlarmsCompanion.insert(
            minute: draft.minute,
            label: Value(draft.label.trim()),
            weekdays: Value(jsonEncode(draft.weekdays.toList()..sort())),
            sound: Value(draft.sound),
            vibrate: Value(draft.vibrate),
            snoozeMinutes: Value(draft.snoozeMinutes),
            gradualVolume: Value(draft.gradualVolume),
            createdAt: DateTime.now().toUtc(),
          ),
        );
    await resync();
    return AlarmEntry.of(await (_db.select(_db.alarms)..where((a) => a.id.equals(id))).getSingle());
  }

  Future<void> save(AlarmEntry a) async {
    await _write(a);
    await resync();
  }

  Future<void> setEnabled(AlarmEntry a, bool on) => save(a.copyWith(enabled: on));

  Future<void> delete(int id) async {
    await (_db.delete(_db.alarms)..where((a) => a.id.equals(id))).go();
    await resync();
  }

  /// Stop button on the ring screen.
  Future<void> stop(int id) async {
    await Alarm.stop(id);
    if (id != kTimerAlarmId) await _afterRing(id);
  }

  /// Snooze from the ring screen (works on both platforms).
  Future<void> snooze(AlarmSettings ringingAlarm) async {
    final row = await (_db.select(
      _db.alarms,
    )..where((a) => a.id.equals(AlarmEntry.rowId(ringingAlarm.id)))).getSingleOrNull();
    final minutes = row?.snoozeMinutes ?? 10;
    // Stopping the ring looks like "finished" to the ring listener; without
    // this a one-time alarm would be retired before its snooze is set.
    _snoozing.add(ringingAlarm.id);
    try {
      await Alarm.stop(ringingAlarm.id);
      final at = DateTime.now().add(Duration(minutes: minutes));
      await Alarm.set(alarmSettings: ringingAlarm.copyWith(dateTime: at));
      await _store(_kScheduled, {...await _map(_kScheduled), ringingAlarm.id: at.millisecondsSinceEpoch});
    } finally {
      _snoozing.remove(ringingAlarm.id);
    }
  }

  /// Timer completion rings like an alarm so it's heard with the app closed.
  Future<void> armTimer(DateTime at, {String? label}) => Alarm.set(
    alarmSettings: AlarmSettings(
      id: kTimerAlarmId,
      dateTime: at,
      assetAudioPath: _asset(Get.find<SettingsService>().timerSound.value),
      loopAudio: true,
      androidStopAlarmOnTermination: false,
      vibrate: true,
      volumeSettings: VolumeSettings.fade(fadeDuration: Duration(seconds: 5), volume: 0.8),
      notificationSettings: NotificationSettings(
        title: label == null || label.isEmpty ? 'timer_done'.tr : label,
        body: 'timer_done_body'.tr,
        stopButton: 'stop'.tr,
        icon: 'ic_stat_noteit',
      ),
      warningNotificationOnKill: Platform.isIOS,
      payload: jsonEncode({'type': 'route', 'route': Routes.clock}),
    ),
  );

  Future<void> cancelTimer() => Alarm.stop(kTimerAlarmId);
}
