import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// The Note It! mark: a sheet of paper with a folded corner whose
/// exclamation mark is a pen stroke ending in an ink dot.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 48, this.color});
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return CustomPaint(
      size: Size.square(size),
      painter: BrandMarkPainter(accent: color ?? t.accent, paper: Colors.white, ink: const Color(0xFF1D1B24)),
    );
  }
}

class BrandMarkPainter extends CustomPainter {
  BrandMarkPainter({required this.accent, required this.paper, required this.ink, Color? dotColor})
    : dotColor = dotColor ?? accent;
  final Color accent;
  final Color paper;
  final Color ink;

  /// The ink dot of the "!" (defaults to the accent).
  final Color dotColor;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 100;
    // Tile
    final tile = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(24 * s));
    canvas.drawRRect(tile, Paint()..color = accent);
    // Paper sheet with folded corner
    final sheet = Path()
      ..moveTo(26 * s, 18 * s)
      ..lineTo(62 * s, 18 * s)
      ..lineTo(78 * s, 34 * s)
      ..lineTo(78 * s, 78 * s)
      ..quadraticBezierTo(78 * s, 84 * s, 72 * s, 84 * s)
      ..lineTo(28 * s, 84 * s)
      ..quadraticBezierTo(22 * s, 84 * s, 22 * s, 78 * s)
      ..lineTo(22 * s, 24 * s)
      ..quadraticBezierTo(22 * s, 18 * s, 28 * s, 18 * s)
      ..close();
    canvas.drawPath(sheet, Paint()..color = paper);
    final fold = Path()
      ..moveTo(62 * s, 18 * s)
      ..lineTo(62 * s, 30 * s)
      ..quadraticBezierTo(62 * s, 34 * s, 66 * s, 34 * s)
      ..lineTo(78 * s, 34 * s)
      ..close();
    canvas.drawPath(fold, Paint()..color = Color.lerp(paper, ink, 0.12)!);
    // Exclamation: tapered pen stroke + ink dot
    final stroke = Path()
      ..moveTo(47 * s, 32 * s)
      ..quadraticBezierTo(50 * s, 30 * s, 53 * s, 32 * s)
      ..lineTo(51.5 * s, 60 * s)
      ..quadraticBezierTo(50 * s, 62 * s, 48.5 * s, 60 * s)
      ..close();
    canvas.drawPath(stroke, Paint()..color = ink);
    canvas.drawCircle(Offset(50 * s, 71 * s), 4.6 * s, Paint()..color = dotColor);
  }

  @override
  bool shouldRepaint(BrandMarkPainter o) => o.accent != accent || o.dotColor != dotColor;
}
