import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../core/utils/text_normalizer.dart';
import '../../domain/entities/entities.dart';
import '../../domain/repositories/repositories.dart';
import '../database/app_database.dart';
import 'change_tracker.dart';
import 'mappers.dart';

class TaskRepositoryImpl implements TaskRepository {
  TaskRepositoryImpl(this._db, this._tracker, {DateTime Function()? clock}) : _now = clock ?? DateTime.now;

  final AppDatabase _db;
  final ChangeTracker _tracker;
  final DateTime Function() _now;
  static const _uuid = Uuid();

  $TasksTable get _t => _db.tasks;

  Expression<bool> _live($TasksTable t) => t.deletedAt.isNull() & t.trashedAt.isNull();

  @override
  Stream<List<TaskItem>> watchTopLevel() {
    final s = _db.select(_t)
      ..where((t) => _live(t) & t.parentId.isNull())
      ..orderBy([
        (t) => OrderingTerm.asc(t.isDone),
        (t) => OrderingTerm(expression: t.dueDate, nulls: NullsOrder.last),
        (t) => OrderingTerm.desc(t.priority),
        (t) => OrderingTerm.asc(t.sortOrder),
        (t) => OrderingTerm.desc(t.createdAt),
      ]);
    return s.watch().map((r) => r.map((e) => e.toEntity()).toList());
  }

  @override
  Stream<List<TaskItem>> watchSubtasks(String parentId) {
    final s = _db.select(_t)
      ..where((t) => _live(t) & t.parentId.equals(parentId))
      ..orderBy([(t) => OrderingTerm.asc(t.sortOrder), (t) => OrderingTerm.asc(t.createdAt)]);
    return s.watch().map((r) => r.map((e) => e.toEntity()).toList());
  }

  @override
  Stream<TaskItem?> watchTask(String id) => (_db.select(
    _t,
  )..where((t) => t.id.equals(id) & t.deletedAt.isNull())).watchSingleOrNull().map((r) => r?.toEntity());

  @override
  Future<TaskItem?> getTask(String id) async =>
      (await (_db.select(_t)..where((t) => t.id.equals(id) & t.deletedAt.isNull())).getSingleOrNull())?.toEntity();

  @override
  Future<List<TaskItem>> allActive() async {
    final rows = await (_db.select(_t)..where((t) => _live(t))).get();
    return rows.map((r) => r.toEntity()).toList();
  }

  @override
  Future<List<TaskItem>> byIds(List<String> ids) async {
    if (ids.isEmpty) return const [];
    final rows = await (_db.select(_t)..where((t) => t.id.isIn(ids) & t.deletedAt.isNull())).get();
    return rows.map((r) => r.toEntity()).toList();
  }

  @override
  Stream<List<TaskItem>> watchByIds(List<String> ids) {
    if (ids.isEmpty) return Stream.value(const []);
    return (_db.select(
      _t,
    )..where((t) => t.id.isIn(ids) & _live(t))).watch().map((r) => r.map((e) => e.toEntity()).toList());
  }

  @override
  Future<List<TaskItem>> byCapture(String captureId) async => (await (_db.select(
    _t,
  )..where((t) => t.sourceCaptureId.equals(captureId) & t.deletedAt.isNull())).get()).map((e) => e.toEntity()).toList();

  @override
  Future<void> reorder(List<String> orderedIds) async {
    final now = _now().toUtc();
    await _db.transaction(() async {
      for (var i = 0; i < orderedIds.length; i++) {
        await (_db.update(
          _t,
        )..where((t) => t.id.equals(orderedIds[i]))).write(TasksCompanion(sortOrder: Value(i), updatedAt: Value(now)));
      }
    });
    for (final id in orderedIds) {
      await _tracker.track(SyncEntity.tasks, id);
    }
  }

