import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nauta/core/services/file_storage.dart';

void main() {
  late Directory dir, handover, outside;
  late FileStorage files;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('storage_test');
    handover = await Directory('${dir.path}/cache').create();
    outside = await Directory('${dir.path}/downloads').create();
    files = FileStorage(root: Directory('${dir.path}/app'), handover: [handover]);
  });
  tearDown(() => dir.delete(recursive: true));

  File put(String path) => File(path)
    ..createSync(recursive: true)
    ..writeAsStringSync('private');

  group('a picked file', () {
    test('is deleted after use when it is a copy made for the app', () async {
      final f = put('${handover.path}/file_picker/1/قائمة.txt');
      expect(await files.usePicked(f.path, (path) => File(path).readAsString()), 'private');
      expect(f.existsSync(), isFalse);
      expect(f.parent.existsSync(), isFalse, reason: 'its empty folder goes too');
      expect(handover.existsSync(), isTrue);
    });

    test('is deleted from the app\'s own temporary folder as well', () async {
      final f = put('${(await files.tempDir()).path}/1_a.txt');
      await files.usePicked(f.path, (_) async {});
      expect(f.existsSync(), isFalse);
      expect((await files.tempDir()).existsSync(), isTrue);
    });

    test('is deleted when using it fails', () async {
      final f = put('${handover.path}/a.txt');
      await expectLater(files.usePicked<void>(f.path, (_) => throw const FormatException()), throwsFormatException);
      expect(f.existsSync(), isFalse);
    });

    test('stays when it is the person\'s own file', () async {
      final own = put('${outside.path}/mine.txt');
      await files.usePicked(own.path, (_) async {});
      await files.usePicked('${handover.path}/../downloads/mine.txt', (_) async {});
      expect(own.existsSync(), isTrue);
      expect(await files.isPickedCopy(own.path), isFalse);
    });

    test('may be gone already', () async {
      final f = put('${handover.path}/a.txt');
      await files.usePicked(f.path, (path) => File(path).delete());
      expect(f.existsSync(), isFalse);
    });

    test('leaves other files in the same folder alone', () async {
      final a = put('${handover.path}/file_picker/a.txt'), b = put('${handover.path}/file_picker/b.txt');
      await files.usePicked(a.path, (_) async {});
      expect(b.existsSync(), isTrue);
    });
  });

  test('old copies of pickers and the share sheet are cleared, nothing else', () async {
    const id = '0b7c6a9e-3f1d-4c55-9a53-6f0f8f0c2d11';
    final old = [
      put('${handover.path}/file_picker/1/a.txt'),
      put('${handover.path}/flutter_file_picker/$id/a.txt'),
      put('${handover.path}/share_plus/note.pdf'),
      put('${handover.path}/$id/photo.jpg'),
      put('${handover.path}/$id.jpg'),
      put('${handover.path}/scaled_photo.jpg'),
      put('${handover.path}/image_picker_$id.jpg'),
    ];
    final kept = [put('${handover.path}/WebView/x'), put('${handover.path}/flutter_callback_cache.json')];
    await files.clearOldExports();
    expect(old.every((f) => f.existsSync()), isTrue, reason: 'they may still be in use');
    await files.clearOldExports(olderThan: const Duration(seconds: -5));
    expect([
      for (final f in old)
        if (f.existsSync()) f.path,
    ], isEmpty);
    expect(kept.every((f) => f.existsSync()), isTrue);
  });
}
