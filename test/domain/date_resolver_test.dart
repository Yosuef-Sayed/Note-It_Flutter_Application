import 'package:flutter_test/flutter_test.dart';
import 'package:note_it/domain/entities/entities.dart';
import 'package:note_it/domain/services/date_resolver.dart';
import 'package:note_it/domain/services/task_planner.dart';

void main() {
  // Saturday 19 Dec 2026
  final today = LocalDate.parse('2026-12-19');
  LocalDate? d(String s) => DateResolver.resolve(s, today).date;
  int? t(String s) => DateResolver.resolve(s, today).minute;

  group('English', () {
    test('relative days', () {
      expect(d('finish the flutter project tomorrow'), LocalDate.parse('2026-12-20'));
      expect(d('the day after tomorrow'), LocalDate.parse('2026-12-21'));
      expect(d('call today'), today);
      expect(d('in 3 days'), LocalDate.parse('2026-12-22'));
      expect(d('in 2 weeks'), LocalDate.parse('2027-01-02'));
      expect(d('next week'), LocalDate.parse('2026-12-26'));
    });

    test('weekdays resolve to the coming one', () {
      expect(d('buy groceries on Friday'), LocalDate.parse('2026-12-25'));
      expect(d('monday standup'), LocalDate.parse('2026-12-21'));
      expect(d('saturday'), today, reason: 'same weekday = today');
      expect(d('next saturday'), LocalDate.parse('2026-12-26'));
    });

    test('explicit dates', () {
      expect(d('dentist on 24 December'), LocalDate.parse('2026-12-24'));
      expect(d('Jan 3rd party'), LocalDate.parse('2027-01-03'), reason: 'rolls to next year');
      expect(d('due 2027-02-01'), LocalDate.parse('2027-02-01'));
      expect(d('pay 5/1'), LocalDate.parse('2027-01-05'), reason: 'day/month');
      expect(d('31/2'), isNull, reason: 'impossible dates are rejected, never guessed');
    });

    test('times', () {
      expect(t('meet at 5pm'), 17 * 60);
      expect(t('5:30 am'), 5 * 60 + 30);
      expect(t('12pm lunch'), 12 * 60);
      expect(t('12am'), 0);
      expect(t('at 17:45'), 17 * 60 + 45);
      expect(t('tomorrow at noon'), 12 * 60);
    });

    test('strip phrase from title', () {
      const input = 'Call mom tomorrow at 5pm';
      final w = DateResolver.resolve(input, today);
      expect(DateResolver.stripFrom(input, w), 'Call mom');
    });
  });

  group('Arabic', () {
    test('MSA and colloquial days', () {
      expect(d('لازم أخلص المشروع بكرة'), LocalDate.parse('2026-12-20'));
      expect(d('اشتري خضار غدًا'), LocalDate.parse('2026-12-20'));
      expect(d('بعد بكرة'), LocalDate.parse('2026-12-21'));
      expect(d('النهارده'), today);
      expect(d('بعد ٣ أيام'), LocalDate.parse('2026-12-22'));
      expect(d('الأسبوع الجاي'), LocalDate.parse('2026-12-26'));
    });

    test('weekdays and months', () {
      expect(d('يوم الجمعة'), LocalDate.parse('2026-12-25'));
      expect(d('الاتنين'), LocalDate.parse('2026-12-21'));
      expect(d('٢٤ ديسمبر'), LocalDate.parse('2026-12-24'));
    });

    test('times with periods', () {
      expect(t('الساعة ٥ مساءً'), 17 * 60);
      expect(t('الساعه 7 الصبح'), 7 * 60);
      expect(t('الساعة 3'), 15 * 60, reason: 'bare 1-6 means afternoon');
      expect(t('الساعة 10:30'), 10 * 60 + 30);
    });

    test('vague words give no date', () {
      expect(d('someday maybe'), isNull);
    });
  });

  group('Relative periods', () {
    test('middle / start / end of months and weeks', () {
      expect(d('finish it in the middle of next month'), LocalDate.parse('2027-01-15'));
      expect(d('mid next month'), LocalDate.parse('2027-01-15'));
      expect(d('pay at the end of the month'), LocalDate.parse('2026-12-31'));
      expect(d('end of next month'), LocalDate.parse('2027-01-31'));
      expect(d('start of next month'), LocalDate.parse('2027-01-01'));
      expect(d('at the end of the week'), LocalDate.parse('2026-12-25'), reason: 'Sat-start week ends Friday');
      expect(d('end of next week'), LocalDate.parse('2027-01-01'));
      expect(
        DateResolver.resolve('end of the week', today, weekStart: 1).date,
        LocalDate.parse('2026-12-20'),
        reason: 'Mon-start week ends Sunday',
      );
    });

    test('Arabic periods', () {
      expect(d('نص الشهر الجاي'), LocalDate.parse('2027-01-15'));
      expect(d('آخر الأسبوع'), LocalDate.parse('2026-12-25'));
      expect(d('آخر الأسبوع الجاي'), LocalDate.parse('2027-01-01'));
      expect(d('اخر الشهر'), LocalDate.parse('2026-12-31'));
      expect(d('أول الشهر الجاي'), LocalDate.parse('2027-01-01'));
    });

    test('a part of the day suggests an hour while typing', () {
      final a = DateResolver.resolve('tomorrow evening', today);
      expect(a.date, LocalDate.parse('2026-12-20'));
      expect(a.minute, 18 * 60);
      final b = DateResolver.resolve('next Monday morning', today);
      expect(b.date, LocalDate.parse('2026-12-21'));
      expect(b.minute, 9 * 60);
      expect(DateResolver.resolve('submit the report on Friday', today).minute, isNull);
    });
  });

  group('TaskPlanner', () {
    final now = DateTime.utc(2026, 12, 19);
    TaskItem task(String id, {LocalDate? due, bool done = false, RecurrenceRule? rule, LocalDate? planned}) => TaskItem(
      id: id,
      title: id,
      createdAt: now,
      updatedAt: now,
      dueDate: due,
      isDone: done,
      completedAt: done ? DateTime(2026, 12, 19, 10) : null,
      recurrence: rule,
      plannedFor: planned,
    );

    test('an event that has passed is over, not overdue', () {
      final party = task('party', due: LocalDate.parse('2026-12-18')).copyWith(kind: TaskKind.event);
      final tonight = task('tonight', due: today).copyWith(kind: TaskKind.event);
      final b = TaskPlanner.bucket([party, tonight], {}, today: today);
      expect(b.overdue, isEmpty);
      expect(b.done.map((e) => e.id), ['party']);
      expect(b.today.map((e) => e.id), ['tonight']);
      expect(party.isOverdue(DateTime(2027)), isFalse);
    });

    test('buckets tasks and routines', () {
      final rule = RecurrenceRule(frequency: RecurrenceFrequency.daily, start: LocalDate.parse('2026-12-01'));
      final b = TaskPlanner.bucket(
        [
          task('late', due: LocalDate.parse('2026-12-18')),
          task('now', due: today),
          task('planned', planned: today),
          task('soon', due: LocalDate.parse('2026-12-22')),
          task('far', due: LocalDate.parse('2027-03-01')),
          task('whenever'),
          task('finished', done: true, due: today),
          task('routine', rule: rule),
        ],
        {TaskPlanner.key('routine', today)},
        today: today,
      );
      expect(b.overdue.map((e) => e.id), ['late']);
      expect(b.today.map((e) => e.id), containsAll(['now', 'planned']));
      expect(b.upcoming.map((e) => e.id), ['soon']);
      expect(b.later.map((e) => e.id), ['far']);
      expect(b.someday.map((e) => e.id), ['whenever']);
      expect(b.doneToday.map((e) => e.id), ['finished']);
      expect(b.routinesToday.single.done, isTrue);
      expect(b.todayTotal, 4);
      expect(b.todayDone, 2);
    });

    test('streak counts back and tolerates an open today', () {
      final rule = RecurrenceRule(frequency: RecurrenceFrequency.daily, start: LocalDate.parse('2026-12-01'));
      final r = task('r', rule: rule);
      final keys = {
        for (final day in ['2026-12-16', '2026-12-17', '2026-12-18']) TaskPlanner.key('r', LocalDate.parse(day)),
      };
      expect(TaskPlanner.streak(r, keys, today), 3);
      keys.add(TaskPlanner.key('r', today));
      expect(TaskPlanner.streak(r, keys, today), 4);
      keys.remove(TaskPlanner.key('r', LocalDate.parse('2026-12-17')));
      expect(TaskPlanner.streak(r, keys, today), 2);
    });
  });
}
