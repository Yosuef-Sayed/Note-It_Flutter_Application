// Types an HTML page into the code editor, letter by letter, and prints how
// long the screen was held up. Compares the editor package's own highlighter
// (as used up to 2.0.0+20) with ours.
//
//   flutter run --profile -t tool/perf/typing_main.dart
import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:note_it/features/notes/code/code_languages.dart';
import 'package:note_it/features/notes/code/colored_code.dart';
import 'package:re_editor/re_editor.dart';
import 'package:re_highlight/styles/atom-one-dark.dart';

void main() => runApp(const MaterialApp(debugShowCheckedModeBanner: false, home: _Bench()));

const _part = '<title></title>\n<p class="a">Hello</p>\n<title></title>\n';
final _typed = _part * 4;
int get _mb => ProcessInfo.currentRss ~/ (1024 * 1024);

String _page(int n) =>
    '<!DOCTYPE html>\n<html lang="en">\n<head>\n  <meta charset="UTF-8">\n  \n  <style>\n'
    '${[for (var i = 0; i < n; i++) '    .card-$i > .title:hover { margin: ${i}px auto; color: rgba(0, 0, 0, .$i); }'].join('\n')}\n'
    '  </style>\n  <script>\n'
    '${[for (var i = 0; i < n; i++) "    const el$i = document.querySelector('#x$i'); // it's $i"].join('\n')}\n'
    '  </script>\n</head>\n<body>\n'
    '${[for (var i = 0; i < n; i++) '  <div class="card-$i"><h2>Don\'t stop $i</h2><p>Some &amp; "text"</p></div>'].join('\n')}\n'
    '</body>\n</html>\n';

class _Bench extends StatefulWidget {
  const _Bench();
  @override
  State<_Bench> createState() => _BenchState();
}

class _BenchState extends State<_Bench> {
  CodeLineEditingController? _old;
  ColoredCode? _new;
  var _log = 'starting';

  @override
  void initState() {
    super.initState();
    unawaited(_run());
  }

  Future<void> _run() async {
    await Future<void>.delayed(const Duration(seconds: 2));
    for (final n in [4, 60]) {
      for (final mine in [false, true]) {
        final text = _page(n);
        setState(() {
          _old = mine ? null : CodeLineEditingController.fromText(text);
          _new = mine ? (ColoredCode(text, language: 'html')..theme = atomOneDarkTheme) : null;
        });
        await Future<void>.delayed(const Duration(seconds: 2));
        final c = _new?.code ?? _old!;
        c.selection = const CodeLineSelection.collapsed(index: 4, offset: 2);

        final frames = <int>[];
        void onFrames(List<FrameTiming> t) => frames.addAll(t.map((f) => f.buildDuration.inMicroseconds));
        SchedulerBinding.instance.addTimingsCallback(onFrames);
        // How late a 4 ms timer comes: anything on the main thread shows here.
        var late = 0, held = 0;
        final clock = Stopwatch()..start();
        var last = 0;
        final pulse = Timer.periodic(const Duration(milliseconds: 4), (_) {
          final gap = clock.elapsedMilliseconds - last - 4;
          last = clock.elapsedMilliseconds;
          late = max(late, gap);
          if (gap > 12) held += gap;
        });
        final keys = <int>[];
        final before = _mb;
        var top = before;
        for (final ch in _typed.split('')) {
          final k = Stopwatch()..start();
          ch == '\n' ? c.applyNewLine() : c.replaceSelection(ch);
          keys.add(k.elapsedMicroseconds);
          top = max(top, _mb);
          await Future<void>.delayed(const Duration(milliseconds: 90));
        }
        final typing = clock.elapsedMilliseconds;
        // Work still going on after the last letter holds frames up too.
        await Future<void>.delayed(const Duration(seconds: 3));
        top = max(top, _mb);
        pulse.cancel();
        SchedulerBinding.instance.removeTimingsCallback(onFrames);
        keys.sort();
        frames.sort();
        final line =
            'BENCH ${mine ? 'new' : 'old'} ${text.length} chars: '
            'key median ${keys[keys.length ~/ 2] / 1000} ms, worst ${keys.last / 1000} ms; '
            'frame worst ${frames.isEmpty ? '-' : frames.last / 1000} ms; '
            'longest hold $late ms, held in all $held ms; memory $before -> $top MB; ${_typed.length} keys took $typing ms';
        // ignore: avoid_print
        print(line);
        setState(() => _log = '$_log\n$line');
      }
    }
    // ignore: avoid_print
    print('BENCH done');
    setState(() => _log = '$_log\ndone');
  }

  @override
  Widget build(BuildContext context) {
    final c = _new?.code ?? _old;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Text(_log, style: const TextStyle(fontSize: 9)),
            if (c != null)
              Expanded(
                child: CodeEditor(
                  key: ValueKey(c),
                  controller: c,
                  style: CodeEditorStyle(
                    fontSize: 13,
                    codeTheme: _new != null
                        ? null
                        : CodeHighlightTheme(
                            languages: {for (final l in codeLanguages) l.id: CodeHighlightThemeMode(mode: l.mode)},
                            theme: atomOneDarkTheme,
                          ),
                  ),
                  indicatorBuilder: (_, e, chunks, n) => DefaultCodeLineNumber(controller: e, notifier: n),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
