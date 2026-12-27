import '../entities/entities.dart';

/// A part of the day someone named without saying a time.
enum DayPart {
  morning(9 * 60),
  noon(12 * 60),
  afternoon(15 * 60),
  evening(18 * 60),
  night(20 * 60);

  const DayPart(this.typicalMinute);

  /// Only a suggestion for the interface, never stored as something the
  /// person said.
  final int typicalMinute;
}

/// What the words around a date say about it.
enum WhenRole {
  /// "on Friday", «يوم الجمعة»
  on,

  /// "by Friday", «قبل يوم الجمعة», "within 3 days"
  deadline,
}

enum RepeatEvery { day, week, month }

/// One date/time expression found in a text.
class WhenMention {
  const WhenMention({
    required this.start,
    required this.end,
    required this.text,
    this.date,
    this.minute,
    this.part,
    this.role = WhenRole.on,
    this.vague = false,
    this.past = false,
    this.halfDayUnclear = false,
    this.otherDate,
    this.repeat,
    this.repeatWeekday,
  });

  /// Span in the original text, and the words themselves.
  final int start;
  final int end;
  final String text;

  final LocalDate? date;

  /// Exact time, only when one was said.
  final int? minute;

  /// "tomorrow evening": a part of the day, deliberately not turned into an
  /// exact time.
  final DayPart? part;
  final WhenRole role;

  /// The words name a period, not a day ("next month", «الأسبوع الجاي»), or
  /// can't be pinned down at all ("in a few days", then [date] is null).
  final bool vague;

  /// Already over ("yesterday", «الخميس اللي فات»): never a due date.
  final bool past;

  /// "at 5" without morning or evening. [minute] is the likelier reading.
  final bool halfDayUnclear;

  /// "next Friday" can mean the coming one or the one after.
  final LocalDate? otherDate;

  final RepeatEvery? repeat;
  final int? repeatWeekday;

  bool get hasTime => minute != null || part != null;

  WhenMention _merge(WhenMention o, String source) {
    final s = start < o.start ? start : o.start, e = end > o.end ? end : o.end;
    return WhenMention(
      start: s,
      end: e,
      text: source.substring(s, e).trim(),
      date: date ?? o.date,
      minute: minute ?? o.minute,
      part: part ?? o.part,
      role: role == WhenRole.deadline || o.role == WhenRole.deadline ? WhenRole.deadline : WhenRole.on,
      vague: vague || o.vague,
      past: past || o.past,
      halfDayUnclear: minute != null ? halfDayUnclear : o.halfDayUnclear,
      otherDate: otherDate ?? o.otherDate,
      repeat: repeat ?? o.repeat,
      repeatWeekday: repeatWeekday ?? o.repeatWeekday,
    );
  }

  @override
  String toString() =>
      'When("$text" ${date?.key ?? '-'} ${minute ?? part?.name ?? '-'} ${role.name}'
      '${vague ? ' vague' : ''}${past ? ' past' : ''}${halfDayUnclear ? ' am/pm?' : ''}'
      '${otherDate == null ? '' : ' or ${otherDate!.key}'}${repeat == null ? '' : ' every ${repeat!.name}'})';
}

/// Finds and resolves date and time expressions in Egyptian Arabic, standard
/// Arabic, English, Arabic written in Latin letters, and any mix of them.
///
/// Everything here is calculation: the language model never works out a date.
/// Relative expressions count from [now], the moment of the recording.
class WhenParser {
  WhenParser(this.now, {this.weekStart = 6}) : today = LocalDate.fromDateTime(now);

  final DateTime now;
  final LocalDate today;

  /// First day of the week, 1 = Monday … 7 = Sunday (6 = Saturday, Egypt).
  final int weekStart;

  /// Every expression in [text], in order. Neighbouring date and time words
  /// ("tomorrow at 5", «الساعة ٥ يوم الخميس») come back as one mention.
  List<WhenMention> findAll(String text) {
    final f = _Folded(text);
    final hits = <WhenMention>[..._dates(f), ..._times(f)]
      ..sort((a, b) {
        final c = a.start.compareTo(b.start);
        return c != 0 ? c : (b.end - b.start).compareTo(a.end - a.start);
      });
    final kept = <WhenMention>[];
    for (final h in hits) {
      if (kept.isEmpty || h.start >= kept.last.end) {
        kept.add(h);
      } else if (h.end - h.start > kept.last.end - kept.last.start) {
        // Overlap: the longer expression explains more of the words.
        kept[kept.length - 1] = h;
      }
    }
    final out = <WhenMention>[];
    for (final h in kept) {
      final last = out.isEmpty ? null : out.last;
      if (last != null && _belongTogether(last, h, text)) {
        out[out.length - 1] = last._merge(h, text);
      } else {
        out.add(h);
      }
    }
    return [for (final m in out) _settleHalfDay(m)];
  }

  static final _glue = RegExp(
    r'^[\s,،]*(at|on|in|the|by|around|about|في|على|علي|ع|حوالي|حوالى|يوم|من|fi|3ala)?[\s,،]*$',
    caseSensitive: false,
  );

  bool _belongTogether(WhenMention a, WhenMention b, String text) {
    if (!_glue.hasMatch(text.substring(a.end, b.start))) return false;
    if (a.past != b.past && a.date != null && b.date != null) return false;
    // "soon" says nothing about the day next to it.
    if ((a.vague && a.date == null) || (b.vague && b.date == null)) return false;
    final twoDates = a.date != null && b.date != null;
    final twoTimes = a.minute != null && b.minute != null;
    final twoParts = a.part != null && b.part != null;
    if (twoDates || twoTimes || twoParts) return false;
    // "every day at 5", "tomorrow at 5", "5 in the evening"
    return (a.date != null || a.repeat != null) != (b.date != null || b.repeat != null) ||
        (a.minute != null) != (b.minute != null);
  }

