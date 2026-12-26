import '../entities/entities.dart';
import 'when_parser.dart';

class ResolvedWhen {
  const ResolvedWhen({this.date, this.minute, this.start = 0, this.end = 0});
  final LocalDate? date;
  final int? minute;

  /// Span of the matched phrase in the input (for stripping from titles).
  final int start;
  final int end;

  bool get isEmpty => date == null && minute == null;
}

/// Dates typed into the quick-add field. The result is shown next to the
/// field while typing, so here a part of the day may suggest an hour
/// ("tomorrow evening" → 18:00) and a bare time means its next occurrence;
/// the person sees both and can change them before saving. Recordings go
/// through [WhenParser] directly, which never fills anything in.
abstract final class DateResolver {
  static ResolvedWhen resolve(String input, LocalDate today, {int weekStart = 6, DateTime? now}) {
    final clock = now ?? DateTime.now();
    // The time of day only matters while [today] really is today.
    final base = LocalDate.fromDateTime(clock) == today ? clock : today.toDateTime();
    for (final m in WhenParser(base, weekStart: weekStart).findAll(input)) {
      if (m.past || (m.date == null && !m.hasTime)) continue;
      final minute = m.minute ?? m.part?.typicalMinute;
      var date = m.date;
      if (date == null && minute != null) {
        date = minute <= base.hour * 60 + base.minute ? today.addDays(1) : today;
      }
      return ResolvedWhen(date: date, minute: minute, start: m.start, end: m.end);
    }
    return const ResolvedWhen();
  }

  /// Removes the matched date/time phrase (and a dangling preposition) from
  /// a task title: "Call mom tomorrow at 5" → "Call mom".
  static String stripFrom(String input, ResolvedWhen w) {
    if (w.isEmpty || w.end <= w.start) return input.trim();
    var s = input.substring(0, w.start) + input.substring(w.end);
    s = s.replaceAll(RegExp(r'\s+(on|at|by|due|في|يوم|الساعة|الساعه)\s*$', caseSensitive: false), '');
    return s.replaceAll(RegExp(r'\s{2,}'), ' ').trim();
  }
}
