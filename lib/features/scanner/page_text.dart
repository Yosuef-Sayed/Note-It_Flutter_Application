import '../../domain/entities/entities.dart';
import '../notes/export/markdown_import.dart';

/// Turns what the scanner's model wrote into a note.
abstract final class PageText {
  static final _think = RegExp(r'<think>.*?(</think>|$)', dotAll: true);
  static final _fence = RegExp(r'^\s*```(?:markdown|md|text|html)?\s*\n(.*?)(?:\n```\s*)?$', dotAll: true);
  static final _image = RegExp(r'!\[[^\]]*\]\([^)]*\)|<img[^>]*>', caseSensitive: false);
  static final _tag = RegExp(
    r'</?(?:p|div|span|br|b|i|u|em|strong|sup|sub|center|figure|figcaption|h[1-6]|thead|tbody|table|tr|td|th)\b[^>]*>',
    caseSensitive: false,
  );
  static final _control = RegExp('[\u0000-\u0008\u000b\u000c\u000e-\u001f\u200b\u202a-\u202e\ufeff]');

  /// Markdown with nothing around it: no thoughts, code fences, pictures the
  /// model imagined, or HTML.
  static String tidy(String raw) {
    var s = raw.replaceAll('\r\n', '\n').replaceAll(_think, '').replaceAll(_control, '').trim();
    if (_fence.firstMatch(s) case final m?) s = m[1]!;
    s = NoteTable.htmlToMarkdown(s).replaceAll(_image, '').replaceAll(_tag, ' ');
    s = s.split('\n').map((l) => l.trimRight()).join('\n').replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
    return withoutLoop(s) ?? s;
  }

  /// A small model that loses its place writes the same thing over and over.
  /// Returns the text with one copy of it, or null when it doesn't repeat.
  static String? withoutLoop(String s) {
    for (var period = 1; period <= 160; period++) {
      // Dotted lines on a form are long runs of one character, and real.
      final times = period <= 3 ? 90 ~/ period : (period <= 12 ? 9 : 4);
      if (s.length < period * times) break;
      final unit = s.substring(s.length - period);
      if (unit.trim().isEmpty) continue;
      var n = 1, at = s.length - period;
      while (at >= period && s.substring(at - period, at) == unit) {
        at -= period;
        n++;
      }
      if (n >= times) return s.substring(0, at + period).trimRight();
    }
    return null;
  }

  /// Title and rich text for the pages' [texts].
  static ({String title, String body, String plainText}) toNote(List<String> texts) {
    final all = texts.where((t) => t.trim().isNotEmpty).join('\n\n');
    // The first heading is the title, whatever its level.
    final parsed = MarkdownImport.parse(all.replaceFirst(RegExp(r'^\s*#{2,6}\s'), '# '));
    return (title: parsed.title ?? '', body: parsed.body, plainText: parsed.plainText);
  }
}
