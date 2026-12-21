import '../entities/entities.dart';

class ResolvedWhen {
  const ResolvedWhen({this.date, this.minute, this.start = 0, this.end = 0});
  final LocalDate? date;
  final int? minute;

  /// Span of the matched phrase in the input (for stripping from titles).
  final int start;
  final int end;

  bool get isEmpty => date == null && minute == null;
}

/// Deterministic resolver for relative date/time phrases in English and
/// Arabic (MSA + common Egyptian/Levantine colloquial).
///
/// Used to parse quick-add input and to *verify* dates proposed by the
/// on-device language model: the model must quote the phrase it relied on,
/// and we recompute the date here instead of trusting its arithmetic.
abstract final class DateResolver {
  static const _enWeekdays = {
    'monday': 1,
    'mon': 1,
    'tuesday': 2,
    'tue': 2,
    'tues': 2,
    'wednesday': 3,
    'wed': 3,
    'thursday': 4,
    'thu': 4,
    'thur': 4,
    'thurs': 4,
    'friday': 5,
    'fri': 5,
    'saturday': 6,
    'sat': 6,
    'sunday': 7,
    'sun': 7,
  };
  static const _arWeekdays = {
    'الاثنين': 1,
    'الإثنين': 1,
    'الاتنين': 1,
    'الثلاثاء': 2,
    'التلات': 2,
    'التلاتاء': 2,
    'الثلاثا': 2,
    'الأربعاء': 3,
    'الاربعاء': 3,
    'الأربع': 3,
    'الاربع': 3,
    'الخميس': 4,
    'الجمعة': 5,
    'الجمعه': 5,
    'السبت': 6,
    'الأحد': 7,
    'الاحد': 7,
    'الحد': 7,
  };
  static const _enMonths = {
    'january': 1,
    'jan': 1,
    'february': 2,
    'feb': 2,
    'march': 3,
    'mar': 3,
    'april': 4,
    'apr': 4,
    'may': 5,
    'june': 6,
    'jun': 6,
    'july': 7,
    'jul': 7,
    'august': 8,
    'aug': 8,
    'september': 9,
    'sep': 9,
    'sept': 9,
    'october': 10,
    'oct': 10,
    'november': 11,
    'nov': 11,
    'december': 12,
    'dec': 12,
  };
  static const _arMonths = {
    'يناير': 1,
    'فبراير': 2,
    'مارس': 3,
    'أبريل': 4,
    'ابريل': 4,
    'إبريل': 4,
    'مايو': 5,
    'يونيو': 6,
    'يوليو': 7,
    'أغسطس': 8,
    'اغسطس': 8,
    'سبتمبر': 9,
    'أكتوبر': 10,
    'اكتوبر': 10,
    'نوفمبر': 11,
    'ديسمبر': 12,
  };

  static String _digits(String s) {
    final b = StringBuffer();
    for (final r in s.runes) {
      if (r >= 0x0660 && r <= 0x0669) {
        b.writeCharCode(0x30 + r - 0x0660);
      } else if (r >= 0x06F0 && r <= 0x06F9) {
        b.writeCharCode(0x30 + r - 0x06F0);
      } else {
        b.writeCharCode(r);
      }
    }
    return b.toString();
  }

  /// Finds the first date and the first time phrase in [input].
  /// True when the text explicitly asks to be reminded/notified. A date on
  /// its own never creates a reminder.
  static bool wantsReminder(String input) => RegExp(
    r'\bremind(er)?s?\b|\bremind me\b|\balert me\b|\bnotify me\b|\bwake me\b|\bping me\b|'
    r'ذكرني|ذكّرني|فكرني|فكّرني|نبهني|نبّهني|تذكير|منبه|منبّه',
    caseSensitive: false,
  ).hasMatch(input);

  static ResolvedWhen resolve(String input, LocalDate today, {int weekStart = 6}) {
    final text = _digits(input.toLowerCase());
    final d = _date(text, today, weekStart: weekStart);
    final t = _time(text);
    if (d == null && t == null) return const ResolvedWhen();
    final spans = [?d?.$2, ?t?.$2];
    final start = spans.map((s) => s.$1).reduce((a, b) => a < b ? a : b);
    final end = spans.map((s) => s.$2).reduce((a, b) => a > b ? a : b);
    var date = d?.$1;
    // A bare time that has already passed today means tomorrow.
    if (date == null && t != null) {
      final now = DateTime.now();
      final nowMin = now.hour * 60 + now.minute;
      date = (LocalDate.fromDateTime(now) == today && t.$1 <= nowMin) ? today.addDays(1) : today;
    }
    return ResolvedWhen(date: date, minute: t?.$1, start: start, end: end);
  }

