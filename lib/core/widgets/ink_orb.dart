import 'dart:async';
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
      const n = 40; // smooth at every size the orb is drawn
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
      if (layer > 0) {
        // Too faint to show a gradient, and this is drawn all the time.
        canvas.drawPath(path, Paint()..color = color.withValues(alpha: (0.22 - layer * 0.05) * 0.93));
        continue;
      }
      canvas.drawPath(
        path,
        Paint()
          ..shader = RadialGradient(colors: [Color.lerp(color, Colors.white, 0.25)!, color.withValues(alpha: 0.85)])
              .createShader(Rect.fromCircle(center: c, radius: base * 2)),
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

class _LiveOrbState extends State<LiveOrb> with WidgetsBindingObserver {
  /// A gentle idle wave looks identical at 30 fps, while a per-vsync ticker
  /// kept the whole screen redrawing at up to 120 fps with nothing going on.
  static const _idleFrame = Duration(milliseconds: 33);
  static const _liveFrame = Duration(milliseconds: 16);
  static const _periodMs = 6000;

  final _tick = ValueNotifier(0.0);
  final _clock = Stopwatch()..start();
  Timer? _timer;
  bool _visible = true, _foreground = true, _still = false;
  double _level = 0.12;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible = TickerMode.valuesOf(context).enabled;
    _still = MediaQuery.disableAnimationsOf(context);
    _sync();
  }

  @override
  void didUpdateWidget(LiveOrb old) {
    super.didUpdateWidget(old);
    if (old.recording != widget.recording) _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed || state == AppLifecycleState.inactive;
    _sync();
  }

  void _sync() {
    _timer?.cancel();
    _timer = null;
    if (!_visible || !_foreground || _still) return;
    _timer = Timer.periodic(widget.recording ? _liveFrame : _idleFrame, (_) => _advance());
  }

  void _advance() {
    final phase = (_clock.elapsedMilliseconds % _periodMs) / _periodMs;
    final target = widget.recording ? (widget.level?.call() ?? 0) : 0.12 + 0.08 * math.sin(phase * math.pi * 4);
    _level += (target - _level) * (widget.recording ? 0.25 : 0.4);
    _tick.value = phase;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _tick.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: ValueListenableBuilder(
      valueListenable: _tick,
      builder: (context, phase, child) => CustomPaint(
        size: Size.square(widget.size),
        painter: InkOrbPainter(phase: phase, level: _level, color: widget.color, idle: !widget.recording),
        child: child,
      ),
      child: SizedBox.square(
        dimension: widget.size,
        child: Center(child: widget.child),
      ),
    ),
  );
}
