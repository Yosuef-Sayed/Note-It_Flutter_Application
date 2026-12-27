import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart' show TextPainter, TextStyle;
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart' show Characters, TextDirection;
import 'package:flutter/widgets.dart' as fw show TextSpan;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:vector_math/vector_math_64.dart' show Matrix4;

import '../../../domain/entities/note_table.dart';
import '../note_export.dart';
import 'pdf_bidi.dart';

/// Lays out note paragraphs for PDF: Arabic joining, mixed-direction lines,
/// inline styles, list markers, and emoji (drawn as small pictures, since no
/// embedded font has them). Produces one widget per line, so long paragraphs
/// flow across pages.
class PdfLayout {
  PdfLayout._(this._doc, this._regular, this._bold, this._mono);
  final pw.Document _doc;
  final PdfFont _regular, _bold, _mono;
  final _pictures = <String, PdfImage?>{};

  static Future<PdfLayout> load(pw.Document doc) async {
    final context = pw.Context(document: doc.document);
    Future<PdfFont> font(String name) async =>
        pw.Font.ttf(await rootBundle.load('assets/fonts/$name.ttf')).getFont(context);
    return PdfLayout._(
      doc,
      await font('ReadexPdf-Regular'),
      await font('ReadexPdf-Bold'),
      pw.Font.courier().getFont(context),
    );
  }

  static const ink = PdfColor.fromInt(0xFF1B1726);
  static const soft = PdfColor.fromInt(0xFF6B6580);
  static const accent = PdfColor.fromInt(0xFF5B4CF0);
  static const _picture = 0xFFFC; // stands for an emoji while ordering

  PdfFont _fontFor(DocSpan s, DocLine l, int rune) {
    if ((s.code || l.codeBlock) && rune < 0x7F) return _mono;
    return s.bold || l.header != null ? _bold : _regular;
  }

  bool _hasGlyph(int rune) => _regular.isRuneSupported(rune);

  /// Breaks [line] to [width] and returns its lines, top to bottom.
  Future<List<pw.Widget>> paragraph(DocLine line, double width, {double size = 11.5, int number = 0}) async {
    // Code reads left to right whatever its comments say.
    final rtl = !line.codeBlock && line.isRtl;
    final fontSize = switch (line.header) {
      1 => 19.0,
      2 => 16.0,
      3 => 13.5,
      _ => line.codeBlock ? 9.5 : size,
    };

    // Logical text with the style of every character. Characters the font
    // can't draw become a picture; invisible direction marks are dropped.
    final text = <int>[], spans = <DocSpan>[];
    final pictures = <int, PdfImage>{};
    for (final s in line.spans) {
      for (final cluster in Characters(s.text)) {
        final runes = cluster.runes.where((r) => !_invisible(r)).toList();
        final known = runes.every((r) => _hasGlyph(r) || isArabicMark(r) || r == 0x09);
        if (known) {
          for (final r in runes) {
            text.add(r == 0x09 ? 0x20 : r);
            spans.add(s);
          }
        } else if (await _draw(cluster) case final image?) {
          pictures[text.length] = image;
          text.add(_picture);
          spans.add(s);
        }
      }
    }

    final glyphs = shapeArabic(text);
    resolveLevels(glyphs, rtl: rtl);
    double widthOf(Glyph g) {
      if (g.rune == _picture) return fontSize * 1.25;
      final font = _fontFor(spans[g.index], line, g.rune);
      return font.stringMetrics(String.fromCharCode(g.rune)).advanceWidth * fontSize;
    }

    final marker = line.list != null;
    final indent = marker ? 18.0 : (line.quote ? 12.0 : (line.codeBlock ? 8.0 : 0.0));
    final available = width - indent - (line.codeBlock ? 8 : 0);

    // Greedy line breaking in reading order; a word longer than the line is
    // split where it overflows.
    final lines = <List<Glyph>>[];
    var current = <Glyph>[];
    var used = 0.0, lastSpace = -1;
    for (final g in glyphs) {
      final w = widthOf(g);
      if (used + w > available && current.isNotEmpty && g.rune != 0x20) {
        if (lastSpace > 0) {
          lines.add(current.sublist(0, lastSpace));
          current = current.sublist(lastSpace + 1);
        } else {
          lines.add(current);
          current = [];
        }
        used = current.fold(0, (sum, x) => sum + widthOf(x));
        lastSpace = current.lastIndexWhere((x) => x.rune == 0x20);
      }
      if (g.rune == 0x20) lastSpace = current.length;
      current.add(g);
      used += w;
    }
    lines.add(current);

    final height = fontSize * 1.6;
    return [
      for (var i = 0; i < lines.length; i++)
        pw.CustomPaint(
          size: PdfPoint(width, height),
          painter: (canvas, box) {
            final order = visualOrder(lines[i], rtl: rtl);
            final lineWidth = order.fold<double>(0, (sum, g) => sum + widthOf(g));
            final base = height * 0.3;
            _background(canvas, line, width, height, rtl);
            if (marker && i == 0) _marker(canvas, line, number, fontSize, base, width, rtl);
            var x = rtl ? width - indent - lineWidth : indent;
            for (final g in order) {
              final w = widthOf(g);
              _glyph(canvas, g, spans[g.index], line, pictures, x, base, w, fontSize);
              x += w;
            }
          },
        ),
    ];
  }

