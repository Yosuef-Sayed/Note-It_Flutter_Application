// Finds, straightens and cleans test photos, and writes what the text model
// would be given:
//
//   dart run tool/bench/page_image_bench.dart <in dir> <out dir> [max tokens]
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:note_it/features/scanner/page_image.dart';

Pixels load(String path) {
  final i = img.decodeImage(File(path).readAsBytesSync())!.convert(numChannels: 4);
  return Pixels(i.width, i.height, Uint8List.fromList(i.getBytes(order: img.ChannelOrder.rgba)));
}

void save(Pixels p, String path) => File(path).writeAsBytesSync(
  img.encodePng(img.Image.fromBytes(width: p.width, height: p.height, bytes: p.rgba.buffer, numChannels: 4), level: 1),
);

void main(List<String> args) {
  final out = Directory(args[1])..createSync(recursive: true);
  final max = args.length > 2 ? int.parse(args[2]) : 2048;
  for (final f in Directory(args[0]).listSync().whereType<File>().where((f) => f.path.endsWith('_photo.jpg'))) {
    final name = f.path.split('/').last.replaceAll('_photo.jpg', '');
    final src = load(f.path);
    final sw = Stopwatch()..start();
    final quad = findPage(src);
    final found = sw.elapsedMilliseconds;
    sw.reset();
    final flat = straighten(src, quad ?? Quad.whole);
    final straight = sw.elapsedMilliseconds;
    sw.reset();
    final clean = applyLook(flat, PageLook.clean);
    final cleaned = sw.elapsedMilliseconds;
    sw.reset();
    final parts = readingParts(clean, maxTokens: max);
    stdout.writeln(
      '${name.padRight(14)} ${quad == null ? 'NO PAGE' : quad.corners.map((c) => '${(c.x * 100).round()},${(c.y * 100).round()}').join(' ')}'
      '  find $found straighten $straight clean $cleaned parts ${sw.elapsedMilliseconds} ms'
      '  line ${findText(clean)?.line} parts ${[for (final p in parts) '${p.width}x${p.height}=${(p.width * p.height / pixelsPerToken).round()}']}',
    );
    save(clean, '${out.path}/${name}_clean.png');
    // One file for the text benches: the parts below each other.
    if (parts.isEmpty) continue;
    final w = parts.map((p) => p.width).reduce(math.max), h = parts.fold(0, (a, p) => a + p.height);
    final all = Pixels.blank(w, h);
    var y = 0;
    for (final p in parts) {
      for (var r = 0; r < p.height; r++) {
        all.rgba.setRange((y + r) * w * 4, (y + r) * w * 4 + p.width * 4, p.rgba, r * p.width * 4);
      }
      y += p.height;
    }
    save(all, '${out.path}/${name}_flat.png');
    File(f.path.replaceAll('_photo.jpg', '.txt')).copySync('${out.path}/$name.txt');
  }
}
