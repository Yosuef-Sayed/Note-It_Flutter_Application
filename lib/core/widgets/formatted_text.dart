import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

import 'common.dart';

/// Renders a small, portable formatting syntax used by flashcards:
/// `**bold**`, `*italic*`, `` `code` ``, `- bullets` and line breaks.
/// Plain text stays plain; nothing is executed or fetched.
class FormattedText extends StatelessWidget {
  const FormattedText(this.source, {super.key, this.style, this.textAlign = TextAlign.center});
  final String source;
  final TextStyle? style;
  final TextAlign textAlign;

  static final _token = RegExp(r'(\*\*[^*\n]+\*\*|\*[^*\n]+\*|`[^`\n]+`)');

  List<InlineSpan> _inline(String line, TextStyle base, Color codeBg) {
    final spans = <InlineSpan>[];
    var last = 0;
    for (final m in _token.allMatches(line)) {
      if (m.start > last) spans.add(TextSpan(text: line.substring(last, m.start)));
      final t = m.group(0)!;
      if (t.startsWith('**')) {
        spans.add(
          TextSpan(
            text: t.substring(2, t.length - 2),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        );
      } else if (t.startsWith('`')) {
        spans.add(
          TextSpan(
            text: t.substring(1, t.length - 1),
            style: TextStyle(fontFamily: kCodeFont, backgroundColor: codeBg),
          ),
        );
      } else {
        spans.add(
          TextSpan(
            text: t.substring(1, t.length - 1),
            style: const TextStyle(fontStyle: FontStyle.italic),
          ),
        );
      }
      last = m.end;
    }
    if (last < line.length) spans.add(TextSpan(text: line.substring(last)));
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final base = style ?? DefaultTextStyle.of(context).style;
    final codeBg = base.color?.withValues(alpha: 0.08) ?? Colors.black12;
    final lines = source.split('\n');
    final spans = <InlineSpan>[];
    for (var i = 0; i < lines.length; i++) {
      var l = lines[i];
      if (RegExp(r'^\s*[-•]\s+').hasMatch(l)) l = '•  ${l.replaceFirst(RegExp(r'^\s*[-•]\s+'), '')}';
      spans.addAll(_inline(l, base, codeBg));
      if (i < lines.length - 1) spans.add(const TextSpan(text: '\n'));
    }
    return Text.rich(
      TextSpan(style: base, children: spans),
      textAlign: textAlign,
      textDirection: detectDirection(source),
    );
  }
}
