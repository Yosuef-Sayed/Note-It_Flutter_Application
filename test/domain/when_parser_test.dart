import 'package:flutter_test/flutter_test.dart';
import 'package:note_it/domain/entities/entities.dart';
import 'package:note_it/domain/services/when_parser.dart';

/// Recorded on Saturday 19 December 2026 at 14:30.
final _now = DateTime(2026, 12, 19, 14, 30);
final _p = WhenParser(_now);

WhenMention _one(String s) {
  final all = _p.findAll(s);
  expect(all, hasLength(1), reason: '"$s" → $all');
  return all.single;
}

String _date(String s) => _one(s).date?.key ?? 'none';
int? _minute(String s) => _one(s).minute;
int _hm(int h, [int m = 0]) => h * 60 + m;

void main() {
  test('named days of a month', () {
    const cases = {
      'pay the rent before the first of January': '2027-01-01',
      'the fifth of March': '2027-03-05',
      'the end of January': '2027-01-31',
      'قبل أول يناير': '2027-01-01',
      'آخر شهر فبراير': '2027-02-28',
      'آخر ديسمبر': '2026-12-31',
      'نص مارس': '2027-03-15',
      'أول الشهر': '2027-01-01',
    };
    cases.forEach((s, want) => expect(_date(s), want, reason: s));
    expect(_p.findAll('the first of many'), isEmpty);
  });

  test('«بكرة» written the way the speech models mishear it', () {
    final w = _one('بكرت الساعة خمسة العصر عندي اجتماع');
    expect((w.date?.key, w.minute), ('2026-12-20', _hm(17)));
    expect(_date('بكرا عندي معاد'), '2026-12-20');
    expect(_date('وكما أن ثلاثة أيام لازم أدفع الفاتورة'), '2026-12-22');
    expect(_p.findAll('كما أن الأيام بتعدي بسرعة'), isEmpty);
    expect(
      _p.findAll('بكرت النهارده في الشغل').where((w) => w.date?.key == '2026-12-20'),
      isEmpty,
      reason: 'came early',
    );
  });

  test('the name of today asks whether it means a week from now', () {
    // It is Saturday.
    for (final s in ['قبل يوم السبت', 'on Saturday', 'send it by sat']) {
      final w = _one(s);
      expect((w.date?.key, w.otherDate?.key), ('2026-12-19', '2026-12-26'), reason: s);
    }
    expect(_one('this Saturday').otherDate, isNull);
    expect(_one('السبت الجاي').otherDate, isNull);
    expect(_one('on Sunday').otherDate, isNull);
  });

  test('Egyptian Arabic days', () {
    const cases = {
      'النهارده هخلص التقرير': '2026-12-19',
      'بكرة عندي معاد': '2026-12-20',
      'بكره هشتري عيش': '2026-12-20',
      'بعد بكرة مسافر': '2026-12-21',
      'كمان ٣ أيام': '2026-12-22',
      'كمان 3 ايام هسلم المشروع': '2026-12-22',
      'كمان تلات ايام': '2026-12-22',
      'بعد تلت تيام': '2026-12-22',
      'بعد يومين': '2026-12-21',
      'كمان يومين': '2026-12-21',
      'بعد أسبوع': '2026-12-26',
      'كمان أسبوع': '2026-12-26',
      'بعد أسبوعين': '2027-01-02',
      'بعد شهر': '2027-01-19',
      'يوم الخميس الجاي': '2026-12-24',
      'الخميس الجاي هقابل أحمد': '2026-12-24',
      'السبت الجاي': '2026-12-26',
      'يوم الحد': '2026-12-20',
      'آخر الشهر': '2026-12-31',
      'في آخر الشهر الجاي': '2027-01-31',
      'أول الشهر': '2027-01-01',
      'آخر الأسبوع': '2026-12-25',
      'يوم ٢٥': '2026-12-25',
      'يوم 5 في الشهر': '2027-01-05',
      '٢٤ ديسمبر': '2026-12-24',
      '٣ يناير': '2027-01-03',
    };
    cases.forEach((s, d) => expect(_date(s), d, reason: s));
  });

  test('Egyptian Arabic times', () {
    expect(_minute('الساعة ٥ العصر'), _hm(17));
    expect(_minute('الساعة ٨ الصبح'), _hm(8));
    expect(_minute('الساعه 8 ونص بالليل'), _hm(20, 30));
    expect(_minute('الساعة خمسة ونص العصر'), _hm(17, 30));
    expect(_minute('الساعة ٦ إلا ربع المغرب'), _hm(17, 45));
    expect(_minute('الساعة ١ بالليل'), _hm(1));
    expect(_minute('الساعة الخامسة مساءً'), _hm(17));
    expect(_minute('الساعة ١٧:٣٠'), _hm(17, 30));
    expect(_minute('٩ الصبح'), _hm(9));
  });

  test('a bare hour is kept, marked as unclear, and never given a date', () {
    final m = _one('الساعة ٥');
    expect(m.date, isNull);
    expect(m.minute, _hm(17));
    expect(m.halfDayUnclear, isTrue);
    expect(_one('at 9').halfDayUnclear, isTrue);
    expect(_one('الساعة ٥ العصر').halfDayUnclear, isFalse);
    expect(_one('at 5 pm').halfDayUnclear, isFalse);
  });

  test('hours from now count from the recording', () {
    final a = _one('بعد ساعتين هكلم ماما');
    expect((a.date, a.minute), (LocalDate.parse('2026-12-19'), _hm(16, 30)));
    final b = _one('call him in two hours');
    expect((b.date, b.minute), (LocalDate.parse('2026-12-19'), _hm(16, 30)));
    expect(_minute('كمان نص ساعة'), _hm(15));
    expect(_minute('بعد ساعة ونص'), _hm(16));
    expect(_minute('in an hour and a half'), _hm(16));
    expect(_minute('كمان ١٠ دقايق'), _hm(14, 40));
    final late = WhenParser(DateTime(2026, 12, 31, 23)).findAll('بعد ساعتين').single;
    expect((late.date, late.minute), (LocalDate.parse('2027-01-01'), _hm(1)), reason: 'crosses midnight and the year');
  });

  test('English', () {
    const cases = {
      'finish it tomorrow': '2026-12-20',
      'the day after tomorrow': '2026-12-21',
      'in three days': '2026-12-22',
      'in 3 days': '2026-12-22',
      'two weeks from now': '2027-01-02',
      'in a month': '2027-01-19',
      'on Friday': '2026-12-25',
      'end of this week': '2026-12-25',
      'by the end of the month': '2026-12-31',
      'on December 24th': '2026-12-24',
      'on the 15th': '2027-01-15',
      'due 2027-02-01': '2027-02-01',
      'pay 5/1': '2027-01-05',
    };
    cases.forEach((s, d) => expect(_date(s), d, reason: s));
    expect(_minute('at 5 PM'), _hm(17));
    expect(_minute('at 5:30pm'), _hm(17, 30));
    expect(_minute('at half past five in the evening'), _hm(17, 30));
    expect(_minute('at noon'), _hm(12));
    expect(_minute('17:45'), _hm(17, 45));
  });

  test('dates and times that belong together are one expression', () {
    final a = _one('بكرة الساعة ٥ العصر');
    expect((a.date?.key, a.minute), ('2026-12-20', _hm(17)));
    final b = _one('الساعة 5 العصر يوم الخميس');
    expect((b.date?.key, b.minute), ('2026-12-24', _hm(17)));
    final c = _one('next Monday at 9 am');
    expect((c.date?.key, c.minute), ('2026-12-21', _hm(9)));
    expect(_one('Dentist tomorrow at 5pm please').text, 'tomorrow at 5pm');
  });

  test('mixed Arabic and English', () {
    final a = _one('عندي meeting بكرة at 3 pm');
    expect((a.date?.key, a.minute), ('2026-12-20', _hm(15)));
    final b = _one('submit the report يوم الخميس الجاي');
    expect(b.date?.key, '2026-12-24');
  });

  test('Arabic in Latin letters', () {
    expect(_date('bokra ha5alas el report'), '2026-12-20');
    expect(_date('ba3d bokra'), '2026-12-21');
    expect(_date('kaman 3 ayam'), '2026-12-22');
    expect(_date('yom el khamees el gay'), '2026-12-24');
    expect(_date('el gom3a'), '2026-12-25');
    expect(_minute('el sa3a 5 el 3asr'), _hm(17));
    expect(_minute('ba3d sa3teen'), _hm(16, 30));
  });

  test('a part of the day is not an exact time', () {
    final m = _one('tomorrow evening');
    expect((m.date?.key, m.minute, m.part), ('2026-12-20', null, DayPart.evening));
    final a = _one('بكرة الصبح');
    expect((a.date?.key, a.minute, a.part), ('2026-12-20', null, DayPart.morning));
  });

  test('a date alone has no time', () {
    for (final s in ['tomorrow', 'on Friday', 'كمان ٣ أيام', 'آخر الشهر']) {
      expect(_one(s).hasTime, isFalse, reason: s);
    }
  });

  test('periods and fuzzy words stay uncertain', () {
    expect(_one('next month').vague, isTrue);
    expect(_one('الأسبوع الجاي').vague, isTrue);
    expect(_date('بعد كام يوم'), 'none');
    expect(_date('in a few days'), 'none');
    final f = WhenParser(DateTime(2026, 12, 21)).findAll('next Friday').single;
    expect((f.date?.key, f.otherDate?.key), ('2026-12-25', '2027-01-01'), reason: 'two honest readings');
  });

  test('deadlines are told apart from days', () {
    expect(_one('submit it by Friday').role, WhenRole.deadline);
    expect(_one('لازم أسلم قبل يوم الخميس').role, WhenRole.deadline);
    expect(_one('خلال ٣ أيام').role, WhenRole.deadline);
    expect(_one('dinner on Friday').role, WhenRole.on);
  });

  test('the past is never scheduled', () {
    for (final s in [
      'yesterday I went out',
      'امبارح رحت السوق',
      'الخميس اللي فات',
      'last Friday',
      'من يومين',
      '3 days ago',
    ]) {
      final m = _one(s);
      expect(m.past, isTrue, reason: s);
      expect(m.date, isNull, reason: s);
    }
  });

  test('repeating', () {
    expect(_one('every day at 7 am').repeat, RepeatEvery.day);
    final m = _one('كل يوم جمعة');
    expect((m.repeat, m.repeatWeekday), (RepeatEvery.week, 5));
    expect(_one('every Monday').repeatWeekday, 1);
  });

  test('several dates in one text stay separate and in order', () {
    final all = _p.findAll('لازم أخلص المشروع بكرة، وأشتري طلبات البيت يوم الجمعة، وأكلم الدكتور بعد ساعتين');
    expect(all.map((m) => m.date?.key), ['2026-12-20', '2026-12-25', '2026-12-19']);
    expect(all.map((m) => m.minute), [null, null, _hm(16, 30)]);
  });

  test('ordinary words are not dates', () {
    for (final s in [
      '.',
      'I sat with my friend in the sun',
      'اشتري الغدا وأنا راجع',
      'the car may be fixed',
      'call 5 people',
      'عايز اتنين كيلو طماطم',
      'version 5.30 of the app',
      'I ran 10 km',
      'الحمد لله على كل حال',
      'march to the store',
    ]) {
      expect(_p.findAll(s), isEmpty, reason: s);
    }
  });

  test('impossible dates are rejected', () {
    expect(_p.findAll('31/2'), isEmpty);
    expect(_p.findAll('2026-13-40'), isEmpty);
  });

  test('the quoted words are the exact original ones', () {
    const s = 'هاتلي الكتاب يومَ الخَميسِ من فضلك';
    final m = _one(s);
    expect(s.substring(m.start, m.end), m.text);
    expect(m.date?.key, '2026-12-24');
  });

  test('reminder intent and lead time', () {
    expect(WhenParser.wantsReminder('فكرني أكلم ماما بكرة'), isTrue);
    expect(WhenParser.wantsReminder("don't let me forget the keys"), isTrue);
    expect(WhenParser.wantsReminder('أكلم ماما بكرة'), isFalse);
    expect(WhenParser.reminderLead('فكرني قبلها بيوم'), 1440);
    expect(WhenParser.reminderLead('remind me an hour before'), 60);
    expect(WhenParser.reminderLead('قبلها بساعتين'), 120);
    expect(WhenParser.reminderLead('remind me tomorrow'), isNull);
  });

  test('daylight saving: a wall-clock time stays the same time', () {
    // Egypt moves its clocks on the last Friday of April.
    final p = WhenParser(DateTime(2027, 4, 29, 10));
    final m = p.findAll('بكرة الساعة ٨ الصبح').single;
    expect((m.date?.key, m.minute), ('2027-04-30', _hm(8)));
  });
}
