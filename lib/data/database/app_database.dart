import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'tables.dart';

part 'app_database.g.dart';

const kSchemaVersion = 1;

@DriftDatabase(
  tables: [
    Folders,
    Tags,
    Notes,
    NoteRevisions,
    Tasks,
    TaskCompletions,
    Attachments,
    Captures,
    SyncOutbox,
    ScheduledNotifications,
    ModelInstalls,
    KeyValues,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  /// Production database stored in the app's private documents directory.
  factory AppDatabase.open() =>
      AppDatabase(driftDatabase(name: 'note_it', native: const DriftNativeOptions(shareAcrossIsolates: true)));

  @override
  int get schemaVersion => kSchemaVersion;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await _createSearchIndex();
    },
    onUpgrade: (m, from, to) async {
      // Step-by-step migrations go here, e.g.
      // if (from < 2) { await m.addColumn(notes, notes.someNewColumn); }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
      // WAL gives concurrent readers while the AI worker isolate writes.
      await customStatement('PRAGMA journal_mode = WAL');
      await customStatement('PRAGMA synchronous = NORMAL');
    },
  );

  /// Full-text index over normalized text. Normalization (Arabic diacritics,
  /// alef/yaa/taa-marbuta forms, case) happens in Dart before insert so
  /// "كتب" finds "كَتَبَ" and "Café" finds "cafe".
  Future<void> _createSearchIndex() => customStatement('''
    CREATE VIRTUAL TABLE IF NOT EXISTS search_index USING fts5(
      entity_id UNINDEXED,
      entity_type UNINDEXED,
      title,
      body,
      tokenize = 'unicode61 remove_diacritics 2'
    )
  ''');

  Future<void> upsertSearch({
    required String entityId,
    required String entityType,
    required String title,
    required String body,
  }) async {
    await transaction(() async {
      await customStatement('DELETE FROM search_index WHERE entity_id = ?', [entityId]);
      await customStatement(
        'INSERT INTO search_index(entity_id, entity_type, title, body) '
        'VALUES (?, ?, ?, ?)',
        [entityId, entityType, title, body],
      );
    });
  }

  Future<void> removeSearch(String entityId) =>
      customStatement('DELETE FROM search_index WHERE entity_id = ?', [entityId]);

  /// Returns (entityType, entityId) pairs ranked by bm25.
  Future<List<(String, String)>> searchIds(String ftsQuery, {int limit = 80}) async {
    final rows = await customSelect(
      'SELECT entity_type, entity_id FROM search_index '
      'WHERE search_index MATCH ? ORDER BY bm25(search_index, 4.0, 1.0) LIMIT ?',
      variables: [Variable.withString(ftsQuery), Variable.withInt(limit)],
    ).get();
    return [for (final r in rows) (r.read<String>('entity_type'), r.read<String>('entity_id'))];
  }

  Future<String?> getKv(String key) async =>
      (await (select(keyValues)..where((t) => t.key.equals(key))).getSingleOrNull())?.value;

  Future<void> setKv(String key, String value) =>
      into(keyValues).insertOnConflictUpdate(KeyValuesCompanion.insert(key: key, value: value));

  Future<void> deleteKv(String key) => (delete(keyValues)..where((t) => t.key.equals(key))).go();
}
