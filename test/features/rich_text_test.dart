import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as q;
import 'package:flutter_test/flutter_test.dart';
import 'package:note_it/domain/entities/entities.dart';
import 'package:note_it/features/notes/export/markdown_import.dart';
import 'package:note_it/features/notes/rich_text.dart';

q.QuillController _open(String markdown) => q.QuillController(
  document: q.Document.fromJson(jsonDecode(MarkdownImport.parse(markdown).body) as List),
  selection: const TextSelection.collapsed(offset: 0),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every paragraph gets its own direction, inside lists too', () {
    final c = _open('Intro\n- لبن وعيش\n- Eggs\n- جبنة\n\nنهاية')..directAllLines();
    final rtl = <String>[];
    var line = '';
    for (final op in c.document.toDelta().toJson().cast<Map<dynamic, dynamic>>()) {
      for (final ch in (op['insert'] as String).split('')) {
        if (ch != '\n') {
          line += ch;
          continue;
        }
        if ((op['attributes'] as Map?)?['direction'] == 'rtl') rtl.add(line);
        line = '';
      }
    }
    expect(rtl, ['لبن وعيش', 'جبنة', 'نهاية']);
    expect(c.fullText, 'Intro\nلبن وعيش\nEggs\nجبنة\n\nنهاية');
  });

  test('a table can be changed and taken out without touching the text', () {
    final c = _open('Before\n\n| a | b |\n|---|---|\n| 1 | 2 |\n\nAfter');
    final at = c.document.toPlainText().indexOf('\uFFFC');
    c.updateTable(
      at,
      NoteTable([
        ['x', 'y'],
      ]),
    );
    expect(c.fullText, contains('x\ty'));
    c.updateTable(at, null);
    expect(c.fullText, startsWith('Before'));
    expect(c.fullText, endsWith('After'));
    expect(c.fullText, isNot(contains('x')));
  });
}
