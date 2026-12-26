import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../core/theme/app_theme.dart';

/// A live analog clock with a smoothly sweeping second hand. Repaints from a
/// [Ticker] (paused automatically when the widget is off-screen via
/// TickerMode) and steps once a second when animations are disabled.
class AnalogClock extends StatefulWidget {
  const AnalogClock({super.key, this.size = 240, this.offset = Duration.zero, this.showNumbers = true});
  final double size;

  /// Shift from local time (for world clocks).
  final Duration offset;
  final bool showNumbers;

  @override
  State<AnalogClock> createState() => _AnalogClockState();
}

class _AnalogClockState extends State<AnalogClock> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _now = ValueNotifier(DateTime.now());
  int _lastSecond = -1;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((_) {
      final n = DateTime.now();
      final smooth = !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
      if (smooth || n.second != _lastSecond) {
        _lastSecond = n.second;
        _now.value = n;
      }
    })..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _now.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return RepaintBoundary(
      child: SizedBox.square(
        dimension: widget.size,
        child: CustomPaint(
          painter: _ClockPainter(
            now: _now,
            offset: widget.offset,
            face: t.raised,
            rim: t.line,
            ink: t.ink,
            faint: t.inkFaint,
            accent: t.accent,
            shadow: t.isDark ? Colors.black54 : Colors.black12,
            numbers: widget.showNumbers,
            textStyle: context.text.labelLarge!.copyWith(color: t.inkSoft, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }
}

class _ClockPainter extends CustomPainter {
  _ClockPainter({
    required this.now,
    required this.offset,
    required this.face,
    required this.rim,
    required this.ink,
    required this.faint,
    required this.accent,
    required this.shadow,
    required this.numbers,
    required this.textStyle,
  }) : super(repaint: now);

  final ValueNotifier<DateTime> now;
  final Duration offset;
  final Color face, rim, ink, faint, accent, shadow;
  final bool numbers;
  final TextStyle textStyle;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final time = now.value.add(offset);

    // Face with a soft drop shadow and an inner rim.
    canvas.drawCircle(
      c.translate(0, r * 0.04),
      r * 0.97,
      Paint()
        ..color = shadow
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );
    canvas.drawCircle(c, r * 0.97, Paint()..color = face);
    canvas.drawCircle(
      c,
      r * 0.97,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.02
        ..color = rim,
    );
    canvas.drawCircle(
      c,
      r * 0.86,
      Paint()
        ..shader = RadialGradient(colors: [accent.withValues(alpha: 0.0), accent.withValues(alpha: 0.07)])
            .createShader(Rect.fromCircle(center: c, radius: r * 0.86)),
    );

    // Minute ticks, heavier every 5.
    for (var i = 0; i < 60; i++) {
      final a = i * math.pi / 30;
      final major = i % 5 == 0;
      final p1 = c + Offset(math.sin(a), -math.cos(a)) * r * (major ? 0.78 : 0.82);
      final p2 = c + Offset(math.sin(a), -math.cos(a)) * r * 0.88;
      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..color = major ? ink : faint
          ..strokeWidth = major ? r * 0.022 : r * 0.009
          ..strokeCap = StrokeCap.round,
      );
    }

    if (numbers) {
      for (var h = 1; h <= 12; h++) {
        final a = h * math.pi / 6;
        final tp = TextPainter(
          text: TextSpan(
            text: '$h',
            style: textStyle.copyWith(fontSize: r * 0.12),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final pos = c + Offset(math.sin(a), -math.cos(a)) * r * 0.64;
        tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
      }
    }

    final sec = time.second + time.millisecond / 1000;
    final min = time.minute + sec / 60;
    final hour = (time.hour % 12) + min / 60;

    void hand(double turns, double length, double width, Color color, {double tail = 0.12}) {
      final a = turns * 2 * math.pi;
      final dir = Offset(math.sin(a), -math.cos(a));
      canvas.drawLine(
        c - dir * r * tail,
        c + dir * r * length,
        Paint()
          ..color = color
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round,
      );
    }

    // Shadowed hour & minute hands.
    canvas.save();
    canvas.translate(r * 0.012, r * 0.02);
    hand(hour / 12, 0.45, r * 0.06, shadow);
    hand(min / 60, 0.66, r * 0.04, shadow);
    canvas.restore();
    hand(hour / 12, 0.45, r * 0.06, ink);
    hand(min / 60, 0.66, r * 0.04, ink);

    // Accent second hand with an ink-drop counterweight.
    hand(sec / 60, 0.78, r * 0.014, accent, tail: 0.2);
    final a = sec / 60 * 2 * math.pi;
    canvas.drawCircle(c - Offset(math.sin(a), -math.cos(a)) * r * 0.16, r * 0.035, Paint()..color = accent);
    canvas.drawCircle(c, r * 0.05, Paint()..color = accent);
    canvas.drawCircle(c, r * 0.022, Paint()..color = face);
  }

  @override
  bool shouldRepaint(_ClockPainter o) =>
      o.face != face || o.accent != accent || o.ink != ink || o.offset != offset || o.numbers != numbers;
}
