import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as q;
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:image/image.dart' as img;
import 'package:note_it/core/di/injector.dart';
import 'package:note_it/domain/entities/entities.dart';
import 'package:note_it/domain/repositories/repositories.dart';
import 'package:note_it/features/notes/note_editor_controller.dart';
import 'package:note_it/features/notes/note_table_embed.dart';
import 'package:note_it/features/scanner/crop_view.dart';
import 'package:note_it/features/scanner/page_image.dart';
import 'package:note_it/features/scanner/page_reader.dart';
import 'package:note_it/features/scanner/scan_controller.dart';
import 'package:note_it/features/scanner/scan_view.dart';

import '../support/harness.dart';
import 'page_image_test.dart' show sheet;

class _Reader implements PageReader {
  @override
  int get maxTokens => 640;
  @override
  Future<List<String>> read(
    List<List<Uint8List>> pages, {
    required bool Function() stopped,
    void Function(int page, int part, String text)? onText,
  }) async => [
    '## Shopping list for the weekend\n\n- لبن وعيش من السوبر ماركت القريب\n- Eggs\n\n| Item | Price |\n|---|---|\n| قلم | 8 |',
  ];
}

Future<File> _photo() async {
  final p = sheet();
  final i = img.Image.fromBytes(width: p.width, height: p.height, bytes: p.rgba.buffer, numChannels: 4);
  final dir = await Directory.systemTemp.createTemp('scan_view');
  return File('${dir.path}/a.jpg')..writeAsBytesSync(img.encodeJpg(i));
}

void main() {
  for (final lang in ['en', 'ar']) {
    appTest('every step of a scan fits a small phone with large text ($lang)', (tester) async {
      final c = ScanController(_Reader());
      await tester.runAsync(() async => c.add([(await _photo()).path]));
      await Harness.pump(
        tester,
        ScanView(controller: c),
        locale: Locale(lang),
        size: const Size(360, 640),
        textScale: 1.3,
      );
      await Harness.settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('scan_read'.tr), findsOneWidget);
      // The page fills the picture, so there were no edges to find.
      expect(find.text('scan_no_edges'.tr), findsOneWidget);

      c.reading.value = (page: 0, part: 0, parts: 2, text: 'نص يظهر أثناء القراءة ' * 60);
      c.stage.value = ScanStage.reading;
      await Harness.settle(tester);
      expect(tester.takeException(), isNull);

      await tester.runAsync(c.read);
      await Harness.settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.byType(NoteTableView), findsOneWidget);
      expect(find.text('Shopping list for the weekend'), findsOneWidget);
      await tester.drag(find.byType(ListView), const Offset(0, -600));
      await Harness.settle(tester);
      expect(tester.takeException(), isNull);

      // Without an organizer the last step says what is missing.
      c.stage.value = ScanStage.sort;
      await Harness.settle(tester);
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 1));
      expect(
        find.text('go_to_models'.tr),
        findsOneWidget,
        reason: tester.widgetList<Text>(find.byType(Text)).map((t) => t.data).join(' / '),
      );
    });
  }

  appTest('the checked text is saved as a note with its page', (tester) async {
    final c = ScanController(_Reader());
    await tester.runAsync(() async {
      await c.add([(await _photo()).path]);
      await c.read();
    });
    await Harness.pump(tester, ScanView(controller: c));
    final note = await tester.runAsync(() async {
      final parsed = ScanController.noteOf(c.texts);
      return c.saveNote(title: parsed.title, body: parsed.body, plainText: parsed.plainText);
    });
    final files = await tester.runAsync(
      () => sl<AttachmentRepository>().watchFor(AttachmentOwner.note, note!.id).first,
    );
    expect(note!.plainText, contains('قلم'));
    expect(files!.single.fileName, endsWith('.jpg'));
  });

  appTest('a corner can be dragged but never across the page', (tester) async {
    final file = await tester.runAsync(_photo);
    Quad? result;
    await Harness.pump(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () async => result = await CropView.open(
            ScanPage(source: file!, width: 600, height: 800, quad: Quad.whole, found: false),
          ),
          child: const Text('go'),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await Harness.settle(tester);
    await tester.drag(find.byKey(const ValueKey('corner0')), const Offset(60, 90));
    await tester.pump();
    await tester.drag(find.byKey(const ValueKey('corner2')), const Offset(-900, -1200));
    await tester.pump();
    await tester.tap(find.text('done'.tr));
    await Harness.settle(tester);
    expect(result!.corners[0].x, greaterThan(0.08));
    expect(result!.corners[0].y, greaterThan(0.08));
    expect(result!.isConvex, isTrue);
  });

  appTest('a scanned page is added to an open note at the cursor', (tester) async {
    final n = await tester.runAsync(() => sl<NoteRepository>().create(title: 'T', plainText: 'first'));
    final editor = Get.put(NoteEditorController(n!.id), tag: 'x');
    await Harness.settle(tester);
    editor.quill.updateSelection(const TextSelection.collapsed(offset: 5), q.ChangeSource.local);
    final page = ScanController.noteOf(['مرحبا بكم\n\n| a | b |\n|---|---|\n| 1 | 2 |']);
    editor.insertDelta([for (final op in jsonDecode(page.body) as List) (op as Map).cast<String, Object?>()]);
    expect(editor.plainText, startsWith('first\nمرحبا بكم'));
    expect(editor.plainText, contains('1\t2'));
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(editor.save);
    final saved = await tester.runAsync(() => sl<NoteRepository>().getNote(n.id));
    expect(saved!.body, contains('"table"'));
    expect(saved.plainText, contains('1\t2'));
    // The Arabic line runs right to left, the English one doesn't.
    expect(saved.body, contains('"direction":"rtl"'));
    await Get.delete<NoteEditorController>(tag: 'x');
  });
}