  /// "at 5" + "evening" is 17:00. Without any hint the likelier half of the
  /// day is offered and flagged, not asserted.
  WhenMention _settleHalfDay(WhenMention m) {
    final minute = m.minute;
    if (minute == null || !m.halfDayUnclear) return m;
    final part = m.part;
    var value = minute;
    var unclear = true;
    if (part != null) {
      final h = minute ~/ 60;
      final pm = switch (part) {
        DayPart.morning => false,
        DayPart.noon => h < 11,
        DayPart.afternoon || DayPart.evening => true,
        DayPart.night => h >= 6 && h < 12,
      };
      value = minute % 720 + (pm ? 720 : 0);
      unclear = false;
    } else {
      final h = minute ~/ 60 % 12;
      final likelyPm = h <= 6; // 12, 1 … 6
      value = minute % 720 + (likelyPm ? 720 : 0);
      if (m.date == today) {
        final nowMinute = now.hour * 60 + now.minute;
        final other = (value + 720) % 1440;
        if (value <= nowMinute && other > nowMinute) value = other;
        // Only one of the two readings is still ahead: nothing to ask.
        if (minute % 720 <= nowMinute) unclear = false;
      }
    }
    return WhenMention(
      start: m.start,
      end: m.end,
      text: m.text,
      date: m.date,
      minute: value,
      part: unclear ? m.part : null,
      role: m.role,
      vague: m.vague,
      past: m.past,
      halfDayUnclear: unclear,
      otherDate: m.otherDate,
      repeat: m.repeat,
      repeatWeekday: m.repeatWeekday,
    );
  }

  // ---------------------------------------------------------------- words

  static const _numbers = <String, int>{
    'a': 1, 'an': 1, 'one': 1, 'two': 2, 'three': 3, 'four': 4, 'five': 5, 'six': 6, 'seven': 7, 'eight': 8, //
    'nine': 9, 'ten': 10, 'eleven': 11, 'twelve': 12, 'fifteen': 15, 'twenty': 20, 'thirty': 30, 'forty': 40,
    'a couple of': 2, 'couple of': 2,
    'واحد': 1, 'واحده': 1, 'وحده': 1, 'اتنين': 2, 'اثنين': 2, 'اثنتين': 2, //
    'تلات': 3, 'تلاته': 3, 'تلت': 3, 'ثلاث': 3, 'ثلاثه': 3, 'اربع': 4, 'اربعه': 4,
    'خمس': 5, 'خمسه': 5, 'ست': 6, 'سته': 6, 'سبع': 7, 'سبعه': 7,
    'تمن': 8, 'تمان': 8, 'تمانيه': 8, 'تمنيه': 8, 'ثمان': 8, 'ثماني': 8, 'ثمانيه': 8,
    'تسع': 9, 'تسعه': 9, 'عشر': 10, 'عشره': 10,
    'حداشر': 11, 'احدي عشر': 11, 'اتناشر': 12, 'اثني عشر': 12, 'اثنا عشر': 12, //
    'خمستاشر': 15, 'خمسه عشر': 15, 'عشرين': 20, 'تلاتين': 30, 'ثلاثين': 30, 'اربعين': 40,
  };

  /// Hours as they are told in standard Arabic: «الساعة الخامسة».
  static const _hourNames = <String, int>{
    'الواحده': 1, 'الثانيه': 2, 'الثالثه': 3, 'الرابعه': 4, 'الخامسه': 5, 'السادسه': 6, //
    'السابعه': 7, 'الثامنه': 8, 'التاسعه': 9, 'العاشره': 10, 'الحاديه عشر': 11, 'الحاديه عشره': 11,
    'الثانيه عشر': 12, 'الثانيه عشره': 12,
  };

  static String _any(Iterable<String> words) => (words.toList()..sort((a, b) => b.length - a.length)).join('|');

  static final _n = '(\\d{1,3}|${_any(_numbers.keys)})';
  static int _num(String s) => int.tryParse(s) ?? _numbers[s.trim()]!;

  static const _weekdays = <String, int>{
    'monday': 1, 'tuesday': 2, 'wednesday': 3, 'thursday': 4, 'friday': 5, 'saturday': 6, 'sunday': 7, //
    'الاثنين': 1, 'الاتنين': 1, 'الثلاثاء': 2, 'الثلاثا': 2, 'التلات': 2, 'التلاتاء': 2, 'الاربعاء': 3,
    'الاربعا': 3, 'الاربع': 3, 'الخميس': 4, 'الجمعه': 5, 'السبت': 6, 'الاحد': 7, 'الحد': 7,
    'el etnen': 1, 'el etneen': 1, 'el tlat': 2, 'el talat': 2, 'el arba3': 3, 'el arb3': 3, //
    'el khamees': 4, 'el khamis': 4, 'el 5amis': 4, 'el 5amees': 4, 'el gom3a': 5, 'el gomaa': 5, 'el gom3aa': 5,
    'el sabt': 6, 'el 7ad': 7,
  };

  /// Short forms are also ordinary words ("sat", "sun"), so they only count
  /// after a word that announces a day.
  static const _shortWeekdays = <String, int>{
    'mon': 1, 'tue': 2, 'tues': 2, 'wed': 3, 'thu': 4, 'thur': 4, 'thurs': 4, 'fri': 5, 'sat': 6, 'sun': 7, //
  };

