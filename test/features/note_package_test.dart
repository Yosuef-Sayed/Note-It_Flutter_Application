import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:note_it/core/services/file_storage.dart';
import 'package:note_it/data/database/app_database.dart';
import 'package:note_it/data/repositories/change_tracker.dart';
import 'package:note_it/data/repositories/note_repository_impl.dart';
import 'package:note_it/data/repositories/other_repositories_impl.dart';
import 'package:note_it/domain/entities/entities.dart';
import 'package:note_it/features/privacy/vault_service.dart';
import 'package:note_it/features/data_portability/backup_service.dart';
import 'package:note_it/features/notes/export/export_files.dart';
import 'package:note_it/features/notes/export/markdown_import.dart';
import 'package:note_it/features/notes/export/note_package.dart';
import 'package:note_it/features/notes/note_export.dart';

import '../support/fake_vault.dart';

void main() {
  late Directory tmp;
  late AppDatabase db;
  late FileStorage files;
  late NoteRepositoryImpl notes;
  late AttachmentRepositoryImpl attachments;
  late BackupService backup;

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    tmp = Directory.systemTemp.createTempSync('noteit_package');
    db = AppDatabase(NativeDatabase.memory());
    files = FileStorage(root: Directory('${tmp.path}/app')..createSync());
    final tracker = ChangeTracker(db);
    notes = NoteRepositoryImpl(db, tracker);
    attachments = AttachmentRepositoryImpl(db, ChangeTracker(db), files);
    backup = BackupService(
      db,
      files,
      tracker,
      vault: VaultService(db, files, keys: FakeKeys(), stretch: quick),
    );
  });
  tearDown(() async {
    await db.close();
    tmp.deleteSync(recursive: true);
  });

  /// A note with one file between its lines and one below them, both named
  /// the same.
  Future<Note> noteWithFiles() async {
    final n = await notes.create(title: 'رحلة / Trip', plainText: 'before\nafter');
    Future<Attachment> add(List<int> bytes) async {
      final f = File('${tmp.path}/src')..writeAsBytesSync(bytes);
      return attachments.importFile(f.path, fileName: 'خريطة.png', owner: AttachmentOwner.note, ownerId: n.id);
    }

    final inline = await add([1, 2, 3]);
    final below = await add([4, 5]);
    await attachments.setLayout(below.id, x: 2, y: 1, w: 2, h: 3);
    await notes.save(
      n.copyWith(
        body: jsonEncode([
          {'insert': 'before\n'},
          {
            'insert': {'attachment': inline.id},
          },
          {'insert': '\nafter\n'},
        ]),
      ),
    );
    return (await notes.getNote(n.id))!;
  }

  Future<File> export(Note n, NoteExportFormat f) async => NoteExporter.write(
    n,
    f,
    files,
    files: await ExportFile.prepare(
      await attachments.watchFor(AttachmentOwner.note, n.id).first,
      attachments.absolutePath,
    ),
  );

  Future<Note?> import(File zip) => NotePackage.read(zip, notes: notes, attachments: attachments, storage: files);

  Iterable<String> inside(File zip) => ZipDecoder().decodeBytes(zip.readAsBytesSync()).map((f) => f.name);

  test('to another device: the note comes back exactly, files in place', () async {
    final original = await noteWithFiles();
    final zip = await export(original, NoteExportFormat.package);
    expect(inside(zip), containsAll(['note.json', 'attachments/خريطة.png', 'attachments/خريطة (2).png']));

    final copy = (await import(zip))!;
    expect(copy.id, isNot(original.id));
    expect(copy.title, original.title);
    final restored = await attachments.watchFor(AttachmentOwner.note, copy.id).first;
    expect(restored.map((a) => a.fileName), ['خريطة.png', 'خريطة.png']);
    final inline = restored.firstWhere((a) => a.sizeBytes == 3);
    final below = restored.firstWhere((a) => a.sizeBytes == 2);
    expect(copy.body, contains('"attachment":"${inline.id}"'));
    expect((below.gridX, below.gridY, below.gridW, below.gridH), (2, 1, 2, 3));
    expect(await attachments.watchFor(AttachmentOwner.note, original.id).first, hasLength(2));
  });

  for (final format in [NoteExportFormat.md, NoteExportFormat.txt, NoteExportFormat.docx]) {
    test('${format.name}: the document and its files, and nothing else', () async {
      final names = inside(await export(await noteWithFiles(), format));
      expect(names, hasLength(3));
      expect(names, containsAll(['attachments/خريطة.png', 'attachments/خريطة (2).png']));
      expect(names.any((n) => n.endsWith('.${format.name}')), isTrue);
    });
  }

  test('PDF: one PDF, whatever is attached', () async {
    final f = await export(await noteWithFiles(), NoteExportFormat.pdf);
    expect(f.path, endsWith('رحلة - Trip.pdf'));
    expect(String.fromCharCodes(f.readAsBytesSync().take(5)), '%PDF-');
    expect(File('${f.parent.path}/رحلة - Trip.zip').existsSync(), isFalse);
  });

  test('a note without files exports as a plain document', () async {
    final n = await notes.create(title: 'Plain', plainText: 'hello');
    final f = await export(n, NoteExportFormat.txt);
    expect(f.path, endsWith('Plain.txt'));
    expect(f.readAsStringSync(), 'Plain\n\nhello');
  });

  test('other zips are not notes, and tampered files are dropped', () async {
    final other = File('${tmp.path}/other.zip');
    final enc = ZipFileEncoder()..create(other.path);
    enc.addArchiveFile(ArchiveFile.string('readme.txt', 'x'));
    await enc.close();
    expect(await import(other), isNull);

    final tampered = File('${tmp.path}/tampered.zip');
    final enc2 = ZipFileEncoder()..create(tampered.path);
    enc2.addArchiveFile(ArchiveFile.string('attachments/a.txt', 'changed'));
    enc2.addArchiveFile(
      ArchiveFile.string(
        'note.json',
        jsonEncode({
          'format': 'noteit-note',
          'version': 1,
          'title': 'T',
          'attachments': [
            {'file': 'attachments/a.txt', 'fileName': 'a.txt', 'sha256': 'not this'},
          ],
        }),
      ),
    );
    await enc2.close();
    final n = (await import(tampered))!;
    expect(await attachments.watchFor(AttachmentOwner.note, n.id).first, isEmpty);
  });

  test('all notes: Markdown, source code and files, one folder per note with files', () async {
    await noteWithFiles();
    await notes.create(title: 'main.py', plainText: 'print("hi")\n', kind: NoteKind.code, codeLanguage: 'python');
    await notes.create(title: 'Same', plainText: 'a');
    await notes.create(title: 'Same', plainText: 'b');
    final zip = ZipDecoder().decodeBytes((await backup.exportNotes()).readAsBytesSync());
    final names = zip.map((f) => f.name).toSet();
    expect(names, containsAll(['main.py', 'Same.md', 'Same (2).md', 'رحلة - Trip/رحلة - Trip.md']));
    expect(names, contains('رحلة - Trip/attachments/خريطة (2).png'));
    expect(utf8.decode(zip.findFile('main.py')!.content), 'print("hi")\n');
  });

  group('Markdown', () {
    const md =
        '# Plan\n\n## Goals\n- Ship **v2** now\n- [x] Write tests\n- [ ] مراجعة *الكود*\n1. one\n2. two\n'
        '> quoted\n```\nfinal a = 1; // **raw**\n```\nuse `x` and ~~old~~\n5 * 3 * 2';

    test('keeps headings, lists, checklists, code and emphasis', () {
      final r = MarkdownImport.parse(md);
      expect(r.title, 'Plan');
      expect(r.plainText, contains('Ship v2 now'));
      expect(r.plainText, endsWith('5 * 3 * 2'));
      final lines = parseDelta(r.body, '');
      expect(lines.first.header, 1);
      expect(lines.map((l) => l.list), containsAllInOrder(['bullet', 'checked', 'unchecked', 'ordered', 'ordered']));
      expect(lines.firstWhere((l) => l.codeBlock).text, 'final a = 1; // **raw**');
    });

    test('export, import, export again gives the same text', () {
      Note asNote(({String? title, String body, String plainText}) r) => Note(
        id: 'n',
        title: r.title!,
        body: r.body,
        plainText: r.plainText,
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      );
      final once = NoteExporter.toMarkdown(asNote(MarkdownImport.parse(md)));
      expect(NoteExporter.toMarkdown(asNote(MarkdownImport.parse(once))), once);
    });

    test('files import with their formatting; text keeps its first line', () async {
      final a = File('${tmp.path}/a.md')..writeAsStringSync('---\ncreated: x\n---\n\n# عنوان\n\n**مهم** جدا');
      final b = File('${tmp.path}/b.txt')..writeAsStringSync('first line\nsecond');
      expect(await backup.importTextFiles([a, b]), 2);
      final all = {for (final n in await db.select(db.notes).get()) n.title: n};
      expect(all['عنوان']!.plainText, 'مهم جدا');
      expect(all['عنوان']!.body, contains('"bold":true'));
      expect(all['b']!.plainText, 'first line\nsecond');
    });
  });
}
