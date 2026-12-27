import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/utils/text_normalizer.dart';
import '../../data/database/app_database.dart';
import '../../data/repositories/change_tracker.dart';
import '../../domain/entities/entities.dart';
import '../../domain/services/note_sealer.dart';

/// What happened to one incoming row.
enum RowResult { added, updated, kept, rejected }

/// Reads and writes one database table as portable JSON rows.
///
/// Columns come from the schema itself, so a column added to the database is
/// part of every backup from then on without touching this file. Incoming
/// rows are untrusted: unknown fields are ignored, each value must fit its
/// column, and ids must look like ids.
class TableSnapshot {
  const TableSnapshot(
    this.name,
    this.table, {
    this.entity,
    this.identity,
    this.unique,
    this.skip = const {},
    this.rename = const {},
    this.search,
  });

  /// Key in the backup's `data.json`.
  final String name;
  final TableInfo<Table, Object?> table;

  /// Sync name, for tables that take part in cloud sync.
  final String? entity;

  /// For tables whose ids only mean something on this device: the columns
  /// that recognise a row that is already here.
  final List<String>? identity;

  /// Columns that may exist only once whatever the id, e.g. one completion
  /// per task and day. A local row with the same values wins.
  final List<String>? unique;

  /// Columns that describe this device or its server state, not user data.
  final Set<String> skip;

  /// Field names that differ from the column (kept from format version 1).
  final Map<String, String> rename;

  /// (type, title column, body column) in the full-text index.
  final (String, String, String)? search;

  static const _always = {'rev', 'deleted_at'};

  /// Allowed numeric ranges. Mostly enum positions: a value outside them
  /// would crash the screen that reads it.
  static const _ranges = <String, (num, num)>{
    'folders.kind': (0, 2),
    'folders.lock': (0, 2),
    'notes.lock': (0, 2),
    'tasks.kind': (0, 1),
    'notes.kind': (0, 1),
    'notes.source': (0, 3),
    'notes.tint': (0, 0xFFFFFFFF),
    'notes.font_size': (8, 60),
    'tasks.priority': (0, 3),
    'tasks.urgency': (0, 2),
    'tasks.due_minute': (0, 1439),
    'attachments.owner_type': (0, 3),
    'attachments.grid_w': (1, 12),
    'attachments.grid_h': (1, 60),
    'cards.fsrs_state': (1, 3),
    'card_reviews.rating': (1, 4),
    'card_reviews.state_before': (0, 3),
    'alarms.minute': (0, 1439),
    'alarms.snooze_minutes': (1, 60),
    'pomodoro_sessions.kind': (0, 2),
    'counters.step': (1, 1000000),
    'captures.status': (0, 8),
  };
  static const _lengths = {'folders.name': 80, 'tags.name': 40, 'decks.name': 120, 'counters.name': 80};
  static const _dates = {'tasks.due_date', 'tasks.planned_for', 'task_completions.occurrence_date'};

  Iterable<GeneratedColumn> get _columns => table.$columns.where(
    (c) => !_always.contains(c.name) && !skip.contains(c.name) && !(identity != null && c.name == 'id'),
  );

  static String _camel(String column) => column.replaceAllMapped(RegExp('_([a-z0-9])'), (m) => m[1]!.toUpperCase());
  String _field(GeneratedColumn c) => rename[c.name] ?? _camel(c.name);
  String _sql(GeneratedColumn c) => '"${c.name}"';
  bool get _tombstones => table.$columns.any((c) => c.name == 'deleted_at');

  Future<List<Map<String, Object?>>> export(AppDatabase db, {String? where}) async {
    final conditions = [if (_tombstones) 'deleted_at IS NULL', ?where];
    final rows = await db
        .customSelect(
          'SELECT ${_columns.map(_sql).join(', ')} FROM ${table.actualTableName}'
          '${conditions.isEmpty ? '' : ' WHERE ${conditions.join(' AND ')}'}',
        )
        .get();
    return [
      for (final r in rows) {for (final c in _columns) _field(c): toJson(c, r.data[c.name])},
    ];
  }

  /// A stored value as JSON.
  Object? toJson(GeneratedColumn c, Object? v) {
    if (v == null) return null;
    if (c.type == DriftSqlType.dateTime) {
      return DateTime.fromMillisecondsSinceEpoch((v as int) * 1000, isUtc: true).toIso8601String();
    }
    if (c.type == DriftSqlType.bool) return v == 1;
    if (_isJson(c)) {
      try {
        return jsonDecode(v as String);
      } catch (_) {
        return null;
      }
    }
    return v;
  }