  @override
  Future<TaskItem> create({
    required String title,
    String notes = '',
    TaskPriority priority = TaskPriority.none,
    LocalDate? dueDate,
    int? dueMinute,
    int? reminderMinutesBefore,
    String? folderId,
    List<String> tagIds = const [],
    String? parentId,
    RecurrenceRule? recurrence,
    LocalDate? plannedFor,
    String? sourceCaptureId,
  }) async {
    final now = _now().toUtc();
    final id = _uuid.v4();
    final order = parentId == null ? 0 : await _nextSubtaskOrder(parentId);
    await _db
        .into(_t)
        .insert(
          TasksCompanion.insert(
            id: id,
            title: title.trim(),
            createdAt: now,
            updatedAt: now,
            notes: Value(notes),
            priority: Value(priority.index),
            dueDate: Value(dueDate?.key),
            dueMinute: Value(dueDate == null ? null : dueMinute),
            reminderMinutesBefore: Value(reminderMinutesBefore),
            folderId: Value(folderId),
            tagIds: Value(encodeIds(tagIds)),
            parentId: Value(parentId),
            sortOrder: Value(order),
            recurrence: Value(recurrence?.encode()),
            plannedFor: Value(plannedFor?.key),
            sourceCaptureId: Value(sourceCaptureId),
          ),
        );
    await _index(id, title, notes);
    await _tracker.track(SyncEntity.tasks, id);
    return (await getTask(id))!;
  }

  Future<int> _nextSubtaskOrder(String parentId) async {
    final max = _t.sortOrder.max();
    final r =
        await (_db.selectOnly(_t)
              ..addColumns([max])
              ..where(_t.parentId.equals(parentId)))
            .getSingle();
    return (r.read(max) ?? -1) + 1;
  }

  @override
  Future<void> save(TaskItem task) async {
    await (_db.update(_t)..where((t) => t.id.equals(task.id))).write(
      TasksCompanion(
        title: Value(task.title.trim()),
        notes: Value(task.notes),
        priority: Value(task.priority.index),
        dueDate: Value(task.dueDate?.key),
        dueMinute: Value(task.dueDate == null ? null : task.dueMinute),
        reminderMinutesBefore: Value(task.reminderMinutesBefore),
        isDone: Value(task.isDone),
        completedAt: Value(task.completedAt),
        folderId: Value(task.folderId),
        tagIds: Value(encodeIds(task.tagIds)),
        parentId: Value(task.parentId),
        sortOrder: Value(task.sortOrder),
        recurrence: Value(task.recurrence?.encode()),
        plannedFor: Value(task.plannedFor?.key),
        trashedAt: Value(task.trashedAt),
        urgency: Value(task.urgency.index),
        updatedAt: Value(_now().toUtc()),
      ),
    );
    await _index(task.id, task.title, task.notes);
    await _tracker.track(SyncEntity.tasks, task.id);
  }

  @override
  Future<void> setDone(String id, bool done) async {
    final now = _now().toUtc();
    await (_db.update(_t)..where((t) => t.id.equals(id))).write(
      TasksCompanion(isDone: Value(done), completedAt: Value(done ? now : null), updatedAt: Value(now)),
    );
    await _tracker.track(SyncEntity.tasks, id);
  }

  @override
  Future<void> trash(String id) async {
    final now = _now().toUtc();
    final ids = [id, ...await _subtaskIds(id)];
    await (_db.update(
      _t,
    )..where((t) => t.id.isIn(ids))).write(TasksCompanion(trashedAt: Value(now), updatedAt: Value(now)));
    for (final i in ids) {
      await _tracker.track(SyncEntity.tasks, i);
    }
  }

  @override
  Future<void> restore(String id) async {
    final now = _now().toUtc();
    final ids = [id, ...await _subtaskIds(id)];
    await (_db.update(
      _t,
    )..where((t) => t.id.isIn(ids))).write(TasksCompanion(trashedAt: const Value(null), updatedAt: Value(now)));
    for (final i in ids) {
      await _tracker.track(SyncEntity.tasks, i);
    }
  }

  Future<List<String>> _subtaskIds(String parentId) =>
      (_db.selectOnly(_t)
            ..addColumns([_t.id])
            ..where(_t.parentId.equals(parentId)))
          .map((r) => r.read(_t.id)!)
          .get();

