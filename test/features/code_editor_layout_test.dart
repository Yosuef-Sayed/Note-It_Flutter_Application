import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nauta/features/notes/code/colored_code.dart';
import 'package:re_editor/re_editor.dart';

/// The code editor in a window of any height, as it is with the keyboard up
/// and the row of suggestions coming and going.
void main() {
  Future<ColoredCode> editor(WidgetTester tester, ValueNotifier<double> height, String text) async {
    final colored = ColoredCode(text, language: 'html');
    final focus = FocusNode();
    addTearDown(() {
      colored.dispose();
      focus.dispose();
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Align(
          alignment: Alignment.topCenter,
          child: ValueListenableBuilder(
            valueListenable: height,
            builder: (_, h, child) => SizedBox(height: h, child: child),
            child: CodeEditor(
              controller: colored.code,
              focusNode: focus,
              wordWrap: false,
              padding: const EdgeInsets.fromLTRB(4, 8, 16, 120),
              style: const CodeEditorStyle(fontSize: 15, fontHeight: 1.45),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    return colored;
  }

  const page = '<!DOCTYPE html>\n<html>\n<head>\n<title></title>\n';

  testWidgets('typing goes on when the suggestions make the editor lower', (tester) async {
    // A phone with the keyboard up: 275 points without the row, 237 with it.
    final height = ValueNotifier<double>(275);
    final c = await editor(tester, height, page);
    c.code.selection = const CodeLineSelection.collapsed(index: 4, offset: 0);
    for (final letter in '<title></ti'.split('')) {
      c.code.replaceSelection(letter);
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.takeException(), isNull, reason: 'after ${c.code.codeLines[4].text}');
      height.value = RegExp(r'\w{2}$').hasMatch(c.code.codeLines[4].text) ? 237 : 275;
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.takeException(), isNull, reason: 'row after ${c.code.codeLines[4].text}');
    }
    await tester.pumpAndSettle();
    expect(c.code.text, '$page<title></ti');
  });

  testWidgets('no height and no line number ever stops the layout', (tester) async {
    final height = ValueNotifier<double>(400);
    final c = await editor(tester, height, page * 6);
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    for (var h = 40.0; h <= 420; h += 19) {
      height.value = h;
      for (var line = 0; line < 24; line += 3) {
        c.code.selection = CodeLineSelection.collapsed(index: line, offset: 0);
        c.code.replaceSelection('t');
        await tester.pump(const Duration(milliseconds: 16));
        expect(tester.takeException(), isNull, reason: 'height $h, line $line');
        expect(scroll.pixels, greaterThanOrEqualTo(0), reason: 'height $h, line $line');
      }
    }
    await tester.pumpAndSettle();
  });

  testWidgets('pulling the page beyond its start is harmless', (tester) async {
    final height = ValueNotifier<double>(225);
    await editor(tester, height, page * 3);
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    for (final p in [-1.0, -60.0, 0.0, 5000.0]) {
      scroll.correctPixels(p);
      height.value += 1;
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.takeException(), isNull, reason: 'at $p');
    }
    await tester.pumpAndSettle();
  });
}
