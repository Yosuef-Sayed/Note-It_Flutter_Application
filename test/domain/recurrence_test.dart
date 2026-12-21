import 'package:flutter_test/flutter_test.dart';
import 'package:note_it/domain/entities/entities.dart';

void main() {
  LocalDate d(String s) => LocalDate.parse(s);

  group('LocalDate', () {
    test('parses and rejects impossible dates', () {
      expect(d('2026-02-28').key, '2026-02-28');
      expect(() => d('2026-02-30'), throwsFormatException);
      expect(LocalDate.tryParse('nope'), isNull);
    });

    test('day arithmetic ignores DST transitions', () {
      // Europe/US DST changes happen around these dates; UTC math must not
      // produce duplicate or skipped days.
      var x = d('2026-03-07');
      final seen = <String>{};
      for (var i = 0; i < 400; i++) {
        expect(seen.add(x.key), isTrue);
        x = x.addDays(1);
      }
      expect(d('2026-03-28').addDays(2), d('2026-03-30'));
      expect(d('2026-10-24').addDays(2), d('2026-10-26'));
    });

    test('addMonths clamps to month end', () {
      expect(d('2026-01-31').addMonths(1), d('2026-02-28'));
      expect(d('2028-01-31').addMonths(1), d('2028-02-29'));
      expect(d('2026-12-15').addMonths(1), d('2027-01-15'));
      expect(d('2026-03-31').addMonths(-1), d('2026-02-28'));
    });
  });

  group('RecurrenceRule', () {
    test('daily every 2 days', () {
      final r = RecurrenceRule(frequency: RecurrenceFrequency.daily, start: d('2026-12-01'), interval: 2);
      expect(r.occurrences(d('2026-12-01'), d('2026-12-08')).map((e) => e.key), [
        '2026-12-01',
        '2026-12-03',
        '2026-12-05',
        '2026-12-07',
      ]);
      expect(r.occursOn(d('2026-12-04')), isFalse);
      expect(r.occursOn(d('2026-11-29')), isFalse, reason: 'before start');
    });

    test('weekly on Mon/Wed/Fri every other week', () {
      final r = RecurrenceRule(
        frequency: RecurrenceFrequency.weekly,
        start: d('2026-12-07'), // Monday
        interval: 2,
        weekdays: {1, 3, 5},
      );
      final occ = r.occurrences(d('2026-12-07'), d('2026-12-27')).map((e) => e.key).toList();
      expect(occ, ['2026-12-07', '2026-12-09', '2026-12-11', '2026-12-21', '2026-12-23', '2026-12-25']);
    });

    test('weekly without weekdays uses start weekday', () {
      final r = RecurrenceRule(frequency: RecurrenceFrequency.weekly, start: d('2026-12-10'));
      expect(r.nextOnOrAfter(d('2026-12-11')), d('2026-12-17'));
    });

    test('monthly on the 31st clamps to short months', () {
      final r = RecurrenceRule(frequency: RecurrenceFrequency.monthly, start: d('2026-01-31'));
      expect(r.occurrences(d('2026-01-01'), d('2026-05-31')).map((e) => e.key), [
        '2026-01-31',
        '2026-02-28',
        '2026-03-31',
        '2026-04-30',
        '2026-05-31',
      ]);
    });

    test('count limits the series', () {
      final r = RecurrenceRule(frequency: RecurrenceFrequency.daily, start: d('2026-12-01'), count: 3);
      expect(r.occurrences(d('2026-12-01'), d('2026-12-31')).length, 3);
      expect(r.occursOn(d('2026-12-03')), isTrue);
      expect(r.occursOn(d('2026-12-04')), isFalse);
      expect(r.nextOnOrAfter(d('2026-12-04')), isNull);
    });

    test('until ends the series', () {
      final r = RecurrenceRule(frequency: RecurrenceFrequency.daily, start: d('2026-12-01'), until: d('2026-12-02'));
      expect(r.occurrences(d('2026-11-01'), d('2027-01-01')).length, 2);
    });

    test('yearly on Feb 29 clamps in non-leap years', () {
      final r = RecurrenceRule(frequency: RecurrenceFrequency.yearly, start: d('2028-02-29'));
      expect(r.nextOnOrAfter(d('2029-01-01')), d('2029-02-28'));
    });

    test('encode/decode round trip and rejects garbage', () {
      final r = RecurrenceRule(
        frequency: RecurrenceFrequency.weekly,
        start: d('2026-12-07'),
        interval: 3,
        weekdays: {5, 1},
        until: d('2027-06-01'),
      );
      expect(RecurrenceRule.tryDecode(r.encode()), r);
      expect(RecurrenceRule.tryDecode('{"freq":"hourly","start":"2026-01-01"}'), isNull);
      expect(RecurrenceRule.tryDecode('{"freq":"daily","start":"2026-01-01","interval":0}'), isNull);
      expect(RecurrenceRule.tryDecode('[1,2]'), isNull);
      expect(RecurrenceRule.tryDecode('not json'), isNull);
    });
  });
}
