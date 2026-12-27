import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:note_it/core/di/injector.dart';
import 'package:note_it/domain/entities/entities.dart';
import 'package:note_it/domain/repositories/repositories.dart';
import 'package:note_it/features/notes/code/code_note_view.dart';
import 'package:re_editor/re_editor.dart';

import '../support/harness.dart';

void main() {
  // Holding the code used to do nothing: there was no way to paste.
  appTest('holding the code offers Paste, and pastes', (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      return switch (call.method) {
        'Clipboard.getData' => {'text': 'print(1)\nprint(2)'},
        'Clipboard.hasStrings' => {'value': true},
        _ => null,
      };
    });
    final note = await tester.runAsync(() => sl<NoteRepository>().create(kind: NoteKind.code));
    await Harness.pump(tester, CodeNoteView(note: note!));
    await tester.longPress(find.byType(CodeEditor));
    await Harness.settle(tester);
    await tester.tap(find.text('Paste'));
    await Harness.settle(tester);
    final editor = tester.widget<CodeEditor>(find.byType(CodeEditor));
    expect(editor.controller!.text, 'print(1)\nprint(2)');
    expect(find.text('Paste'), findsNothing);
    await Get.delete<CodeNoteController>(tag: 'code-${note.id}', force: true);
  });
}
