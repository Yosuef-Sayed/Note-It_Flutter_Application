import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'local_date.dart';

enum RecurrenceFrequency { daily, weekly, monthly, yearly }

/// A small, well-defined subset of RFC 5545 RRULE that covers what users
/// actually configure: every N days/weeks/months/years, specific weekdays,
/// an optional end date or occurrence count.
///
/// Occurrences are calendar dates; the time of day lives on the task as a
/// floating wall-clock minute so DST changes never move a 09:00 reminder.
@immutable
class RecurrenceRule {
  const RecurrenceRule({
    required this.frequency,
    required this.start,
    this.interval = 1,
    this.weekdays = const {},
    this.until,
    this.count,
  }) : assert(interval >= 1);

  final RecurrenceFrequency frequency;
  final LocalDate start;
  final int interval;

  /// ISO weekdays (1 = Monday). Only meaningful for weekly rules; empty means
  /// "same weekday as [start]".
  final Set<int> weekdays;
  final LocalDate? until;
  final int? count;

  static const int _maxIterations = 20000;

  Set<int> get _effectiveWeekdays => weekdays.isEmpty ? {start.weekday} : weekdays;

  /// Whether [date] is an occurrence, ignoring [count] (use [occurrences]
  /// when count matters).
  bool _matchesPattern(LocalDate date) {
    if (date.isBefore(start)) return false;
    if (until != null && date.isAfter(until!)) return false;
    switch (frequency) {
      case RecurrenceFrequency.daily:
        return start.daysUntil(date) % interval == 0;
      case RecurrenceFrequency.weekly:
        if (!_effectiveWeekdays.contains(date.weekday)) return false;
        final weeks = start.startOfWeekMonday.daysUntil(date.startOfWeekMonday) ~/ 7;
        return weeks % interval == 0;
      case RecurrenceFrequency.monthly:
        final months = (date.year - start.year) * 12 + (date.month - start.month);
        if (months < 0 || months % interval != 0) return false;
        return start.addMonths(months) == date;
      case RecurrenceFrequency.yearly:
        final years = date.year - start.year;
        if (years < 0 || years % interval != 0) return false;
        return start.addMonths(years * 12) == date;
    }
  }

  bool occursOn(LocalDate date) {
    if (!_matchesPattern(date)) return false;
    if (count == null) return true;
    // With a count we must make sure this is within the first N occurrences.
    var n = 0;
    for (final d in _iterate(start)) {
      if (d.isAfter(date)) return false;
      n++;
      if (n > count!) return false;
      if (d == date) return true;
    }
    return false;
  }

  /// Occurrences within [from]..[to] inclusive, in order.
  List<LocalDate> occurrences(LocalDate from, LocalDate to) {
    final out = <LocalDate>[];
    var n = 0;
    for (final d in _iterate(start)) {
      if (d.isAfter(to)) break;
      n++;
      if (count != null && n > count!) break;
      if (!d.isBefore(from)) out.add(d);
    }
    return out;
  }

  /// First occurrence on or after [date], or null if the series ended.
  LocalDate? nextOnOrAfter(LocalDate date) {
    var n = 0;
    for (final d in _iterate(start)) {
      n++;
      if (count != null && n > count!) return null;
      if (!d.isBefore(date)) return d;
    }
    return null;
  }

  /// Lazily walks candidate dates and yields those matching the pattern.
  Iterable<LocalDate> _iterate(LocalDate from) sync* {
    var i = 0;
    switch (frequency) {
      case RecurrenceFrequency.daily:
        var d = from;
        while (i++ < _maxIterations) {
          if (until != null && d.isAfter(until!)) return;
          yield d;
          d = d.addDays(interval);
        }
      case RecurrenceFrequency.weekly:
        var d = from;
        while (i++ < _maxIterations * 7) {
          if (until != null && d.isAfter(until!)) return;
          if (_matchesPattern(d)) yield d;
          d = d.addDays(1);
        }
      case RecurrenceFrequency.monthly:
      case RecurrenceFrequency.yearly:
        final step = frequency == RecurrenceFrequency.monthly ? interval : interval * 12;
        var k = 0;
        while (i++ < _maxIterations) {
          final d = start.addMonths(k * step);
          if (until != null && d.isAfter(until!)) return;
          if (!d.isBefore(from)) yield d;
          k++;
        }
    }
  }

  RecurrenceRule copyWith({
    RecurrenceFrequency? frequency,
    LocalDate? start,
    int? interval,
    Set<int>? weekdays,
    LocalDate? until,
    bool clearUntil = false,
    int? count,
    bool clearCount = false,
  }) => RecurrenceRule(
    frequency: frequency ?? this.frequency,
    start: start ?? this.start,
    interval: interval ?? this.interval,
    weekdays: weekdays ?? this.weekdays,
    until: clearUntil ? null : (until ?? this.until),
    count: clearCount ? null : (count ?? this.count),
  );

  Map<String, Object?> toJson() => {
    'v': 1,
    'freq': frequency.name,
    'start': start.key,
    'interval': interval,
    if (weekdays.isNotEmpty) 'weekdays': (weekdays.toList()..sort()),
    if (until != null) 'until': until!.key,
    if (count != null) 'count': count,
  };

  String encode() => jsonEncode(toJson());

  /// Defensive decode: returns null for anything malformed (synced or
  /// imported data is untrusted).
  static RecurrenceRule? tryDecode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final j = jsonDecode(raw);
      if (j is! Map) return null;
      final freq = RecurrenceFrequency.values.where((f) => f.name == j['freq']).firstOrNull;
      final start = LocalDate.tryParse(j['start'] as String?);
      if (freq == null || start == null) return null;
      final interval = (j['interval'] as num?)?.toInt() ?? 1;
      if (interval < 1 || interval > 999) return null;
      final wd = (j['weekdays'] as List?)
          ?.whereType<num>()
          .map((e) => e.toInt())
          .where((e) => e >= 1 && e <= 7)
          .toSet();
      final count = (j['count'] as num?)?.toInt();
      return RecurrenceRule(
        frequency: freq,
        start: start,
        interval: interval,
        weekdays: wd ?? const {},
        until: LocalDate.tryParse(j['until'] as String?),
        count: (count != null && count > 0) ? count : null,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  bool operator ==(Object other) => other is RecurrenceRule && other.encode() == encode();

  @override
  int get hashCode => encode().hashCode;
}