  static const _months = <String, int>{
    'january': 1, 'jan': 1, 'february': 2, 'feb': 2, 'march': 3, 'mar': 3, 'april': 4, 'apr': 4, 'may': 5, //
    'june': 6, 'jun': 6, 'july': 7, 'jul': 7, 'august': 8, 'aug': 8, 'september': 9, 'sept': 9, 'sep': 9,
    'october': 10, 'oct': 10, 'november': 11, 'nov': 11, 'december': 12, 'dec': 12,
    'يناير': 1, 'فبراير': 2, 'مارس': 3, 'ابريل': 4, 'مايو': 5, 'يونيو': 6, 'يونيه': 6, 'يوليو': 7, 'يوليه': 7, //
    'اغسطس': 8, 'سبتمبر': 9, 'اكتوبر': 10, 'نوفمبر': 11, 'ديسمبر': 12,
    'كانون الثاني': 1, 'شباط': 2, 'اذار': 3, 'نيسان': 4, 'ايار': 5, 'حزيران': 6, 'تموز': 7, 'ايلول': 9, //
    'تشرين الاول': 10, 'تشرين الثاني': 11, 'كانون الاول': 12,
  };

  // A word boundary that also works for Arabic. The prefixes و ف ل ب are
  // written attached to the next word.
  static const _b = r'(?<![\p{L}\p{N}])';
  static const _pre = '(?<![\\p{L}\\p{N}])[وفبل]?';
  static const _e = r'(?![\p{L}\p{N}])';

  static const _next = '(?:اللي )?(?:الجاي|الجايه|جاي|جايه|القادم|القادمه|المقبل|المقبله)';
  static const _last = '(?:اللي )?(?:فات|فاتت|الماضي|الماضيه|السابق|السابقه)';

  static const _by = '(?:by|before|until|till|no later than|due|due on|due by|deadline|deadline is)';
  static const _byAr = '(?:قبل|لحد|لغايه|حتي|بحد اقصي|اخر معاد|اخر ميعاد|في خلال|خلال)';

  static final _cache = <String, RegExp>{};
  static RegExp _re(String s) => _cache[s] ??= RegExp(s, unicode: true);

  Iterable<WhenMention> _find(
    _Folded f,
    String pattern,
    WhenMention? Function(RegExpMatch m, WhenMention Function(LocalDate? d) at) make,
  ) sync* {
    for (final m in _re(pattern).allMatches(f.text)) {
      final (s, e) = f.span(m.start, m.end);
      final r = make(m, (d) => WhenMention(start: s, end: e, text: f.original.substring(s, e).trim(), date: d));
      if (r != null) yield r;
    }
  }

  // ---------------------------------------------------------------- dates

  LocalDate get _weekEnd {
    final last = (weekStart + 5) % 7 + 1;
    return today.addDays((last - today.weekday) % 7);
  }

  LocalDate _monthDay(int offset, int day) {
    final first = LocalDate(today.year, today.month, 1).addMonths(offset);
    final last = LocalDate.daysInMonth(first.year, first.month);
    return LocalDate(first.year, first.month, day > last ? last : day);
  }

  LocalDate _weekday(int wd) => today.addDays((wd - today.weekday) % 7);

  /// "Sunday", said on a Sunday, can also mean a week from now.
  WhenMention _bareWeekday(WhenMention Function(LocalDate?) at, LocalDate coming) =>
      coming == today ? _with(at(coming), other: coming.addDays(7)) : at(coming);

  static LocalDate? _safe(int y, int m, int d) =>
      m < 1 || m > 12 || d < 1 || d > LocalDate.daysInMonth(y, m) ? null : LocalDate(y, m, d);

  /// The next time that day of that month comes round.
  LocalDate? _dayMonth(int day, int month, [int? year]) {
    if (year != null) return _safe(year < 100 ? year + 2000 : year, month, day);
    final d = _safe(today.year, month, day);
    if (d == null) return _safe(today.year + 1, month, day);
    return d.isBefore(today) ? _safe(today.year + 1, month, day) : d;
  }

  WhenMention _with(
    WhenMention m, {
    bool vague = false,
    bool past = false,
    WhenRole? role,
    LocalDate? other,
    int? minute,
    DayPart? part,
    bool unclear = false,
    RepeatEvery? repeat,
    int? repeatWeekday,
  }) => WhenMention(
    start: m.start,
    end: m.end,
    text: m.text,
    date: m.date,
    minute: minute,
    part: part,
    role: role ?? m.role,
    vague: vague,
    past: past,
    otherDate: other,
    halfDayUnclear: unclear,
    repeat: repeat,
    repeatWeekday: repeatWeekday,
  );

  Iterable<WhenMention> _dates(_Folded f) sync* {
    for (final m in _rawDates(f)) {
      yield _withRole(f, m);
    }
  }

  /// "by Friday" and «قبل يوم الخميس» make a deadline out of a date.
  WhenMention _withRole(_Folded f, WhenMention m) {
    if (m.past || m.repeat != null) return m;
    final before = f.original.substring(0, m.start);
    final lead = _re('(?:$_b$_by(?: the)?|$_pre$_byAr(?: يوم)?)\\s*\$').firstMatch(_Folded(before).text);
    if (lead == null) return m;
    final (s, _) = _Folded(before).span(lead.start, lead.end);
    return WhenMention(
      start: s,
      end: m.end,
      text: f.original.substring(s, m.end).trim(),
      date: m.date,
      minute: m.minute,
      role: WhenRole.deadline,
      vague: m.vague,
      otherDate: m.otherDate,
    );
  }

