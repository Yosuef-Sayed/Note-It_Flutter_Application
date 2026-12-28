import 'dart:async';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:re_highlight/re_highlight.dart';

import 'code_languages.dart';

/// Colors for one version of a file: for every line, runs of characters that
/// share a scope ("keyword", "string"...).
class CodeColors {
  CodeColors(this.text, this._data, this.scopes);

  /// The text these colors were worked out for.
  final String text;
  final List<String> scopes;

  /// `lines`, then per line where its runs start in this list, then the runs:
  /// line start in [text], line end, and (run end, scope or -1) pairs.
  final Int32List _data;

  int get lines => _data.isEmpty ? 0 : _data[0];

  /// The runs of [line] fitted to [now], what the line says at this moment.
  /// While someone types, the newest colors are a few letters behind: the
  /// unchanged beginning and end of a line keep theirs, so nothing flickers.
  List<(String, String?)> runs(int line, String now) {
    if (line < 0 || line >= lines) return [(now, null)];
    var at = _data[1 + line];
    final end = line + 1 < lines ? _data[2 + line] : _data.length;
    final start = _data[at++];
    final length = _data[at++] - start;
    final limit = min(length, now.length);
    var head = 0;
    while (head < limit && text.codeUnitAt(start + head) == now.codeUnitAt(head)) {
      head++;
    }
    var tail = 0;
    while (tail < limit - head && text.codeUnitAt(start + length - 1 - tail) == now.codeUnitAt(now.length - 1 - tail)) {
      tail++;
    }
    final out = <(String, String?)>[];
    void add(int from, int to, int scope) {
      if (to > from) out.add((now.substring(from, to), scope < 0 ? null : scopes[scope]));
    }

    // What was typed takes the color it was typed into.
    final shift = now.length - length;
    var from = 0, typed = false;
    for (; at < end; at += 2) {
      final to = _data[at], scope = _data[at + 1];
      if (from < head) add(from, min(to, head), scope);
      if (!typed && to >= head) {
        add(head, now.length - tail, scope);
        typed = true;
      }
      if (to > length - tail) add(max(from, length - tail) + shift, to + shift, scope);
      from = to;
    }
    if (!typed) add(head, now.length - tail, -1);
    return out;
  }
}

/// What a look at the whole file finds out.
typedef CodeFacts = ({Set<String> words, String? language});

const CodeFacts _nothing = (words: {}, language: null);

/// Colors code away from the screen's thread.
///
/// Only the newest text counts: while one version is being worked on, any
/// number of keystrokes leave one job waiting, not one each. The worker sets a
/// language up once and keeps it.
class CodeWorker {
  CodeWorker({required this.onColors});

  final void Function(CodeColors colors) onColors;

  /// Longer files and lines stay without colors.
  static const maxSize = 300 * 1024, maxLine = 8000;

  /// A file no language should ever need this long for. The worker is then
  /// replaced and that text left plain.
  static const _patience = Duration(seconds: 6);

  Isolate? _isolate;
  SendPort? _to;
  ReceivePort? _from;
  Timer? _watch;
  Timer? _next;
  bool _busy = false, _closed = false, _starting = false;
  final _clock = Stopwatch();

  ({String Function() text, String language})? _waiting;
  String _text = '';
  Completer<CodeFacts>? _facts;
  (String, bool)? _askFacts;

  /// Asks for the colors of [text], read only when the worker is free.
  void color(String Function() text, String language) {
    if (_closed) return;
    _waiting = (text: text, language: language);
    if (!_busy && !(_next?.isActive ?? false)) _send();
  }

  /// Words worth suggesting and, with [detect], which language this looks like.
  Future<CodeFacts> look(String sample, {required bool detect}) {
    if (!(_facts?.isCompleted ?? true)) _facts!.complete(_nothing);
    _facts = Completer();
    _askFacts = (sample, detect);
    if (!_busy) _send();
    return _facts!.future;
  }

  Future<void> _start() async {
    if (_starting) return;
    _starting = true;
    final from = _from = ReceivePort();
    from.listen(_onMessage);
    final isolate = await Isolate.spawn(_work, from.sendPort, debugName: 'code colors', errorsAreFatal: false);
    _starting = false;
    if (_closed) {
      isolate.kill(priority: Isolate.immediate);
      return;
    }
    _isolate = isolate;
  }

  void _send() {
    if (_closed || _busy) return;
    final to = _to;
    if (to == null) {
      unawaited(_start());
      return;
    }
    final facts = _askFacts, job = _waiting;
    if (facts == null && job == null) return;
    _busy = true;
    _clock
      ..reset()
      ..start();
    if (facts != null) {
      _askFacts = null;
      to.send(('look', facts.$1, facts.$2));
    } else {
      _waiting = null;
      _text = job!.text();
      to.send(('color', _text, job.language));
    }
    _watch = Timer(_patience, _replace);
  }

