import 'package:drift/drift.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:note_it/data/database/app_database.dart';

import '../generated_migrations/schema.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late SchemaVerifier verifier;

  setUpAll(() => verifier = SchemaVerifier(GeneratedHelper()));

  test('v1 → v4 upgrade produces exactly the v4 schema', () async {
    final connection = await verifier.startAt(1);
    final db = AppDatabase(connection);
    await verifier.migrateAndValidate(db, 4);
    await db.close();
  });

  test('v2 → v4 upgrade produces exactly the v4 schema and keeps the data', () async {
    final schema = await verifier.schemaAt(2);
    schema.rawDatabase.execute(
      "INSERT INTO tasks (id, created_at, updated_at, rev, title, notes, priority, is_done, tag_ids, sort_order, urgency, reminder_minutes_before) "
      "VALUES ('22222222-2222-4222-8222-222222222222', 1700000000, 1700000000, 4, 'Kept', 'n', 2, 0, '[]', 3, 1, 30)",
    );
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 4);
    final t = await db.select(db.tasks).getSingle();
    expect((t.title, t.rev, t.sortOrder, t.reminderMinutesBefore), ('Kept', 4, 3, 30));
    expect((t.kind, t.remindAt, t.isDeadline), (0, null, false));
    await db.close();
  });

  test('v3 → v4 upgrade keeps notes, which have no reminder yet', () async {
    final schema = await verifier.schemaAt(3);
    schema.rawDatabase.execute(
      "INSERT INTO notes (id, created_at, updated_at, rev, title, body, plain_text, tag_ids, tint, is_pinned, is_favorite, is_archived, source, kind, sort_order, lock, cipher) "
      "VALUES ('11111111-1111-4111-8111-111111111111', 1700000000, 1700000000, 7, '', '', '', '[]', 0, 0, 0, 0, 0, 0, 0, 1, 'sealed')",
    );
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 4);
    final n = await db.select(db.notes).getSingle();
    expect((n.rev, n.lock, n.cipher, n.remindAt), (7, 1, 'sealed', null));
    await db.close();
  });

  test('v1 user data survives the upgrade', () async {
    final schema = await verifier.schemaAt(1);
    // Seed with raw SQL in the v1 layout (as an installed v1 app would have).
    final raw = schema.rawDatabase;
    raw.execute(
      "INSERT INTO notes (id, created_at, updated_at, rev, title, body, plain_text, tag_ids, tint, is_pinned, is_favorite, is_archived, source) "
      "VALUES ('11111111-1111-4111-8111-111111111111', 1700000000, 1700000000, 0, 'Keep me', '', 'body text', '[]', 0, 1, 0, 0, 0)",
    );
    raw.execute(
      "INSERT INTO tasks (id, created_at, updated_at, rev, title, notes, priority, is_done, tag_ids, sort_order) "
      "VALUES ('22222222-2222-4222-8222-222222222222', 1700000000, 1700000000, 0, 'Old task', '', 3, 0, '[]', 0)",
    );
    raw.execute(
      "INSERT INTO captures (id, audio_path, status, duration_ms, transcript, attempts, created_at, updated_at) "
      "VALUES ('c1', 'c1.wav', 5, 1000, 'hello world', 0, 1700000000, 1700000000)",
    );
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 4);
    final note = await db.select(db.notes).getSingle();
    expect(note.title, 'Keep me');
    expect(note.isPinned, isTrue);
    expect(note.kind, 0, reason: 'new column defaults to rich text');
    final task = await db.select(db.tasks).getSingle();
    expect(task.priority, 3);
    expect(task.urgency, 0);
    final cap = await db.select(db.captures).getSingle();
    expect(cap.originalTranscript, 'hello world', reason: 'backfilled');
    expect(await db.select(db.decks).get(), isEmpty);
    await db.close();
  });
}
