import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as q;
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:note_it/core/di/injector.dart';
import 'package:note_it/domain/entities/entities.dart';
import 'package:note_it/domain/repositories/repositories.dart';
import 'package:note_it/features/attachments/attachment_drag.dart';
import 'package:note_it/features/notes/attachment_moves.dart';
import 'package:note_it/features/notes/note_editor_controller.dart';
import 'package:note_it/features/notes/note_editor_view.dart';

import '../support/harness.dart';

q.Document doc(String text) => q.Document()..insert(0, text);
q.BlockEmbed pic(String id) => q.BlockEmbed(NoteEditorController.embedType, id);

/// The text with "+" for an attachment.
String plain(q.Document d) => d.toPlainText().replaceAll('\uFFFC', '+');

const long =
    'This is a paragraph that is much longer than one line on a phone, so it is broken into several of them, '
    'and a picture should fit between any two of those lines as well.';

void main() {
  group('One change per move', () {
    test('into the middle of a paragraph and on again makes it whole', () {
      final d = doc('first second\nend');
      d.compose(AttachmentMoves.move(d, pic('a'), to: 6)!, q.ChangeSource.local);
      expect(plain(d), 'first \n+\nsecond\nend\n');
      d.compose(AttachmentMoves.move(d, pic('a'), from: 7, to: 16, rejoin: true)!, q.ChangeSource.local);
      expect(plain(d), 'first second\n+\nend\n');
    });

    test('several, one after the other, keep their order', () {
      final d = doc('one\ntwo');
      for (final id in ['a', 'b', 'c']) {
        d.compose(AttachmentMoves.move(d, pic(id), to: null)!, q.ChangeSource.local);
      }
      expect(plain(d), 'one\ntwo\n+\n+\n+\n\n');
      final ids = [
        for (final op in d.toDelta().toList())
          if (op.data case {'attachment': final String id}) id,
      ];
      expect(ids, ['a', 'b', 'c']);
      // The last one to the top.
      final at = plain(d).lastIndexOf('+');
      d.compose(AttachmentMoves.move(d, pic('c'), from: at, to: 0)!, q.ChangeSource.local);
      expect(plain(d), '+\none\ntwo\n+\n+\n\n');
    });

    test('dropped where it is already', () {
      final d = doc('one\ntwo');
      d.compose(AttachmentMoves.move(d, pic('a'), to: 4)!, q.ChangeSource.local);
      expect(plain(d), 'one\n+\ntwo\n');
      expect(AttachmentMoves.move(d, pic('a'), from: 4, to: 4), isNull);
      expect(AttachmentMoves.move(d, pic('a'), from: 4, to: 6), isNull);
    });

    test('an empty note, and formatting on both sides', () {
      final e = q.Document();
      e.compose(AttachmentMoves.move(e, pic('a'))!, q.ChangeSource.local);
      expect(plain(e), '+\n\n');

      final d = doc('red blue');
      d
        ..format(0, 3, q.Attribute.bold)
        ..format(0, 8, q.Attribute.blockQuote);
      d.compose(AttachmentMoves.move(d, pic('a'), to: 4)!, q.ChangeSource.local);
      expect(jsonDecode(jsonEncode(d.toDelta().toJson())), [
        {
          'insert': 'red',
          'attributes': {'bold': true},
        },
        {'insert': ' '},
        {
          'insert': '\n',
          'attributes': {'blockquote': true},
        },
        {
          'insert': {'attachment': 'a'},
        },
        {'insert': '\nblue'},
        {
          'insert': '\n',
          'attributes': {'blockquote': true},
        },
      ]);
    });
  });

  group('With a finger', () {
    late NoteEditorController c;

    Future<List<Attachment>> open(WidgetTester tester, String text, List<String> files) async {
      late List<Attachment> made;
      final id = await tester.runAsync(() async {
        final n = await sl<NoteRepository>().create(title: 'T', plainText: text);
        final dir = await Directory.systemTemp.createTemp('drag');
        made = [];
        for (final f in files) {
          final file = File('${dir.path}/$f')..writeAsStringSync('x' * 400);
          made.add(
            await sl<AttachmentRepository>().importFile(
              file.path,
              fileName: f,
              owner: AttachmentOwner.note,
              ownerId: n.id,
            ),
          );
        }
        return n.id;
      });
      await Harness.pump(tester, const Scaffold());
      Get.to<void>(() => const NoteEditorView(), arguments: id);
      await Harness.settle(tester);
      c = Get.find<NoteEditorController>(tag: id);
      return made;
    }

    /// The middle of the visual line that starts at [offset].
    Offset lineAt(int offset, {double part = 0.5}) {
      final e = c.editorKey.currentState!.renderEditor;
      final p = TextPosition(offset: offset);
      return e.localToGlobal(Offset(60, e.getLocalRectForCaret(p).top + e.preferredLineHeight(p) * part));
    }

    Future<void> drag(WidgetTester tester, Finder what, Offset to, {bool drop = true}) async {
      final g = await tester.startGesture(tester.getCenter(what));
      await tester.pump(const Duration(milliseconds: 420));
      final from = tester.getCenter(what);
      for (var i = 1; i <= 8; i++) {
        await g.moveTo(Offset.lerp(from, to, i / 8)!);
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(find.byKey(const Key('landing-line')), findsOneWidget);
      if (drop) await g.up();
      await Harness.settle(tester);
    }

    Future<void> close(WidgetTester tester) async {
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpWidget(const SizedBox());
      await Harness.settle(tester);
    }

    appTest('a file from below the text goes between two lines of a paragraph', (tester) async {
      final made = await open(tester, long, ['plan.pdf']);
      final e = c.editorKey.currentState!.renderEditor;
      // Where the third line on screen begins.
      final h = e.preferredLineHeight(const TextPosition(offset: 0));
      var third = 0;
      while (e.getLocalRectForCaret(TextPosition(offset: third)).top < h * 1.5) {
        third++;
      }
      c.quill.updateSelection(const TextSelection.collapsed(offset: 9), q.ChangeSource.local);
      await drag(tester, find.byType(DraggableAttachment), lineAt(third, part: 0.2));
      expect(plain(c.quill.document), '${long.substring(0, third)}\n+\n${long.substring(third)}\n');
      expect(long[third - 1], ' ', reason: 'between words, not inside one');
      expect(c.embedded, {made.single.id});
      expect(c.quill.selection.baseOffset, 9);

      // On to the end: the paragraph is one again.
      await drag(tester, find.byType(DraggableAttachment), lineAt(long.length + 2) + const Offset(0, 60));
      expect(plain(c.quill.document), '$long\n+\n\n');

      // Undo brings back each step.
      c.quill.undo();
      expect(plain(c.quill.document), isNot('$long\n+\n\n'));
      await close(tester);
    });

    appTest('Arabic lines, and a picture that is in the text already', (tester) async {
      final made = await open(tester, 'السطر الأول\nالسطر الثاني\nالسطر الثالث', ['خريطة.zip']);
      c.moveAttachment(made.single.id, null);
      await Harness.settle(tester);
      expect(
        Directionality.of(tester.element(find.byType(DraggableAttachment))),
        TextDirection.rtl,
        reason: 'on the side the text starts from',
      );
      await drag(tester, find.byType(DraggableAttachment), lineAt(12, part: 0.8));
      expect(plain(c.quill.document), 'السطر الأول\nالسطر الثاني\n+\nالسطر الثالث\n\n');
      await drag(tester, find.byType(DraggableAttachment), lineAt(0, part: 0.1));
      expect(plain(c.quill.document).startsWith('+\nالسطر الأول\n'), isTrue);
      await close(tester);
    });

    appTest('a checklist item is never cut in two', (tester) async {
      await open(tester, '$long\nMilk', ['list.txt']);
      c.quill.formatText(0, c.quill.document.length, q.Attribute.unchecked);
      await Harness.settle(tester);
      await drag(tester, find.byType(DraggableAttachment), lineAt(long.length - 40, part: 0.9));
      expect(plain(c.quill.document), '$long\n+\nMilk\n');
      await close(tester);
    });

    appTest('several files, and holding one still opens its menu', (tester) async {
      await open(tester, 'one\ntwo\nthree', ['a.pdf', 'b.docx', 'c.mp3']);
      expect(find.byType(DraggableAttachment), findsNWidgets(3));
      await drag(tester, find.byType(DraggableAttachment).first, lineAt(4, part: 0.2));
      await drag(tester, find.byType(DraggableAttachment).last, lineAt(0, part: 0.2));
      expect(plain(c.quill.document), '+\none\n+\ntwo\nthree\n');
      final boxes = tester.widgetList(find.byType(DraggableAttachment)).length;
      expect(boxes, 3);
      final rects = [for (final e in find.byType(DraggableAttachment).evaluate()) _rect(e)];
      for (final a in rects) {
        for (final b in rects) {
          if (!identical(a, b)) expect(a.deflate(1).overlaps(b.deflate(1)), isFalse);
        }
      }

      final g = await tester.startGesture(tester.getCenter(find.byType(DraggableAttachment).first));
      await tester.pump(const Duration(milliseconds: 420));
      await g.up();
      await Harness.settle(tester);
      expect(find.text('delete'.tr), findsOneWidget);
      Get.back<void>();
      await Harness.settle(tester);
      await close(tester);
    });

    appTest('scrolling over an attachment moves nothing', (tester) async {
      await open(tester, List.filled(12, 'line').join('\n'), ['a.pdf']);
      final before = plain(c.quill.document);
      await tester.drag(find.byType(DraggableAttachment), const Offset(0, -120));
      await Harness.settle(tester);
      expect(plain(c.quill.document), before);
      expect(find.byKey(const Key('landing-line')), findsNothing);
      await close(tester);
    });
  });
}

Rect _rect(Element e) {
  final b = e.renderObject! as RenderBox;
  return b.localToGlobal(Offset.zero) & b.size;
}
