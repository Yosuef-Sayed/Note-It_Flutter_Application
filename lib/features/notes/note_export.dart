import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:archive/archive.dart';
import 'package:flutter/widgets.dart' show TextDirection;
import 'package:get/get.dart' show Trans;
import 'package:path/path.dart' as p;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/app_name.dart';
import '../../core/services/file_storage.dart';
import '../../core/widgets/common.dart' show detectDirection;
import '../../domain/entities/entities.dart';
import 'code/code_languages.dart';
import 'export/export_files.dart';
import 'export/note_package.dart';
import 'export/pdf_files.dart';
import 'export/pdf_layout.dart';

/// One run of text with inline styles.
class DocSpan {
  const DocSpan(
    this.text, {
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.strike = false,
    this.code = false,
  });
  final String text;
  final bool bold, italic, underline, strike, code;
}

/// One paragraph with its block style.
class DocLine {
  const DocLine(
    this.spans, {
    this.header,
    this.list,
    this.quote = false,
    this.codeBlock = false,
    this.attachmentId,
    this.table,
    this.rtl,
  });
  final bool? rtl;

  /// Set when this line is an attachment placed between lines of text.
  final String? attachmentId;

  /// Set when this line is a table.
  final NoteTable? table;
  final List<DocSpan> spans;
  final int? header; // 1..3
  final String? list; // bullet | ordered | checked | unchecked
  final bool quote;
  final bool codeBlock;

  String get text => spans.map((s) => s.text).join();

  /// The paragraph's direction in the editor; without one, the direction of
  /// its first letter, which is how the editor decides too.
  bool get isRtl => rtl ?? (detectDirection(table?.text ?? text) == TextDirection.rtl);
}

/// Parses the editor's Quill Delta JSON into lines; falls back to plain
/// text for notes without rich content. Unknown attributes are ignored.
List<DocLine> parseDelta(String body, String plainFallback) {
  List<dynamic>? ops;
  try {
    final d = jsonDecode(body);
    if (d is List) ops = d;
  } catch (_) {}
  if (ops == null || ops.isEmpty) {
    return [
      for (final l in plainFallback.split('\n')) DocLine([DocSpan(l)]),
    ];
  }
  final lines = <DocLine>[];
  var spans = <DocSpan>[];
  var afterEmbed = false;
  for (final op in ops) {
    if (op is! Map) continue;
    final ins = op['insert'];
    final a = (op['attributes'] as Map?) ?? const {};
    if (ins is Map) {
      if (ins['attachment'] case final String id) {
        if (spans.isNotEmpty) lines.add(DocLine(spans));
        spans = <DocSpan>[];
        lines.add(DocLine(const [], attachmentId: id));
        afterEmbed = true;
      } else if (NoteTable.decode(ins[NoteTable.embedType]) case final table?) {
        if (spans.isNotEmpty) lines.add(DocLine(spans));
        spans = <DocSpan>[];
        lines.add(DocLine(const [], table: table));
        afterEmbed = true;
      }
      continue; // other embeds are not text
    }
    if (ins is! String) continue;
    final parts = ins.split('\n');
    for (var i = 0; i < parts.length; i++) {
      // The line break that ends an attachment's own line isn't an empty line.
      if (afterEmbed) {
        afterEmbed = false;
        if (parts[i].isEmpty && parts.length > 1) continue;
      }
      if (parts[i].isNotEmpty) {
        spans.add(
          DocSpan(
            parts[i],
            bold: a['bold'] == true,
            italic: a['italic'] == true,
            underline: a['underline'] == true,
            strike: a['strike'] == true,
            code: a['code'] == true,
          ),
        );
      }
      if (i < parts.length - 1) {
        // The newline carries the block attributes of the line it ends.
        final h = a['header'];
        lines.add(
          DocLine(
            spans,
            header: h is int && h >= 1 && h <= 6 ? h.clamp(1, 3) : null,
            list: a['list'] is String ? a['list'] as String : null,
            quote: a['blockquote'] == true,
            codeBlock: a['code-block'] == true,
            rtl: a['direction'] == 'rtl' ? true : null,
          ),
        );
        spans = <DocSpan>[];
      }
    }
  }
  if (spans.isNotEmpty) lines.add(DocLine(spans));
  // Drop the trailing empty line Quill always keeps.
  while (lines.isNotEmpty &&
      lines.last.text.isEmpty &&
      lines.last.list == null &&
      lines.last.attachmentId == null &&
      lines.last.table == null) {
    lines.removeLast();
  }
  return lines;
}