  Iterable<WhenMention> _rawDates(_Folded f) sync* {
    // ---- repeating
    yield* _find(
      f,
      '$_b(?:every ?day|daily|each day)$_e|$_pre(?:كل يوم|يوميا)$_e(?! (?:${_any(_weekdays.keys)}))',
      (_, at) => _with(at(null), repeat: RepeatEvery.day),
    );
    yield* _find(
      f,
      '$_b(?:every week|weekly)$_e|$_pre(?:كل اسبوع|اسبوعيا)$_e',
      (_, at) => _with(at(null), repeat: RepeatEvery.week),
    );
    yield* _find(
      f,
      '$_b(?:every month|monthly)$_e|$_pre(?:كل شهر|شهريا)$_e',
      (_, at) => _with(at(null), repeat: RepeatEvery.month),
    );
    yield* _find(
      f,
      '(?:$_b(?:every|each) |$_pre(?:كل )(?:يوم )?|${_b}kol (?:yom )?)'
      '(${_any([..._weekdays.keys, for (final k in _weekdays.keys)
        if (k.startsWith('ال')) k.substring(2)])})s?$_e',
      (m, at) {
        final wd = _weekdays[m[1]!] ?? _weekdays['ال${m[1]!}']!;
        return _with(at(_weekday(wd)), repeat: RepeatEvery.week, repeatWeekday: wd);
      },
    );

    // ---- already over
    yield* _find(
      f,
      '$_b(?:yesterday|last (?:night|week|month|year|${_any(_weekdays.keys)})|$_n (?:days?|weeks?|months?|years?|hours?) ago)$_e'
      '|$_pre(?:امبارح|امس|مبارح|اول امبارح)$_e'
      '|$_pre(?:يوم )?(?:${_any([..._weekdays.keys, 'الاسبوع', 'الشهر', 'السنه'])}) $_last$_e'
      '|$_pre(?:من) $_n ?(?:يوم|ايام|اسبوع|اسابيع|شهر|شهور|سنه|سنين)$_e|$_pre(?:من) (?:يومين|اسبوعين|شهرين|سنتين)$_e'
      '|$_b(?:embare7|imbare7|mbare7)$_e',
      (_, at) => _with(at(null), past: true),
    );

    // ---- today, tomorrow …
    yield* _find(
      f,
      '$_b(?:the )?day after tomorrow$_e|$_pre(?:بعد ?بكر[ها]|بعد ?غد|بعد ?غدا|بعد الغد)$_e|${_b}ba3d ?bo?u?kra$_e',
      (_, at) => at(today.addDays(2)),
    );
    // «بكرت» is how the speech models often write «بكرة» before an hour.
    yield* _find(
      f,
      '$_b(?:tomorrow|tmrw|tmr)$_e|$_pre(?:بكره|بكرا|غدا|الغد)$_e|${_b}bo?u?kra$_e'
      '|$_pre(?:بكرت)(?= (?:الساعه|الصبح|الضهر|الظهر|العصر|المغرب|العشا|بالليل|بليل)$_e)',
      (_, at) => at(today.addDays(1)),
    );
    yield* _find(
      f,
      '$_b(?:today)$_e|$_pre(?:النهارده|انهارده|النهاردا|اليوم)$_e|${_b}(?:el ?)?(?:naharda|nahrda|nharda|enaharda|elnaharda)$_e',
      (_, at) => at(today),
    );
    yield* _find(
      f,
      '${_b}tonight$_e|$_pre(?:الليله|الليله دي|الليلادي)$_e',
      (_, at) => _with(at(today), part: DayPart.night),
    );

    // ---- counted from now
    const inEn = '(?:in|after|within)';
    // «كما ان» is «كمان» misheard; before a number of days it means nothing else.
    const inAr = '(?:بعد|كمان|كما ان|خلال|في خلال|في ظرف)';
    const inLatin = '(?:ba3d|kaman)';
    WhenMention? counted(RegExpMatch m, WhenMention Function(LocalDate?) at, int days, {int months = 0}) {
      final d = months > 0 ? today.addMonths(months) : today.addDays(days);
      final within = RegExp('within|خلال|ظرف', unicode: true).hasMatch(m[0]!);
      return _with(at(d), role: within ? WhenRole.deadline : null);
    }

    yield* _find(f, '$_b(?:$inEn $_n (days?|weeks?|months?)|$_n (days?|weeks?|months?) from now)$_e', (m, at) {
      final n = _num(m[1] ?? m[3]!), unit = (m[2] ?? m[4])!;
      return counted(m, at, unit.startsWith('w') ? n * 7 : n, months: unit.startsWith('m') ? n : 0);
    });
    yield* _find(f, '$_pre$inAr $_n ?(يوم|ايام|تيام|اسبوع|اسابيع|شهر|شهور|اشهر|تشهر)$_e', (m, at) {
      final n = _num(m[1]!), unit = m[2]!;
      return counted(
        m,
        at,
        unit.contains('سب') || unit.contains('ساب') ? n * 7 : n,
        months: unit.contains('شه') ? n : 0,
      );
    });
    yield* _find(f, '$_pre$inAr (يوم|يومين|اسبوع|اسبوعين|شهر|شهرين)$_e(?! (?:${_any(_weekdays.keys)}))', (m, at) {
      return switch (m[1]!) {
        'يوم' => counted(m, at, 1),
        'يومين' => counted(m, at, 2),
        'اسبوع' => counted(m, at, 7),
        'اسبوعين' => counted(m, at, 14),
        'شهر' => counted(m, at, 0, months: 1),
        _ => counted(m, at, 0, months: 2),
      };
    });
    yield* _find(
      f,
      '$_b$inLatin (?:(\\d{1,2}|talat|arba3|khamas) (?:ayam|teyam|tiyam)|(yom|yomen|yomeen|esbo3|osbo3|esbo3en))$_e',
      (m, at) {
        final n = switch (m[1]) {
          null => switch (m[2]!) {
            'yom' => 1,
            'yomen' || 'yomeen' => 2,
            'esbo3en' => 14,
            _ => 7,
          },
          'talat' => 3,
          'arba3' => 4,
          'khamas' => 5,
          final d => int.parse(d),
        };
        return counted(m, at, n);
      },
    );
    // Hours and minutes give an exact moment, which may be tomorrow.
    WhenMention moment(WhenMention Function(LocalDate?) at, int minutes) {
      final t = now.add(Duration(minutes: minutes));
      return _with(at(LocalDate.fromDateTime(t)), minute: t.hour * 60 + t.minute);
    }

    yield* _find(f, '$_b$inEn (?:half an hour|$_n (hours?|hrs?|minutes?|mins?)( and a half)?)$_e', (m, at) {
      if (m[1] == null) return moment(at, 30);
      final n = _num(m[1]!);
      return m[2]!.startsWith('h') ? moment(at, n * 60 + (m[3] == null ? 0 : 30)) : moment(at, n);
    });
    yield* _find(f, '$_b$inEn (?:an|one) hour and a half$_e', (_, at) => moment(at, 90));
    yield* _find(
      f,
      '$_pre(?:بعد|كمان|في خلال|خلال) (?:(نص|نصف|ربع|تلت|ثلث) ساعه|(ساعه|ساعتين)(?: (ونص|ونصف|وربع|وتلت|وثلث|الا ربع))?'
      '|$_n ?(ساعات|ساعه|دقايق|دقائق|دقيقه|دقيقتين))$_e',
      (m, at) {
        int bit(String? s) => switch (s) {
          'نص' || 'نصف' || 'ونص' || 'ونصف' => 30,
          'ربع' || 'وربع' => 15,
          'تلت' || 'ثلث' || 'وتلت' || 'وثلث' => 20,
          'الا ربع' => -15,
          _ => 0,
        };
        if (m[1] != null) return moment(at, bit(m[1]));
        if (m[2] != null) return moment(at, (m[2] == 'ساعه' ? 60 : 120) + bit(m[3]));
        return moment(at, _num(m[4]!) * (m[5]!.startsWith('سا') ? 60 : 1));
      },
    );
    yield* _find(f, '$_b$inLatin (?:(sa3a|sa3ten|sa3teen)|(\\d{1,2}) (?:sa3at|sa3a))$_e', (m, at) {
      return moment(at, m[1] == null ? int.parse(m[2]!) * 60 : (m[1] == 'sa3a' ? 60 : 120));
    });

    // ---- parts of weeks and months
    yield* _find(
      f,
      '$_b(?:the )?(?:middle of|mid)[ -](?:the )?next month$_e|$_pre(?:نص|منتصف) الشهر $_next$_e',
      (_, at) => _with(at(_monthDay(1, 15)), vague: true),
    );
    yield* _find(
      f,
      '$_b(?:the )?(?:middle of|mid)[ -](?:the |this )?month$_e|$_pre(?:نص|منتصف) (?:هذا )?الشهر(?: ده)?$_e(?! $_next)',
      (_, at) {
        final d = _monthDay(0, 15);
        return _with(at(d.isBefore(today) ? _monthDay(1, 15) : d), vague: true);
      },
    );
    yield* _find(
      f,
      '$_b(?:the )?(?:beginning|start|first) of (?:the )?next month$_e|$_pre(?:اول|بدايه) الشهر $_next$_e',
      (_, at) => at(_monthDay(1, 1)),
    );
    yield* _find(
      f,
      '$_b(?:the )?end of (?:the )?next month$_e|$_pre(?:اخر|نهايه) الشهر $_next$_e',
      (_, at) => at(_monthDay(1, 31)),
    );
    yield* _find(
      f,
      '$_b(?:the )?end of (?:the |this )?month$_e|$_pre(?:اخر|نهايه) (?:هذا )?الشهر(?: ده)?$_e(?! $_next)',
      (_, at) => at(_monthDay(0, 31)),
    );
    yield* _find(f, '$_pre(?:اول|بدايه) الشهر$_e(?! $_next)', (_, at) => at(today.day == 1 ? today : _monthDay(1, 1)));
    yield* _find(
      f,
      '$_b(?:the )?end of (?:the )?next week$_e|$_pre(?:اخر|نهايه) الاسبوع $_next$_e',
      (_, at) => at(_weekEnd.addDays(7)),
    );
    yield* _find(
      f,
      '$_b(?:the )?end of (?:the |this )?week$_e|$_pre(?:اخر|نهايه) (?:هذا )?الاسبوع(?: ده)?$_e(?! $_next)',
      (_, at) => at(_weekEnd),
    );
    yield* _find(
      f,
      '$_b(?:this |the |next )?weekend$_e|$_pre(?:الويك ?اند|عطله نهايه الاسبوع)$_e',
      (_, at) => _with(at(_weekday(weekStart == 6 ? 5 : 6)), vague: true),
    );
    yield* _find(
      f,
      '${_b}next week$_e|$_pre(?:الاسبوع) $_next$_e|${_b}el ?(?:esbo3|osbo3) el ?gay$_e',
      (_, at) => _with(at(today.addDays(7)), vague: true),
    );
    yield* _find(
      f,
      '${_b}next month$_e|$_pre(?:الشهر) $_next$_e|${_b}el ?shahr el ?gay$_e',
      (_, at) => _with(at(_monthDay(1, 1)), vague: true),
    );
    yield* _find(
      f,
      '$_b(?:this week)$_e|$_pre(?:هذا الاسبوع|الاسبوع ده)$_e',
      (_, at) => _with(at(_weekEnd), vague: true),
    );

    // ---- impossible to pin down: kept as words, never turned into a day
    yield* _find(
      f,
      '$_b(?:in a few (?:days|weeks|months)|soon|someday|some day|one of these days)$_e'
      '|$_pre(?:بعد كام يوم|كمان كام يوم|بعد كذا يوم|بعد فتره|بعد شويه|كمان شويه|قريب|قريبا)$_e',
      (_, at) => _with(at(null), vague: true),
    );

    // ---- weekdays
    yield* _find(
      f,
      '$_b(next |this |on |coming )?(${_any(_weekdays.keys.where((k) => RegExp('^[a-z]+\$').hasMatch(k)))})$_e',
      (m, at) {
        final wd = _weekdays[m[2]!]!;
        final coming = _weekday(wd);
        if (m[1] == 'this ') return at(coming);
        if (m[1] != 'next ') return _bareWeekday(at, coming);
        if (coming == today) return at(today.addDays(7));
        return _with(at(coming), other: coming.addDays(7));
      },
    );
    yield* _find(
      f,
      '$_b(?:on|next|this|by|until|before) (${_any(_shortWeekdays.keys)})$_e',
      (m, at) => _bareWeekday(at, _weekday(_shortWeekdays[m[1]!]!)),
    );
    yield* _find(
      f,
      '$_pre(?:يوم )?(${_any(_weekdays.keys.where((k) => k.startsWith('ال')))})(?: (?:($_next)|(اللي بعد ?(?:الجاي|القادم|ده)|بعد ?(?:الجاي|القادم))))?$_e(?! $_last)',
      (m, at) {
        final coming = _weekday(_weekdays[m[1]!]!);
        if (m[3] != null) return at((coming == today ? today.addDays(7) : coming).addDays(7));
        if (m[2] == null) return _bareWeekday(at, coming);
        return at(coming == today ? today.addDays(7) : coming);
      },
    );
    yield* _find(
      f,
      '$_b(?:yom )?(${_any(_weekdays.keys.where((k) => k.startsWith('el ')))})(?: (el ?gay|el ?gaya))?$_e',
      (m, at) {
        final coming = _weekday(_weekdays[m[1]!]!);
        if (m[2] == null) return _bareWeekday(at, coming);
        return at(coming == today ? today.addDays(7) : coming);
      },
    );

    // ---- calendar dates
    yield* _find(f, '$_b(\\d{4})-(\\d{1,2})-(\\d{1,2})$_e', (m, at) {
      final d = _safe(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
      return d == null ? null : at(d);
    });
    yield* _find(f, '$_b(\\d{1,2})[/.-](\\d{1,2})(?:[/.-](\\d{4}|\\d{2}))?$_e(?!\\s*(?:%|kg|cm))', (m, at) {
      // Day first, the convention in both of the app's regions.
      if (m[0]!.contains('.') && m[3] == null) return null; // 5.30 is a time or a number
      final d = _dayMonth(int.parse(m[1]!), int.parse(m[2]!), m[3] == null ? null : int.parse(m[3]!));
      return d == null ? null : at(d);
    });
    final month = _any(_months.keys);
    yield* _find(f, '$_b(?:on )?(?:the )?(\\d{1,2})(?:st|nd|rd|th)?(?: of| من| شهر)? ($month)(?:,? (\\d{4}))?$_e', (
      m,
      at,
    ) {
      final d = _dayMonth(int.parse(m[1]!), _months[m[2]!]!, m[3] == null ? null : int.parse(m[3]!));
      return d == null ? null : at(d);
    });
    yield* _find(
      f,
      '$_b(?:on )?(${_any(_months.keys.where((k) => RegExp('^[a-z]+\$').hasMatch(k)))}) (?:the )?(\\d{1,2})(?:st|nd|rd|th)?(?:,? (\\d{4}))?$_e',
      (m, at) {
        final d = _dayMonth(int.parse(m[2]!), _months[m[1]!]!, m[3] == null ? null : int.parse(m[3]!));
        return d == null ? null : at(d);
      },
    );
    // "the first of January", «أول يناير», «نص مارس», «آخر مارس»
    yield* _find(
      f,
      '$_b(?:on )?(?:the )?(${_any(_ordinals.keys)}|beginning|start|middle|end) of ($month)(?:,? (\\d{4}))?$_e'
      '|$_pre(?:يوم )?(اول|بدايه|نص|منتصف|اخر|نهايه)(?: شهر)? ($month)(?: (\\d{4}))?$_e',
      (m, at) {
        final word = m[1] ?? m[4]!, mon = _months[m[2] ?? m[5]!]!, year = m[3] ?? m[6];
        final middle = const {'middle', 'نص', 'منتصف'}.contains(word);
        final end = const {'end', 'اخر', 'نهايه'}.contains(word);
        var y = year == null ? today.year : int.parse(year);
        LocalDate on(int y) => LocalDate(
          y,
          mon,
          end
              ? LocalDate.daysInMonth(y, mon)
              : middle
              ? 15
              : _ordinals[word] ?? 1,
        );
        if (year == null && on(y).isBefore(today)) y++;
        return middle ? _with(at(on(y)), vague: true) : at(on(y));
      },
    );
    // "on the 15th", «يوم 15»
    yield* _find(
      f,
      '${_b}on the (\\d{1,2})(?:st|nd|rd|th)$_e|$_pre(?:يوم) (\\d{1,2})(?: (?:في )?الشهر)?$_e(?! (?:$month)|/)',
      (m, at) {
        final day = int.parse(m[1] ?? m[2]!);
        if (day < 1 || day > 31) return null;
        for (var k = 0; k < 3; k++) {
          final first = LocalDate(today.year, today.month, 1).addMonths(k);
          final d = _safe(first.year, first.month, day);
          if (d != null && !d.isBefore(today)) return at(d);
        }
        return null;
      },
    );
  }

  // ---------------------------------------------------------------- times

  static const _ordinals = <String, int>{
    'first': 1, 'second': 2, 'third': 3, 'fourth': 4, 'fifth': 5, 'sixth': 6, 'seventh': 7, 'eighth': 8, //
    'ninth': 9, 'tenth': 10, 'eleventh': 11, 'twelfth': 12, 'fifteenth': 15, 'twentieth': 20,
  };

  static const _partsAr = <String, DayPart>{
    'الصبح': DayPart.morning, 'صباحا': DayPart.morning, 'الصباح': DayPart.morning, 'ص': DayPart.morning, //
    'الفجر': DayPart.morning, 'فجرا': DayPart.morning, 'الضحي': DayPart.morning,
    'الضهر': DayPart.noon, 'الظهر': DayPart.noon, 'ظهرا': DayPart.noon,
    'العصر': DayPart.afternoon, 'عصرا': DayPart.afternoon, 'بعد الضهر': DayPart.afternoon,
    'بعد الظهر': DayPart.afternoon,
    'المغرب': DayPart.evening, 'مساء': DayPart.evening, 'المسا': DayPart.evening, 'المساء': DayPart.evening,
    'م': DayPart.evening, 'العشا': DayPart.evening, 'العشاء': DayPart.evening,
    'بالليل': DayPart.night, 'بليل': DayPart.night, 'ليلا': DayPart.night, 'الليل': DayPart.night,
    'bel leil': DayPart.night, 'belel': DayPart.night, 'el sob7': DayPart.morning, 'elsob7': DayPart.morning, //
    'el 3asr': DayPart.afternoon, 'el dohr': DayPart.noon,
  };

  Iterable<WhenMention> _times(_Folded f) sync* {
    // «الساعة ٥ ونص العصر», «الساعة الخامسة مساءً», "el sa3a 5"
    final part = _any(_partsAr.keys);
    yield* _find(
      f,
      '(?:$_pre(?:ال)?ساعه|$_b(?:el ?)?sa3a) (?:(\\d{1,2})(?::(\\d{2}))?|(${_any([..._hourNames.keys, ..._numbers.keys.where((k) => _numbers[k]! <= 12 && RegExp('^[^a-z]').hasMatch(k))])}))'
      '(?: (ونص|والنصف|وربع|والربع|وتلت|والثلث|الا ربع|الا الربع|الا تلت|w nos|w rob3|ونص وخمسه|وخمسه|وعشره))?(?: (?:ال)?($part))?$_e',
      (m, at) {
        final h = m[1] != null ? int.parse(m[1]!) : (_hourNames[m[3]!] ?? _numbers[m[3]!]!);
        final extra = switch (m[4]) {
          'ونص' || 'والنصف' || 'w nos' => 30,
          'وربع' || 'والربع' || 'w rob3' => 15,
          'وتلت' || 'والثلث' => 20,
          'الا ربع' || 'الا الربع' => -15,
          'الا تلت' => -20,
          'ونص وخمسه' => 35,
          'وخمسه' => 5,
          'وعشره' => 10,
          _ => 0,
        };
        return _clock(at, h, (int.tryParse(m[2] ?? '') ?? 0) + extra, m[5] == null ? null : _partsAr[m[5]!]);
      },
    );
    // "5 العصر", «٨ الصبح» without the word «الساعة»
    yield* _find(
      f,
      '$_b(\\d{1,2})(?::(\\d{2}))? ($part)$_e',
      (m, at) => _clock(at, int.parse(m[1]!), int.tryParse(m[2] ?? '') ?? 0, _partsAr[m[3]!]),
    );

    // 5pm, 5:30 p.m.
    yield* _find(f, '$_b(?:at |by |around )?(\\d{1,2})(?:[:.](\\d{2}))? ?(am|pm|a\\.m\\.?|p\\.m\\.?)$_e', (m, at) {
      final h = int.parse(m[1]!), min = int.tryParse(m[2] ?? '') ?? 0;
      if (h < 1 || h > 12 || min > 59) return null;
      return _with(at(null), minute: (h % 12 + (m[3]!.startsWith('p') ? 12 : 0)) * 60 + min);
    });
    // 17:45, 5:30
    yield* _find(
      f,
      '$_b(?:at |by |around )?(\\d{1,2}):(\\d{2})$_e(?! ?(?:am|pm|a\\.m|p\\.m))',
      (m, at) => _clock(at, int.parse(m[1]!), int.parse(m[2]!), null),
    );
    // at 5, at five o'clock, half past five
    final hour =
        '(\\d{1,2}|${_any(_numbers.keys.where((k) => _numbers[k]! <= 12 && RegExp(r'^[a-z]+$').hasMatch(k) && k.length > 2))})';
    yield* _find(
      f,
      '$_b(?:at|around) $hour(?: ?o\'? ?clock)?$_e(?! ?(?:am|pm|a\\.m|p\\.m|:|%|percent|\\d|people|dollars|pounds|places|times|minutes|hours|days|the |least|most))',
      (m, at) => _clock(at, _num(m[1]!), 0, null),
    );
    yield* _find(f, '$_b$hour ?o\'? ?clock$_e', (m, at) => _clock(at, _num(m[1]!), 0, null));
    yield* _find(f, '$_b(?:at )?(half past|quarter past|quarter to) $hour$_e', (m, at) {
      return _clock(at, _num(m[2]!), switch (m[1]!) {
        'half past' => 30,
        'quarter past' => 15,
        _ => -15,
      }, null);
    });
    yield* _find(f, '$_b(?:at )?(?:noon|midday)$_e', (_, at) => _with(at(null), minute: 12 * 60));
    yield* _find(f, '$_b(?:at )?midnight$_e|$_pre(?:نص الليل|منتصف الليل)$_e', (_, at) => _with(at(null), minute: 0));

    // Parts of the day on their own
    yield* _find(
      f,
      '$_b(?:in the |this |the )?(morning|afternoon|evening)$_e|${_b}at night$_e|(?<=tomorrow )night$_e',
      (m, at) {
        return _with(
          at(null),
          part: switch (m[1]) {
            'morning' => DayPart.morning,
            'afternoon' => DayPart.afternoon,
            'evening' => DayPart.evening,
            _ => DayPart.night,
          },
        );
      },
    );
    yield* _find(f, '$_pre($part)$_e', (m, at) {
      final word = m[1]!;
      return word.length < 3 ? null : _with(at(null), part: _partsAr[word]!);
    });
  }

  WhenMention? _clock(WhenMention Function(LocalDate?) at, int h, int min, DayPart? part) {
    var total = h * 60 + min;
    if (h > 23 || min > 59 || total < 0) return null;
    // 13:00 and later, and 0:xx, can only be read one way.
    if (h > 12 || h == 0) return _with(at(null), minute: total);
    total %= 720;
    if (part == DayPart.night && (h == 12 || h < 5)) return _with(at(null), minute: total); // «١ بالليل» = 01:00
    return _with(at(null), minute: total, part: part, unclear: true);
  }

  // ---------------------------------------------------------------- intent

  static final _remind = RegExp(
    r"\bremind(?:er|ers|s)?\b|\balert me\b|\bnotify me\b|\bwake me\b|\bping me\b|\bdon'?t let me forget\b|\bset an? alarm\b|"
    r'ذكرني|ذكريني|فكرني|فكريني|نبهني|نبهيني|تذكير|منبه|صحيني|\bfakk?a?rn[iy]\b|\bnabb?ehn[iy]\b',
    caseSensitive: false,
  );

  /// True when the text asks to be reminded. A date alone never does.
  static bool wantsReminder(String text) => _remind.hasMatch(_Folded(text).text);

  static final _lead = _re(
    '$_b(?:(\\d{1,3}|an?|one|two|three|half an?) ?(minutes?|mins?|hours?|days?) (?:before|earlier|ahead))$_e'
    '|$_pre(?:قبلها|قبله|قبل كده) ?(?:ب)? ?(?:(\\d{1,3}|${_any(_numbers.keys.where((k) => !RegExp('[a-z]').hasMatch(k)))}) ?)?(دقايق|دقيقه|دقائق|ساعه|ساعات|ساعتين|يوم|يومين|ايام|نص ساعه|ربع ساعه)$_e',
  );

  /// "an hour before", «قبلها بيوم»: minutes ahead of the date it belongs to.
  static int? reminderLead(String text) {
    final m = _lead.firstMatch(_Folded(text).text);
    if (m == null) return null;
    if (m[2] != null) {
      final unit = m[2]!;
      if (m[1]!.startsWith('half')) return 30;
      final n = _num(m[1]!);
      return n * (unit.startsWith('m') ? 1 : (unit.startsWith('h') ? 60 : 1440));
    }
    final n = m[3] == null ? 1 : _num(m[3]!);
    return switch (m[4]!) {
      'نص ساعه' => 30,
      'ربع ساعه' => 15,
      'ساعتين' => 120,
      'يومين' => 2880,
      'ساعه' || 'ساعات' => n * 60,
      'يوم' || 'ايام' => n * 1440,
      _ => n,
    };
  }
}

