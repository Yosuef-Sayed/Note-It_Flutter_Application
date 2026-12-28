import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'tables.dart';

part 'app_database.g.dart';

const kSchemaVersion = 4;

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
    Decks,
    Cards,
    CardReviews,
    Alarms,
    PomodoroSessions,
    Counters,
    CounterEvents,
    GlossaryEntries,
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
      // Step-by-step migrations. Never edit a shipped step.
      if (from < 2) {
        await m.addColumn(notes, notes.kind);
        await m.addColumn(notes, notes.codeLanguage);
        await m.addColumn(notes, notes.fontSize);
        await m.addColumn(notes, notes.sortOrder);
        await m.addColumn(notes, notes.sourceCaptureId);
        await m.addColumn(tasks, tasks.urgency);
        await m.addColumn(tags, tags.sortOrder);
        await m.addColumn(attachments, attachments.gridX);
        await m.addColumn(attachments, attachments.gridY);
        await m.addColumn(attachments, attachments.gridW);
        await m.addColumn(attachments, attachments.gridH);
        await m.addColumn(attachments, attachments.sortOrder);
        await m.addColumn(captures, captures.originalTranscript);
        await m.createTable(decks);
        await m.createTable(cards);
        await m.createTable(cardReviews);
        await m.createTable(alarms);
        await m.createTable(pomodoroSessions);
        await m.createTable(counters);
        await m.createTable(counterEvents);
        await m.createTable(glossaryEntries);
        await m.createIndex(idxCardsDeck);
        await m.createIndex(idxCardsDue);
        await m.createIndex(idxReviewsCard);
        await m.createIndex(idxPomodoroStarted);
        await m.createIndex(idxCounterEvents);
        // Link existing voice-created notes to their captures where possible.
        await customStatement("UPDATE captures SET original_transcript = transcript WHERE original_transcript IS NULL");
      }
      if (from < 3) {
        await m.addColumn(notes, notes.cardStyle);
        await m.addColumn(notes, notes.cardColor);
        await m.addColumn(notes, notes.lock);
        await m.addColumn(notes, notes.cipher);
        await m.addColumn(folders, folders.lock);
        await m.addColumn(tasks, tasks.kind);
        await m.addColumn(tasks, tasks.remindAt);
        await m.addColumn(tasks, tasks.isDeadline);
        await m.addColumn(tasks, tasks.whenPhrase);
        await m.addColumn(attachments, attachments.isEncrypted);
        await m.addColumn(captures, captures.quality);
      }
      if (from < 4) {
        await m.addColumn(notes, notes.remindAt);
        await m.createIndex(idxNotesRemind);
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
      // WAL gives concurrent readers while the AI worker isolate writes.
      await customStatement('PRAGMA journal_mode = WAL');
      await customStatement('PRAGMA synchronous = NORMAL');
      // Overwrites what is deleted, so text that was locked or removed can't
      // be read out of unused parts of the file.
      await customStatement('PRAGMA secure_delete = ON');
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

  /// Clears out leftovers of earlier edits, from the file and the search
  /// index, and keeps the index clean from now on. Rewrites the whole file;
  /// needed once, when private notes are set up.
  Future<void> scrub() async {
    await customStatement("INSERT INTO search_index(search_index, rank) VALUES('secure-delete', 1)");
    await customStatement("INSERT INTO search_index(search_index) VALUES('optimize')");
    await customStatement('VACUUM');
    await customStatement('PRAGMA wal_checkpoint(TRUNCATE)');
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

  /// Every stored key/value in one query (startup reads this once).
  Future<Map<String, String>> allKv() async => {for (final r in await select(keyValues).get()) r.key: r.value};

  Future<String?> getKv(String key) async =>
      (await (select(keyValues)..where((t) => t.key.equals(key))).getSingleOrNull())?.value;

  Future<void> setKv(String key, String value) =>
      into(keyValues).insertOnConflictUpdate(KeyValuesCompanion.insert(key: key, value: value));

  Future<void> deleteKv(String key) => (delete(keyValues)..where((t) => t.key.equals(key))).go();
}
