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
    return (db, BackupService(db, files, tracker), files);
  }

  test('full backup round-trips notes, tasks, routines and files to a new device', () async {
    final (db, svc, files) = await fresh('a');
    final tracker = ChangeTracker(db);
    final notes = NoteRepositoryImpl(db, tracker);
    final tasks = TaskRepositoryImpl(db, tracker);
    final att = AttachmentRepositoryImpl(db, files);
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
