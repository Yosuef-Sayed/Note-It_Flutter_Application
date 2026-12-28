import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';

/// A phone keyboard as the system runs it: it has its own copy of the line and
/// hears about the editor's changes only when [listen] is called.
class _SlowKeyboard {
  _SlowKeyboard(this.tester);
  final WidgetTester tester;
  TextEditingValue _own = TextEditingValue.empty;
  final _mail = <TextEditingValue>[];

  void attach() {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.textInput, (call) async {
      if (call.method == 'TextInput.setClient') _client = (call.arguments as List).first as int;
      if (call.method == 'TextInput.setEditingState') {
        _mail.add(TextEditingValue.fromJSON((call.arguments as Map).cast<String, dynamic>()));
      }
      return null;
    });
  }

  int _client = 0;

  /// The system gets round to the editor's messages, in the order they came.
  void listen() {
    for (final v in _mail) {
      _own = v;
    }
    _mail.clear();
  }

  Future<void> _send(String method, Object? args) async {
    final done = Completer<void>();
    unawaited(
      tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        SystemChannels.textInput.name,
        SystemChannels.textInput.codec.encodeMethodCall(MethodCall(method, args)),
        (_) => done.complete(),
      ),
    );
    await done.future;
  }

  Future<void> _replace(int from, int to, String text, {TextRange composing = TextRange.empty}) {
    final old = _own.text;
    final cursor = from + text.length;
    _own = TextEditingValue(
      text: old.replaceRange(from, to, text),
      selection: TextSelection.collapsed(offset: cursor),
      composing: composing,
    );
    return _send('TextInputClient.updateEditingStateWithDeltas', [
      _client,
      {
        'deltas': [
          {
            'oldText': old,
            'deltaText': text,
            'deltaStart': from,
            'deltaEnd': to,
            'selectionBase': cursor,
            'selectionExtent': cursor,
            'selectionAffinity': 'TextAffinity.downstream',
            'selectionIsDirectional': false,
            'composingBase': composing.start,
            'composingExtent': composing.end,
          },
        ],
      },
    ]);
  }

  /// [lag]: how many keys pass before the system reads its messages.
  Future<void> type(String text, {int lag = 0}) async {
    var n = 0;
    for (final c in text.split('')) {
      if (c == '\n') {
        await _send('TextInputClient.performAction', [_client, 'TextInputAction.newline']);
      } else {
        await _replace(_own.selection.start, _own.selection.end, c);
      }
      if (++n > lag) {
        listen();
        n = 0;
      }
    }
    listen();
  }

  Future<void> backspace([int times = 1]) async {
    for (var i = 0; i < times; i++) {
      final at = _own.selection.start;
      if (at > 0) await _replace(at - 1, at, '');
    }
  }

  /// A word the way Gboard writes it: underlined and sent again with every
  /// letter.
  Future<void> compose(String word) async {
    final start = _own.selection.start;
    for (var i = 1; i <= word.length; i++) {
      await _replace(
        start,
        start + i - 1,
        word.substring(0, i),
        composing: TextRange(start: start, end: start + i),
      );
    }
  }

  String get text => _own.text.replaceFirst('\u200b', '');
}

void main() {
  late CodeLineEditingController code;

  Future<_SlowKeyboard> open(WidgetTester tester, [String text = '']) async {
    code = CodeLineEditingController.fromText(text);
    final keyboard = _SlowKeyboard(tester)..attach();
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CodeEditor(controller: code, focusNode: focus, autofocus: true),
        ),
      ),
    );
    await tester.pumpAndSettle();
    keyboard.listen();
    return keyboard;
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    code.dispose();
  }

  for (final lag in [0, 1, 3, 100]) {
    testWidgets('a page typed fast stays as it was typed (lag $lag)', (tester) async {
      final k = await open(tester);
      await k.type('<!DOCTYPE html><html lang="', lag: lag);
      await k.type('en', lag: lag);
      // Over the closing quote the editor put there.
      await k.type('"><head><title></title>', lag: lag);
      expect(code.text, '<!DOCTYPE html><html lang="en"><head><title></title>');
      expect(k.text, code.text, reason: 'keyboard and editor agree again');
      await close(tester);
    });

    testWidgets('brackets, quotes and new lines typed fast (lag $lag)', (tester) async {
      final k = await open(tester);
      await k.type('main() {\nprint("hi");', lag: lag);
      expect(code.text, 'main() {\n  print("hi");\n}');
      await close(tester);
    });
  }

  testWidgets('deleting before the keyboard has heard of the last change', (tester) async {
    final k = await open(tester);
    await k.type('a("bc');
    await k.type('[d', lag: 100);
    expect(code.text, 'a("bc[d]")');
    // This one is typed on a line the keyboard no longer agrees with.
    await k.type('(e', lag: 100);
    k._own = const TextEditingValue(text: '\u200ba("bc[d(e]")', selection: TextSelection.collapsed(offset: 10));
    await k.backspace();
    expect(code.text, 'a("bc[d()]")');
    await close(tester);
  });

  testWidgets('an apostrophe stays one, a string prefix opens a string', (tester) async {
    final k = await open(tester);
    await k.type("don't r'x'");
    expect(code.text, "don't r'x'");
    await close(tester);
  });

  testWidgets('a word that is being composed survives a change by the editor', (tester) async {
    final k = await open(tester);
    await k.type('("');
    // The editor wrote `("")`; the next word is typed while that is on its way.
    await k.type('(', lag: 100);
    k._mail.clear();
    await k.compose('title');
    expect(code.text, contains('title'));
    expect('title'.allMatches(code.text).length, 1);
    await close(tester);
  });

  testWidgets('deleting at the start of a line joins it to the one above', (tester) async {
    final k = await open(tester, 'one\ntwo');
    code.selection = const CodeLineSelection.collapsed(index: 1, offset: 0);
    await tester.pump();
    k.listen();
    await k.backspace();
    expect(code.text, 'onetwo');
    await close(tester);
  });
}