enum NoteExportFormat {
  txt,
  md,
  pdf,
  docx,

  /// Everything the app needs to bring the note back exactly.
  package;

  bool get showsPictures => this == pdf || this == docx;
}

abstract final class NoteExporter {
  static String _bullet(DocLine l, int n) => switch (l.list) {
    'bullet' => '• ',
    'ordered' => '$n. ',
    'checked' => '☑ ',
    'unchecked' => '☐ ',
    _ => '',
  };

  /// Attachments in reading order: those between the lines first, then the
  /// ones kept below the text.
  static List<ExportFile> _below(List<DocLine> lines, List<ExportFile> files) {
    final placed = {for (final l in lines) ?l.attachmentId};
    return [
      for (final f in files)
        if (!placed.contains(f.attachment.id)) f,
    ];
  }

  static ExportFile? _file(DocLine l, List<ExportFile> files) =>
      files.where((f) => f.attachment.id == l.attachmentId).firstOrNull;

  static String toText(Note note, {List<ExportFile> files = const []}) {
    final b = StringBuffer();
    if (note.title.trim().isNotEmpty)
      b
        ..writeln(note.title.trim())
        ..writeln();
    var n = 0;
    final lines = parseDelta(note.body, note.plainText);
    for (final l in lines) {
      if (l.attachmentId != null) {
        if (_file(l, files) case final f?) b.writeln('[${f.name}]');
        continue;
      }
      if (l.table case final table?) {
        b.writeln(table.text);
        continue;
      }
      n = l.list == 'ordered' ? n + 1 : 0;
      b.writeln('${_bullet(l, n)}${l.text}');
    }
    final below = _below(lines, files);
    if (below.isNotEmpty) b.writeln();
    for (final f in below) {
      b.writeln('[${f.name}]');
    }
    return b.toString().trimRight();
  }

  /// With [linked], attachments point to the files under `attachments/`.
  /// Without, there is nothing to point to, so they are named.
  static String toMarkdown(Note note, {List<ExportFile> files = const [], bool linked = true}) {
    String inline(DocSpan s) {
      if (s.text.trim().isEmpty) return s.text;
      var t = s.text;
      if (s.code) return '`$t`';
      if (s.strike) t = '~~$t~~';
      if (s.italic) t = '*$t*';
      if (s.bold) t = '**$t**';
      return t;
    }

    final b = <String>[
      if (note.title.trim().isNotEmpty) ...['# ${note.title.trim()}', ''],
    ];
    // Tables and files need an empty line around them. One that is already
    // there is enough, or every export and import would add another.
    var apart = false;
    void line(String s) {
      if (apart && s.trim().isNotEmpty) b.add('');
      apart = false;
      b.add(s);
    }

    void block(String s) {
      if (b.isNotEmpty && b.last.isNotEmpty) b.add('');
      b.add(s);
      apart = true;
    }

    var n = 0;
    var inCode = false;
    String link(ExportFile f) {
      final target = 'attachments/${Uri.encodeComponent(f.name)}';
      final label = f.name.replaceAll('[', '(').replaceAll(']', ')');
      if (!linked) return '*$label*';
      return f.attachment.isImage ? '![$label]($target)' : '[$label]($target)';
    }

    final lines = parseDelta(note.body, note.plainText);
    for (final l in lines) {
      if (l.attachmentId != null) {
        if (_file(l, files) case final f?) block(link(f));
        continue;
      }
      if (l.table case final table?) {
        block(table.toMarkdown());
        continue;
      }
      if (l.codeBlock != inCode) {
        line('```');
        inCode = l.codeBlock;
      }
      if (inCode) {
        line(l.text);
        continue;
      }
      n = l.list == 'ordered' ? n + 1 : 0;
      final prefix = switch (l.list) {
        'bullet' => '- ',
        'ordered' => '$n. ',
        'checked' => '- [x] ',
        'unchecked' => '- [ ] ',
        _ => l.header != null ? '${'#' * (l.header! + 1)} ' : (l.quote ? '> ' : ''),
      };
      line('$prefix${l.spans.map(inline).join()}');
    }
    if (inCode) line('```');
    for (final f in _below(lines, files)) {
      block(link(f));
    }
    return b.join('\n').trimRight();
  }

