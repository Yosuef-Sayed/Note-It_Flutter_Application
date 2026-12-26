/// Pure time arithmetic for alarms, timers and the Pomodoro clock.
/// Everything works in local wall-clock time so DST changes keep alarms at
/// the same clock time (07:00 stays 07:00).
abstract final class ClockMath {
  /// Next moment an alarm at [minute] (minutes after midnight) rings.
  /// [weekdays] are ISO weekdays (1 = Monday … 7 = Sunday); empty = one-shot
  /// (today if still ahead, otherwise tomorrow).
  static DateTime nextAlarm(int minute, Set<int> weekdays, DateTime now) {
    final h = minute ~/ 60, m = minute % 60;
    for (var add = 0; add <= 7; add++) {
      // Constructing from Y/M/D (not adding Durations) keeps DST days right.
      final day = DateTime(now.year, now.month, now.day + add, h, m);
      if (!day.isAfter(now)) continue;
      if (weekdays.isEmpty || weekdays.contains(day.weekday)) return day;
    }
    // Unreachable for valid weekdays; fall back to tomorrow.
    return DateTime(now.year, now.month, now.day + 1, h, m);
  }

  /// "in 7 h 20 min" style split of the time until [at].
  static ({int days, int hours, int minutes}) until(DateTime at, DateTime now) {
    var mins = (at.difference(now).inSeconds / 60).ceil();
    if (mins < 0) mins = 0;
    return (days: mins ~/ 1440, hours: (mins % 1440) ~/ 60, minutes: mins % 60);
  }

  /// mm:ss or h:mm:ss for countdowns (rounded up so 0:00 means done).
  static String countdown(Duration d) {
    var s = (d.inMilliseconds / 1000).ceil();
    if (s < 0) s = 0;
    final h = s ~/ 3600, m = (s % 3600) ~/ 60, sec = s % 60;
    String two(int v) => v.toString().padLeft(2, '0');
    return h > 0 ? '$h:${two(m)}:${two(sec)}' : '${two(m)}:${two(sec)}';
  }

  /// mm:ss.cc for the stopwatch.
  static String stopwatch(Duration d) {
    final cs = (d.inMilliseconds ~/ 10) % 100;
    final s = d.inSeconds % 60, m = d.inMinutes % 60, h = d.inHours;
    String two(int v) => v.toString().padLeft(2, '0');
    return h > 0 ? '$h:${two(m)}:${two(s)}.${two(cs)}' : '${two(m)}:${two(s)}.${two(cs)}';
  }
}

enum PomodoroPhase { focus, shortBreak, longBreak }

/// Which phase follows [phase], given how many focus sessions are done in
/// the current cycle (after this one finishes).
PomodoroPhase nextPomodoroPhase(PomodoroPhase phase, int focusDoneInCycle, int longEvery) {
  if (phase != PomodoroPhase.focus) return PomodoroPhase.focus;
  return focusDoneInCycle > 0 && focusDoneInCycle % longEvery == 0 ? PomodoroPhase.longBreak : PomodoroPhase.shortBreak;
}