  /// Resolves a short phrase that the language model quoted as its evidence
  /// for a date (e.g. "on Friday", "بكرة"). Returns null if unrecognized.
  static LocalDate? resolvePhrase(String phrase, LocalDate today, {int weekStart = 6}) =>
      _date(_digits(phrase.toLowerCase()), today, weekStart: weekStart)?.$1;

  /// Removes the matched date/time phrase (and a dangling preposition) from
  /// a task title: "Call mom tomorrow at 5" → "Call mom".
  static String stripFrom(String input, ResolvedWhen w) {
    if (w.isEmpty || w.end <= w.start) return input.trim();
    var s = input.substring(0, w.start) + input.substring(w.end);
    s = s.replaceAll(RegExp(r'\s+(on|at|by|due|في|يوم|الساعة|الساعه)\s*$', caseSensitive: false), '');
    return s.replaceAll(RegExp(r'\s{2,}'), ' ').trim();
  }

  static (LocalDate, (int, int))? _date(String s, LocalDate today, {int weekStart = 6}) {
    LocalDate endOfWeek(LocalDate from) {
      // The day before the week starts (Sat-start week → Friday).
      final last = (weekStart + 5) % 7 + 1;
      var d = from;
      while (d.weekday != last) {
        d = d.addDays(1);
      }
      return d;
    }

    LocalDate monthDay(int monthOffset, int day) {
      final first = LocalDate(today.year, today.month, 1).addMonths(monthOffset);
      final last = LocalDate.daysInMonth(first.year, first.month);
      return LocalDate(first.year, first.month, day > last ? last : day);
    }

    (LocalDate, (int, int))? hit(RegExpMatch? m, LocalDate? Function(RegExpMatch m) f) {
      if (m == null) return null;
      final r = f(m);
      return r == null ? null : (r, (m.start, m.end));
    }

    const next = '(الجاي|الجاى|القادم|المقبل)';
    final candidates = <(LocalDate, (int, int))?>[
      // Parts of months/weeks; the earliest, longest match in the text wins.
      hit(
        RegExp('\\b(the )?(middle|mid) of (the )?next month\\b|\\bmid[- ]next month\\b|(نص|منتصف) الشهر $next')
            .firstMatch(s),
        (_) => monthDay(1, 15),
      ),
      hit(RegExp('\\b(the )?(middle|mid) of (the |this )?month\\b|(نص|منتصف) (هذا )?الشهر(?! $next)').firstMatch(s), (
        _,
      ) {
        final d = monthDay(0, 15);
        return d.isBefore(today) ? monthDay(1, 15) : d;
      }),
      hit(
        RegExp('\\b(the )?(beginning|start) of next month\\b|(أول|اول|بداية) الشهر $next').firstMatch(s),
        (_) => monthDay(1, 1),
      ),
      hit(RegExp('\\b(the )?end of next month\\b|(آخر|اخر|نهاية) الشهر $next').firstMatch(s), (_) => monthDay(1, 31)),
      hit(
        RegExp('\\b(the )?end of (the |this )?month\\b|(آخر|اخر|نهاية) (هذا )?الشهر(?! $next)').firstMatch(s),
        (_) => monthDay(0, 31),
      ),
      hit(
        RegExp('\\b(the )?end of next week\\b|(آخر|اخر|نهاية) (الأسبوع|الاسبوع) $next').firstMatch(s),
        (_) => endOfWeek(today).addDays(7),
      ),
      hit(
        RegExp('\\b(the )?end of (the |this )?week\\b|(آخر|اخر|نهاية) (هذا )?(الأسبوع|الاسبوع)(?! $next)')
            .firstMatch(s),
        (_) => endOfWeek(today),
      ),
      // ISO 2026-12-24
      hit(RegExp(r'\b(\d{4})-(\d{1,2})-(\d{1,2})\b').firstMatch(s), (m) {
        final r = LocalDate.tryParse('${m[1]}-${m[2]!.padLeft(2, '0')}-${m[3]!.padLeft(2, '0')}');
        return r;
      }),
      // day after tomorrow (before "tomorrow")
      hit(
        RegExp(r'(the )?day after tomorrow|بعد ?بكر[ةه]|بعد غد[اًا]?|بعد الغد').firstMatch(s),
        (_) => today.addDays(2),
      ),
      hit(RegExp(r'\btomorrow\b|\btmrw\b|بكر[ةه]|غد[اًا]|غدًا|الغد|بُكرة').firstMatch(s), (_) => today.addDays(1)),
      hit(RegExp(r'\btoday\b|\btonight\b|النهارد[ةه]|اليوم|الليلة|الليله|انهارده').firstMatch(s), (_) => today),
      // in N days / weeks
      hit(RegExp(r'\bin (\d{1,3}) (day|days|week|weeks)\b').firstMatch(s), (m) {
        final n = int.parse(m[1]!);
        return today.addDays(m[2]!.startsWith('week') ? n * 7 : n);
      }),
      hit(RegExp(r'(بعد|خلال) (\d{1,3}) ?(يوم|أيام|ايام|أسبوع|اسبوع|أسابيع|اسابيع)').firstMatch(s), (m) {
        final n = int.parse(m[2]!);
        return today.addDays(m[3]!.contains('سبوع') || m[3]!.contains('سابيع') ? n * 7 : n);
      }),
      hit(RegExp(r'بعد (يومين)').firstMatch(s), (_) => today.addDays(2)),
      hit(RegExp(r'بعد (أسبوع|اسبوع)').firstMatch(s), (_) => today.addDays(7)),
      // next week
      hit(
        RegExp(r'\bnext week\b|(الأسبوع|الاسبوع|الإسبوع) (الجاي|الجاى|القادم|المقبل|اللي جاي)').firstMatch(s),
        (_) => today.addDays(7),
      ),
      // weekdays (EN)
      hit(
        RegExp(
          r'\b(next |this |on )?(monday|tuesday|wednesday|thursday|friday|saturday|sunday|mon|tues|tue|wed|thurs|thur|thu|fri|sat|sun)\b',
        ).firstMatch(s),
        (m) {
          final wd = _enWeekdays[m[2]!]!;
          return _nextWeekday(today, wd, forceNextWeek: m[1]?.trim() == 'next');
        },
      ),
      // weekdays (AR) — optional "يوم" and "الجاي/القادم"
      hit(RegExp('(يوم )?(${_arWeekdays.keys.join('|')})( (الجاي|الجاى|القادم|المقبل|الجاية|الجايه))?').firstMatch(s), (
        m,
      ) {
        final wd = _arWeekdays[m[2]!]!;
        return _nextWeekday(today, wd, forceNextWeek: false);
      }),
      // 24 December / December 24 / Dec 24th
      hit(
        RegExp('\\b(\\d{1,2})(st|nd|rd|th)? (of )?(${_enMonths.keys.join('|')})\\b').firstMatch(s),
        (m) => _dayMonth(today, int.parse(m[1]!), _enMonths[m[4]!]!),
      ),
      hit(
        RegExp('\\b(${_enMonths.keys.join('|')}) (\\d{1,2})(st|nd|rd|th)?\\b').firstMatch(s),
        (m) => _dayMonth(today, int.parse(m[2]!), _enMonths[m[1]!]!),
      ),
      hit(
        RegExp('(\\d{1,2}) (${_arMonths.keys.join('|')})').firstMatch(s),
        (m) => _dayMonth(today, int.parse(m[1]!), _arMonths[m[2]!]!),
      ),
      // 24/12 (day/month, the regional convention for both target locales)
      hit(RegExp(r'\b(\d{1,2})/(\d{1,2})(/(\d{2,4}))?\b').firstMatch(s), (m) {
        final day = int.parse(m[1]!), month = int.parse(m[2]!);
        if (m[4] != null) {
          var y = int.parse(m[4]!);
          if (y < 100) y += 2000;
          return _safe(y, month, day);
        }
        return _dayMonth(today, day, month);
      }),
    ];
    final found = candidates.whereType<(LocalDate, (int, int))>().toList();
    if (found.isEmpty) return null;
    // Earliest match first; for the same start, the longer phrase wins
    // ("end of next week" beats "next week").
    found.sort((a, b) {
      final c = a.$2.$1.compareTo(b.$2.$1);
      return c != 0 ? c : (b.$2.$2 - b.$2.$1).compareTo(a.$2.$2 - a.$2.$1);
    });
    return found.first;
  }

