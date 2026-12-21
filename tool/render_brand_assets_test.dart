// Renders the Note It! brand assets from the same vector painter the app
// uses, so icons, splash and in-app logo can never drift apart.
//
//   flutter test tool/render_brand_assets_test.dart
//
// Outputs PNG masters into assets/brand/; tool/make_icons.sh resizes them
// into the Android/iOS icon sets.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:note_it/features/onboarding/brand_mark.dart';

const accent = Color(0xFF5B4CF0);
const ink = Color(0xFF1D1B24);
const paper = Color(0xFFFFFDF8);

Future<void> _save(String name, int size, void Function(Canvas, Size) draw) async {
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec);
  draw(canvas, Size.square(size.toDouble()));
  final img = await rec.endRecording().toImage(size, size);
  final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
  final f = File('assets/brand/$name')..createSync(recursive: true);
  f.writeAsBytesSync(bytes!.buffer.asUint8List());
}

/// Mark without its own tile, scaled into [rect].
void _sheet(Canvas c, Rect rect) {
  c.save();
  c.translate(rect.left, rect.top);
  c.scale(rect.width / 100);
  // Draw the full mark at 100x100 but with a transparent tile.
  BrandMarkPainter(
    accent: const Color(0x00000000),
    paper: paper,
    ink: ink,
    dotColor: accent,
  ).paint(c, const Size(100, 100));
  c.restore();
}

void main() {
  test('render brand assets', () async {
    // iOS master: full-bleed square (iOS applies its own corner mask, and
    // App Store icons must not have transparency).
    await _save('icon_ios_1024.png', 1024, (c, s) {
      c.drawRect(Offset.zero & s, Paint()..color = accent);
      _sheet(c, Rect.fromCenter(center: s.center(Offset.zero), width: s.width * 0.92, height: s.height * 0.92));
    });
    // Legacy Android / Play Store 512 icon: rounded tile.
    await _save('icon_rounded_1024.png', 1024, (c, s) {
      BrandMarkPainter(accent: accent, paper: paper, ink: ink).paint(c, s);
    });
    // Android adaptive foreground (108dp canvas, art inside 66dp safe zone).
    await _save('icon_adaptive_fg_432.png', 432, (c, s) {
      final safe = s.width * 66 / 108;
      _sheet(c, Rect.fromCenter(center: s.center(Offset.zero), width: safe * 1.18, height: safe * 1.18));
    });
    // Monochrome (themed icons, Android 13+): single-color silhouette.
    await _save('icon_adaptive_mono_432.png', 432, (c, s) {
      final safe = s.width * 66 / 108;
      final r = Rect.fromCenter(center: s.center(Offset.zero), width: safe * 1.18, height: safe * 1.18);
      c.save();
      c.translate(r.left, r.top);
      c.scale(r.width / 100);
      BrandMarkPainter(
        accent: const Color(0x00000000),
        paper: Colors.white,
        ink: const Color(0x00000000),
        dotColor: const Color(0x00000000),
      ).paint(c, const Size(100, 100));
      c.restore();
    });
    // Splash logo (transparent background).
    await _save('splash_logo_768.png', 768, (c, s) {
      c.save();
      c.translate(s.width * 0.25, s.height * 0.25);
      BrandMarkPainter(accent: accent, paper: paper, ink: ink).paint(c, Size.square(s.width * 0.5));
      c.restore();
    });
  });
}