  /// A table as one widget for each row, so a long one flows across pages.
  Future<List<pw.Widget>> table(NoteTable t, double width, {required bool rtl}) async {
    const pad = 5.0, line = pw.BorderSide(color: PdfColor.fromInt(0xFFB8B2CC), width: 0.6);
    // Columns as wide as their text asks for, within reason.
    final want = [
      for (var c = 0; c < t.columns; c++) t.rows.map((r) => r[c].length).fold(4, math.max).clamp(4, 40).toDouble(),
    ];
    final total = want.fold<double>(0, (a, b) => a + b);
    final widths = [for (final w in want) width * w / total];
    final out = <pw.Widget>[];
    for (final (i, row) in t.rows.indexed) {
      final cells = <pw.Widget>[];
      for (var c = 0; c < t.columns; c++) {
        final text = DocLine([
          DocSpan(row[c], bold: i == 0),
        ], rtl: rtl && !row[c].contains(RegExp('[A-Za-z]')) ? true : null);
        cells.add(
          pw.Container(
            width: widths[c],
            padding: const pw.EdgeInsets.symmetric(horizontal: pad, vertical: 2.5),
            child: pw.Column(children: await paragraph(text, widths[c] - pad * 2, size: 10)),
          ),
        );
      }
      out.add(
        pw.Container(
          decoration: pw.BoxDecoration(
            color: i == 0 ? const PdfColor.fromInt(0xFFF3F1FA) : null,
            border: pw.Border(top: i == 0 ? line : pw.BorderSide.none, bottom: line, left: line, right: line),
          ),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: rtl ? cells.reversed.toList() : cells,
          ),
        ),
      );
    }
    return out;
  }

  void _background(PdfGraphics c, DocLine l, double width, double height, bool rtl) {
    if (l.codeBlock) {
      c
        ..setFillColor(const PdfColor.fromInt(0xFFF3F1FA))
        ..drawRect(0, 0, width, height + 0.5)
        ..fillPath();
    }
    if (l.quote) {
      c
        ..setFillColor(accent)
        ..drawRect(rtl ? width - 2.5 : 0, 0, 2.5, height + 0.5)
        ..fillPath();
    }
  }

  void _marker(PdfGraphics c, DocLine l, int n, double size, double base, double width, bool rtl) {
    final center = rtl ? width - 7 : 7.0;
    final middle = base + size * 0.33;
    switch (l.list) {
      case 'ordered':
        final label = '$n.';
        final w = _regular.stringMetrics(label).advanceWidth * size;
        c
          ..setFillColor(soft)
          ..drawString(_regular, size, rtl ? '.$n' : label, rtl ? width - w : 0, base);
      case 'checked' || 'unchecked':
        final done = l.list == 'checked';
        c
          ..setStrokeColor(done ? accent : soft)
          ..setLineWidth(1)
          ..drawRRect(center - 5, middle - 5, 10, 10, 2.5, 2.5)
          ..strokePath();
        if (done) {
          c
            ..setLineWidth(1.4)
            ..moveTo(center - 2.8, middle - 0.2)
            ..lineTo(center - 0.6, middle - 2.6)
            ..lineTo(center + 3.2, middle + 2.6)
            ..strokePath();
        }
      default:
        c
          ..setFillColor(accent)
          ..drawEllipse(center, middle, 2, 2)
          ..fillPath();
    }
  }

  void _glyph(
    PdfGraphics c,
    Glyph g,
    DocSpan s,
    DocLine l,
    Map<int, PdfImage> pictures,
    double x,
    double base,
    double w,
    double size,
  ) {
    if (pictures[g.index] case final image?) {
      c.drawImage(image, x + size * 0.05, base - size * 0.22, size * 1.15, size * 1.15);
      return;
    }
    if (s.code && !l.codeBlock) {
      c
        ..setFillColor(const PdfColor.fromInt(0xFFEDEAF8))
        ..drawRect(x, base - size * 0.28, w + 0.2, size * 1.2)
        ..fillPath();
    }
    final font = _fontFor(s, l, g.rune);
    c.setFillColor(l.list == 'checked' ? soft : ink);
    if (g.rune != 0x20) {
      if (s.italic) {
        // The font has no italic: slant it, as the app itself does.
        c
          ..saveContext()
          ..setTransform(
            Matrix4.identity()
              ..setEntry(0, 1, 0.21)
              ..setEntry(0, 3, x)
              ..setEntry(1, 3, base),
          )
          ..drawString(font, size, String.fromCharCode(g.rune), 0, 0)
          ..restoreContext();
      } else {
        c.drawString(font, size, String.fromCharCode(g.rune), x, base);
      }
    }
    // Vowel marks have no width of their own: centre them on their letter.
    for (var i = 0; i < g.marks.length; i++) {
      final m = String.fromCharCode(g.marks[i]);
      if (!font.isRuneSupported(g.marks[i])) continue;
      final box = font.stringMetrics(m) * size;
      c.drawString(font, size, m, x + (w - box.width) / 2 - box.left, base + i * size * 0.16);
    }
    if (s.underline || s.strike) {
      c
        ..setStrokeColor(ink)
        ..setLineWidth(0.7)
        ..drawLine(
          x,
          base + (s.strike ? size * 0.28 : -size * 0.14),
          x + w,
          base + (s.strike ? size * 0.28 : -size * 0.14),
        )
        ..strokePath();
    }
  }

  static bool _invisible(int r) =>
      (r >= 0x200B && r <= 0x200F) ||
      (r >= 0x202A && r <= 0x202E) ||
      (r >= 0x2060 && r <= 0x2069) ||
      r == 0xFEFF ||
      r == 0xAD;

  /// Paints one character with the device's own fonts.
  Future<PdfImage?> _draw(String cluster) async {
    if (_pictures.containsKey(cluster)) return _pictures[cluster];
    const side = 96.0;
    final painter = TextPainter(
      text: fw.TextSpan(
        text: cluster,
        style: const TextStyle(fontSize: 76, color: ui.Color(0xFF1B1726)),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final scale = math.min(1.0, side / math.max(painter.width, painter.height));
    canvas
      ..translate((side - painter.width * scale) / 2, (side - painter.height * scale) / 2)
      ..scale(scale);
    painter.paint(canvas, ui.Offset.zero);
    final image = await recorder.endRecording().toImage(side.toInt(), side.toInt());
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    painter.dispose();
    return _pictures[cluster] = png == null ? null : PdfImage.file(_doc.document, bytes: png.buffer.asUint8List());
  }
}
