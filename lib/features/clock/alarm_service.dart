import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:alarm/alarm.dart';
import 'package:alarm/utils/alarm_set.dart';
import 'package:drift/drift.dart' show OrderingTerm, Value;
import 'package:flutter/foundation.dart';
import 'package:get/get.dart' hide Value;

import '../../core/di/injector.dart';
import '../../data/database/app_database.dart';
import '../../domain/services/clock_math.dart';
import '../../routes/app_routes.dart';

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
const alarmSounds = ['dawn', 'chime', 'bloom', 'pulse'];

/// Alarm ids reserved for the timer (user alarms are small autoincrement ids).
const kTimerAlarmId = 900001;

/// Schedules alarms through the `alarm` plugin: Android's AlarmManager
/// alarm-clock API (rings even when the app is closed) and, on iOS, a
/// background audio session (rings while the app is alive in the background
/// — iOS does not let third-party apps ring after being force-quit, so a
/// warning notification is shown if that happens).
class AlarmService extends GetxService {
  final AppDatabase _db = sl<AppDatabase>();
  final alarms = <AlarmEntry>[].obs;
  final ringing = Rxn<AlarmSettings>();
  StreamSubscription<List<AlarmRow>>? _dbSub;
  StreamSubscription<AlarmSet>? _ringSub;
  static const _kScheduled = 'alarms.scheduled';

  /// Called when a user alarm starts ringing (the app shows the ring screen).
  void Function(AlarmSettings)? onRing;

  Future<AlarmService> init() async {
    try {
      await Alarm.init();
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

  Future<Map<int, int>> _scheduledMap() async {
    final raw = await _db.getKv(_kScheduled);
    if (raw == null) return {};
    try {
      return {for (final e in (jsonDecode(raw) as Map<String, dynamic>).entries) int.parse(e.key): e.value as int};
    } catch (_) {
      return {};
    }
  }

  Future<void> _saveScheduled(Map<int, int> m) =>
      _db.setKv(_kScheduled, jsonEncode({for (final e in m.entries) '${e.key}': e.value}));

  /// Makes the plugin's schedule match the table (app start, edits, reboot,
  /// timezone change).
  Future<void> resync() async {
    final rows = (await _db.select(_db.alarms).get()).map(AlarmEntry.of).toList();
    final now = DateTime.now();
    final scheduled = await _scheduledMap();
    final pending = {for (final a in await Alarm.getAlarms()) a.id: a};
    for (final a in rows) {
      if (!a.enabled) {
        if (pending.containsKey(a.id)) await Alarm.stop(a.id);
        scheduled.remove(a.id);
        continue;
      }
      final last = scheduled[a.id];
      final rangWhileAway = last != null && last <= now.millisecondsSinceEpoch && !pending.containsKey(a.id);
      if (rangWhileAway && !a.repeats) {
        // One-shot alarm already went off while the app wasn't running.
        await _write(a.copyWith(enabled: false));
        scheduled.remove(a.id);
        continue;
      }
      final at = a.next(now);
      final p = pending[a.id];
      if (p == null || p.dateTime != at) await _arm(a, at);
      scheduled[a.id] = at.millisecondsSinceEpoch;
    }
    // Drop plugin alarms whose rows were deleted (keep the timer's).
    final ids = {for (final a in rows) a.id};
    for (final id in pending.keys) {
      if (!ids.contains(id) && id != kTimerAlarmId) await Alarm.stop(id);
    }
    scheduled.removeWhere((id, _) => !ids.contains(id));
    await _saveScheduled(scheduled);
  }

  Future<void> _afterRing(int id) async {
    if (id == kTimerAlarmId) return;
    final row = await (_db.select(_db.alarms)..where((a) => a.id.equals(id))).getSingleOrNull();
    if (row == null) return;
    final a = AlarmEntry.of(row);
    // A snooze re-registers the same id in the future; leave it alone.
    final pending = await Alarm.getAlarm(id);
    if (pending != null && pending.dateTime.isAfter(DateTime.now())) return;
    if (!a.repeats) {
      await _write(a.copyWith(enabled: false));
    }
    await resync();
  }

  AlarmSettings _settings(AlarmEntry a, DateTime at) => AlarmSettings(
    id: a.id,
    dateTime: at,
    assetAudioPath: 'assets/sounds/${alarmSounds.contains(a.sound) ? a.sound : 'dawn'}.m4a',
    loopAudio: true,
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
    ),
    androidSnoozeDuration: Duration(minutes: a.snoozeMinutes.clamp(1, 60)),
    warningNotificationOnKill: Platform.isIOS,
    androidFullScreenIntent: true,
    payload: jsonEncode({'type': 'route', 'route': Routes.clock}),
  );

  Future<void> _arm(AlarmEntry a, DateTime at) async {
    if (Platform.isIOS) {
      await Alarm.setWarningNotificationOnKill('alarm_kill_title'.tr, 'alarm_kill_body'.tr);
    }
    await Alarm.set(alarmSettings: _settings(a, at));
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
    await Alarm.stop(id);
    await resync();
  }

  /// Stop button on the ring screen.
  Future<void> stop(int id) async {
    await Alarm.stop(id);
    if (id != kTimerAlarmId) await _afterRing(id);
  }

  /// Snooze from the ring screen (works on both platforms).
  Future<void> snooze(AlarmSettings ringingAlarm) async {
    final row = await (_db.select(_db.alarms)..where((a) => a.id.equals(ringingAlarm.id))).getSingleOrNull();
    final minutes = row?.snoozeMinutes ?? 10;
    await Alarm.stop(ringingAlarm.id);
    await Alarm.set(
      alarmSettings: ringingAlarm.copyWith(dateTime: DateTime.now().add(Duration(minutes: minutes))),
    );
    final scheduled = await _scheduledMap();
    scheduled[ringingAlarm.id] = DateTime.now().add(Duration(minutes: minutes)).millisecondsSinceEpoch;
    await _saveScheduled(scheduled);
  }

  /// Timer completion rings like an alarm so it's heard with the app closed.
  Future<void> armTimer(DateTime at, {String? label}) => Alarm.set(
    alarmSettings: AlarmSettings(
      id: kTimerAlarmId,
      dateTime: at,
      assetAudioPath: 'assets/sounds/chime.m4a',
      loopAudio: true,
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
