import 'package:flutter_test/flutter_test.dart';
import 'package:note_it/domain/services/clock_math.dart';

void main() {
  group('nextAlarm', () {
    final now = DateTime(2026, 12, 23, 8, 30); // Wednesday
    test('one-shot later today', () {
      expect(ClockMath.nextAlarm(9 * 60, {}, now), DateTime(2026, 12, 23, 9));
    });
    test('one-shot already passed → tomorrow', () {
      expect(ClockMath.nextAlarm(7 * 60, {}, now), DateTime(2026, 12, 24, 7));
    });
    test('exactly now is not "next"', () {
      expect(ClockMath.nextAlarm(8 * 60 + 30, {}, now), DateTime(2026, 12, 24, 8, 30));
    });
    test('weekdays skip to the next allowed day', () {
      // Weekend only (Sat 6, Sun 7) from a Wednesday → Saturday.
      expect(ClockMath.nextAlarm(7 * 60, {6, 7}, now), DateTime(2026, 12, 26, 7));
    });
    test('same weekday later today', () {
      expect(ClockMath.nextAlarm(20 * 60, {3}, now), DateTime(2026, 12, 23, 20));
    });
    test('same weekday already passed → next week', () {
      expect(ClockMath.nextAlarm(6 * 60, {3}, now), DateTime(2026, 12, 30, 6));
    });
    test('month and year rollover', () {
      expect(ClockMath.nextAlarm(6 * 60, {}, DateTime(2026, 12, 31, 23)), DateTime(2027, 1, 1, 6));
    });
  });

  test('countdown formatting rounds up', () {
    expect(ClockMath.countdown(const Duration(minutes: 25)), '25:00');
    expect(ClockMath.countdown(const Duration(milliseconds: 1)), '00:01');
    expect(ClockMath.countdown(Duration.zero), '00:00');
    expect(ClockMath.countdown(const Duration(hours: 1, minutes: 2, seconds: 3)), '1:02:03');
  });

  test('stopwatch formatting', () {
    expect(ClockMath.stopwatch(const Duration(minutes: 1, seconds: 2, milliseconds: 345)), '01:02.34');
  });

  test('pomodoro cycle: long break after every 4th focus', () {
    expect(nextPomodoroPhase(PomodoroPhase.focus, 1, 4), PomodoroPhase.shortBreak);
    expect(nextPomodoroPhase(PomodoroPhase.focus, 4, 4), PomodoroPhase.longBreak);
    expect(nextPomodoroPhase(PomodoroPhase.shortBreak, 1, 4), PomodoroPhase.focus);
    expect(nextPomodoroPhase(PomodoroPhase.longBreak, 4, 4), PomodoroPhase.focus);
  });
}
