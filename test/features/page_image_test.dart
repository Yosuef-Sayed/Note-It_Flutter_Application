import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:note_it/features/scanner/page_image.dart';

/// A sheet of paper with [lines] bars of "text" on it.
Pixels sheet({int w = 600, int h = 800, int lines = 12, int lineHeight = 14, int step = 40, bool ruled = false}) {
  final p = Pixels.blank(w, h);
  void box(int l, int t, int r, int b, int v) {
    for (var y = t; y < b; y++) {
      for (var x = l; x < r; x++) {
        p.rgba.fillRange((y * w + x) * 4, (y * w + x) * 4 + 3, v);
      }
    }
  }

  for (var i = 0; i < lines; i++) {
    // Letters, not a solid bar.
    for (var x = 80; x < w - 80; x += 12) {
      box(x, 80 + i * step, x + 7, 80 + i * step + lineHeight, 20);
    }
  }
  if (ruled) {
    for (var i = 0; i <= lines; i++) {
      box(60, 67 + i * step, w - 60, 69 + i * step, 20);
    }
    box(60, 67, 62, 67 + lines * step, 20);
    box(w - 62, 67, w - 60, 67 + lines * step, 20);
  }
  return p;
}

/// Photographs [page]: [quad] says where its corners land on a dark table,
/// lit from one side.
Pixels photo(Pixels page, Quad quad, {int w = 900, int h = 1100}) {
  final out = Pixels.blank(w, h);
  final c = [for (final k in quad.corners) (k.x * w, k.y * h)];
  // Inverse bilinear mapping by search over the two triangles.
  (double, double)? at(double x, double y) {
    for (final (a, b, d, ua, ub, ud) in [
      (c[0], c[1], c[2], (0.0, 0.0), (1.0, 0.0), (1.0, 1.0)),
      (c[0], c[2], c[3], (0.0, 0.0), (1.0, 1.0), (0.0, 1.0)),
    ]) {
      final den = (b.$2 - d.$2) * (a.$1 - d.$1) + (d.$1 - b.$1) * (a.$2 - d.$2);
      final p = ((b.$2 - d.$2) * (x - d.$1) + (d.$1 - b.$1) * (y - d.$2)) / den;
      final q = ((d.$2 - a.$2) * (x - d.$1) + (a.$1 - d.$1) * (y - d.$2)) / den;
      final r = 1 - p - q;
      if (p >= 0 && q >= 0 && r >= 0) {
        return (p * ua.$1 + q * ub.$1 + r * ud.$1, p * ua.$2 + q * ub.$2 + r * ud.$2);
      }
    }
    return null;
  }

  final noise = math.Random(4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final o = (y * w + x) * 4;
      final light = 0.62 + 0.36 * x / w;
      final uv = at(x.toDouble(), y.toDouble());
      if (uv == null) {
        final grain = noise.nextInt(14);
        out.rgba
          ..[o] = 92 + grain
          ..[o + 1] = 62 + grain
          ..[o + 2] = 40 + grain;
        continue;
      }
      final s = ((uv.$2 * (page.height - 1)).round() * page.width + (uv.$1 * (page.width - 1)).round()) * 4;
      for (var k = 0; k < 3; k++) {
        out.rgba[o + k] = (page.rgba[s + k] * light).round();
      }
    }
  }
  return out;
}

const tilted = Quad([(x: 0.14, y: 0.08), (x: 0.90, y: 0.05), (x: 0.94, y: 0.93), (x: 0.08, y: 0.90)]);