  static bool _isJson(GeneratedColumn c) => c.name == 'tag_ids' || c.name == 'weekdays' || c.name == 'recurrence';

  static final _id = RegExp(r'^[0-9a-fA-F-]{36}$');
  static bool isId(Object? v) => v is String && _id.hasMatch(v);

  /// The SQL value for [c], or null when [v] doesn't fit it.
  Object? fromJson(GeneratedColumn c, Object? v) {
    if (v == null) return null;
    final key = '${table.actualTableName}.${c.name}';
    switch (c.type) {
      case DriftSqlType.dateTime:
        final d = v is String && v.isNotEmpty ? DateTime.tryParse(v) : null;
        return d == null ? null : d.millisecondsSinceEpoch ~/ 1000;
      case DriftSqlType.bool:
        return v is bool ? (v ? 1 : 0) : null;
      case DriftSqlType.int || DriftSqlType.double:
        if (v is! num || !v.isFinite) return null;
        final range = _ranges[key];
        final n = range == null ? v : v.clamp(range.$1, range.$2);
        return c.type == DriftSqlType.int ? n.toInt() : n.toDouble();
      case DriftSqlType.string:
        if (c.name == 'tag_ids') return jsonEncode(v is List ? v.where(isId).toSet().toList() : const []);
        if (c.name == 'weekdays') {
          return jsonEncode(v is List ? v.whereType<int>().where((d) => d >= 1 && d <= 7).toSet().toList() : const []);
        }
        if (c.name == 'recurrence') return RecurrenceRule.tryDecode(jsonEncode(v))?.encode();
        if (v is! String) return null;
        if (key == 'notes.cipher') return isSealedText(v) ? v : null;
        if (_dates.contains(key)) return LocalDate.tryParse(v)?.key;
        if (c.name == 'id' || c.name.endsWith('_id')) return isId(v) ? v : null;
        final max = _lengths[key];
        return max != null && v.length > max ? v.substring(0, max) : v;
      default:
        return null;
    }
  }

  /// Merges one row: added when new, updated when newer than the local one.
  /// A row deleted here comes back, since restoring is asking for it.
  /// [fixed] sets columns the caller decides (such as where a file went).
  Future<RowResult> import(
    AppDatabase db,
    ChangeTracker tracker,
    Map<Object?, Object?> row, {
    Map<String, Object?> fixed = const {},
  }) async {
    final values = <String, Object?>{};
    for (final c in _columns) {
      final field = _field(c);
      if (fixed.containsKey(c.name)) {
        values[c.name] = fixed[c.name];
      } else if (row.containsKey(field)) {
        final v = fromJson(c, row[field]);
        if (v == null && !c.$nullable) {
          // A required value that is missing or malformed: use the column's
          // default if it has one, otherwise the row can't be trusted.
          if (c.defaultValue == null) return RowResult.rejected;
          continue;
        }
        values[c.name] = v;
      } else if (!c.$nullable && c.defaultValue == null) {
        if (c.name != 'created_at' && c.name != 'updated_at') return RowResult.rejected;
        values[c.name] = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      }
    }
    if (_lengths.keys.any((k) => k == '${table.actualTableName}.name') && '${values['name']}'.trim().isEmpty) {
      return RowResult.rejected;
    }
    // The lock and the encryption go together, whatever the file says.
    if (table.actualTableName == 'notes') {
      final sealed = values['cipher'] != null;
      if (sealed != ((values['lock'] as int? ?? 0) > 0)) values['lock'] = sealed ? 1 : 0;
      if (sealed) values.addAll({'title': '', 'body': '', 'plain_text': ''});
    }
    return identity == null ? _mergeById(db, tracker, values) : _addIfMissing(db, values);
  }