  void _onMessage(Object? m) {
    if (_closed) return;
    if (m is SendPort) {
      _to = m;
      _send();
      return;
    }
    _watch?.cancel();
    _busy = false;
    if (m is (Int32List, List<String>)) {
      onColors(CodeColors(_text, m.$1, m.$2));
    } else if (m is (List<String>, String?)) {
      _facts?.complete((words: m.$1.toSet(), language: m.$2));
      _facts = null;
    }
    // Long files get a breath between passes, so typing them doesn't keep a
    // processor core running flat out.
    final pause = Duration(milliseconds: _clock.elapsedMilliseconds.clamp(0, 400));
    _next?.cancel();
    if (_waiting == null && _askFacts == null) return;
    _next = Timer(pause, _send);
  }

  void _replace() {
    _isolate?.kill(priority: Isolate.immediate);
    _from?.close();
    _isolate = null;
    _to = null;
    _busy = false;
    if (!(_facts?.isCompleted ?? true)) _facts!.complete(_nothing);
    _facts = null;
    if (_waiting != null || _askFacts != null) _send();
  }

  void close() {
    _closed = true;
    _watch?.cancel();
    _next?.cancel();
    _isolate?.kill(priority: Isolate.immediate);
    _from?.close();
    if (!(_facts?.isCompleted ?? true)) _facts!.complete(_nothing);
  }
}

void _work(SendPort back) {
  final inbox = ReceivePort();
  back.send(inbox.sendPort);
  final ready = <String, Highlight>{};
  inbox.listen((m) {
    try {
      switch (m) {
        case ('color', final String text, final String language):
          back.send(colorCode(text, language, ready));
        case ('look', final String sample, final bool detect):
          back.send((
            _words.allMatches(sample).map((m) => m.group(0)!).toSet().toList(),
            detect ? detectLanguage(sample) : null,
          ));
      }
    } catch (_) {
      // A file the highlighter stumbles over is shown without colors.
      back.send((Int32List(0), const <String>[]));
    }
  });
}

final _words = RegExp(r'[A-Za-z_]\w{2,40}');

/// One pass over [text]. [ready] keeps languages that are set up already.
(Int32List, List<String>) colorCode(String text, String language, Map<String, Highlight> ready) {
  if (text.length > CodeWorker.maxSize) return (Int32List(0), const []);
  for (var a = 0; a < text.length;) {
    final b = text.indexOf('\n', a);
    final end = b < 0 ? text.length : b;
    if (end - a > CodeWorker.maxLine) return (Int32List(0), const []);
    a = end + 1;
  }
  final lang = languageById(language);
  final h = ready[lang.id] ??= Highlight()
    ..registerLanguages({
      lang.id: lang.mode,
      // Styles and scripts inside a page.
      if (lang.id == 'html' || lang.id == 'php') ...{
        for (final id in ['css', 'javascript']) id: languageById(id).mode,
      },
    });
  final out = _Runs();
  h.highlight(code: text, language: lang.id).render(out);
  return out.pack();
}

class _Runs implements HighlightRenderer {
  final _scopes = <String, int>{};
  final _open = <String?>[];
  final _lines = <List<int>>[<int>[]];
  int _column = 0;

  @override
  void addText(String text) {
    final name = _open.isEmpty ? null : _open.last;
    final scope = name == null ? -1 : _scopes.putIfAbsent(name, () => _scopes.length);
    var a = 0;
    while (true) {
      final b = text.indexOf('\n', a);
      final end = b < 0 ? text.length : b;
      if (end > a) {
        _column += end - a;
        final line = _lines.last;
        if (line.isNotEmpty && line.last == scope) {
          line[line.length - 2] = _column;
        } else {
          line
            ..add(_column)
            ..add(scope);
        }
      }
      if (b < 0) return;
      _lines.add(<int>[]);
      _column = 0;
      a = b + 1;
    }
  }

  @override
  void openNode(DataNode node) {
    final outer = _open.isEmpty ? null : _open.last, own = node.scope;
    _open.add((outer == null || own == null ? own ?? outer : '$outer-$own')?.split('.').first);
  }

  @override
  void closeNode(DataNode node) {
    if (_open.isNotEmpty) _open.removeLast();
  }

  (Int32List, List<String>) pack() {
    final runs = _lines.fold(0, (n, l) => n + l.length);
    final data = Int32List(1 + _lines.length * 3 + runs);
    data[0] = _lines.length;
    var at = 1 + _lines.length, start = 0;
    for (var i = 0; i < _lines.length; i++) {
      final line = _lines[i];
      final length = line.isEmpty ? 0 : line[line.length - 2];
      data[1 + i] = at;
      data[at++] = start;
      data[at++] = start + length;
      for (final v in line) {
        data[at++] = v;
      }
      start += length + 1;
    }
    return (data, _scopes.keys.toList());
  }
}

/// The style [theme] gives a scope like "tag-attr-string", from the whole name
/// down to its last part.
TextStyle? codeStyle(Map<String, TextStyle> theme, String? scope) {
  for (var s = scope; s != null && s.isNotEmpty;) {
    final style = theme[s];
    if (style != null) return style;
    final cut = s.indexOf('-');
    s = cut < 0 ? null : s.substring(cut + 1);
  }
  return null;
}
