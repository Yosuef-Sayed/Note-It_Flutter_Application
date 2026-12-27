// Renders the Note It! brand assets from the same painter the app uses, so
// icons, splash and in-app logo can never drift apart.
//
//   flutter test tool/render_brand_assets_test.dart && tool/make_icons.sh
//
// Outputs PNG masters into assets/brand/; tool/make_icons.sh resizes them
// into the Android/iOS icon sets.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:note_it/core/theme/app_colors.dart';
import 'package:note_it/core/widgets/brand_mark.dart';

Future<void> _save(String name, int size, void Function(Canvas, Rect) draw) async {
  final rec = ui.PictureRecorder();
  draw(Canvas(rec), Offset.zero & Size.square(size.toDouble()));
  final img = await rec.endRecording().toImage(size, size);
  final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
  File('assets/brand/$name')
    ..createSync(recursive: true)
    ..writeAsBytesSync(bytes!.buffer.asUint8List());
}

/// The mark in the middle of [r], as wide as [share] of it.
void _mark(Canvas c, Rect r, double share, BrandPainter painter) {
  final side = r.width * share;
  c.save();
  c.translate(r.center.dx - side / 2, r.center.dy - side / 2);
  painter.paint(c, Size.square(side));
  c.restore();
}

void main() {
  const accent = AppColors.iris, onDark = Color(0xFFA79CFF);
  final onTile = BrandPainter(letter: Colors.white, fold: Color.lerp(Colors.white, accent, 0.3)!);
  final fold = Color.lerp(accent, AppColors.paper, 0.5)!;

  test('render brand assets', () async {
    // iOS cuts the corners itself, and store icons must not be transparent.
    await _save('icon_ios_1024.png', 1024, (c, r) {
      c.drawRect(r, Paint()..shader = BrandTilePainter.gradient(accent, r));
      _mark(c, r, 0.76, onTile);
    });
    await _save('icon_ios_dark_1024.png', 1024, (c, r) {
      c.drawRect(r, Paint()..shader = BrandTilePainter.gradient(const Color(0xFF1C1831), r));
      _mark(c, r, 0.76, BrandPainter(letter: onDark, fold: Color.lerp(onDark, AppColors.night, 0.5)!));
    });
    // iOS colours this one itself: brightness is all that counts.
    await _save('icon_ios_tinted_1024.png', 1024, (c, r) {
      c.drawRect(r, Paint()..color = const Color(0xFF000000));
      _mark(
        c,
        r,
        0.76,
        const BrandPainter(letter: Color(0xFFD8D8D8), fold: Color(0xFF8C8C8C), note: Color(0xFFFFFFFF)),
      );
    });
    // Android before 8.
    await _save('icon_rounded_1024.png', 1024, (c, r) => const BrandTilePainter(color: accent).paint(c, r.size));
    // Android adaptive foreground: 108 dp, of which the middle 66 always show.
    await _save('icon_adaptive_fg_432.png', 432, (c, r) => _mark(c, r, 0.52, onTile));
    // Themed icons (Android 13+) use only the shape, so the fold and the note
    // are set apart by a gap.
    await _save('icon_adaptive_mono_432.png', 432, (c, r) {
      _mark(c, r, 0.52, const BrandPainter(letter: Colors.white, fold: Color(0x66FFFFFF), note: Color(0xB3FFFFFF)));
    });
    // Splash: Android 12 shows the middle two thirds as a circle.
    await _save(
      'splash_light_768.png',
      768,
      (c, r) => _mark(c, r, 0.42, BrandPainter(letter: accent, fold: fold)),
    );
    await _save(
      'splash_dark_768.png',
      768,
      (c, r) => _mark(c, r, 0.42, BrandPainter(letter: onDark, fold: Color.lerp(onDark, AppColors.night, 0.5)!)),
    );
  });
}
