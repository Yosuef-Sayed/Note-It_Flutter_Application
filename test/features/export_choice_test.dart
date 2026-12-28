import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:nauta/core/di/injector.dart';
import 'package:nauta/core/services/file_storage.dart';
import 'package:nauta/domain/entities/entities.dart';
import 'package:nauta/domain/repositories/repositories.dart';
import 'package:nauta/features/notes/note_actions.dart';
import 'package:share_plus_platform_interface/share_plus_platform_interface.dart';

import '../support/harness.dart';

/// Stands in for the system's share sheet and keeps what it was given.
class _Sheet extends SharePlatform {
  final shared = <(String, List<int>)>[];
  @override
  Future<ShareResult> share(ShareParams params) async {
    for (final f in params.files!) {
      shared.add((f.path.split('/').last, File(f.path).readAsBytesSync()));
    }
    return const ShareResult('', ShareResultStatus.success);
  }
}

void main() {
  // The package holds on to the first one it is given.
  final sheet = _Sheet();
  setUp(() {
    SharePlatform.instance = sheet;
    sheet.shared.clear();
  });

  Future<Note> make(WidgetTester tester, {required int files}) async => (await tester.runAsync(() async {
    final n = await sl<NoteRepository>().create(title: 'خطة', plainText: 'text');
    final src = File('${(await sl<FileStorage>().tempDir()).path}/src.txt')..writeAsStringSync('original');
    for (var i = 0; i < files; i++) {
      await sl<AttachmentRepository>().importFile(
        src.path,
        fileName: 'ملف.txt',
        owner: AttachmentOwner.note,
        ownerId: n.id,
      );
    }
    return n;
  }))!;

  Future<void> choose(WidgetTester tester, Note n, List<String> taps) async {
    exportNote(n);
    await Harness.settle(tester);
    for (final key in taps) {
      await tester.tap(find.text(key.tr));
      await Harness.settle(tester, 25);
    }
  }

  Future<List<FileSystemEntity>> left(WidgetTester tester) async =>
      (await tester.runAsync(() async => (await sl<FileStorage>().exportsDir()).listSync()))!;

  for (final locale in const [Locale('en'), Locale('ar')]) {
    appTest('a note with files: one file, or a zip (${locale.languageCode})', (tester) async {
      final n = await make(tester, files: 2);
      await Harness.pump(tester, const Scaffold(), locale: locale, textScale: 1.3);
      await choose(tester, n, ['export_txt', 'export_one']);
      expect(sheet.shared.single.$1, 'خطة.txt');
      expect(utf8.decode(sheet.shared.single.$2), contains('[ملف (2).txt]'));
      expect(await left(tester), isEmpty, reason: 'nothing stays behind');

      await choose(tester, n, ['export_txt', 'export_separate']);
      final (name, bytes) = sheet.shared.last;
      expect(name, 'خطة.zip');
      expect(ZipDecoder().decodeBytes(bytes).map((f) => f.name), [
        'خطة.txt',
        'attachments/ملف.txt',
        'attachments/ملف (2).txt',
      ]);
      expect(await left(tester), isEmpty);
    });
  }

  appTest('without files there is nothing to choose', (tester) async {
    final n = await make(tester, files: 0);
    await Harness.pump(tester, const Scaffold());
    await choose(tester, n, ['export_md']);
    expect(find.text('export_one'.tr), findsNothing);
    expect(sheet.shared.single.$1, 'خطة.md');
  });

  appTest('turning back exports nothing', (tester) async {
    final n = await make(tester, files: 1);
    await Harness.pump(tester, const Scaffold());
    await choose(tester, n, ['export_md']);
    await tester.binding.handlePopRoute();
    await Harness.settle(tester);
    expect(sheet.shared, isEmpty);
    expect(await left(tester), isEmpty);
  });
}
