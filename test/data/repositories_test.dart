import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:note_it/core/services/file_storage.dart';
import 'package:note_it/core/utils/text_normalizer.dart';
import 'package:note_it/data/database/app_database.dart';
import 'package:note_it/data/repositories/change_tracker.dart';
import 'package:note_it/data/repositories/note_repository_impl.dart';
import 'package:note_it/data/repositories/other_repositories_impl.dart';
import 'package:note_it/data/repositories/task_repository_impl.dart';
import 'package:note_it/domain/entities/entities.dart';
import 'package:note_it/domain/repositories/repositories.dart';

void main() {
  late AppDatabase db;
  late ChangeTracker tracker;
  late NoteRepositoryImpl notes;
  late TaskRepositoryImpl tasks;
  late SearchRepositoryImpl search;
  var now = DateTime.utc(2026, 12, 19, 10);

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    tracker = ChangeTracker(db);
    await tracker.load();
    notes = NoteRepositoryImpl(db, tracker, clock: () => now);
    tasks = TaskRepositoryImpl(db, tracker, clock: () => now);
    search = SearchRepositoryImpl(db, notes, tasks);
  });

  tearDown(() => db.close());

  group('TextNormalizer', () {
    test('normalizes Arabic forms and diacritics', () {
      expect(TextNormalizer.normalize('كَتَبَ'), 'كتب');
      expect(TextNormalizer.normalize('أحمد إلى مدرسة'), 'احمد الي مدرسه');
      expect(TextNormalizer.normalize('٢٠٢٦'), '2026');
    });

    test('FTS query escapes operators', () {
      expect(TextNormalizer.toFtsQuery('flutter "OR" app*'), '"flutter"* AND "or"* AND "app*"*');
      expect(TextNormalizer.toFtsQuery('   '), isNull);
    });
  });

  group('NoteRepository', () {
    test('create, search (mixed Arabic/English), trash and restore', () async {
      final n = await notes.create(title: 'فكرة تطبيق', plainText: 'Build a Flutter app لتنظيم المهام');
      expect((await search.search('تطبيق')).single.note!.id, n.id);
      expect((await search.search('flutter')).single.note!.id, n.id);
      expect((await search.search('المهام')).length, 1);
      // Diacritics in the query must still match.
      expect((await search.search('تَطْبِيق')).length, 1);

      await notes.trash(n.id);
      expect(await notes.watchNotes(const NoteQuery()).first, isEmpty);
      expect((await notes.watchNotes(const NoteQuery(trashed: true)).first).single.id, n.id);
      expect(await search.search('flutter'), isEmpty, reason: 'trashed notes hidden');

      await notes.restore(n.id);
      expect((await notes.watchNotes(const NoteQuery()).first).single.id, n.id);
    });

    test('pinned notes sort first', () async {
      final a = await notes.create(title: 'A');
      now = now.add(const Duration(minutes: 1));
      await notes.create(title: 'B');
      await notes.setPinned(a.id, true);
      final list = await notes.watchNotes(const NoteQuery()).first;
      expect(list.first.title, 'A');
    });

    test('revision snapshots are throttled', () async {
      final n = await notes.create(title: 'v1', plainText: 'one');
      await notes.save(n.copyWith(title: 'v2', plainText: 'two'));
      await notes.save(n.copyWith(title: 'v3', plainText: 'three'));
      expect((await notes.revisions(n.id)).length, 1);
      now = now.add(const Duration(minutes: 11));
      await notes.save(n.copyWith(title: 'v4', plainText: 'four'));
      final revs = await notes.revisions(n.id);
      expect(revs.length, 2);
      expect(revs.first.title, 'v3');
    });

    test('delete forever without sync removes the row', () async {
      final n = await notes.create(title: 'x');
      await notes.deleteForever(n.id);
      expect(await notes.getNote(n.id), isNull);
      expect(await db.select(db.notes).get(), isEmpty);
    });

    test('delete forever with sync keeps a content-free tombstone', () async {
      await tracker.setEnabled(true);
      final n = await notes.create(title: 'secret', plainText: 'pin 1234');
      await notes.deleteForever(n.id);
      expect(await notes.getNote(n.id), isNull);
      final row = await (db.select(db.notes)..where((t) => t.id.equals(n.id))).getSingle();
      expect(row.deletedAt, isNotNull);
      expect(row.plainText, isEmpty);
      final outbox = await db.select(db.syncOutbox).get();
      expect(outbox.where((o) => o.entityId == n.id).length, 1, reason: 'coalesced');
    });
  });

  group('TaskRepository', () {
    test('recurring completion is per occurrence', () async {
      final rule = RecurrenceRule(frequency: RecurrenceFrequency.daily, start: LocalDate.parse('2026-12-19'));
      final t = await tasks.create(title: 'Water plants', recurrence: rule);
      await tasks.setOccurrenceDone(t.id, LocalDate.parse('2026-12-19'), true);
      final done = await tasks.watchCompletions(taskId: t.id).first;
      expect(done.single.date, LocalDate.parse('2026-12-19'));
      // Tomorrow is untouched and the series itself is not "done".
      expect((await tasks.getTask(t.id))!.isDone, isFalse);
      // Toggling twice is idempotent.
      await tasks.setOccurrenceDone(t.id, LocalDate.parse('2026-12-19'), true);
      expect((await tasks.watchCompletions(taskId: t.id).first).length, 1);
      await tasks.setOccurrenceDone(t.id, LocalDate.parse('2026-12-19'), false);
      expect(await tasks.watchCompletions(taskId: t.id).first, isEmpty);
    });

    test('completion ids are deterministic across devices', () {
      final d = LocalDate.parse('2026-12-19');
      expect(TaskRepositoryImpl.completionId('t1', d), TaskRepositoryImpl.completionId('t1', d));
      expect(TaskRepositoryImpl.completionId('t1', d), isNot(TaskRepositoryImpl.completionId('t2', d)));
    });

    test('subtasks follow parent into trash', () async {
      final p = await tasks.create(title: 'Launch');
      final s = await tasks.create(title: 'Icons', parentId: p.id);
      await tasks.trash(p.id);
      expect((await tasks.getTask(s.id))!.isTrashed, isTrue);
      expect(await tasks.watchTopLevel().first, isEmpty);
    });

    test('dueMinute is dropped when there is no due date', () async {
      final t = await tasks.create(title: 'x', dueMinute: 600);
      expect(t.dueMinute, isNull);
    });
  });

  group('FileStorage', () {
    test('rejects path traversal', () {
      expect(() => FileStorage.resolveInside('/data/app', '../etc/passwd'), throwsA(isA<FileSystemException>()));
      expect(() => FileStorage.resolveInside('/data/app', '/etc/passwd'), throwsA(isA<FileSystemException>()));
      expect(FileStorage.resolveInside('/data/app', 'a/b.txt'), '/data/app/a/b.txt');
    });

    test('sanitizes file names but keeps them readable', () {
      expect(FileStorage.sanitizeFileName('../../evil.sh'), 'evil.sh');
      expect(FileStorage.sanitizeFileName('C:\\x\\report:v2.pdf'), 'report_v2.pdf');
      expect(FileStorage.sanitizeFileName('.hidden'), 'hidden');
      expect(FileStorage.sanitizeFileName('ملاحظات.txt'), 'ملاحظات.txt');
    });

    test('import preserves original name and content hash', () async {
      final tmp = await Directory.systemTemp.createTemp('noteit');
      final storage = FileStorage(root: tmp);
      final repo = AttachmentRepositoryImpl(db, ChangeTracker(db), storage);
      final src = File('${tmp.path}/src.bin')..writeAsBytesSync(List.generate(1000, (i) => i % 256));
      final a = await repo.importFile(src.path, fileName: 'تقرير final.pdf');
      expect(a.fileName, 'تقرير final.pdf');
      expect(a.sizeBytes, 1000);
      expect(await File(await repo.absolutePath(a)).readAsBytes(), src.readAsBytesSync());
      expect(a.sha256, await FileStorage.sha256Of(src));
      await repo.delete(a.id);
      expect(File(await repo.absolutePath(a)).existsSync(), isFalse);
      await tmp.delete(recursive: true);
    });
  });
}
