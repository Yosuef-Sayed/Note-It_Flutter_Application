import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/services/file_storage.dart';
import '../../domain/entities/entities.dart';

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
  const DocLine(this.spans, {this.header, this.list, this.quote = false, this.codeBlock = false});
  final List<DocSpan> spans;
  final int? header; // 1..3
  final String? list; // bullet | ordered | checked | unchecked
  final bool quote;
  final bool codeBlock;

  String get text => spans.map((s) => s.text).join();
  bool get isRtl => RegExp(r'[\u0600-\u06FF]').hasMatch(text) && _arabicShare(text) >= 0.3;
  static double _arabicShare(String s) {
    final letters = s.runes.where((r) => (r >= 0x41 && r <= 0x7A) || (r >= 0x0600 && r <= 0x06FF)).toList();
    if (letters.isEmpty) return 0;
    return letters.where((r) => r >= 0x0600).length / letters.length;
  }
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
  for (final op in ops) {
    if (op is! Map) continue;
    final ins = op['insert'];
    final a = (op['attributes'] as Map?) ?? const {};
    if (ins is! String) continue; // embeds (images etc.) are not text
    final parts = ins.split('\n');
    for (var i = 0; i < parts.length; i++) {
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
          ),
        );
        spans = <DocSpan>[];
      }
    }
  }
  if (spans.isNotEmpty) lines.add(DocLine(spans));
  // Drop the trailing empty line Quill always keeps.
  while (lines.isNotEmpty && lines.last.text.isEmpty && lines.last.list == null) {
    lines.removeLast();
  }
  return lines;
}

enum NoteExportFormat { txt, md, pdf, docx }

abstract final class NoteExporter {
  static String _bullet(DocLine l, int n) => switch (l.list) {
    'bullet' => '• ',
    'ordered' => '$n. ',
    'checked' => '☑ ',
    'unchecked' => '☐ ',
    _ => '',
  };

  static String toText(Note note) {
    final b = StringBuffer();
    if (note.title.trim().isNotEmpty)
      b
        ..writeln(note.title.trim())
        ..writeln();
    var n = 0;
    for (final l in parseDelta(note.body, note.plainText)) {
      n = l.list == 'ordered' ? n + 1 : 0;
      b.writeln('${_bullet(l, n)}${l.text}');
    }
    return b.toString().trimRight();
  }