  Future<RowResult> _mergeById(AppDatabase db, ChangeTracker tracker, Map<String, Object?> values) async {
    final id = values['id']! as String;
    final local = await db
        .customSelect(
          'SELECT updated_at${_tombstones ? ', deleted_at' : ''} FROM ${table.actualTableName} WHERE id = ?',
          variables: [Variable(id)],
        )
        .getSingleOrNull();
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    if (local != null) {
      final deleted = _tombstones && local.data['deleted_at'] != null;
      if (deleted) {
        values['updated_at'] = now;
      } else if ((values['updated_at']! as int) <= (local.data['updated_at'] as int)) {
        return RowResult.kept;
      }
      final set = values.keys.where((k) => k != 'id').toList();
      await db.customUpdate(
        'UPDATE ${table.actualTableName} SET ${set.map((k) => '"$k" = ?').join(', ')}'
        '${_tombstones ? ', deleted_at = NULL' : ''} WHERE id = ?',
        variables: [for (final k in set) Variable(values[k]), Variable(id)],
        updates: {table},
      );
    } else {
      if (unique != null && await _exists(db, unique!, values)) return RowResult.kept;
      await _insert(db, values);
    }
    if (search case (final type, final title, final body)) {
      await db.upsertSearch(
        entityId: id,
        entityType: type,
        title: TextNormalizer.normalize('${values[title] ?? ''}'),
        body: TextNormalizer.normalize('${values[body] ?? ''}'),
      );
    }
    if (entity != null) await tracker.track(entity!, id);
    return local == null ? RowResult.added : RowResult.updated;
  }

  Future<RowResult> _addIfMissing(AppDatabase db, Map<String, Object?> values) async {
    if (await _exists(db, identity!, values)) return RowResult.kept;
    await _insert(db, values);
    return RowResult.added;
  }

  Future<bool> _exists(AppDatabase db, List<String> columns, Map<String, Object?> values) async =>
      await db
          .customSelect(
            'SELECT 1 FROM ${table.actualTableName} WHERE ${columns.map((k) => '"$k" IS ?').join(' AND ')} LIMIT 1',
            variables: [for (final k in columns) Variable(values[k])],
          )
          .getSingleOrNull() !=
      null;

  Future<void> _insert(AppDatabase db, Map<String, Object?> values) => db.customInsert(
    'INSERT INTO ${table.actualTableName} (${values.keys.map((k) => '"$k"').join(', ')}) '
    'VALUES (${List.filled(values.length, '?').join(', ')})',
    variables: [for (final v in values.values) Variable(v)],
    updates: {table},
  );

  /// Everything a backup carries, parents before children.
  static List<TableSnapshot> all(AppDatabase db) => [
    TableSnapshot('folders', db.folders, entity: SyncEntity.folders),
    TableSnapshot('tags', db.tags, entity: SyncEntity.tags),
    TableSnapshot('notes', db.notes, entity: SyncEntity.notes, search: ('note', 'title', 'plain_text')),
    TableSnapshot('noteHistory', db.noteRevisions, identity: const ['note_id', 'created_at', 'body']),
    TableSnapshot('tasks', db.tasks, entity: SyncEntity.tasks, search: ('task', 'title', 'notes')),
    TableSnapshot(
      'completions',
      db.taskCompletions,
      entity: SyncEntity.completions,
      rename: const {'occurrence_date': 'date'},
      unique: const ['task_id', 'occurrence_date'],
    ),
    TableSnapshot('decks', db.decks, entity: SyncEntity.decks),
    TableSnapshot('cards', db.cards, entity: SyncEntity.cards, search: ('card', 'front', 'back')),
    TableSnapshot('cardReviews', db.cardReviews, entity: SyncEntity.cardReviews),
    TableSnapshot('counters', db.counters, entity: SyncEntity.counters),
    TableSnapshot('counterEvents', db.counterEvents, identity: const ['counter_id', 'at', 'delta', 'value_after']),
    TableSnapshot('alarms', db.alarms, identity: const ['label', 'minute', 'weekdays']),
    TableSnapshot('focusSessions', db.pomodoroSessions, identity: const ['kind', 'started_at']),
    TableSnapshot('glossary', db.glossaryEntries, identity: const ['arabic', 'english']),
    attachments(db),
    captures(db),
  ];

  static TableSnapshot attachments(AppDatabase db) => TableSnapshot(
    'attachments',
    db.attachments,
    entity: SyncEntity.attachments,
    skip: const {'remote_key'},
    rename: const {'relative_path': 'path'},
  );

  static TableSnapshot captures(AppDatabase db) =>
      TableSnapshot('recordings', db.captures, rename: const {'audio_path': 'path'});
}
