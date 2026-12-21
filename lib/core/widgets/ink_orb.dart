import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The signature "ink orb": a soft blob whose layers breathe with the voice
/// level. Shared by the recorder and the dock's capture button so both show
/// the same live animation.
class InkOrbPainter extends CustomPainter {
  InkOrbPainter({required this.phase, required this.level, required this.color, required this.idle});
  final double phase;
  final double level;
  final Color color;
  final bool idle;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final base = size.width * (idle ? 0.26 : 0.28);
    for (var layer = 3; layer >= 0; layer--) {
      final path = Path();
      const n = 64;
      for (var i = 0; i <= n; i++) {
        final a = i / n * math.pi * 2;
        final wobble =
            math.sin(a * 3 + phase * math.pi * 2 * (1 + layer * 0.3)) * 0.06 +
            math.sin(a * 5 - phase * math.pi * 2) * 0.04;
        final r = base * (1 + layer * 0.16 + level * (0.35 + layer * 0.12)) * (1 + wobble * (0.6 + level));
        final p = c + Offset(math.cos(a) * r, math.sin(a) * r);
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      path.close();
      final alpha = layer == 0 ? 1.0 : 0.22 - layer * 0.05;
      canvas.drawPath(
        path,
        Paint()
          ..shader = RadialGradient(
            colors: [
              Color.lerp(color, Colors.white, layer == 0 ? 0.25 : 0)!.withValues(alpha: alpha),
              color.withValues(alpha: alpha * 0.85),
            ],
          ).createShader(Rect.fromCircle(center: c, radius: base * 2)),
      );
    }
  }

  @override
  bool shouldRepaint(InkOrbPainter o) => o.phase != phase || o.level != level || o.color != color;
}


/// Small animated orb for buttons. Breathes when idle; reacts to [level]
/// (0..1) while recording. Stops animating when motion is reduced.
class LiveOrb extends StatefulWidget {
  const LiveOrb({super.key, required this.color, required this.size, this.level, this.recording = false, this.child});
  final Color color;
  final double size;

  /// Latest normalized input level, read every frame while recording.
  final double Function()? level;
  final bool recording;
  final Widget? child;

  @override
  State<LiveOrb> createState() => _LiveOrbState();
}

class _LiveOrbState extends State<LiveOrb> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(seconds: 6));
  double _level = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final target = widget.recording ? (widget.level?.call() ?? 0) : 0.12 + 0.08 * math.sin(_c.value * math.pi * 4);
        _level += (target - _level) * 0.25;
        return CustomPaint(
          size: Size.square(widget.size),
          painter: InkOrbPainter(phase: _c.value, level: _level, color: widget.color, idle: !widget.recording),
          child: child,
        );
      },
      child: SizedBox.square(dimension: widget.size, child: Center(child: widget.child)),
    ),
  );
}