  static LocalDate? _safe(int y, int m, int d) {
    if (m < 1 || m > 12 || d < 1 || d > LocalDate.daysInMonth(y, m)) return null;
    return LocalDate(y, m, d);
  }

  /// Next date with that day/month; rolls to next year if already past.
  static LocalDate? _dayMonth(LocalDate today, int day, int month) {
    final thisYear = _safe(today.year, month, day);
    if (thisYear == null) return null;
    return thisYear.isBefore(today) ? (_safe(today.year + 1, month, day) ?? thisYear) : thisYear;
  }

  static LocalDate _nextWeekday(LocalDate today, int weekday, {required bool forceNextWeek}) {
    var diff = (weekday - today.weekday) % 7;
    if (forceNextWeek && diff == 0) diff = 7;
    // "next friday" said on a Tuesday is ambiguous; most people mean the
    // coming one, so only a same-day match is pushed a week.
    return today.addDays(diff);
  }

  static (int, (int, int))? _time(String s) {
    // 5pm, 5:30 pm, 17:00, at 5
    final en = RegExp(r'\b(at |by )?(\d{1,2})(:(\d{2}))? ?(am|pm|a\.m\.|p\.m\.)').firstMatch(s);
    if (en != null) {
      var h = int.parse(en[2]!);
      final m = int.tryParse(en[4] ?? '0') ?? 0;
      final pm = en[5]!.startsWith('p');
      if (h == 12) h = 0;
      if (pm) h += 12;
      if (h < 24 && m < 60) return (h * 60 + m, (en.start, en.end));
    }
    final h24 = RegExp(r'\b(at )?([01]?\d|2[0-3]):([0-5]\d)\b').firstMatch(s);
    if (h24 != null) {
      return (int.parse(h24[2]!) * 60 + int.parse(h24[3]!), (h24.start, h24.end));
    }
    // Arabic: الساعة 5 / الساعة ٥:٣٠ مساءً / الساعه 7 الصبح
    final ar = RegExp(
      r'(الساعة|الساعه|ساعة) (\d{1,2})(:(\d{2}))?( (مساء|مساءً|مساءا|م|بالليل|بليل|العصر|الضهر|الظهر|صباحًا|صباحا|صباح|ص|الصبح))?',
    ).firstMatch(s);
    if (ar != null) {
      var h = int.parse(ar[2]!);
      final m = int.tryParse(ar[4] ?? '0') ?? 0;
      final period = ar[6];
      final isPm = period != null && RegExp(r'مساء|^م$|بالليل|بليل|العصر|الضهر|الظهر').hasMatch(period);
      final isAm = period != null && RegExp(r'صباح|^ص$|الصبح').hasMatch(period);
      if (isPm && h < 12) h += 12;
      if (isAm && h == 12) h = 0;
      // Without a period, 1-6 almost always means afternoon in speech.
      if (period == null && h >= 1 && h <= 6) h += 12;
      if (h < 24 && m < 60) return (h * 60 + m, (ar.start, ar.end));
    }
    final named = <RegExp, int>{
      RegExp(r'\bnoon\b|\bmidday\b|الظهر|الضهر'): 12 * 60,
      RegExp(r'\btonight\b|الليلة|الليله|بالليل'): 20 * 60,
      RegExp(r'\bthis evening\b|\bin the evening\b|المساء|بالمسا'): 18 * 60,
      RegExp(r'\bin the morning\b|\bthis morning\b|\bmorning\b|الصبح|الصباح|صباحا|صباحًا'): 9 * 60,
      RegExp(r'\bevening\b|مساء|مساءً|مساءا'): 18 * 60,
      RegExp(r'\bat night\b|\bnight\b|بليل'): 21 * 60,
      RegExp(r'\bafternoon\b|العصر'): 15 * 60,
    };
    for (final e in named.entries) {
      final m = e.key.firstMatch(s);
      if (m != null) return (e.value, (m.start, m.end));
    }
    return null;
  }
}
