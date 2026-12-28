import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nauta/core/services/file_storage.dart';
import 'package:nauta/data/database/app_database.dart';
import 'package:nauta/data/repositories/change_tracker.dart';
import 'package:nauta/data/repositories/note_repository_impl.dart';
import 'package:nauta/data/repositories/other_repositories_impl.dart';
import 'package:nauta/domain/entities/entities.dart';
import 'package:nauta/features/privacy/vault_service.dart';
import 'package:nauta/features/data_portability/backup_service.dart';
import 'package:nauta/features/notes/export/export_files.dart';
import 'package:nauta/features/notes/export/markdown_import.dart';
import 'package:nauta/features/notes/export/note_package.dart';
import 'package:nauta/features/notes/note_export.dart';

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

  Future<File> export(Note n, NoteExportFormat f, {bool separate = false}) async => NoteExporter.write(
    n,
    f,
    files,
    files: await ExportFile.prepare(
      await attachments.watchFor(AttachmentOwner.note, n.id).first,
      attachments.absolutePath,
    ),
    separate: separate,
  );

  List<String> left() => [for (final f in Directory('${tmp.path}/app/exports').listSync()) f.uri.pathSegments.last];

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

  for (final format in NoteExportFormat.values.where((f) => f != NoteExportFormat.package)) {
    test('${format.name}, separately: the document and the original files, nothing else', () async {
      final zip = await export(await noteWithFiles(), format, separate: true);
      expect(zip.path, endsWith('رحلة - Trip.zip'));
      expect(
        inside(zip),
        unorderedEquals(['رحلة - Trip.${format.name}', 'attachments/خريطة.png', 'attachments/خريطة (2).png']),
      );
      final archive = ZipDecoder().decodeBytes(zip.readAsBytesSync());
      expect(archive.findFile('attachments/خريطة.png')!.readBytes(), [1, 2, 3]);
      expect(archive.findFile('attachments/خريطة (2).png')!.readBytes(), [4, 5]);
      expect(left(), ['رحلة - Trip.zip'], reason: 'no other files on the way');
    });

    test('${format.name}, as one file: just that', () async {
      final f = await export(await noteWithFiles(), format);
      expect(f.path, endsWith('رحلة - Trip.${format.name}'));
      expect(left(), ['رحلة - Trip.${format.name}']);
      if (format == NoteExportFormat.pdf) expect(String.fromCharCodes(f.readAsBytesSync().take(5)), '%PDF-');
      if (format == NoteExportFormat.md) {
        expect(f.readAsStringSync(), allOf(contains('*خريطة.png*'), isNot(contains('attachments/'))));
      }
    });
  }

  test('separately, the Markdown points to the files next to it', () async {
    final zip = await export(await noteWithFiles(), NoteExportFormat.md, separate: true);
    final md = utf8.decode(ZipDecoder().decodeBytes(zip.readAsBytesSync()).findFile('رحلة - Trip.md')!.readBytes()!);
    expect(md, contains('](attachments/${Uri.encodeComponent('خريطة.png')})'));
  });

  test('many kinds of files, awkward names, large and empty ones', () async {
    final n = await notes.create(title: '../..\\CON: *خطة*?');
    final names = ['عقد الإيجار (نهائي).pdf', 'a/b:c.txt', 'song.m4a', 'Song.M4A', '.hidden', 'clip.mp4', 'empty.csv'];
    final big = List.filled(6 * 1024 * 1024, 7);
    for (final name in names) {
      final f = File('${tmp.path}/src')
        ..writeAsBytesSync(switch (name) {
          'clip.mp4' => big,
          'empty.csv' => const [],
          _ => utf8.encode(name),
        });
      await attachments.importFile(f.path, fileName: name, owner: AttachmentOwner.note, ownerId: n.id);
    }
    final zip = await export(n, NoteExportFormat.pdf, separate: true);
    final archive = ZipDecoder().decodeBytes(zip.readAsBytesSync());
    expect(archive.files, hasLength(names.length + 1));
    expect(archive.files.map((f) => f.name.toLowerCase()).toSet(), hasLength(names.length + 1));
    for (final f in archive.files) {
      expect(f.name.split(RegExp(r'[/\\]')), isNot(anyOf(contains('..'), contains(''))));
      expect('/'.allMatches(f.name).length, f.name.startsWith('attachments/') ? 1 : 0);
    }
    expect(archive.findFile('attachments/clip.mp4')!.readBytes(), hasLength(big.length));
    expect(archive.findFile('attachments/empty.csv')!.size, 0);
    // Other programs read the names too.
    if (Platform.isMacOS || Platform.isLinux) {
      final r = await Process.run('python3', [
        '-I',
        '-c',
        'import sys,zipfile; z=zipfile.ZipFile(sys.argv[1]); assert z.testzip() is None; '
            'sys.stdout.buffer.write("\\n".join(z.namelist()).encode())',
        zip.path,
      ], stdoutEncoding: utf8);
      expect(r.exitCode, 0, reason: '${r.stderr}');
      expect(r.stdout, contains('attachments/عقد الإيجار (نهائي).pdf'));
    }
  });

  test('a file that vanishes on the way: an error, and nothing half written', () async {
    final n = await noteWithFiles();
    final list = await ExportFile.prepare(
      await attachments.watchFor(AttachmentOwner.note, n.id).first,
      attachments.absolutePath,
    );
    list.last.file.deleteSync();
    await expectLater(
      NoteExporter.write(n, NoteExportFormat.docx, files, files: list, separate: true),
      throwsA(anything),
    );
    expect(left(), isEmpty);
  });

  test('a PDF has room for a limited amount', () async {
    final f = File('${tmp.path}/big.bin')..createSync();
    f.openSync(mode: FileMode.write)
      ..truncateSync(NoteExporter.embedLimit + 1)
      ..closeSync();
    final n = await notes.create(title: 'Big');
    await attachments.importFile(f.path, fileName: 'big.bin', owner: AttachmentOwner.note, ownerId: n.id);
    final list = await ExportFile.prepare(
      await attachments.watchFor(AttachmentOwner.note, n.id).first,
      attachments.absolutePath,
    );
    expect(NoteExporter.fitsInOne(NoteExportFormat.pdf, list), isFalse);
    expect(NoteExporter.fitsInOne(NoteExportFormat.docx, list), isTrue);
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
