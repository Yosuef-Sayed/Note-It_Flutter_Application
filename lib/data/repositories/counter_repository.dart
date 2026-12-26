import 'dart:math' as math;

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../database/app_database.dart';
import 'change_tracker.dart';
import 'row_order.dart';

@immutable
class Counter {
  const Counter({
    required this.id,
    required this.name,
    required this.color,
    required this.createdAt,
    this.description = '',
    this.icon = 'touch_app',
    this.target,
    this.count = 0,
    this.step = 1,
    this.sortOrder = 0,
    this.completedAt,
  });

  final String id;
  final String name;
  final String description;
  final String icon;
  final int color;
  final int? target;
  final int count;
  final int step;
  final int sortOrder;
  final DateTime? completedAt;
  final DateTime createdAt;

  bool get hasTarget => target != null && target! > 0;
  bool get isComplete => hasTarget && count >= target!;
  double get progress => hasTarget ? (count / target!).clamp(0.0, 1.0) : 0;

  Counter copyWith({
    String? name,
    String? description,
    String? icon,
    int? color,
    int? target,
    bool clearTarget = false,
    int? step,
  }) => Counter(
    id: id,
    name: name ?? this.name,
    description: description ?? this.description,
    icon: icon ?? this.icon,
    color: color ?? this.color,
    target: clearTarget ? null : (target ?? this.target),
    count: count,
    step: step ?? this.step,
    sortOrder: sortOrder,
    completedAt: completedAt,
    createdAt: createdAt,
  );

  static Counter of(CounterRow r) => Counter(
    id: r.id,
    name: r.name,
    description: r.description,
    icon: r.icon,
    color: r.color,
    target: r.target,
    count: r.count,
    step: r.step,
    sortOrder: r.sortOrder,
    completedAt: r.completedAt,
    createdAt: r.createdAt,
  );
}

/// Counters (أذكار, reps, habits…). Every change is written immediately in a
/// transaction together with an event row, so counts survive crashes and
/// "undo" is exact.
class CounterRepository {
  CounterRepository(this._db, this._tracker);
  final AppDatabase _db;
  final ChangeTracker _tracker;
  static const entity = 'counters';
  static const _uuid = Uuid();

  Stream<List<Counter>> watchAll() =>
      (_db.select(_db.counters)
            ..where((c) => c.deletedAt.isNull())
            ..orderBy([(c) => OrderingTerm.asc(c.sortOrder), (c) => OrderingTerm.asc(c.createdAt)]))
          .watch()
          .map((rows) => rows.map(Counter.of).toList());

  Stream<Counter?> watch(String id) => (_db.select(_db.counters)..where((c) => c.id.equals(id) & c.deletedAt.isNull()))
      .watchSingleOrNull()
      .map((r) => r == null ? null : Counter.of(r));

  Future<Counter?> get(String id) async {
    final r = await (_db.select(_db.counters)..where((c) => c.id.equals(id))).getSingleOrNull();
    return r == null ? null : Counter.of(r);
  }

  Future<Counter> create({
    required String name,
    required int color,
    String description = '',
    String icon = 'touch_app',
    int? target,
    int step = 1,
  }) async {
    final now = DateTime.now().toUtc();
    final id = _uuid.v4();
    final maxOrder = _db.counters.sortOrder.max();
    final last = await (_db.selectOnly(_db.counters)..addColumns([maxOrder])).map((r) => r.read(maxOrder)).getSingle();
    await _db
        .into(_db.counters)
        .insert(
          CountersCompanion.insert(
            id: id,
            name: name.trim(),
            color: color,
            createdAt: now,
            updatedAt: now,
            description: Value(description.trim()),
            icon: Value(icon),
            target: Value(target != null && target > 0 ? target : null),
            step: Value(math.max(1, step)),
            sortOrder: Value((last ?? -1) + 1),
          ),
        );
    await _tracker.track(entity, id);
    return (await get(id))!;
  }

