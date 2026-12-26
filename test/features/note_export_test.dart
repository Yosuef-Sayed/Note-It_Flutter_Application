import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:note_it/domain/entities/entities.dart';
import 'package:note_it/features/notes/note_export.dart';

Note note(List<Map<String, Object?>> ops, {String title = 'Plan'}) => Note(
  id: 'n',
  title: title,
  body: jsonEncode(ops),
  plainText: '',
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

void main() {
  final ops = [
    {'insert': 'Goals'},
    {
      'insert': '\n',
      'attributes': {'header': 1},
    },
    {'insert': 'Ship '},
    {
      'insert': 'v2',
      'attributes': {'bold': true},
    },
    {
      'insert': '\n',
      'attributes': {'list': 'bullet'},
    },
    {'insert': 'Write tests'},
    {
      'insert': '\n',
      'attributes': {'list': 'checked'},
    },
    {'insert': 'مراجعة الكود'},
    {
      'insert': '\n',
      'attributes': {'list': 'unchecked'},
    },
    {'insert': '\n'},
  ];

  test('delta parses into styled lines', () {
    final lines = parseDelta(note(ops).body, '');
    expect(lines.map((l) => l.text), ['Goals', 'Ship v2', 'Write tests', 'مراجعة الكود']);
    expect(lines[0].header, 1);
    expect(lines[1].spans[1].bold, isTrue);
    expect(lines[3].isRtl, isTrue);
  });

  test('markdown keeps headings, emphasis and checklists', () {
    expect(
      NoteExporter.toMarkdown(note(ops)),
      '# Plan\n\n## Goals\n- Ship **v2**\n- [x] Write tests\n- [ ] مراجعة الكود',
    );
  });

  test('plain text uses readable bullets', () {
    expect(NoteExporter.toText(note(ops)), 'Plan\n\nGoals\n• Ship v2\n☑ Write tests\n☐ مراجعة الكود');
  });

  test('falls back to plain text for notes without rich content', () {
    final n = Note(
      id: 'n',
      title: '',
      body: '',
      plainText: 'a\nb',
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );
    expect(NoteExporter.toText(n), 'a\nb');
  });

  test('docx is a valid zip with escaped, RTL-aware paragraphs', () {
    final bytes = NoteExporter.toDocx(
      note([
        ...ops.take(8),
        {'insert': 'a < b & c'},
        {'insert': '\n'},
      ]),
    );
    final zip = ZipDecoder().decodeBytes(bytes);
    final doc = utf8.decode(zip.findFile('word/document.xml')!.content as List<int>);
    expect(zip.findFile('[Content_Types].xml'), isNotNull);
    expect(doc, contains('<w:pStyle w:val="Heading1"/>'));
    expect(doc, contains('<w:bidi/>'));
    expect(doc, contains('a &lt; b &amp; c'));
    expect(doc, contains('<w:b/>'));
  });
}
