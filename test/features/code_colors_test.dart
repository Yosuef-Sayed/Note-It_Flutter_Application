import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:note_it/features/notes/code/code_colors.dart';
import 'package:note_it/features/notes/code/code_languages.dart';

const _head = '<!DOCTYPE html>\n<html lang="en">\n<head>\n  <meta charset="UTF-8">\n  ';
String _page(String title, int n) =>
    '$_head$title\n  <style>\n${[for (var i = 0; i < n; i++) '    .card-$i > .title:hover { margin: ${i}px auto; }'].join('\n')}\n'
    '  </style>\n  <script>\n${[for (var i = 0; i < n; i++) "    const el$i = document.querySelector('#x$i'); // it's $i"].join('\n')}\n'
    '  </script>\n</head>\n<body>\n${[for (var i = 0; i < n; i++) '  <div class="card-$i"><p>Don\'t stop &amp; "go" $i</p></div>'].join('\n')}\n</body>\n</html>\n';

CodeColors _colors(String text, String language) {
  final (data, scopes) = colorCode(text, language, {});
  return CodeColors(text, data, scopes);
}

void main() {
  test('every line of every language keeps its exact text', () {
    final text = '${_page('<title></ti', 3)}\r\n\n\u{1F600} مرحبا "x"\n';
    for (final l in codeLanguages) {
      final c = _colors(text, l.id);
      final lines = text.split('\n');
      expect(c.lines, lines.length, reason: l.id);
      for (var i = 0; i < lines.length; i++) {
        expect(c.runs(i, lines[i]).map((r) => r.$1).join(), lines[i], reason: '${l.id} line $i');
      }
    }
  });

  test('tags, styles and scripts of a page are colored', () {
    final lines = _page('<title>Hi</title>', 1).split('\n');
    final c = _colors(lines.join('\n'), 'html');
    String? scope(String line, String word) => c
        .runs(lines.indexWhere((l) => l.contains(line)), lines.firstWhere((l) => l.contains(line)))
        .firstWhere((r) => r.$1.contains(word))
        .$2;
    expect(scope('<title>', 'title'), contains('name'));
    expect(scope('.card-0 >', '.card-0'), contains('selector-class'));
    expect(scope('querySelector', 'const'), contains('keyword'));
  });

  test('a line being typed keeps the colors around the cursor', () {
    final c = _colors('final a = "x"; // note', 'dart');
    for (final now in [
      'final a = "xyz"; // note',
      'final a = "x"; // note!',
      'fin',
      '',
      'final  a = "x"; // note',
      'other',
    ]) {
      final runs = c.runs(0, now);
      expect(runs.map((r) => r.$1).join(), now);
    }
    expect(c.runs(0, 'final a = "xyz"; // note').firstWhere((r) => r.$1.contains('yz')).$2, 'string');
    expect(c.runs(0, 'final a = "xyz"; // note').last.$2, 'comment');
    expect(c.runs(7, 'no such line'), [('no such line', null)]);
  });

  // Typing "<title></ti" in a page made the editor crawl: one pass over the
  // file per keystroke, in 21 languages, none of them ever skipped.
  test('typing fast leaves one pass to do, and the last text wins', () async {
    final seen = <String>[];
    var reads = 0;
    final done = Completer<void>();
    const last = '<title></title>';
    final w = CodeWorker(
      onColors: (c) {
        seen.add(c.text);
        if (c.text == _page(last, 60) && !done.isCompleted) done.complete();
      },
    );
    addTearDown(w.close);
    final typing = Stopwatch()..start();
    for (var round = 0; round < 10; round++) {
      for (var i = 1; i <= last.length; i++) {
        final text = _page(last.substring(0, i), 60);
        w.color(() {
          reads++;
          return text;
        }, 'html');
        if (i % 5 == 0) await Future<void>.delayed(const Duration(milliseconds: 1));
      }
    }
    typing.stop();
    await done.future.timeout(const Duration(seconds: 20));
    expect(seen.last, _page(last, 60));
    expect(reads, lessThan(40), reason: '150 keystrokes');
  });

  test('words and language are found in the background', () async {
    final w = CodeWorker(onColors: (_) {});
    addTearDown(w.close);
    final facts = await w.look(_page('<title></ti', 2), detect: true);
    expect(facts.language, 'html');
    expect(facts.words, containsAll(['title', 'querySelector']));
  });

  test('huge files and lines stay plain', () {
    expect(_colors('x' * (CodeWorker.maxSize + 1), 'dart').lines, 0);
    expect(_colors('a\n${'x' * (CodeWorker.maxLine + 1)}', 'dart').lines, 0);
  });
}