  @override
  Future<void> deleteForever(String id) async {
    final ids = [id, ...await _subtaskIds(id)];
    final now = _now().toUtc();
    for (final i in ids) {
      await _db.removeSearch(i);
    }
    final completionIds =
        await (_db.selectOnly(_db.taskCompletions)
              ..addColumns([_db.taskCompletions.id])
              ..where(_db.taskCompletions.taskId.isIn(ids)))
            .map((r) => r.read(_db.taskCompletions.id)!)
            .get();
    if (_tracker.keepTombstones) {
      await (_db.update(_t)..where((t) => t.id.isIn(ids))).write(
        TasksCompanion(deletedAt: Value(now), updatedAt: Value(now), title: const Value(''), notes: const Value('')),
      );
      await (_db.update(_db.taskCompletions)..where((c) => c.id.isIn(completionIds))).write(
        TaskCompletionsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
      );
      for (final i in ids) {
        await _tracker.track(SyncEntity.tasks, i);
      }
      for (final c in completionIds) {
        await _tracker.track(SyncEntity.completions, c);
      }
    } else {
      await (_db.delete(_db.taskCompletions)..where((c) => c.taskId.isIn(ids))).go();
      await (_db.delete(_t)..where((t) => t.id.isIn(ids))).go();
    }
  }

  @override
  Stream<List<OccurrenceCompletion>> watchCompletions({String? taskId, LocalDate? from, LocalDate? to}) {
    final c = _db.taskCompletions;
    final s = _db.select(c)..where((x) => x.deletedAt.isNull());
    if (taskId != null) s.where((x) => x.taskId.equals(taskId));
    if (from != null) s.where((x) => x.occurrenceDate.isBiggerOrEqualValue(from.key));
    if (to != null) s.where((x) => x.occurrenceDate.isSmallerOrEqualValue(to.key));
    s.orderBy([(x) => OrderingTerm.desc(x.occurrenceDate)]);
    return s.watch().map(
      (rows) => [
        for (final r in rows)
          if (LocalDate.tryParse(r.occurrenceDate) case final d?)
            OccurrenceCompletion(id: r.id, taskId: r.taskId, date: d, completedAt: r.completedAt),
      ],
    );
  }

  @override
  Future<void> setOccurrenceDone(String taskId, LocalDate date, bool done) async {
    final c = _db.taskCompletions;
    final now = _now().toUtc();
    final existing = await (_db.select(
      c,
    )..where((x) => x.taskId.equals(taskId) & x.occurrenceDate.equals(date.key))).getSingleOrNull();
    String id;
    if (done) {
      if (existing != null) {
        id = existing.id;
        await (_db.update(c)..where((x) => x.id.equals(id))).write(
          TaskCompletionsCompanion(deletedAt: const Value(null), completedAt: Value(now), updatedAt: Value(now)),
        );
      } else {
        id = completionId(taskId, date);
        await _db
            .into(c)
            .insert(
              TaskCompletionsCompanion.insert(
                id: id,
                taskId: taskId,
                occurrenceDate: date.key,
                completedAt: now,
                createdAt: now,
                updatedAt: now,
              ),
            );
      }
    } else {
      if (existing == null) return;
      id = existing.id;
      if (_tracker.keepTombstones) {
        await (_db.update(
          c,
        )..where((x) => x.id.equals(id))).write(TaskCompletionsCompanion(deletedAt: Value(now), updatedAt: Value(now)));
      } else {
        await (_db.delete(c)..where((x) => x.id.equals(id))).go();
      }
    }
    await _tracker.track(SyncEntity.completions, id);
  }

  /// Deterministic id: the same occurrence completed offline on two devices
  /// yields the same row id, so sync merges instead of conflicting.
  static String completionId(String taskId, LocalDate date) =>
      _uuid.v5(Namespace.url.value, 'noteit:completion:$taskId:${date.key}');

  Future<void> _index(String id, String title, String notes) => _db.upsertSearch(
    entityId: id,
    entityType: 'task',
    title: TextNormalizer.normalize(title),
    body: TextNormalizer.normalize(notes),
  );
}
