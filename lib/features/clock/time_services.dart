import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart' hide Value;

import '../../core/di/injector.dart';
import '../../core/localization/app_translations.dart';
import '../../core/services/settings_service.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/paper.dart';
import '../../data/database/app_database.dart';
import '../../domain/services/clock_math.dart';
import '../../routes/app_routes.dart';
import '../notifications/notification_service.dart';
import 'alarm_service.dart';

/// Shared persistence for the clock tools: in-process timing uses a
/// monotonic [Stopwatch]; a wall-clock anchor is saved so state survives the
/// app being closed or killed.
mixin _Persisted on GetxService {
  AppDatabase get _db => sl<AppDatabase>();
  String get _key;
  Map<String, dynamic>? _decode(Map<String, String> kv) {
    final raw = kv[_key];
    if (raw == null) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  Future<void> _store(Map<String, dynamic>? v) => v == null ? _db.deleteKv(_key) : _db.setKv(_key, jsonEncode(v));

  /// Posts, updates or removes this tool's pinned notification.
  Future<void> refreshOngoing();

  Future<void> _notify(Future<void> Function(NotificationService) f) async {
    if (!Get.isRegistered<NotificationService>()) return;
    try {
      await f(Get.find<NotificationService>());
    } catch (e) {
      debugPrint('clock notification: ${e.runtimeType}');
    }
  }
}

/// True inside the short-lived background isolate that serves notification
/// buttons: state is saved and native alarms armed, but no in-process timers
/// are left running there.
bool clockHeadless = false;

// ------------------------------------------------------------------ stopwatch

class StopwatchService extends GetxService with _Persisted {
  @override
  String get _key => 'clock.stopwatch';
  final running = false.obs;

  /// Cumulative split times.
  final laps = <Duration>[].obs;
  Duration _base = Duration.zero;
  final _sw = Stopwatch();

  Duration get elapsed => _base + _sw.elapsed;
  bool get isZero => elapsed == Duration.zero && laps.isEmpty;

  /// Restores state from the startup key-value snapshot.
  Future<StopwatchService> restore(Map<String, String> kv) async {
    final s = _decode(kv);
    if (s != null) {
      _base = Duration(milliseconds: s['base'] as int? ?? 0);
      laps.assignAll([for (final l in (s['laps'] as List? ?? const [])) Duration(milliseconds: l as int)]);
      final started = s['startedAt'] as int?;
      if (s['running'] == true && started != null) {
        final gap = DateTime.now().millisecondsSinceEpoch - started;
        if (gap > 0) _base += Duration(milliseconds: gap);
        _sw.start();
        running.value = true;
        await _save();
      }
    }
    return this;
  }

  Future<void> _save() => _store({
    'base': _base.inMilliseconds,
    'running': running.value,
    // Anchor: when the current run would have started if _base were zero.
    'startedAt': running.value ? DateTime.now().millisecondsSinceEpoch - _sw.elapsedMilliseconds : null,
    'laps': [for (final l in laps) l.inMilliseconds],
  });

  Future<void> start() async {
    if (running.value) return;
    _sw
      ..reset()
      ..start();
    running.value = true;
    Haptics.light();
    await _save();
    await refreshOngoing();
  }

  Future<void> pause() async {
    if (!running.value) return;
    _base += _sw.elapsed;
    _sw
      ..stop()
      ..reset();
    running.value = false;
    Haptics.light();
    await _save();
    await refreshOngoing();
  }

  Future<void> lap() async {
    if (!running.value) return;
    laps.add(elapsed);
    Haptics.tick();
    await _save();
    await refreshOngoing();
  }

  Future<void> reset() async {
    _sw
      ..stop()
      ..reset();
    _base = Duration.zero;
    laps.clear();
    running.value = false;
    await _store(null);
    await refreshOngoing();
  }

  @override
  Future<void> refreshOngoing() => _notify((ns) async {
    if (isZero && !running.value) return ns.cancelAlert(NotificationService.stopwatchId);
    final lapText = laps.isEmpty
        ? null
        : '${'lap_n'.trWith({'n': laps.length})} · ${ClockMath.stopwatch(laps.length == 1 ? laps.last : laps.last - laps[laps.length - 2])}';
    await ns.showOngoing(
      id: NotificationService.stopwatchId,
      title: running.value ? 'stopwatch'.tr : '${'stopwatch'.tr} · ${'paused'.tr}',
      body: lapText ?? (running.value ? 'stopwatch_running'.tr : ClockMath.stopwatch(elapsed)),
      route: Routes.clock,
      tab: 3,
      anchor: running.value ? DateTime.now().subtract(elapsed) : null,
      actions: running.value
          ? const [('sw_pause', 'pause'), ('sw_lap', 'lap')]
          : const [('sw_resume', 'resume'), ('sw_reset', 'reset')],
    );
  });
}

// ---------------------------------------------------------------------- timer

enum TimerState { idle, running, paused, done }

class TimerService extends GetxService with _Persisted {
  @override
  String get _key => 'clock.timer';
  final state = TimerState.idle.obs;
  final total = const Duration(minutes: 5).obs;
  final label = ''.obs;
  Duration _remainingAtStart = Duration.zero;
  final _sw = Stopwatch();
  Timer? _done;

  Duration get remaining => switch (state.value) {
    TimerState.running => _remainingAtStart - _sw.elapsed,
    TimerState.paused => _remainingAtStart,
    TimerState.done => Duration.zero,
    TimerState.idle => total.value,
  };

  double get progress =>
      total.value.inMilliseconds == 0 ? 0 : (1 - remaining.inMilliseconds / total.value.inMilliseconds).clamp(0.0, 1.0);

  /// Restores state from the startup key-value snapshot.
  Future<TimerService> restore(Map<String, String> kv) async {
    final s = _decode(kv);
    if (s == null) return this;
    total.value = Duration(milliseconds: s['total'] as int? ?? 300000);
    label.value = s['label'] as String? ?? '';
    final st = TimerState.values.byName(s['state'] as String? ?? 'idle');
    if (st == TimerState.running) {
      final left = DateTime.fromMillisecondsSinceEpoch(s['endsAt'] as int).difference(DateTime.now());
      if (left <= Duration.zero) {
        state.value = TimerState.done;
      } else {
        _run(left, rearm: false);
      }
    } else if (st == TimerState.paused) {
      _remainingAtStart = Duration(milliseconds: s['remaining'] as int? ?? 0);
      state.value = TimerState.paused;
    } else {
      state.value = st;
    }
    return this;
  }

  Future<void> _save() => _store({
    'state': state.value.name,
    'total': total.value.inMilliseconds,
    'label': label.value,
    'remaining': remaining.inMilliseconds,
    if (state.value == TimerState.running) 'endsAt': DateTime.now().add(remaining).millisecondsSinceEpoch,
  });

  void _run(Duration left, {bool rearm = true}) {
    _remainingAtStart = left;
    _sw
      ..reset()
      ..start();
    state.value = TimerState.running;
    _done?.cancel();
    if (!clockHeadless) _done = Timer(left, _finish);
    if (rearm) _arming = _alarm((s) => s.armTimer(DateTime.now().add(left), label: label.value));
  }

  Future<void> _arming = Future.value();

  Future<void> _persist() async {
    await _save();
    await _arming;
    await refreshOngoing();
  }

  @override
  Future<void> refreshOngoing() => _notify((ns) async {
    final st = state.value;
    if (st != TimerState.running && st != TimerState.paused) return ns.cancelAlert(NotificationService.timerId);
    final left = remaining;
    final name = label.value.trim().isEmpty ? 'timer'.tr : label.value.trim();
    await ns.showOngoing(
      id: NotificationService.timerId,
      title: st == TimerState.running ? name : '$name · ${'paused'.tr}',
      body: st == TimerState.running
          ? 'timer_ends_at'.trWith({'time': Fmt.time(DateTime.now().add(left))})
          : 'time_left'.trWith({'time': ClockMath.countdown(left)}),
      route: Routes.clock,
      tab: 2,
      anchor: st == TimerState.running ? DateTime.now().add(left) : null,
      countDown: true,
      // Removes itself when time is up, even if the app is no longer alive.
      removeAfter: st == TimerState.running ? left : null,
      actions: [
        st == TimerState.running ? ('timer_pause', 'pause') : ('timer_resume', 'resume'),
        ('timer_add', 'add_one_minute'),
        ('timer_reset', 'reset'),
      ],
    );
  });

  Future<void> _alarm(Future<void> Function(AlarmService) f) async {
    if (!Get.isRegistered<AlarmService>()) return;
    try {
      await f(Get.find<AlarmService>());
    } catch (e) {
      debugPrint('timer alarm: ${e.runtimeType}');
    }
  }

  void _finish() {
    _sw.stop();
    state.value = TimerState.done;
    Haptics.celebrate();
    unawaited(_persist());
  }

  Future<void> start([Duration? d]) async {
    if (d != null) total.value = d;
    if (total.value <= Duration.zero) return;
    Haptics.medium();
    _run(total.value);
    await _persist();
  }

  Future<void> pause() async {
    if (state.value != TimerState.running) return;
    _remainingAtStart = remaining;
    _sw.stop();
    _done?.cancel();
    state.value = TimerState.paused;
    _arming = _alarm((s) => s.cancelTimer());
    await _persist();
  }

  Future<void> resume() async {
    if (state.value != TimerState.paused) return;
    _run(_remainingAtStart);
    await _persist();
  }

  /// +1 minute while running/paused.
  Future<void> addMinute() async {
    if (state.value == TimerState.running) {
      final left = remaining + const Duration(minutes: 1);
      total.value += const Duration(minutes: 1);
      _run(left);
    } else if (state.value == TimerState.paused) {
      _remainingAtStart += const Duration(minutes: 1);
      total.value += const Duration(minutes: 1);
    }
    await _persist();
  }

  Future<void> reset() async {
    _done?.cancel();
    _sw
      ..stop()
      ..reset();
    state.value = TimerState.idle;
    _arming = _alarm((s) => s.stop(kTimerAlarmId));
    await _persist();
  }

  @override
  void onClose() {
    _done?.cancel();
    super.onClose();
  }
}

// ------------------------------------------------------------------- pomodoro

@immutable
class PomodoroDay {
  const PomodoroDay(this.day, this.focusMinutes, this.sessions);
  final DateTime day;
  final int focusMinutes;
  final int sessions;
}

class PomodoroService extends GetxService with _Persisted {
  @override
  String get _key => 'clock.pomodoro';
  static const _notifId = 21;

  final phase = PomodoroPhase.focus.obs;
  final running = false.obs;

  /// Focus sessions finished in the current cycle (resets after a long break).
  final focusDone = 0.obs;
  final taskId = RxnString();

  /// Bumped on every completed phase so the UI can celebrate.
  final completions = 0.obs;
  Duration _remainingAtStart = Duration.zero;
  final _sw = Stopwatch();
  DateTime? _sessionStart;
  Timer? _done;

  SettingsService get _s => Get.find<SettingsService>();

  Duration durationOf(PomodoroPhase p) => Duration(
    minutes: switch (p) {
      PomodoroPhase.focus => _s.pomoFocus.value,
      PomodoroPhase.shortBreak => _s.pomoShort.value,
      PomodoroPhase.longBreak => _s.pomoLong.value,
    },
  );

  Duration get planned => durationOf(phase.value);
  bool get started => running.value || _remainingAtStart != Duration.zero;
  Duration get remaining => running.value
      ? _remainingAtStart - _sw.elapsed
      : (_remainingAtStart == Duration.zero ? planned : _remainingAtStart);
  double get progress => (1 - remaining.inMilliseconds / planned.inMilliseconds).clamp(0.0, 1.0);

  /// Restores state from the startup key-value snapshot.
  Future<PomodoroService> restore(Map<String, String> kv) async {
    final s = _decode(kv);
    if (s == null) return this;
    phase.value = PomodoroPhase.values.byName(s['phase'] as String? ?? 'focus');
    focusDone.value = s['focusDone'] as int? ?? 0;
    taskId.value = s['taskId'] as String?;
    final start = s['sessionStart'] as int?;
    _sessionStart = start == null ? null : DateTime.fromMillisecondsSinceEpoch(start);
    if (s['running'] == true && s['endsAt'] is int) {
      final ends = DateTime.fromMillisecondsSinceEpoch(s['endsAt'] as int);
      final left = ends.difference(DateTime.now());
      if (left <= Duration.zero) {
        // Finished while the app was closed: record it at its real end time.
        await _complete(endedAt: ends, silent: true);
      } else {
        _run(left, notify: false);
      }
    } else {
      _remainingAtStart = Duration(milliseconds: s['remaining'] as int? ?? 0);
    }
    return this;
  }

  Future<void> _save() => _store({
    'phase': phase.value.name,
    'focusDone': focusDone.value,
    'taskId': taskId.value,
    'running': running.value,
    'remaining': _remainingAtStart.inMilliseconds,
    'sessionStart': _sessionStart?.millisecondsSinceEpoch,
    if (running.value) 'endsAt': DateTime.now().add(remaining).millisecondsSinceEpoch,
  });

  void _run(Duration left, {bool notify = true}) {
    _remainingAtStart = left;
    _sw
      ..reset()
      ..start();
    running.value = true;
    _done?.cancel();
    if (!clockHeadless) _done = Timer(left, () => _complete());
    if (notify) _alert = _scheduleNotification(DateTime.now().add(left));
  }

  Future<void> _alert = Future.value();

  Future<void> _persist() async {
    await _save();
    await _alert;
    await refreshOngoing();
  }

  @override
  Future<void> refreshOngoing() => _notify((ns) async {
    if (!started) return ns.cancelAlert(NotificationService.pomodoroId);
    final name = switch (phase.value) {
      PomodoroPhase.focus => 'pomo_focus'.tr,
      PomodoroPhase.shortBreak => 'pomo_short'.tr,
      PomodoroPhase.longBreak => 'pomo_long'.tr,
    };
    final left = remaining;
    await ns.showOngoing(
      id: NotificationService.pomodoroId,
      title: running.value ? name : '$name · ${'paused'.tr}',
      body: running.value
          ? 'timer_ends_at'.trWith({'time': Fmt.time(DateTime.now().add(left))})
          : 'time_left'.trWith({'time': ClockMath.countdown(left)}),
      route: Routes.pomodoro,
      anchor: running.value ? DateTime.now().add(left) : null,
      countDown: true,
      removeAfter: running.value ? left : null,
      actions: [running.value ? ('pomo_pause', 'pause') : ('pomo_resume', 'resume'), ('pomo_skip', 'pomo_skip')],
    );
  });

  Future<void> _scheduleNotification(DateTime at) async {
    if (!Get.isRegistered<NotificationService>()) return;
    final focus = phase.value == PomodoroPhase.focus;
    await Get.find<NotificationService>().scheduleAlert(
      id: _notifId,
      at: at,
      title: focus ? 'pomo_focus_done'.tr : 'pomo_break_done'.tr,
      body: focus ? 'pomo_focus_done_body'.tr : 'pomo_break_done_body'.tr,
      route: Routes.pomodoro,
    );
  }

  Future<void> _cancelNotification() async {
    if (Get.isRegistered<NotificationService>()) await Get.find<NotificationService>().cancelAlert(_notifId);
  }

  Future<void> start() async {
    if (running.value) return;
    _sessionStart ??= DateTime.now();
    Haptics.medium();
    _run(remaining);
    await _persist();
  }

  Future<void> pause() async {
    if (!running.value) return;
    _remainingAtStart = remaining;
    _sw.stop();
    _done?.cancel();
    running.value = false;
    _alert = _cancelNotification();
    await _persist();
  }

  /// Ends the current phase early (recorded as not completed).
  Future<void> skip() async {
    final elapsed = planned - remaining;
    if (_sessionStart != null && elapsed.inSeconds >= 30) {
      await _record(completed: false, actual: elapsed, endedAt: DateTime.now());
    }
    await _advance(countFocus: false);
  }

  Future<void> reset() async {
    _done?.cancel();
    _sw
      ..stop()
      ..reset();
    running.value = false;
    _remainingAtStart = Duration.zero;
    _sessionStart = null;
    phase.value = PomodoroPhase.focus;
    focusDone.value = 0;
    _alert = _cancelNotification();
    await _persist();
  }

  void setTask(String? id) {
    taskId.value = id;
    _save();
  }

  Future<void> _complete({DateTime? endedAt, bool silent = false}) async {
    _sw.stop();
    await _record(completed: true, actual: planned, endedAt: endedAt ?? DateTime.now());
    if (!silent) Haptics.celebrate();
    completions.value++;
    // The scheduled "phase finished" alert is due right now: leave it alone.
    await _advance(countFocus: true, keepAlert: true);
  }

  Future<void> _advance({required bool countFocus, bool keepAlert = false}) async {
    _done?.cancel();
    _sw
      ..stop()
      ..reset();
    running.value = false;
    if (!keepAlert) _alert = _cancelNotification();
    final wasFocus = phase.value == PomodoroPhase.focus;
    if (wasFocus && countFocus) focusDone.value++;
    final longEvery = _s.pomoLongEvery.value;
    final next = nextPomodoroPhase(phase.value, wasFocus && countFocus ? focusDone.value : 0, longEvery);
    if (phase.value == PomodoroPhase.longBreak) focusDone.value = 0;
    phase.value = next;
    _remainingAtStart = Duration.zero;
    _sessionStart = null;
    await _persist();
  }

  Future<void> _record({required bool completed, required Duration actual, required DateTime endedAt}) async {
    final start = _sessionStart ?? endedAt.subtract(actual);
    await _db
        .into(_db.pomodoroSessions)
        .insert(
          PomodoroSessionsCompanion.insert(
            kind: phase.value.index,
            startedAt: start.toUtc(),
            endedAt: endedAt.toUtc(),
            plannedSeconds: planned.inSeconds,
            actualSeconds: actual.inSeconds,
            completed: completed,
            taskId: Value(taskId.value),
          ),
        );
  }

  /// Focus minutes and completed focus sessions per day (oldest first).
  Stream<List<PomodoroDay>> watchDays({int days = 7}) {
    final now = DateTime.now();
    final from = DateTime(now.year, now.month, now.day - (days - 1));
    return (_db.select(_db.pomodoroSessions)
          ..where((s) => s.startedAt.isBiggerOrEqualValue(from.toUtc()) & s.kind.equals(0))
          ..orderBy([(s) => OrderingTerm.asc(s.startedAt)]))
        .watch()
        .map((rows) {
          final mins = List.filled(days, 0), count = List.filled(days, 0);
          for (final r in rows) {
            final l = r.startedAt.toLocal();
            final i = DateTime(l.year, l.month, l.day).difference(from).inDays;
            if (i < 0 || i >= days) continue;
            mins[i] += r.actualSeconds ~/ 60;
            if (r.completed) count[i]++;
          }
          return [
            for (var i = 0; i < days; i++)
              PomodoroDay(DateTime(from.year, from.month, from.day + i), mins[i], count[i]),
          ];
        });
  }

  /// Recent sessions, newest first.
  Stream<List<PomodoroSessionRow>> watchHistory({int limit = 30}) =>
      (_db.select(_db.pomodoroSessions)
            ..orderBy([(s) => OrderingTerm.desc(s.startedAt)])
            ..limit(limit))
          .watch();

  /// Total focus minutes ever (for the header).
  Future<int> totalFocusMinutes() async {
    final r = await _db
        .customSelect(
          'SELECT COALESCE(SUM(actual_seconds), 0) AS s FROM pomodoro_sessions WHERE kind = ?',
          variables: [Variable.withInt(0)],
        )
        .getSingle();
    return r.read<int>('s') ~/ 60;
  }

  @override
  void onClose() {
    _done?.cancel();
    super.onClose();
  }
}
