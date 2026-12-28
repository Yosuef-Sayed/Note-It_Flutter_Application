import 'package:flutter/widgets.dart';
import 'package:re_editor/re_editor.dart';

import 'code_colors.dart';

/// The text of a code file together with its colors.
///
/// The editor package has a highlighter of its own, but it queues one pass over
/// the whole file per keystroke and never drops one, so typing got slower the
/// longer it went on.
class ColoredCode {
  ColoredCode(String text, {String language = 'plaintext'}) : _language = language {
    code = CodeLineEditingController(codeLines: CodeLines.fromText(text), spanBuilder: _span);
    _seen = code.codeLines;
    code.addListener(_onCode);
    _refresh();
  }

  late final CodeLineEditingController code;
  late final worker = CodeWorker(
    onColors: (c) {
      _colors = c;
      // Edits made since the text was handed over.
      _added = c.lines == 0 ? 0 : code.codeLines.length - c.lines;
      code.forceRepaint();
    },
  );

  CodeColors? _colors;
  late CodeLines _seen;

  /// Lines the text has gained since it was colored, and where: the colors of
  /// what follows move along.
  int _added = 0, _cursor = 0;

  String _language;
  set language(String id) {
    if (id == _language) return;
    _language = id;
    _refresh();
  }

  Map<String, TextStyle> _theme = const {};
  final _styles = <String?, TextStyle?>{};
  set theme(Map<String, TextStyle> t) {
    if (identical(t, _theme)) return;
    _theme = t;
    _styles.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) => code.forceRepaint());
  }

  void _onCode() {
    if (identical(code.codeLines, _seen)) return;
    _seen = code.codeLines;
    final colored = _colors?.lines ?? 0;
    _added = colored == 0 ? 0 : code.codeLines.length - colored;
    _cursor = code.selection.extentIndex;
    _refresh();
  }

  void _refresh() => worker.color(() => code.codeLines.asString(TextLineBreak.lf, false), _language);

  int _lineOf(int index) {
    if (_added == 0) return index;
    if (index > _cursor) return index - _added;
    // Lines that came in just now have no colors yet.
    return _added > 0 && index > _cursor - _added ? -1 : index;
  }

  TextSpan _span({
    required BuildContext context,
    required int index,
    required CodeLine codeLine,
    required TextSpan textSpan,
    required TextStyle style,
  }) {
    final colors = _colors;
    if (colors == null || colors.lines == 0 || codeLine.text.isEmpty) return textSpan;
    return TextSpan(
      style: style,
      children: [
        for (final (text, scope) in colors.runs(_lineOf(index), codeLine.text))
          TextSpan(text: text, style: _styles[scope] ??= codeStyle(_theme, scope)),
      ],
    );
  }

  void dispose() {
    worker.close();
    code.removeListener(_onCode);
    code.dispose();
  }
}
