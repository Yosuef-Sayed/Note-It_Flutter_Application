import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:note_it/core/services/file_storage.dart';
import 'package:note_it/data/database/app_database.dart';
import 'package:note_it/data/repositories/change_tracker.dart';
import 'package:note_it/data/repositories/note_repository_impl.dart';
import 'package:note_it/data/repositories/other_repositories_impl.dart';
import 'package:note_it/data/repositories/task_repository_impl.dart';
import 'package:note_it/domain/entities/entities.dart';
import 'package:note_it/features/data_portability/backup_service.dart';
import 'package:note_it/features/data_portability/table_snapshot.dart';
import 'package:note_it/features/privacy/vault_service.dart';

import '../support/fake_vault.dart';

void main() {
  late Directory tmp;
  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    tmp = await Directory.systemTemp.createTemp('noteit_backup');
  });
  tearDown(() => tmp.delete(recursive: true));

  Future<(AppDatabase, BackupService, FileStorage)> fresh(String name) async {
    final db = AppDatabase(NativeDatabase.memory());
    final tracker = ChangeTracker(db);
    await tracker.load();
    final files = FileStorage(root: Directory('${tmp.path}/$name')..createSync());
    final vault = VaultService(db, files, keys: FakeKeys(), stretch: quick);
    return (db, BackupService(db, files, tracker, vault: vault), files);
  }

  test('full backup round-trips notes, tasks, routines and files to a new device', () async {
    final (db, svc, files) = await fresh('a');
    final tracker = ChangeTracker(db);
    final notes = NoteRepositoryImpl(db, tracker);
    final tasks = TaskRepositoryImpl(db, tracker);
    final att = AttachmentRepositoryImpl(db, tracker, files);
    final n = await notes.create(title: 'فكرة', plainText: 'mixed عربي and English');
    final rule = RecurrenceRule(
      frequency: RecurrenceFrequency.weekly,
      start: LocalDate.parse('2026-12-14'),
      weekdays: {1, 3},
    );
    final t = await tasks.create(title: 'Gym', recurrence: rule, dueMinute: 420);
    await tasks.setOccurrenceDone(t.id, LocalDate.parse('2026-12-16'), true);
    final src = File('${tmp.path}/photo.jpg')..writeAsBytesSync(List.filled(4096, 7));
    await att.importFile(src.path, fileName: 'صورة.jpg', owner: AttachmentOwner.note, ownerId: n.id);

    final backup = await svc.createBackup(appVersion: 'test');

    final (db2, svc2, files2) = await fresh('b');
    final r = await svc2.restore(backup.path);
    expect(r.notes, 1);
    expect(r.tasks, 1);
    expect(r.files, 1);
    final restoredNote = (await db2.select(db2.notes).getSingle());
    expect(restoredNote.title, 'فكرة');
    final restoredTask = await db2.select(db2.tasks).getSingle();
    expect(RecurrenceRule.tryDecode(restoredTask.recurrence), rule);
    expect((await db2.select(db2.taskCompletions).get()).single.occurrenceDate, '2026-12-16');
    final a = await db2.select(db2.attachments).getSingle();
    expect(a.fileName, 'صورة.jpg');
    expect(File('${(await files2.attachmentsDir()).path}/${a.relativePath}').lengthSync(), 4096);

    // Restoring again is idempotent (no duplicates).
    await svc2.restore(backup.path);
    expect((await db2.select(db2.notes).get()).length, 1);
    await db.close();
    await db2.close();
  });

  /// Puts one row in [t] with a telling value in every column.
  Future<void> fill(AppDatabase db, TableSnapshot t) async {
    const id = '11111111-2222-4333-8444-555555555555';
    // Locked notes and their files are covered in vault_test.dart.
    Object? value(GeneratedColumn c) => switch (c.name) {
      'lock' || 'is_encrypted' when t.name != 'folders' => 0,
      'cipher' => null,
      'tag_ids' => '["$id"]',
      'weekdays' => '[1,3]',
      'recurrence' => RecurrenceRule(
        frequency: RecurrenceFrequency.weekly,
        start: LocalDate.parse('2026-12-14'),
        weekdays: {1, 3},
      ).encode(),
      'due_date' || 'planned_for' || 'occurrence_date' => '2026-12-16',
      'relative_path' => '$id/photo.jpg',
      'audio_path' => 'memo.wav',
      'id' when t.identity == null => id,
      final n when n.endsWith('_id') => id,
      _ => switch (c.type) {
        DriftSqlType.int => 1,
        DriftSqlType.bool => 1,
        DriftSqlType.double => 12.5,
        DriftSqlType.dateTime => 1790000000,
        _ => 'text ${c.name}',
      },
    };
    final cols = t.table.$columns.where((c) => c.name != 'deleted_at').toList();
    await db.customStatement(
      'INSERT INTO ${t.table.actualTableName} (${cols.map((c) => '"${c.name}"').join(',')}) '
      'VALUES (${List.filled(cols.length, '?').join(',')})',
      [for (final c in cols) value(c)],
    );
  }

  test('every table and column survives a move to a new device', () async {
    final (db, svc, files) = await fresh('all');
    final tables = TableSnapshot.all(db);
    for (final t in tables) {
      await fill(db, t);
    }
    final photo = File('${(await files.attachmentsDir()).path}/11111111-2222-4333-8444-555555555555/photo.jpg');
    await photo.create(recursive: true);
    await photo.writeAsBytes([1, 2, 3]);
    final hash = await FileStorage.sha256Of(photo);
    await db.customStatement('UPDATE attachments SET sha256 = ?, size_bytes = 3, file_name = ?', [hash, 'photo.jpg']);
    await File('${(await files.recordingsDir()).path}/memo.wav').writeAsBytes([4, 5]);
    await db.setKv('pref.theme', 'dark');
    await db.setKv('sync.userId', 'someone');

    final (db2, svc2, files2) = await fresh('all2');
    await svc2.restore((await svc.createBackup()).path);
    for (final t in tables) {
      Map<String, Object?> row(Map<String, Object?> r) => {
        for (final e in r.entries)
          if (!{'rev', 'deleted_at', ...t.skip, if (t.identity != null) 'id'}.contains(e.key)) e.key: e.value,
      };
      final sql = 'SELECT * FROM ${t.table.actualTableName}';
      final before = (await db.customSelect(sql).get()).map((r) => row(r.data)).toList();
      final after = (await db2.customSelect(sql).get()).map((r) => row(r.data)).toList();
      expect(after, before, reason: t.name);
    }
    expect(File('${(await files2.recordingsDir()).path}/memo.wav').readAsBytesSync(), [4, 5]);
    expect(await db2.getKv('pref.theme'), 'dark');
    expect(await db2.getKv('sync.userId'), isNull, reason: 'device state stays behind');

    // A second restore changes nothing, including tables without global ids.
    await svc2.restore((await svc.createBackup()).path);
    for (final t in tables) {
      final n = await db2.customSelect('SELECT COUNT(*) AS n FROM ${t.table.actualTableName}').getSingle();
      expect(n.data['n'], 1, reason: t.name);
    }
    await db.close();
    await db2.close();
  });

  test('no table is left out of backups by accident', () async {
    final (db, _, _) = await fresh('tables');
    final covered = {for (final t in TableSnapshot.all(db)) t.table.actualTableName};
    // Work queues, device state, and preferences (exported separately).
    const deviceOnly = {'sync_outbox', 'scheduled_notifications', 'model_installs', 'key_values'};
    expect({for (final t in db.allTables) t.actualTableName}.difference(covered), deviceOnly);
    await db.close();
  });

  Future<String> archive(String name, Map<String, Object?> data, {int version = 2}) async {
    final path = '${tmp.path}/$name.noteit';
    final enc = ZipFileEncoder()..create(path);
    enc.addArchiveFile(
      ArchiveFile.string('manifest.json', jsonEncode({'format': 'noteit-backup', 'version': version})),
    );
    enc.addArchiveFile(ArchiveFile.string('data.json', jsonEncode(data)));
    await enc.close();
    return path;
  }

  test('version 1 backups still restore', () async {
    final (db, svc, _) = await fresh('v1');
    const id = '11111111-2222-4333-8444-555555555555';
    const at = '2026-12-01T10:00:00.000Z';
    final r = await svc.restore(
      await archive('v1', {
        'notes': [
          {
            'id': id,
            'title': 'Old',
            'plainText': 'x',
            'body': '',
            'tagIds': [id],
            'createdAt': at,
            'updatedAt': at,
          },
        ],
        'completions': [
          {'id': id, 'taskId': id, 'date': '2026-12-16', 'completedAt': at},
        ],
      }, version: 1),
    );
    expect(r.notes, 1);
    expect((await db.select(db.notes).getSingle()).tagIds, '["$id"]');
    expect((await db.select(db.taskCompletions).getSingle()).occurrenceDate, '2026-12-16');
    await db.close();
  });

  test('malformed records are skipped, out-of-range values are contained', () async {
    final (db, svc, _) = await fresh('bad');
    const id = '11111111-2222-4333-8444-555555555555';
    const at = '2026-12-01T10:00:00.000Z';
    await svc.restore(
      await archive('bad', {
        'notes': [
          {'id': '../../etc', 'title': 'x'},
          {'id': id, 'title': 42, 'kind': 99, 'folderId': "'; DROP TABLE notes; --", 'createdAt': at, 'updatedAt': at},
          'nonsense',
        ],
        'folders': [
          {'id': id, 'name': '  ', 'color': 1},
        ],
        'tasks': 'not a list',
      }),
    );
    final n = await db.select(db.notes).getSingle();
    expect((n.title, n.kind, n.folderId), ('', 1, null));
    expect(await db.select(db.folders).get(), isEmpty);
    await db.close();
  });

  test('a note deleted here comes back from the backup, newer edits stay', () async {
    final (db, svc, _) = await fresh('merge');
    final tracker = ChangeTracker(db);
    final notes = NoteRepositoryImpl(db, tracker);
    final gone = await notes.create(title: 'Gone', plainText: 'a');
    final edited = await notes.create(title: 'Before', plainText: 'b');
    final path = (await svc.createBackup()).path;
    await db.customStatement('UPDATE notes SET deleted_at = 1900000000 WHERE id = ?', [gone.id]);
    await db.customStatement("UPDATE notes SET title = 'After', updated_at = 1900000000 WHERE id = ?", [edited.id]);
    await svc.restore(path);
    final rows = {for (final n in await db.select(db.notes).get()) n.id: n};
    expect(rows[gone.id]!.deletedAt, isNull);
    expect(rows[edited.id]!.title, 'After');
    await db.close();
  });

  test('a backup from a newer app version is refused', () async {
    final (db, svc, _) = await fresh('new');
    await expectLater(
      svc.restore(await archive('new', {}, version: 99)),
      throwsA(isA<BackupError>().having((e) => e.reason, 'reason', 'newer_version')),
    );
    await db.close();
  });

  test('rejects archives with path traversal entries', () async {
    final (db, svc, _) = await fresh('c');
    final path = '${tmp.path}/evil.noteit';
    final enc = ZipFileEncoder()..create(path);
    enc.addArchiveFile(ArchiveFile.string('manifest.json', jsonEncode({'format': 'noteit-backup', 'version': 1})));
    enc.addArchiveFile(ArchiveFile.string('data.json', '{}'));
    enc.addArchiveFile(ArchiveFile.string('../../escape.txt', 'pwned'));
    await enc.close();
    await expectLater(svc.restore(path), throwsA(isA<BackupError>()));
    expect(File('${tmp.path}/escape.txt').existsSync(), isFalse);
    await db.close();
  });

  test('rejects files that are not Note It! backups', () async {
    final (db, svc, _) = await fresh('d');
    final junk = File('${tmp.path}/junk.noteit')..writeAsStringSync('not a zip');
    await expectLater(svc.restore(junk.path), throwsA(isA<BackupError>()));
    final path = '${tmp.path}/other.zip';
    final enc = ZipFileEncoder()..create(path);
    enc.addArchiveFile(ArchiveFile.string('manifest.json', jsonEncode({'format': 'something-else'})));
    enc.addArchiveFile(ArchiveFile.string('data.json', '{}'));
    await enc.close();
    await expectLater(svc.restore(path), throwsA(isA<BackupError>()));
    await db.close();
  });

  test('CSV parser handles quotes, commas and newlines', () {
    final rows = BackupService.parseCsv('title,notes\n"Buy ""milk""","a, b"\n"multi\nline",x\r\n');
    expect(rows.length, 3);
    expect(rows[1], ['Buy "milk"', 'a, b']);
    expect(rows[2][0], 'multi\nline');
  });

  test('CSV export neutralizes spreadsheet formula injection', () async {
    final (db, svc, _) = await fresh('e');
    final tasks = TaskRepositoryImpl(db, ChangeTracker(db));
    await tasks.create(title: '=HYPERLINK("http://evil")');
    final csv = await (await svc.exportTasksCsv()).readAsString();
    expect(csv, contains("\"'=HYPERLINK"));
    final imported = await svc.importTasksCsv(await svc.exportTasksCsv());
    expect(imported, 1);
    final titles = (await db.select(db.tasks).get()).map((t) => t.title);
    expect(titles.every((t) => t.startsWith('=HYPERLINK')), isTrue, reason: 'round-trip strips the guard quote');
    await db.close();
  });
}