/// Text folded for matching (lower case, Arabic letter forms unified, no
/// vowel marks, Western digits) that remembers where each letter came from.
class _Folded {
  _Folded(this.original) {
    final b = StringBuffer();
    var lastSpace = false;
    for (var i = 0; i < original.length; i++) {
      final c = original.codeUnitAt(i);
      if ((c >= 0x0610 && c <= 0x061A) ||
          (c >= 0x064B && c <= 0x065F) ||
          c == 0x0670 ||
          (c >= 0x06D6 && c <= 0x06ED) ||
          c == 0x0640 ||
          (c >= 0x200B && c <= 0x200F) ||
          (c >= 0x202A && c <= 0x202E) ||
          (c >= 0x2066 && c <= 0x2069)) {
        continue;
      }
      final r = switch (c) {
        0x0622 || 0x0623 || 0x0625 || 0x0671 => 0x0627,
        0x0649 => 0x064A,
        0x0629 => 0x0647,
        >= 0x0660 && <= 0x0669 => 0x30 + c - 0x0660,
        >= 0x06F0 && <= 0x06F9 => 0x30 + c - 0x06F0,
        0x2019 => 0x27,
        0x0A || 0x0D || 0x09 || 0xA0 => 0x20,
        _ => c,
      };
      if (r == 0x20 && lastSpace) continue;
      lastSpace = r == 0x20;
      final low = String.fromCharCode(r).toLowerCase();
      if (low.length != 1) {
        b.writeCharCode(r);
      } else {
        b.write(low);
      }
      _at.add(i);
    }
    text = b.toString();
  }

  final String original;
  late final String text;
  final _at = <int>[];

  (int, int) span(int start, int end) {
    if (start >= end) return (0, 0);
    var e = _at[end - 1] + 1;
    // Keep vowel marks that belong to the last letter.
    while (e < original.length) {
      final c = original.codeUnitAt(e);
      if (!((c >= 0x064B && c <= 0x065F) || c == 0x0670)) break;
      e++;
    }
    var s = _at[start];
    while (s < e && original[s].trim().isEmpty) {
      s++;
    }
    return (s, e);
  }
}