  Future<void> save(Counter c) async {
    await (_db.update(_db.counters)..where((x) => x.id.equals(c.id))).write(
      CountersCompanion(
        name: Value(c.name.trim()),
        description: Value(c.description.trim()),
        icon: Value(c.icon),
        color: Value(c.color),
        target: Value(c.hasTarget ? c.target : null),
        step: Value(math.max(1, c.step)),
        completedAt: Value(c.hasTarget && c.count >= c.target! ? (c.completedAt ?? DateTime.now().toUtc()) : null),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
    await _tracker.track(entity, c.id);
  }

  /// Adds [delta] (never below zero). Returns the updated counter and whether
  /// this change just reached the target.
  Future<({Counter counter, bool reachedTarget})> add(String id, int delta) async {
    late Counter updated;
    var reached = false;
    await _db.transaction(() async {
      final row = await (_db.select(_db.counters)..where((c) => c.id.equals(id))).getSingle();
      final before = row.count;
      final after = math.max(0, before + delta);
      final now = DateTime.now().toUtc();
      final target = row.target;
      reached = target != null && target > 0 && before < target && after >= target;
      await (_db.update(_db.counters)..where((c) => c.id.equals(id))).write(
        CountersCompanion(
          count: Value(after),
          completedAt: Value(target != null && target > 0 && after >= target ? (row.completedAt ?? now) : null),
          updatedAt: Value(now),
        ),
      );
      if (after != before) {
        await _db
            .into(_db.counterEvents)
            .insert(CounterEventsCompanion.insert(counterId: id, delta: after - before, valueAfter: after, at: now));
      }
      updated = Counter.of(await (_db.select(_db.counters)..where((c) => c.id.equals(id))).getSingle());
    });
    await _tracker.track(entity, id);
    return (counter: updated, reachedTarget: reached);
  }

  /// Reverts the most recent change (increment, decrement or reset).
  Future<bool> undo(String id) async {
    var done = false;
    await _db.transaction(() async {
      final last =
          await (_db.select(_db.counterEvents)
                ..where((e) => e.counterId.equals(id))
                ..orderBy([(e) => OrderingTerm.desc(e.id)])
                ..limit(1))
              .getSingleOrNull();
      if (last == null) return;
      final before = math.max(0, last.valueAfter - last.delta);
      final row = await (_db.select(_db.counters)..where((c) => c.id.equals(id))).getSingle();
      final target = row.target;
      await (_db.update(_db.counters)..where((c) => c.id.equals(id))).write(
        CountersCompanion(
          count: Value(before),
          completedAt: Value(target != null && target > 0 && before >= target ? row.completedAt : null),
          updatedAt: Value(DateTime.now().toUtc()),
        ),
      );
      await (_db.delete(_db.counterEvents)..where((e) => e.id.equals(last.id))).go();
      done = true;
    });
    if (done) await _tracker.track(entity, id);
    return done;
  }

  Future<void> reset(String id) async {
    final c = await get(id);
    if (c == null || c.count == 0) return;
    await add(id, -c.count);
  }

  Future<void> moveBetween(String id, {String? above, String? below}) async {
    final touched = await moveRowBetween(
      _db,
      table: _db.counters.actualTableName,
      id: id,
      above: above,
      below: below,
      listOrder: 'sort_order ASC, created_at ASC',
      listFilter: 'deleted_at IS NULL',
      updates: {_db.counters},
    );
    for (final x in touched) {
      await _tracker.track(entity, x);
    }
  }

  Future<void> delete(String id) async {
    await (_db.delete(_db.counterEvents)..where((e) => e.counterId.equals(id))).go();
    if (_tracker.keepTombstones) {
      final now = DateTime.now().toUtc();
      await (_db.update(
        _db.counters,
      )..where((c) => c.id.equals(id))).write(CountersCompanion(deletedAt: Value(now), updatedAt: Value(now)));
      await _tracker.track(entity, id);
    } else {
      await (_db.delete(_db.counters)..where((c) => c.id.equals(id))).go();
    }
  }

  /// Net count added per local day for the last [days] days (oldest first).
  Future<List<int>> daily(String id, {int days = 7}) async {
    final now = DateTime.now();
    final from = DateTime(now.year, now.month, now.day - (days - 1));
    final rows = await (_db.select(
      _db.counterEvents,
    )..where((e) => e.counterId.equals(id) & e.at.isBiggerOrEqualValue(from.toUtc()))).get();
    final out = List.filled(days, 0);
    for (final r in rows) {
      if (r.delta <= 0) continue; // resets/decrements aren't "activity"
      final l = r.at.toLocal();
      final i = DateTime(l.year, l.month, l.day).difference(from).inDays;
      if (i >= 0 && i < days) out[i] += r.delta;
    }
    return out;
  }
}
