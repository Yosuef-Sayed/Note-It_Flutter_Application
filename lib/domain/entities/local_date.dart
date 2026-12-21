import 'package:flutter/foundation.dart';

/// A calendar date without time or zone ("floating" date).
///
/// All arithmetic is done in UTC so daylight-saving transitions can never
/// shift a date by an hour and land on the wrong day.
@immutable
class LocalDate implements Comparable<LocalDate> {
  const LocalDate(this.year, this.month, this.day);

  factory LocalDate.fromDateTime(DateTime dt) => LocalDate(dt.year, dt.month, dt.day);

  factory LocalDate.today([DateTime? now]) => LocalDate.fromDateTime(now ?? DateTime.now());

  /// Parses `yyyy-MM-dd`. Throws [FormatException] for malformed input.
  factory LocalDate.parse(String key) {
    final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(key);
    if (m == null) throw FormatException('Invalid date key', key);
    final d = LocalDate(int.parse(m.group(1)!), int.parse(m.group(2)!), int.parse(m.group(3)!));
    // Reject impossible dates such as 2026-02-31.
    final utc = d._utc;
    if (utc.year != d.year || utc.month != d.month || utc.day != d.day) {
      throw FormatException('Invalid calendar date', key);
    }
    return d;
  }

  static LocalDate? tryParse(String? key) {
    if (key == null) return null;
    try {
      return LocalDate.parse(key);
    } on FormatException {
      return null;
    }
  }

  final int year;
  final int month;
  final int day;

  DateTime get _utc => DateTime.utc(year, month, day);

  /// ISO weekday, Monday = 1 ... Sunday = 7.
  int get weekday => _utc.weekday;

  LocalDate addDays(int days) => LocalDate.fromDateTime(_utc.add(Duration(days: days)));

  /// Adds months, clamping the day to the target month's length
  /// (Jan 31 + 1 month = Feb 28/29).
  LocalDate addMonths(int months) {
    final total = (year * 12 + (month - 1)) + months;
    final y = total ~/ 12;
    final m = total % 12 + 1;
    final last = daysInMonth(y, m);
    return LocalDate(y, m, day > last ? last : day);
  }

  int daysUntil(LocalDate other) => other._utc.difference(_utc).inDays;

  LocalDate get startOfWeekMonday => addDays(1 - weekday);

  static int daysInMonth(int year, int month) => DateTime.utc(year, month + 1, 0).day;

  /// Local wall-clock DateTime at [minuteOfDay] (device zone).
  DateTime atMinute(int minuteOfDay) => DateTime(year, month, day, minuteOfDay ~/ 60, minuteOfDay % 60);

  DateTime toDateTime() => DateTime(year, month, day);

  String get key =>
      '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';

  bool isBefore(LocalDate o) => compareTo(o) < 0;
  bool isAfter(LocalDate o) => compareTo(o) > 0;

  @override
  int compareTo(LocalDate o) {
    if (year != o.year) return year.compareTo(o.year);
    if (month != o.month) return month.compareTo(o.month);
    return day.compareTo(o.day);
  }

  @override
  bool operator ==(Object other) =>
      other is LocalDate && other.year == year && other.month == month && other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() => key;
}
