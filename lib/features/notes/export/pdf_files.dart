// The library's own attachments are text with Latin names only.
// ignore_for_file: implementation_imports
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/src/pdf/format/array.dart';
import 'package:pdf/src/pdf/format/dict.dart';
import 'package:pdf/src/pdf/format/num.dart';
import 'package:pdf/src/pdf/format/string.dart';
import 'package:pdf/src/pdf/obj/object.dart';
import 'package:pdf/src/pdf/obj/object_stream.dart';

/// Puts files inside a PDF (ISO 32000, 7.11.4). Readers list them in their
/// attachments panel, from where they are opened or saved.
void embedFiles(PdfDocument doc, List<({String name, String mime, Uint8List bytes})> files) {
  if (files.isEmpty) return;
  final specs = <(String, PdfObject)>[];
  for (final f in files) {
    final data = PdfObjectStream(doc, type: '/EmbeddedFile', isBinary: true)..buf.putBytes(f.bytes);
    data.params['/Subtype'] = PdfName('/${f.mime.replaceAll('/', '#2F')}');
    data.params['/Params'] = PdfDict.values({'/Size': PdfNum(f.bytes.length)});
    specs.add((
      f.name,
      PdfObject<PdfDict>(
        doc,
        params: PdfDict.values({
          '/Type': const PdfName('/Filespec'),
          '/F': PdfString.fromString(f.name),
          '/UF': PdfString.fromString(f.name),
          '/EF': PdfDict.values({'/F': data.ref(), '/UF': data.ref()}),
        }),
      ),
    ));
  }
  // A name tree is sorted by its keys. Numbered ones keep the note's order.
  final names = PdfArray();
  for (final (i, (_, spec)) in specs.indexed) {
    names
      ..add(PdfString.fromString('${i + 1}'.padLeft(5, '0')))
      ..add(spec.ref());
  }
  doc.pdfNames.params['/EmbeddedFiles'] = PdfDict.values({'/Names': names});
}
