import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as q;
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:note_it/core/di/injector.dart';
import 'package:note_it/domain/repositories/repositories.dart';
import 'package:note_it/features/notes/note_editor_controller.dart';
import 'package:note_it/features/notes/note_editor_view.dart';

import '../support/harness.dart';

void main() {
  // Text below a picture used to sit across the notebook lines.
  testWidgets('blocks on ruled paper take whole lines', (tester) async {
    for (final (own, want) in [(3.0, 26.0), (26.0, 26.0), (26.3, 26.0), (100.0, 104.0), (572.0, 572.0)]) {
      await tester.pumpWidget(
        Center(
          child: WholeLines(line: 26, child: SizedBox(width: 50, height: own)),
        ),
      );
      expect(tester.getSize(find.byType(WholeLines)).height, want, reason: '$own');
      expect(tester.getCenter(find.byType(SizedBox)).dy, closeTo(tester.getCenter(find.byType(WholeLines)).dy, 0.01));
    }
  });

  appTest('a picture moves between list lines and to the end, without a checkbox', (tester) async {
    final n = await tester.runAsync(() => sl<NoteRepository>().create(title: 'T', plainText: 'one\ntwo\nthree'));
    final c = Get.put(NoteEditorController(n!.id), tag: 'x');
    await Harness.settle(tester);
    c.quill.formatText(0, c.quill.document.length, q.Attribute.unchecked);

    // The lines of the note, "+" for a picture and "[]" before a list item.
    String lines() {
      final out = <String>[];
      var line = '';
      for (final op in c.quill.document.toDelta().toList()) {
        if (op.data is! String) {
          line += '+';
          continue;
        }
        for (final ch in (op.data! as String).split('')) {
          if (ch != '\n') {
            line += ch;
            continue;
          }
          out.add(op.attributes?['list'] == null ? line : '[]$line');
          line = '';
        }
      }
      return out.join(' ');
    }

    expect(lines(), '[]one []two []three');
    c.moveAttachment('pic', 5);
    expect(lines(), '[]one + []two []three');
    c.moveAttachment('pic', 0);
    expect(lines(), '+ []one []two []three');
    c.moveAttachment('pic', null);
    expect(lines(), '[]one []two []three + ');
    c.moveAttachment('pic', null);
    expect(lines(), '[]one []two []three + ');
    c.moveAttachment('pic', 9);
    expect(lines(), '[]one []two + []three ');
    await tester.pump(const Duration(seconds: 1));
    await Get.delete<NoteEditorController>(tag: 'x');
  });

  // Only the paragraph under the cursor used to be looked at.
  appTest('every pasted paragraph starts from its own side', (tester) async {
    final n = await tester.runAsync(() => sl<NoteRepository>().create(title: 'T', plainText: ''));
    final c = Get.put(NoteEditorController(n!.id), tag: 'x');
    await Harness.settle(tester);
    const text = 'رحلة الإسكندرية\nTrain at 5\nنهاية\nEnd';
    c.quill.replaceText(0, 0, text, const TextSelection.collapsed(offset: text.length));
    await Harness.settle(tester);
    final sides = [
      for (final op in c.quill.document.toDelta().toList())
        if (op.data case final String s when s.contains('\n'))
          for (final _ in '\n'.allMatches(s)) op.attributes?['direction'] ?? 'ltr',
    ];
    expect(sides, ['rtl', 'ltr', 'rtl', 'ltr']);
    await Get.delete<NoteEditorController>(tag: 'x');
  });
}
