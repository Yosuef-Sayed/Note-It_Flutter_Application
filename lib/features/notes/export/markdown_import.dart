import 'dart:convert';

import '../../../domain/entities/note_table.dart';

/// Turns Markdown into the editor's rich text. Covers what notes can hold
/// (headings, lists, checklists, quotes, tables, code, bold, italic, strike,
/// inline code); anything else stays as the text the author wrote.
abstract final class MarkdownImport {
  static final _frontMatter = RegExp(r'^---\n[\s\S]*?\n---\n');
  static final _heading = RegExp(r'^(#{1,6})\s+(.*?)\s*#*$');
  static final _check = RegExp(r'^\s*[-*+]\s+\[([ xX])\]\s+(.*)$');
  static final _bullet = RegExp(r'^\s*[-*+•]\s+(.*)$');
  static final _ordered = RegExp(r'^\s*\d{1,9}[.)]\s+(.*)$');
  static final _quote = RegExp(r'^\s*>\s?(.*)$');
  static final _fence = RegExp(r'^\s*(```|~~~)');
  static final _inline = RegExp(
    r'(`+)(.+?)\1|\*\*\*(\S(?:.*?\S)?)\*\*\*|\*\*(\S(?:.*?\S)?)\*\*|~~(\S(?:.*?\S)?)~~|\*(\S(?:.*?\S)?)\*',
  );

  /// The title is the opening heading, or null when the text has none.
  static ({String? title, String body, String plainText}) parse(String source) {
    final lines = source.replaceAll('\r\n', '\n').replaceFirst(_frontMatter, '').trim().split('\n');
    String? title;
    if (_heading.firstMatch(lines.first) case final m? when m[1]!.length == 1) {
      title = _plain(m[2]!);
      lines.removeAt(0);
      while (lines.isNotEmpty && lines.first.trim().isEmpty) {
        lines.removeAt(0);
      }
    }
    final ops = <Map<String, Object?>>[];
    final plain = StringBuffer();
    void line(String text, [Map<String, Object?>? block, bool raw = false]) {
      for (final (run, style) in raw ? [(text, const <String, Object?>{})] : _spans(text)) {
        if (run.isEmpty) continue;
        ops.add({'insert': run, if (style.isNotEmpty) 'attributes': style});
        plain.write(run);
      }
      ops.add({'insert': '\n', 'attributes': ?block});
      plain.write('\n');
    }

    var code = false;
    for (var i = 0; i < lines.length; i++) {
      final l = lines[i];
      if (!code) {
        if (NoteTable.markdownAt(lines, i) case (final table, final next)?) {
          ops
            ..add({
              'insert': {NoteTable.embedType: table.encode()},
            })
            ..add({'insert': '\n'});
          plain.writeln(table.text);
          i = next - 1;
          continue;
        }
      }
      if (_fence.hasMatch(l)) {
        code = !code;
      } else if (code) {
        line(l, const {'code-block': true}, true);
      } else if (_heading.firstMatch(l) case final m?) {
        // Exports nest headings under the title; undo that.
        final level = m[1]!.length - (title == null ? 0 : 1);
        line(m[2]!, {'header': level.clamp(1, 3)});
      } else if (_check.firstMatch(l) case final m?) {
        line(m[2]!, {'list': m[1] == ' ' ? 'unchecked' : 'checked'});
      } else if (_bullet.firstMatch(l) case final m?) {
        line(m[1]!, const {'list': 'bullet'});
      } else if (_ordered.firstMatch(l) case final m?) {
        line(m[1]!, const {'list': 'ordered'});
      } else if (_quote.firstMatch(l) case final m?) {
        line(m[1]!, const {'blockquote': true});
      } else {
        line(l);
      }
    }
    if (ops.isEmpty) ops.add({'insert': '\n'});
    return (title: title, body: jsonEncode(ops), plainText: plain.toString().trimRight());
  }

  static String _plain(String s) => _spans(s).map((e) => e.$1).join();

  static List<(String, Map<String, Object?>)> _spans(String s, [Map<String, Object?> style = const {}]) {
    final out = <(String, Map<String, Object?>)>[];
    var at = 0;
    for (final m in _inline.allMatches(s)) {
      if (m.start > at) out.add((s.substring(at, m.start), style));
      if (m[2] != null) {
        out.add((m[2]!, {...style, 'code': true}));
      } else if (m[3] != null) {
        out.addAll(_spans(m[3]!, {...style, 'bold': true, 'italic': true}));
      } else if (m[4] != null) {
        out.addAll(_spans(m[4]!, {...style, 'bold': true}));
      } else if (m[5] != null) {
        out.addAll(_spans(m[5]!, {...style, 'strike': true}));
      } else {
        out.addAll(_spans(m[6]!, {...style, 'italic': true}));
      }
      at = m.end;
    }
    if (at < s.length) out.add((s.substring(at), style));
    return out;
  }
}
