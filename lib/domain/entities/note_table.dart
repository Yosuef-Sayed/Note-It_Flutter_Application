import 'dart:convert';

/// A table inside a note: rows of plain text cells, the first row being the
/// heading. Kept in the note's text as one block, like an attachment.
class NoteTable {
  NoteTable._(this.rows);

  /// Squares [rows] off to the same number of cells, within the limits.
  factory NoteTable(List<List<String>> rows) {
    final kept = rows.take(maxRows).toList();
    var columns = 1;
    for (final r in kept) {
      if (r.length > columns) columns = r.length;
    }
    if (columns > maxColumns) columns = maxColumns;
    return NoteTable._([
      for (final r in kept.isEmpty ? [const <String>[]] : kept)
        [for (var c = 0; c < columns; c++) c < r.length ? _clean(r[c]) : ''],
    ]);
  }

  /// The key of the block in the note's rich text.
  static const embedType = 'table';
  static const maxRows = 200, maxColumns = 12, maxCell = 2000;

  final List<List<String>> rows;

  int get columns => rows.first.length;
  bool get isEmpty => rows.every((r) => r.every((c) => c.isEmpty));

  /// One line for each row: what search finds and plain text shows.
  String get text => rows.map((r) => r.join('\t').trimRight()).join('\n');

  String encode() => jsonEncode(rows);

  static NoteTable? decode(Object? data) {
    if (data is! String) return null;
    try {
      final rows = jsonDecode(data);
      if (rows is! List || rows.isEmpty) return null;
      return NoteTable([
        for (final r in rows)
          if (r is List) [for (final c in r) '$c'],
      ]);
    } on FormatException {
      return null;
    }
  }

  static String _clean(String s) {
    final one = s.replaceAll(RegExp(r'\s+'), ' ').trim();
    return one.length > maxCell ? one.substring(0, maxCell) : one;
  }

  // ------------------------------------------------------------- Markdown

  String toMarkdown() {
    String row(List<String> cells) => '| ${cells.map((c) => c.replaceAll('|', r'\|')).join(' | ')} |';
    return [row(rows.first), '|${' --- |' * columns}', for (final r in rows.skip(1)) row(r)].join('\n');
  }

  static final _rule = RegExp(r'^\s*\|?\s*:?-+:?\s*(\|\s*:?-+:?\s*)*\|?\s*$');
  static bool _isRow(String l) => l.trimLeft().startsWith('|') && l.trimRight().length > 1;

  static List<String> _cells(String line) {
    var s = line.trim();
    if (s.startsWith('|')) s = s.substring(1);
    if (s.endsWith('|') && !s.endsWith(r'\|')) s = s.substring(0, s.length - 1);
    return [for (final c in s.split(RegExp(r'(?<!\\)\|'))) c.replaceAll(r'\|', '|').trim()];
  }

  /// Reads the Markdown table starting at [start]; null when there is none.
  /// Returns the line after it.
  static (NoteTable, int)? markdownAt(List<String> lines, int start) {
    if (!_isRow(lines[start]) || start + 1 >= lines.length) return null;
    if (!_rule.hasMatch(lines[start + 1]) || !lines[start + 1].contains('-')) return null;
    final rows = [_cells(lines[start])];
    var i = start + 2;
    while (i < lines.length && _isRow(lines[i])) {
      rows.add(_cells(lines[i++]));
    }
    return (NoteTable(rows), i);
  }

  static final _htmlTable = RegExp(r'<table[^>]*>(.*?)(?:</table>|$)', caseSensitive: false, dotAll: true);
  static final _htmlRow = RegExp(r'<tr[^>]*>(.*?)(?=</tr>|<tr|$)', caseSensitive: false, dotAll: true);
  static final _htmlCell = RegExp(
    r'<t[hd]([^>]*)>(.*?)(?=</t[hd]>|<t[hd]|</tr>|$)',
    caseSensitive: false,
    dotAll: true,
  );
  static final _span = RegExp(r'colspan\s*=\s*"?(\d+)', caseSensitive: false);

  /// Rewrites the HTML tables in [text], as the scanner's models and some web
  /// pages write them, as Markdown tables.
  static String htmlToMarkdown(String text) => text.replaceAllMapped(_htmlTable, (t) {
    final rows = [
      for (final r in _htmlRow.allMatches(t[1]!))
        [
          for (final c in _htmlCell.allMatches(r[1]!)) ...[
            _unescape(c[2]!),
            // A wide cell stands above several columns.
            for (var k = 1; k < (int.tryParse(_span.firstMatch(c[1]!)?[1] ?? '') ?? 1).clamp(1, maxColumns); k++) '',
          ],
        ],
    ]..removeWhere((r) => r.isEmpty);
    return rows.isEmpty ? '' : '\n${NoteTable(rows).toMarkdown()}\n';
  });

  static String _unescape(String s) => s
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), ' ')
      .replaceAll(RegExp('<[^>]*>'), '')
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&amp;', '&');
}
