import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:nauta/core/services/file_storage.dart';
import 'package:nauta/features/ai_assistant/ai_engines.dart';
import 'package:nauta/features/scanner/page_image.dart';
import 'package:nauta/features/scanner/page_reader.dart';
import 'package:nauta/features/scanner/scan_controller.dart';

import 'page_image_test.dart' show photo, sheet, tilted;

class FakeReader implements PageReader {
  FakeReader(this.answer);
  final Future<List<String>> Function(List<List<Uint8List>> pages, bool Function() stopped) answer;
  List<List<Uint8List>>? given;

  @override
  int get maxTokens => 400;

  @override
  Future<List<String>> read(
    List<List<Uint8List>> pages, {
    required bool Function() stopped,
    void Function(int page, int part, String text)? onText,
  }) {
    given = pages;
    onText?.call(0, 0, 'so far');
    return answer(pages, stopped);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late FileStorage files;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('scan_test');
    files = FileStorage(root: dir);
  });
  tearDown(() async {
    // A closed scanner clears its own folder in the background, so files can
    // vanish while this walks through them.
    while (dir.existsSync()) {
      try {
        await dir.delete(recursive: true);
      } on PathNotFoundException {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    }
  });

  Future<String> save(String name, Pixels p, {int? orientation}) async {
    final i = img.Image.fromBytes(width: p.width, height: p.height, bytes: p.rgba.buffer, numChannels: 4);
    if (orientation != null) i.exif.imageIfd.orientation = orientation;
    final f = File('${dir.path}/$name')..writeAsBytesSync(img.encodeJpg(i, quality: 90));
    return f.path;
  }

  ScanController controller(FakeReader r) => ScanController(r, files: files);

  test('the copy a picker hands over is gone once the photo is in the scan', () async {
    final handed = File(await save('a.jpg', photo(sheet(), tilted)));
    final copy = await handed.copy('${(await files.tempDir()).path}/a.jpg');
    final c = controller(FakeReader((_, _) async => []));
    expect(await c.add([copy.path, handed.path]), 0);
    expect(c.pages, hasLength(2));
    expect(copy.existsSync(), isFalse);
    expect(handed.existsSync(), isTrue, reason: 'not a copy made for the app');
    c.onClose();
  });

  test('a photo becomes a straight page, and changes make a new one', () async {
    final c = controller(FakeReader((_, _) async => []));
    expect(await c.add([await save('a.jpg', photo(sheet(), tilted))]), 0);
    final page = c.pages.single;
    expect(page.found, isTrue);
    final made = img.decodeJpg(page.result!.readAsBytesSync())!;
    expect(made.height, greaterThan(made.width));

    await c.change(0, turns: 1);
    final turned = img.decodeJpg(c.pages.single.result!.readAsBytesSync())!;
    expect((turned.width, turned.height), (made.height, made.width));
    c.onClose();
  });

  test('the next scan has its own files, and keeps them when the last one closes', () async {
    // The picture cache goes by the file's path: a name used twice shows the
    // page of the scan before.
    final path = await save('a.jpg', sheet());
    final first = controller(FakeReader((_, _) async => []));
    await first.add([path]);
    final second = controller(FakeReader((_, _) async => []));
    await second.add([path]);
    expect(second.pages.single.result!.path, isNot(first.pages.single.result!.path));
    expect(second.pages.single.source.path, isNot(first.pages.single.source.path));
    expect(first.pages.single.result!.existsSync(), isTrue);

    first.onClose();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(second.pages.single.result!.existsSync(), isTrue);
    second.onClose();
  });

  test('pages of a scan the system interrupted are cleared', () async {
    final old = File('${(await files.dir('tmp/scan/123')).path}/page0.jpg')..writeAsStringSync('x');
    final c = controller(FakeReader((_, _) async => []));
    await c.add([await save('a.jpg', sheet())]);
    expect(old.existsSync(), isFalse);
    c.onClose();
  });

  test('a photo taken with the phone on its side is upright', () async {
    final c = controller(FakeReader((_, _) async => []));
    // Orientation 6: the camera stored the picture lying on its side.
    await c.add([await save('side.jpg', sheet(w: 800, h: 600, lines: 8), orientation: 6)]);
    expect(c.pages.single.width, lessThan(c.pages.single.height));
    c.onClose();
  });

  test('files that are not pictures are counted, not fatal', () async {
    final c = controller(FakeReader((_, _) async => []));
    final bad = File('${dir.path}/x.jpg')..writeAsStringSync('not a picture');
    expect(await c.add([bad.path, await save('a.jpg', sheet())]), 1);
    expect(c.pages, hasLength(1));
    c.onClose();
  });

  test('pages are read in order and reach the review', () async {
    final reader = FakeReader((pages, _) async => ['# One', 'Two']);
    final c = controller(reader);
    await c.add([await save('a.jpg', sheet()), await save('b.jpg', sheet(lines: 4))]);
    await c.read();
    expect(c.problem.value, isNull);
    expect(c.stage.value, ScanStage.review);
    expect(c.texts, ['# One', 'Two']);
    expect(reader.given, hasLength(2));
    // What the model sees has no margins, so it is far smaller than the page.
    final seen = img.decodeJpg(reader.given![1].single)!;
    expect(seen.width / seen.height, greaterThan(2));
    c.onClose();
  });

  test('a page without text is never given to the model', () async {
    final reader = FakeReader((_, _) async => ['Finish the Flutter project']);
    final c = controller(reader);
    await c.add([await save('empty.jpg', Pixels.blank(600, 800))]);
    await c.read();
    expect(reader.given, isNull);
    expect(c.problem.value, ScanProblem.emptyPage);
    expect(c.stage.value, ScanStage.pages);
    c.onClose();
  });

  test('what goes wrong is told apart', () async {
    for (final (error, problem) in [
      (const AiUnavailable(AiUnavailableReason.noScannerModel), ScanProblem.noModel),
      (const AiUnavailable(AiUnavailableReason.insufficientMemory), ScanProblem.memory),
      (Exception('x'), ScanProblem.failed),
    ]) {
      final c = controller(FakeReader((_, _) async => throw error));
      await c.add([await save('a.jpg', sheet())]);
      await c.read();
      expect(c.problem.value, problem);
      expect(c.stage.value, ScanStage.pages);
      c.onClose();
    }
  });

  test('stopping leaves the pages and drops a late answer', () async {
    late final ScanController c;
    c = controller(
      FakeReader((_, stopped) async {
        c.stop();
        expect(stopped(), isTrue);
        return ['late'];
      }),
    );
    await c.add([await save('a.jpg', sheet())]);
    await c.read();
    expect(c.stage.value, ScanStage.pages);
    expect(c.texts, isEmpty);
    expect(c.pages, hasLength(1));
    c.onClose();
  });

  test('photos do not stay behind', () async {
    final c = controller(FakeReader((_, _) async => []));
    await c.add([await save('a.jpg', sheet())]);
    final kept = c.pages.single.source;
    expect(kept.existsSync(), isTrue);
    c.onClose();
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(kept.existsSync(), isFalse);
  });
}