void main() {
  test('finds a tilted page on a table', () {
    final q = findPage(photo(sheet(), tilted))!;
    for (var i = 0; i < 4; i++) {
      expect(q.corners[i].x, closeTo(tilted.corners[i].x, 0.025));
      expect(q.corners[i].y, closeTo(tilted.corners[i].y, 0.025));
    }
  });

  test('says so when there is no page to see', () {
    final dark = Pixels.blank(300, 400);
    for (var i = 0; i < dark.rgba.length; i++) {
      if (i % 4 != 3) dark.rgba[i] = 70;
    }
    expect(findPage(dark), isNull);
    // A page that fills the photo has no edges in it either.
    expect(findPage(sheet()), isNull);
  });

  test('straightening gives the page upright, and turned when asked', () {
    final src = photo(sheet(), tilted);
    final flat = straighten(src, tilted);
    expect(flat.height, greaterThan(flat.width));
    final turned = straighten(src, tilted, turns: 1);
    expect((turned.width, turned.height), (flat.height, flat.width));
    // The top left corner ends at the top right after a quarter turn.
    int at(Pixels p, double u, double v) =>
        p.rgba[((v * (p.height - 1)).round() * p.width + (u * (p.width - 1)).round()) * 4];
    for (final (u, v) in [(0.05, 0.03), (0.4, 0.3), (0.93, 0.5)]) {
      expect(at(turned, 1 - v, u), closeTo(at(flat, u, v), 40));
    }
  });

  test('cleaning makes uneven light even', () {
    final clean = applyLook(straighten(photo(sheet(), tilted), tilted), PageLook.clean);
    int at(double u, double v) =>
        clean.rgba[((v * clean.height).round() * clean.width + (u * clean.width).round()) * 4 + 1];
    for (final u in [0.06, 0.3, 0.6, 0.94]) {
      expect(at(u, 0.8), greaterThan(235), reason: 'paper at $u');
    }
    final ink = applyLook(straighten(photo(sheet(), tilted), tilted), PageLook.ink);
    final grey = [
      for (var i = 0; i < ink.rgba.length; i += 4)
        if (ink.rgba[i] > 20 && ink.rgba[i] < 235) i,
    ];
    expect(grey.length / (ink.width * ink.height), lessThan(0.08));
  });

  test('an empty page has no text to read', () {
    expect(findText(Pixels.blank(600, 800)), isNull);
    expect(readingParts(Pixels.blank(600, 800), maxTokens: 640), isEmpty);
  });

  test('line height is that of the text, also inside a table', () {
    expect(findText(sheet())!.line, closeTo(14, 1));
    expect(findText(sheet(ruled: true))!.line, closeTo(14, 1));
  });

  test('a page is read without its margins', () {
    final area = findText(sheet(lines: 3))!;
    expect(area.left, inInclusiveRange(60, 80));
    expect(area.bottom, inInclusiveRange(174, 200));
  });

  test('a long page is divided between lines and nothing is lost', () {
    final page = sheet(w: 1000, h: 2400, lines: 55);
    final whole = readingParts(page, maxTokens: 100000);
    expect(whole, hasLength(1));
    final parts = readingParts(page, maxTokens: 900);
    expect(parts.length, greaterThan(2));
    for (final p in parts) {
      expect(p.width * p.height / pixelsPerToken, lessThanOrEqualTo(960));
      // Neither the first nor the last row cuts through letters.
      for (final y in [0, p.height - 1]) {
        for (var x = 0; x < p.width; x++) {
          expect(p.rgba[(y * p.width + x) * 4], greaterThan(200));
        }
      }
    }
    int lines(Pixels p) {
      var n = 0, before = false;
      for (var y = 0; y < p.height; y++) {
        var ink = false;
        for (var x = 0; x < p.width && !ink; x++) {
          ink = p.rgba[(y * p.width + x) * 4] < 110;
        }
        if (ink && !before) n++;
        before = ink;
      }
      return n;
    }

    expect(lines(whole.single), 55);
    expect(parts.fold(0, (a, p) => a + lines(p)), 55);
  });

  test('white on black is turned round, a normal page is left alone', () {
    final page = sheet();
    expect(identical(darkOnLight(page), page), isTrue);
    final board = Pixels.blank(600, 800);
    for (var i = 0; i < board.rgba.length; i++) {
      if (i % 4 != 3) board.rgba[i] = 255 - page.rgba[i];
    }
    expect(darkOnLight(board).rgba, page.rgba);
  });

  test('corners that cross are not a page', () {
    expect(tilted.isConvex, isTrue);
    expect(tilted.move(0, 0.95, 0.95).isConvex, isFalse);
    expect(tilted.move(0, -1, 2).corners[0], (x: 0.0, y: 1.0));
  });
}