  /// Pictures are shown. With [embed], every other file is put inside the PDF.
  static Future<List<int>> toPdf(Note note, {List<ExportFile> files = const [], bool embed = false}) async {
    final doc = pw.Document(title: note.title, creator: kAppName);
    final layout = await PdfLayout.load(doc);
    final page = PdfPageFormat.a4;
    const margin = 48.0;
    final width = page.width - margin * 2;
    final lines = parseDelta(note.body, note.plainText);
    final out = <pw.Widget>[];

    Future<void> attachment(ExportFile f) async {
      if (f.image case final image?) {
        // Never wider than the text, never taller than most of a page, never
        // enlarged past its real size.
        final fit = [width / image.width, (page.height - margin * 2) * 0.7 / image.height, 1.0].reduce(math.min);
        out.add(
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(vertical: 8),
            child: pw.Center(
              child: pw.Image(pw.MemoryImage(image.bytes), width: image.width * fit, height: image.height * fit),
            ),
          ),
        );
      } else {
        out.addAll(await layout.paragraph(DocLine([DocSpan(f.name, underline: true)], list: 'bullet'), width));
      }
    }

    if (note.title.trim().isNotEmpty) {
      out
        ..addAll(await layout.paragraph(DocLine([DocSpan(note.title.trim())], header: 1), width))
        ..add(pw.SizedBox(height: 8));
    }
    var n = 0;
    for (final l in lines) {
      if (l.attachmentId != null) {
        if (_file(l, files) case final f?) await attachment(f);
        continue;
      }
      if (l.table case final table?) {
        out
          ..add(pw.SizedBox(height: 6))
          ..addAll(await layout.table(table, width, rtl: l.isRtl))
          ..add(pw.SizedBox(height: 8));
        continue;
      }
      n = l.list == 'ordered' ? n + 1 : 0;
      if (l.header != null) out.add(pw.SizedBox(height: 8));
      out.addAll(await layout.paragraph(l, width, number: n));
      if (!l.codeBlock && !l.quote) out.add(pw.SizedBox(height: l.header != null ? 5 : 3));
    }
    final below = _below(lines, files);
    if (below.isNotEmpty) out.add(pw.SizedBox(height: 10));
    for (final f in below) {
      await attachment(f);
    }
    final loose = [
      for (final f in files)
        if (f.image == null) f,
    ];
    if (loose.isNotEmpty && embed) {
      out
        ..add(pw.SizedBox(height: 10))
        ..addAll(await layout.paragraph(DocLine([DocSpan('pdf_files_inside'.tr, italic: true)]), width));
      embedFiles(doc.document, [
        for (final f in loose) (name: f.name, mime: f.attachment.mimeType, bytes: await f.file.readAsBytes()),
      ]);
    }
    doc.addPage(
      pw.MultiPage(
        pageFormat: page,
        margin: const pw.EdgeInsets.all(margin),
        maxPages: 2000,
        build: (_) => out,
        footer: (c) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text(
            '${c.pageNumber} / ${c.pagesCount}',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
          ),
        ),
      ),
    );
    return doc.save();
  }

  static final _latin = RegExp('[A-Za-z]');

  static String _xml(String s) =>
      s.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;');

  /// Minimal, standards-compliant WordprocessingML (opens in Word, Google
  /// Docs, LibreOffice, Pages). Headings use built-in heading styles; Arabic
  /// paragraphs are marked right-to-left.
  static List<int> toDocx(Note note, {List<ExportFile> files = const []}) {
    final body = StringBuffer();
    final media = <ExportImage>[];
    void para(List<DocSpan> spans, {String? style, bool rtl = false, String prefix = ''}) {
      body.write('<w:p><w:pPr>');
      if (style != null) body.write('<w:pStyle w:val="$style"/>');
      if (rtl) body.write('<w:bidi/>');
      body.write('</w:pPr>');
      final all = [if (prefix.isNotEmpty) DocSpan(prefix), ...spans];
      for (final s in all) {
        body.write('<w:r><w:rPr>');
        if (s.bold) body.write('<w:b/>');
        if (s.italic) body.write('<w:i/>');
        if (s.underline) body.write('<w:u w:val="single"/>');
        if (s.strike) body.write('<w:strike/>');
        if (s.code) body.write('<w:rFonts w:ascii="Consolas" w:hAnsi="Consolas"/>');
        if (rtl) body.write('<w:rtl/>');
        body.write('</w:rPr><w:t xml:space="preserve">${_xml(s.text)}</w:t></w:r>');
      }
      body.write('</w:p>');
    }

    void attachment(ExportFile f) {
      final image = f.image;
      if (image == null) return para([DocSpan(f.name, underline: true)], prefix: '• ');
      media.add(image);
      final id = media.length;
      // English Metric Units: 9525 per pixel, capped to the text width.
      const maxWidth = 6120000, maxHeight = 7200000;
      final fit = [1.0, maxWidth / (image.width * 9525), maxHeight / (image.height * 9525)].reduce(math.min);
      final cx = (image.width * 9525 * fit).round(), cy = (image.height * 9525 * fit).round();
      final name = _xml(f.name);
      body.write(
        '<w:p><w:r><w:drawing><wp:inline distT="0" distB="0" distL="0" distR="0">'
        '<wp:extent cx="$cx" cy="$cy"/><wp:docPr id="$id" name="$name" descr="$name"/>'
        '<a:graphic><a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/picture">'
        '<pic:pic><pic:nvPicPr><pic:cNvPr id="$id" name="$name"/><pic:cNvPicPr/></pic:nvPicPr>'
        '<pic:blipFill><a:blip r:embed="rIdImg$id"/><a:stretch><a:fillRect/></a:stretch></pic:blipFill>'
        '<pic:spPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="$cx" cy="$cy"/></a:xfrm>'
        '<a:prstGeom prst="rect"><a:avLst/></a:prstGeom></pic:spPr></pic:pic>'
        '</a:graphicData></a:graphic></wp:inline></w:drawing></w:r></w:p>',
      );
    }

    void table(NoteTable t, {required bool rtl}) {
      const border = 'w:val="single" w:sz="4" w:space="0" w:color="B8B2CC"';
      body
        ..write('<w:tbl><w:tblPr>${rtl ? '<w:bidiVisual/>' : ''}<w:tblW w:w="5000" w:type="pct"/><w:tblBorders>')
        ..write(
          [
            for (final s in ['top', 'left', 'bottom', 'right', 'insideH', 'insideV']) '<w:$s $border/>',
          ].join(),
        )
        ..write('</w:tblBorders></w:tblPr><w:tblGrid>${'<w:gridCol/>' * t.columns}</w:tblGrid>');
      for (final (i, row) in t.rows.indexed) {
        body.write('<w:tr>${i == 0 ? '<w:trPr><w:tblHeader/></w:trPr>' : ''}');
        for (final cell in row) {
          body.write('<w:tc><w:tcPr><w:tcW w:w="${5000 ~/ t.columns}" w:type="pct"/></w:tcPr>');
          para([DocSpan(cell, bold: i == 0)], rtl: DocLine([DocSpan(cell)]).isRtl || (rtl && !_latin.hasMatch(cell)));
          body.write('</w:tc>');
        }
        body.write('</w:tr>');
      }
      // Word needs a paragraph between two tables and after the last one.
      body.write('</w:tbl><w:p/>');
    }

    if (note.title.trim().isNotEmpty) {
      para([DocSpan(note.title.trim())], style: 'Title', rtl: DocLine([DocSpan(note.title)]).isRtl);
    }
    var n = 0;
    final lines = parseDelta(note.body, note.plainText);
    for (final l in lines) {
      if (l.attachmentId != null) {
        if (_file(l, files) case final f?) attachment(f);
        continue;
      }
      if (l.table case final t?) {
        table(t, rtl: l.isRtl);
        continue;
      }
      n = l.list == 'ordered' ? n + 1 : 0;
      para(
        l.spans,
        style: l.header != null ? 'Heading${l.header}' : (l.quote ? 'Quote' : null),
        rtl: l.isRtl,
        prefix: _bullet(l, n),
      );
    }

    _below(lines, files).forEach(attachment);

    const ct =
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
        '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '<Default Extension="png" ContentType="image/png"/>'
        '<Default Extension="jpeg" ContentType="image/jpeg"/>'
        '<Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>'
        '<Override PartName="/word/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/>'
        '</Types>';
    const rels =
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>'
        '</Relationships>';
    final docRels =
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
        '${[for (var i = 1; i <= media.length; i++) '<Relationship Id="rIdImg$i" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" Target="media/image$i.${media[i - 1].extension}"/>'].join()}'
        '</Relationships>';
    String style(String id, String name, int halfPts, {bool bold = true}) =>
        '<w:style w:type="paragraph" w:styleId="$id"><w:name w:val="$name"/><w:basedOn w:val="Normal"/>'
        '<w:pPr><w:spacing w:before="240" w:after="120"/></w:pPr>'
        '<w:rPr>${bold ? '<w:b/>' : ''}<w:sz w:val="$halfPts"/></w:rPr></w:style>';
    final styles =
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
        '<w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/>'
        '<w:pPr><w:spacing w:after="80"/></w:pPr><w:rPr><w:sz w:val="22"/></w:rPr></w:style>'
        '${style('Title', 'Title', 44)}${style('Heading1', 'heading 1', 32)}${style('Heading2', 'heading 2', 28)}'
        '${style('Heading3', 'heading 3', 24)}${style('Quote', 'Quote', 22, bold: false)}'
        '</w:styles>';
    final document =
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" '
        'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" '
        'xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing" '
        'xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" '
        'xmlns:pic="http://schemas.openxmlformats.org/drawingml/2006/picture">'
        '<w:body>$body<w:sectPr><w:pgSz w:w="11906" w:h="16838"/>'
        '<w:pgMar w:top="1134" w:right="1134" w:bottom="1134" w:left="1134" w:header="0" w:footer="0" w:gutter="0"/>'
        '</w:sectPr></w:body></w:document>';
    final archive = Archive()
      ..add(ArchiveFile.string('[Content_Types].xml', ct))
      ..add(ArchiveFile.string('_rels/.rels', rels))
      ..add(ArchiveFile.string('word/_rels/document.xml.rels', docRels))
      ..add(ArchiveFile.string('word/document.xml', document))
      ..add(ArchiveFile.string('word/styles.xml', styles));
    for (var i = 0; i < media.length; i++) {
      archive.add(ArchiveFile.bytes('word/media/image${i + 1}.${media[i].extension}', media[i].bytes));
    }
    return ZipEncoder().encode(archive);
  }

  static String fileStem(Note note) {
    // A slash in a title is punctuation, not a folder.
    final title = note.title.trim().replaceAll(RegExp(r'[/\\]'), '-');
    final name = FileStorage.sanitizeFileName(title.isEmpty ? 'Note' : title);
    return name.length > 80 ? name.substring(0, 80).trimRight() : name;
  }

  static String sourceFileName(Note note, {String? stem}) {
    final ext = languageById(note.codeLanguage).extension;
    final name = stem ?? fileStem(note);
    return name.toLowerCase().endsWith('.$ext') ? name : '$name.$ext';
  }

  /// The source of a code note, byte for byte.
  static Future<File> writeSource(Note note, FileStorage storage) async =>
      File(p.join((await storage.exportsDir()).path, sourceFileName(note))).writeAsString(note.plainText);

  /// A PDF is built in memory, so there is a limit to what goes inside it.
  static const embedLimit = 48 * 1024 * 1024;

  /// Whether [files] go into one document of format [f]: a PDF takes any
  /// file, as long as they aren't too big for it. The other formats show the
  /// pictures or name the files.
  static bool fitsInOne(NoteExportFormat f, List<ExportFile> files) =>
      f != NoteExportFormat.pdf ||
      files.where((x) => x.image == null).fold(0, (sum, x) => sum + x.file.lengthSync()) <= embedLimit;

  /// Writes the export to the app's exports folder and returns the file: the
  /// document alone, holding what its format can hold, or with [separate] a
  /// zip with the document and the original files under `attachments/`.
  /// Nothing half written stays behind.
  static Future<File> write(
    Note note,
    NoteExportFormat f,
    FileStorage storage, {
    List<ExportFile> files = const [],
    bool separate = false,
  }) async {
    final dir = await storage.exportsDir();
    final stem = fileStem(note);
    final package = f == NoteExportFormat.package;
    final name = '$stem.${package ? NoteExportFormat.md.name : f.name}';
    final zipped = package || (separate && files.isNotEmpty);
    final out = File(p.join(dir.path, zipped ? '$stem.zip' : name));
    try {
      final bytes = switch (f) {
        NoteExportFormat.txt => utf8.encode(toText(note, files: files)),
        NoteExportFormat.md || NoteExportFormat.package => utf8.encode(toMarkdown(note, files: files, linked: zipped)),
        NoteExportFormat.pdf => await toPdf(note, files: files, embed: !zipped),
        NoteExportFormat.docx => toDocx(note, files: files),
      };
      if (!zipped) return await out.writeAsBytes(bytes, flush: true);
      return await NotePackage.write(
        out,
        note: note,
        documentName: name,
        document: bytes,
        files: files,
        importable: package,
      );
    } catch (_) {
      if (await out.exists()) await out.delete();
      rethrow;
    }
  }
}
