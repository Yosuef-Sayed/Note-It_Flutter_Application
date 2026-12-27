import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:note_it/domain/entities/entities.dart';
import 'package:note_it/features/notes/export/markdown_import.dart';
import 'package:note_it/features/notes/note_export.dart';

void main() {
  group('reading tables', () {
    test('Markdown, with and without outer bars, escapes and short rows', () {
      final lines =
          r'''
| Item | Price |
|:-----|------:|
| A \| B | 45 |
| قلم |
after'''
              .split('\n');
      final (table, next) = NoteTable.markdownAt(lines, 0)!;
      expect(table.rows, [
        ['Item', 'Price'],
        ['A | B', '45'],
        ['قلم', ''],
      ]);
      expect(lines[next], 'after');
    });

    test('a line with bars is not a table', () {
      expect(NoteTable.markdownAt(['| just | text |', 'more'], 0), isNull);
      expect(NoteTable.markdownAt(['| last line |'], 0), isNull);
    });

    test('HTML, with wide cells, entities and missing end tags', () {
      const html = 'Before<table><tr><th colspan="2">Q &amp; A</th></tr><tr><td>1<br>2<td>x</tr></table>After';
      final md = NoteTable.htmlToMarkdown(html);
      expect(md, contains('| Q & A |  |'));
      expect(md, contains('| 1 2 | x |'));
      expect(md, startsWith('Before\n'));
      expect(md.trimRight(), endsWith('After'));
    });

    test('Markdown written from a table reads back the same', () {
      final table = NoteTable([
        ['a|b', ''],
        ['x', 'مرحبا'],
      ]);
      expect(NoteTable.markdownAt(table.toMarkdown().split('\n'), 0)!.$1.rows, table.rows);
      expect(NoteTable.decode(table.encode())!.rows, table.rows);
    });

    test('damaged data is refused, huge tables are cut', () {
      expect(NoteTable.decode('{"a":1}'), isNull);
      expect(NoteTable.decode('nonsense'), isNull);
      expect(NoteTable.decode(3), isNull);
      final big = NoteTable(List.generate(500, (_) => List.filled(40, 'x')));
      expect((big.rows.length, big.columns), (NoteTable.maxRows, NoteTable.maxColumns));
    });
  });

  group('tables in notes', () {
    final parsed = MarkdownImport.parse('# Prices\n\nBefore\n\n| Item | Price |\n|---|---|\n| قلم | 8 |\n\nAfter');
    final note = Note(
      id: 'n',
      title: 'Prices',
      body: parsed.body,
      plainText: '',
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );

    test('import keeps the table and its text can be searched', () {
      final ops = jsonDecode(parsed.body) as List;
      expect(ops.where((o) => (o as Map)['insert'] is Map), hasLength(1));
      expect(parsed.plainText, contains('قلم'));
      expect(parsed.plainText, contains('After'));
    });

    test('every export has the cells', () async {
      expect(NoteExporter.toText(note), contains('قلم\t8'));
      expect(MarkdownImport.parse(NoteExporter.toMarkdown(note)).body, parsed.body);
      final docx = ZipDecoder().decodeBytes(NoteExporter.toDocx(note));
      final xml = utf8.decode(docx.findFile('word/document.xml')!.content);
      expect(xml, contains('<w:tbl>'));
      expect(xml, contains('قلم'));
      expect('<w:tr>'.allMatches(xml).length + '<w:tr '.allMatches(xml).length, 2);
    });
  });
}
