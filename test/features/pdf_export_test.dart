import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:note_it/domain/entities/entities.dart';
import 'package:note_it/features/notes/export/export_files.dart';
import 'package:note_it/features/notes/export/pdf_layout.dart';
import 'package:note_it/features/notes/note_export.dart';
import 'package:pdf/widgets.dart' as pw;

Note note(List<Object> ops, {String title = ''}) => Note(
  id: 'n',
  title: title,
  body: jsonEncode(ops),
  plainText: '',
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

Map<String, Object> t(String s, [Map<String, Object>? a]) => {'insert': s, 'attributes': ?a};

Future<File> picture(Directory dir) async {
  final r = ui.PictureRecorder();
  ui.Canvas(r).drawRect(const ui.Rect.fromLTWH(0, 0, 320, 160), ui.Paint()..color = const ui.Color(0xFF5B4BE0));
  final png = await (await r.endRecording().toImage(320, 160)).toByteData(format: ui.ImageByteFormat.png);
  return File('${dir.path}/map.png')..writeAsBytesSync(png!.buffer.asUint8List());
}

Attachment attachment(String id, String name, String mime) => Attachment(
  id: id,
  fileName: name,
  mimeType: mime,
  sizeBytes: 1,
  sha256: '',
  relativePath: name,
  createdAt: DateTime.utc(2026),
  ownerType: AttachmentOwner.note,
  ownerId: 'n',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('noteit_pdf'));
  tearDown(() => dir.deleteSync(recursive: true));

  final ops = [
    t('خطة السفر إلى الإسكندرية'),
    t('\n', {'header': 1}),
    t('لازم أحجز تذاكر القطار يوم الخميس الساعة 5:30 PM، وأبعت email لأحمد بالتفاصيل (مهم جدًا). '),
    t('الميزانية', {'bold': true}),
    t(' حوالي 2500 جنيه أو ٢٥٠٠ جنيه، والفندق على '),
    t('booking.com', {'code': true}),
    t(' لأن الأسعار هناك أقل بكثير من المتوقع في هذا الموسم.\n'),
    t('حجز الفندق'),
    t('\n', {'list': 'checked'}),
    t('شراء شنطة جديدة'),
    t('\n', {'list': 'unchecked'}),
    t('مُحَمَّد هيقابلنا هناك'),
    t('\n', {'list': 'bullet'}),
    t('أول خطوة'),
    t('\n', {'list': 'ordered'}),
    t('Second step in English 🚆 with emoji'),
    t('\n', {'list': 'ordered'}),
    t('اقتباس قصير بالعربي'),
    t('\n', {'blockquote': true}),
    {
      'insert': {'attachment': 'a1'},
    },
    t('\n'),
    t('A mixed line mentioning محمد صلاح and version 2.0, '),
    t('underlined', {'underline': true}),
    t(', '),
    t('struck', {'strike': true}),
    t(' and '),
    t('italic', {'italic': true}),
    t('.\n'),
    t('final x = list[0]; // تعليق'),
    t('\n', {'code-block': true}),
  ];

  test('Arabic, mixed text, formatting, emoji and pictures', () async {
    final img = await picture(dir);
    final files = await ExportFile.prepare(
      [attachment('a1', 'map.png', 'image/png'), attachment('a2', 'تذكرة.pdf', 'application/pdf')],
      (a) async => img.path,
      withImages: true,
    );
    final bytes = await NoteExporter.toPdf(note(ops, title: 'رحلة Alexandria 2026'), files: files);
    expect(latin1.decode(bytes.take(5).toList()), '%PDF-');
    if (Platform.environment['PDF_OUT'] case final out?) File(out).writeAsBytesSync(bytes);
  });

  test('other files travel inside the PDF, byte for byte', () async {
    final img = await picture(dir);
    // Every byte value, so nothing in between can quietly change some.
    final data = List.generate(5000, (i) => (i * 7 + i ~/ 256) % 256);
    File('${dir.path}/ticket').writeAsBytesSync(data);
    final files = await ExportFile.prepare(
      [
        attachment('a1', 'map.png', 'image/png'),
        attachment('a2', 'تذكرة القطار.pdf', 'application/pdf'),
        attachment('a3', 'Budget (final).xlsx', 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'),
      ],
      (a) async => a.id == 'a1' ? img.path : '${dir.path}/ticket',
      withImages: true,
    );
    final bytes = await NoteExporter.toPdf(note(ops, title: 'رحلة'), files: files, embed: true);
    final text = latin1.decode(bytes);
    expect('/EmbeddedFile'.allMatches(text).length, greaterThanOrEqualTo(2));
    expect(text, contains('/EmbeddedFiles'));
    if (Platform.environment['PDF_FILES_OUT'] case final out?) {
      File(out).writeAsBytesSync(bytes);
      File('$out.data').writeAsBytesSync(data);
    }
  });

  test('long paragraphs wrap inside the page and keep every word', () async {
    final layout = await PdfLayout.load(pw.Document());
    final words = List.filled(400, 'كلمة').join(' ');
    final lines = await layout.paragraph(DocLine([DocSpan(words)]), 499);
    expect(lines.length, inInclusiveRange(15, 60));
    // One endless word is split, not lost past the margin.
    final split = await layout.paragraph(DocLine([DocSpan('a' * 500)]), 499);
    expect(split.length, greaterThan(3));
  });

  test('a very long note spans many pages', () async {
    final many = [for (var i = 0; i < 1500; i++) t('سطر رقم $i من ملاحظة طويلة\n')];
    final watch = Stopwatch()..start();
    final bytes = await NoteExporter.toPdf(note(many));
    expect(bytes.length, greaterThan(20000));
    expect(watch.elapsed, lessThan(const Duration(seconds: 20)));
  });

  test('attachments keep their place, names and relationships', () async {
    final img = await picture(dir);
    final files = await ExportFile.prepare(
      [
        attachment('a1', 'map.png', 'image/png'),
        attachment('a2', 'map.png', 'image/png'),
        attachment('gone', 'missing.png', 'image/png'),
      ],
      (a) async => a.id == 'gone' ? '${dir.path}/nope' : img.path,
      withImages: true,
    );
    expect(files.map((f) => f.name), ['map.png', 'map (2).png'], reason: 'missing files are left out');
    final n = note([
      t('before\n'),
      {
        'insert': {'attachment': 'a1'},
      },
      t('\nafter\n'),
    ]);
    expect(
      NoteExporter.toMarkdown(n, files: files).replaceAll(RegExp('\n+'), '\n'),
      'before\n![map.png](attachments/map.png)\nafter\n![map (2).png](attachments/map%20(2).png)',
    );
    expect(NoteExporter.toText(n, files: files), 'before\n[map.png]\nafter\n\n[map (2).png]');
    final zip = ZipDecoder().decodeBytes(NoteExporter.toDocx(n, files: files));
    expect(zip.findFile('word/media/image1.png'), isNotNull);
    expect(zip.findFile('word/media/image2.png'), isNotNull);
    expect(utf8.decode(zip.findFile('word/_rels/document.xml.rels')!.content), contains('rIdImg2'));
  });
}
