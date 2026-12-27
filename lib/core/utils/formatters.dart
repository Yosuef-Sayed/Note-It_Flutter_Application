import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../domain/entities/entities.dart';
import '../localization/app_translations.dart';

/// Locale-aware date/size formatting. Uses the active GetX locale so Arabic
/// gets Arabic month and weekday names.
abstract final class Fmt {
  static String get _loc => Get.locale?.languageCode ?? 'en';

  // ICU puts a narrow no-break space (U+202F) before AM/PM; several fonts
  // (incl. the display serif) have no glyph for it, rendering "5:35PM".
  static String time(DateTime dt) => DateFormat.jm(_loc).format(dt).replaceAll('\u202F', '\u00A0');

  /// "2 h 5 min" / "45 min" for totals.
  static String minutesTotal(int minutes) {
    final h = minutes ~/ 60, m = minutes % 60;
    if (h == 0) return '$m ${'unit_min'.tr}';
    return m == 0 ? '$h ${'unit_hour'.tr}' : '$h ${'unit_hour'.tr} $m ${'unit_min'.tr}';
  }

  /// Locale digits (Arabic-Indic in Arabic).
  static String number(num n) => NumberFormat.decimalPattern(_loc).format(n);

  static String minuteOfDay(int minute) => time(DateTime(2000, 1, 1, minute ~/ 60, minute % 60));

  static String weekdayShort(int isoWeekday) =>
      DateFormat.E(_loc).format(DateTime(2024, 1, isoWeekday)); // 2024-01-01 is Monday

  static String weekdayLong(int isoWeekday) => DateFormat.EEEE(_loc).format(DateTime(2024, 1, isoWeekday));

  static String weekdayNarrow(int isoWeekday) => DateFormat.EEEEE(_loc).format(DateTime(2024, 1, isoWeekday));

  static String monthYear(DateTime d) => DateFormat.yMMMM(_loc).format(d);

  static String monthShort(DateTime d) => DateFormat.MMM(_loc).format(d);

  static String dayMonth(DateTime d) => DateFormat.MMMd(_loc).format(d);

  static String fullDate(DateTime d) => DateFormat.yMMMMEEEEd(_loc).format(d);

  static String headerDate(DateTime d) => DateFormat.MMMMEEEEd(_loc).format(d);

  /// "Today", "Tomorrow", "Mon", "Dec 24" or "Dec 24, 2027".
  static String relativeDate(LocalDate date, {LocalDate? today}) {
    final t = today ?? LocalDate.today();
    final diff = t.daysUntil(date);
    if (diff == 0) return 'today'.tr;
    if (diff == 1) return 'tomorrow'.tr;
    if (diff == -1) return 'yesterday'.tr;
    final dt = date.toDateTime();
    if (diff > 1 && diff < 7) return DateFormat.EEEE(_loc).format(dt);
    if (date.year == t.year) return DateFormat.MMMd(_loc).format(dt);
    return DateFormat.yMMMd(_loc).format(dt);
  }

  /// "By tomorrow", "By Friday 5:00 PM".
  static String by(LocalDate date, {int? minute}) {
    final near = LocalDate.today().daysUntil(date).abs() <= 1;
    final day = near && _loc == 'en' ? relativeDate(date).toLowerCase() : relativeDate(date);
    return 'by_date'.trWith({'date': minute == null ? day : '$day ${minuteOfDay(minute)}'});
  }

  /// "Tomorrow · 5:00 PM", or "By tomorrow · 5:00 PM" for a deadline.
  static String due(TaskItem task) {
    final d = task.dueDate;
    if (d == null) return '';
    final rel = relativeDate(d);
    final day = !task.isDeadline || task.isEvent ? rel : by(d);
    return task.dueMinute == null ? day : '$day · ${minuteOfDay(task.dueMinute!)}';
  }

  /// "2 min ago" style for edits.
  static String ago(DateTime utc) {
    final local = utc.toLocal();
    final now = DateTime.now();
    final d = now.difference(local);
    if (d.inMinutes < 1) return _loc == 'ar' ? 'الآن' : 'just now';
    if (d.inHours < 1) return _loc == 'ar' ? 'منذ ${d.inMinutes} د' : '${d.inMinutes}m ago';
    if (LocalDate.fromDateTime(local) == LocalDate.fromDateTime(now)) return time(local);
    return relativeDate(LocalDate.fromDateTime(local));
  }

  static String bytes(num b) {
    const units = ['B', 'KB', 'MB', 'GB', 'TB'];
    var v = b.toDouble();
    var i = 0;
    while (v >= 1024 && i < units.length - 1) {
      v /= 1024;
      i++;
    }
    final s = (v >= 100 || i == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(1)).replaceFirst(RegExp(r'\.0$'), '');
    // Kept left to right, or Arabic text would show it as "GB 4.4".
    return _loc == 'ar' ? '\u2066$s ${units[i]}\u2069' : '$s ${units[i]}';
  }

  static String duration(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return d.inHours > 0 ? '${d.inHours}:$m:$s' : '$m:$s';
  }

  static String recurrence(RecurrenceRule r) {
    switch (r.frequency) {
      case RecurrenceFrequency.daily:
        return r.interval == 1 ? 'repeat_daily'.tr : 'every_n_days'.tr.replaceAll('@n', '${r.interval}');
      case RecurrenceFrequency.weekly:
        final days = (r.weekdays.isEmpty ? {r.start.weekday} : r.weekdays).toList()..sort();
        final base = r.interval == 1 ? 'repeat_weekly'.tr : 'every_n_weeks'.tr.replaceAll('@n', '${r.interval}');
        if (days.length == 7) return 'repeat_daily'.tr;
        return '$base · ${days.map(weekdayShort).join(_loc == 'ar' ? '، ' : ', ')}';
      case RecurrenceFrequency.monthly:
        return r.interval == 1 ? 'repeat_monthly'.tr : 'every_n_months'.tr.replaceAll('@n', '${r.interval}');
      case RecurrenceFrequency.yearly:
        return r.interval == 1 ? 'repeat_yearly'.tr : 'every_n_years'.tr.replaceAll('@n', '${r.interval}');
    }
  }
}
