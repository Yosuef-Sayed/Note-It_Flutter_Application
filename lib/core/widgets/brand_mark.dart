import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// The Note It! mark: the Arabic letter noon, drawn with a broad pen and
/// folded at one corner like paper. Its dot is a square note falling in.
/// Noon starts the word "note" in Arabic, and its bowl is a smile.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 48, this.color});
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: BrandTilePainter(color: color ?? context.tokens.accent),
  );
}

/// The mark on its rounded tile.
class BrandTilePainter extends CustomPainter {
  const BrandTilePainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(size.width * 0.235)),
      Paint()..shader = gradient(color, Offset.zero & size),
    );
    final side = size.width * 0.78;
    canvas.save();
    canvas.translate((size.width - side) / 2, (size.height - side) / 2);
    BrandPainter(letter: Colors.white, fold: Color.lerp(Colors.white, color, 0.3)!).paint(canvas, Size.square(side));
    canvas.restore();
  }

  static Shader gradient(Color c, Rect r) => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color.lerp(c, Colors.white, 0.1)!, Color.lerp(c, AppColors.ink, 0.14)!],
  ).createShader(r);

  @override
  bool shouldRepaint(BrandTilePainter old) => old.color != color;
}

/// The letter and its note, without a tile, in a square.
class BrandPainter extends CustomPainter {
  const BrandPainter({
    required this.letter,
    required this.fold,
    this.note = AppColors.sun,
    this.height = 0,
    this.turn = 0,
    this.give = 0,
  });

  final Color letter, fold, note;

  /// How far above its place the note is, in letter heights.
  final double height;

  /// How far the note has turned, in quarter turns.
  final double turn;

  /// How deep the letter gives way under the note, 0–1.
  final double give;

  static final _letter = Path()
    ..moveTo(12, 47.5)
    ..cubicTo(16, 41.5, 24, 37.5, 33, 37)
    ..cubicTo(30.5, 56.5, 37, 66, 51.5, 66)
    ..cubicTo(66, 66, 72, 56.5, 71.3, 40)
    ..cubicTo(71, 34, 69.8, 28.5, 67.8, 23)
    ..lineTo(78.5, 20)
    ..lineTo(87, 28.8)
    ..cubicTo(89.2, 37, 89.2, 46, 87.6, 53.5)
    ..cubicTo(83.3, 75.5, 69.5, 88, 49.5, 88)
    ..cubicTo(26.5, 88, 12, 73.5, 12, 47.5)
    ..close();

  static final _fold = Path()
    ..moveTo(78.5, 20)
    ..cubicTo(79.6, 23.2, 80.4, 26, 80.9, 28.4)
    ..cubicTo(81.2, 30, 82.4, 30.7, 83.9, 30.2)
    ..lineTo(87, 28.8)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    // The drawing sits a little low in its box; centre what is seen.
    canvas.scale(size.width / 100);
    canvas.translate(0, 1);
    canvas.save();
    canvas.translate(50, 88);
    canvas.scale(1 + 0.05 * give, 1 - 0.09 * give);
    canvas.translate(-50, -88);
    canvas
      ..drawPath(_letter, Paint()..color = letter)
      ..drawPath(_fold, Paint()..color = fold);
    canvas.restore();
    canvas.translate(50, 29.5 - 60 * height + 5 * give);
    canvas.rotate(math.pi / 4 + turn * math.pi / 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 25, height: 25), const Radius.circular(3.2)),
      Paint()..color = note,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(BrandPainter o) =>
      o.letter != letter || o.fold != fold || o.note != note || o.height != height || o.turn != turn || o.give != give;
}

/// The mark without a tile, moving: the note drops in once, or keeps
/// bouncing while something [loading] takes time.
class BrandMotion extends StatefulWidget {
  const BrandMotion({super.key, this.size = 120, this.loading = false});
  final double size;
  final bool loading;

  @override
  State<BrandMotion> createState() => _BrandMotionState();
}

class _BrandMotionState extends State<BrandMotion> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: widget.loading ? 1100 : 1300),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = widget.loading ? 0 : 1;
    } else if (widget.loading) {
      _c.repeat();
    } else if (!_c.isAnimating && !_c.isCompleted) {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  /// Height, turn and give at [v] of the motion.
  (double, double, double) _at(double v) {
    double arc(double x) => 4 * x * (1 - x);
    double dip(double x) => x < 0 || x > 1 ? 0 : math.sin(x * math.pi);
    if (widget.loading) {
      // Up, round, and down again; the letter gives as the note lands.
      return (0.34 * arc(v), v, dip(v < 0.12 ? 0.5 + v / 0.24 : (v - 0.9) / 0.2));
    }
    const land = 0.42, second = 0.72, third = 0.9;
    final height = v < land
        ? 1.1 * (1 - math.pow(v / land, 2))
        : v < second
        ? 0.2 * arc((v - land) / (second - land))
        : v < third
        ? 0.05 * arc((v - second) / (third - second))
        : 0.0;
    return (
      height.toDouble(),
      v < land ? -1 + v / land : 0,
      dip((v - land + 0.02) / 0.16) + 0.4 * dip((v - second) / 0.12),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, _) {
            final (height, turn, give) = _at(_c.value);
            return CustomPaint(
              size: Size.square(widget.size),
              painter: BrandPainter(
                letter: t.accent,
                fold: Color.lerp(t.accent, t.paper, 0.5)!,
                height: height,
                turn: turn,
                give: give,
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Fills a page or panel that is still loading.
class BrandLoader extends StatelessWidget {
  const BrandLoader({super.key, this.size = 56});
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: MaterialLocalizations.of(context).refreshIndicatorSemanticLabel,
    child: Center(child: BrandMotion(size: size, loading: true)),
  );
}