  static String toMarkdown(Note note) {
    String inline(DocSpan s) {
      if (s.text.trim().isEmpty) return s.text;
      var t = s.text;
      if (s.code) return '`$t`';
      if (s.strike) t = '~~$t~~';
      if (s.italic) t = '*$t*';
      if (s.bold) t = '**$t**';
      return t;
    }

    final b = StringBuffer();
    if (note.title.trim().isNotEmpty)
      b
        ..writeln('# ${note.title.trim()}')
        ..writeln();
    var n = 0;
    var inCode = false;
    for (final l in parseDelta(note.body, note.plainText)) {
      if (l.codeBlock != inCode) {
        b.writeln('```');
        inCode = l.codeBlock;
      }
      if (inCode) {
        b.writeln(l.text);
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
      b.writeln('$prefix${l.spans.map(inline).join()}');
    }
    if (inCode) b.writeln('```');
    return b.toString().trimRight();
  }

  static Future<List<int>> toPdf(Note note) async {
    final font = pw.Font.ttf(await rootBundle.load('assets/fonts/ReadexPro-Variable.ttf'));
    final doc = pw.Document(title: note.title, creator: 'Note It!');
    final lines = parseDelta(note.body, note.plainText);
    final base = pw.TextStyle(font: font, fontSize: 11.5, lineSpacing: 3, fontFallback: [pw.Font.helvetica()]);
    var n = 0;
    final widgets = <pw.Widget>[
      if (note.title.trim().isNotEmpty)
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 12),
          child: pw.Text(
            note.title.trim(),
            style: base.copyWith(fontSize: 22),
            textDirection: DocLine([DocSpan(note.title)]).isRtl ? pw.TextDirection.rtl : pw.TextDirection.ltr,
          ),
        ),
    ];
    for (final l in lines) {
      n = l.list == 'ordered' ? n + 1 : 0;
      final rtl = l.isRtl;
      final style = l.header != null ? base.copyWith(fontSize: 20 - l.header! * 2.5) : base;
      final text = pw.RichText(
        textDirection: rtl ? pw.TextDirection.rtl : pw.TextDirection.ltr,
        text: pw.TextSpan(
          style: style,
          children: [
            if (l.list != null) pw.TextSpan(text: _bullet(l, n)),
            for (final s in l.spans)
              pw.TextSpan(
                text: s.text,
                style: pw.TextStyle(
                  color: s.code ? PdfColors.blueGrey800 : null,
                  decoration: s.underline
                      ? pw.TextDecoration.underline
                      : (s.strike ? pw.TextDecoration.lineThrough : null),
                  background: s.code ? const pw.BoxDecoration(color: PdfColors.grey200) : null,
                ),
              ),
          ],
        ),
      );
      widgets.add(
        pw.Padding(
          padding: pw.EdgeInsets.only(bottom: l.header != null ? 6 : 3, top: l.header != null ? 8 : 0),
          child: l.quote || l.codeBlock
              ? pw.Container(
                  padding: const pw.EdgeInsets.all(6),
                  decoration: pw.BoxDecoration(
                    color: l.codeBlock ? PdfColors.grey100 : null,
                    border: l.quote ? const pw.Border(left: pw.BorderSide(color: PdfColors.grey400, width: 2)) : null,
                  ),
                  child: text,
                )
              : text,
        ),
      );
    }
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(48),
        build: (_) => widgets,
        footer: (c) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text(
            '${c.pageNumber} / ${c.pagesCount}',
            style: base.copyWith(fontSize: 8, color: PdfColors.grey600),
          ),
        ),
      ),
    );
    return doc.save();
  }

  static String _xml(String s) =>
      s.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;');

  /// Minimal, standards-compliant WordprocessingML (opens in Word, Google
  /// Docs, LibreOffice, Pages). Headings use built-in heading styles; Arabic
  /// paragraphs are marked right-to-left.
  static List<int> toDocx(Note note) {
    final body = StringBuffer();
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

    if (note.title.trim().isNotEmpty) {
      para([DocSpan(note.title.trim())], style: 'Title', rtl: DocLine([DocSpan(note.title)]).isRtl);
    }
    var n = 0;
    for (final l in parseDelta(note.body, note.plainText)) {
      n = l.list == 'ordered' ? n + 1 : 0;
      para(
        l.spans,
        style: l.header != null ? 'Heading${l.header}' : (l.quote ? 'Quote' : null),
        rtl: l.isRtl,
        prefix: _bullet(l, n),
      );
    }

    const ct =
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
        '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '<Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>'
        '<Override PartName="/word/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/>'
        '</Types>';
    const rels =
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>'
        '</Relationships>';
    const docRels =
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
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
        '<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
        '<w:body>$body<w:sectPr><w:pgSz w:w="11906" w:h="16838"/>'
        '<w:pgMar w:top="1134" w:right="1134" w:bottom="1134" w:left="1134" w:header="0" w:footer="0" w:gutter="0"/>'
        '</w:sectPr></w:body></w:document>';
    final archive = Archive()
      ..add(ArchiveFile.string('[Content_Types].xml', ct))
      ..add(ArchiveFile.string('_rels/.rels', rels))
      ..add(ArchiveFile.string('word/_rels/document.xml.rels', docRels))
      ..add(ArchiveFile.string('word/document.xml', document))
      ..add(ArchiveFile.string('word/styles.xml', styles));
    return ZipEncoder().encode(archive);
  }

  /// Writes the export to the app's exports folder and returns the file.
  static Future<File> write(Note note, NoteExportFormat f, FileStorage storage) async {
    final dir = await storage.exportsDir();
    var name = FileStorage.sanitizeFileName(note.title.trim().isEmpty ? 'Note' : note.title.trim());
    if (name.length > 80) name = name.substring(0, 80);
    final file = File(p.join(dir.path, '$name.${f.name}'));
    switch (f) {
      case NoteExportFormat.txt:
        await file.writeAsString(toText(note));
      case NoteExportFormat.md:
        await file.writeAsString(toMarkdown(note));
      case NoteExportFormat.pdf:
        await file.writeAsBytes(await toPdf(note));
      case NoteExportFormat.docx:
        await file.writeAsBytes(toDocx(note));
    }
    return file;
  }
}
