import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/services/settings_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/ink_slider.dart';
import '../../core/widgets/paper.dart';
import '../../core/widgets/pickers.dart';
import '../../data/database/app_database.dart';
import '../../domain/services/clock_math.dart';
import '../shared/stores.dart';
import 'time_services.dart';

/// Phase palette: warm for focus, cool for breaks.
({Color a, Color b, Color glow}) _palette(PomodoroPhase p, bool dark) => switch (p) {
  PomodoroPhase.focus => (
    a: dark ? const Color(0xFF3A1622) : const Color(0xFFFFE1D6),
    b: dark ? const Color(0xFF24123A) : const Color(0xFFFFF1C9),
    glow: const Color(0xFFFF6B5B),
  ),
  PomodoroPhase.shortBreak => (
    a: dark ? const Color(0xFF0E2A2A) : const Color(0xFFD5F5EC),
    b: dark ? const Color(0xFF10213A) : const Color(0xFFDDEBFF),
    glow: const Color(0xFF2EC4A6),
  ),
  PomodoroPhase.longBreak => (
    a: dark ? const Color(0xFF1E1840) : const Color(0xFFE6DEFF),
    b: dark ? const Color(0xFF0F2438) : const Color(0xFFD9F0FF),
    glow: const Color(0xFF8B7BFF),
  ),
};

class PomodoroView extends StatefulWidget {
  const PomodoroView({super.key});
  @override
  State<PomodoroView> createState() => _PomodoroViewState();
}

class _PomodoroViewState extends State<PomodoroView> with TickerProviderStateMixin {
  final p = Get.find<PomodoroService>();

  /// Ambient loop (bobbing, floating sparkles, drifting blobs).
  late final _loop = AnimationController(vsync: this, duration: const Duration(seconds: 6))..repeat();

  /// One-shot celebration when a phase completes.
  late final _party = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200));
  Worker? _w;

  @override
  void initState() {
    super.initState();
    _w = ever(p.completions, (_) {
      if (mounted) _party.forward(from: 0);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.disableAnimationsOf(context);
    if (still && _loop.isAnimating) _loop.stop();
    if (!still && !_loop.isAnimating) _loop.repeat();
  }

  @override
  void dispose() {
    _w?.dispose();
    _loop.dispose();
    _party.dispose();
    super.dispose();
  }

  String _phaseLabel(PomodoroPhase ph) => switch (ph) {
    PomodoroPhase.focus => 'pomo_focus'.tr,
    PomodoroPhase.shortBreak => 'pomo_short'.tr,
    PomodoroPhase.longBreak => 'pomo_long'.tr,
  };

  Future<void> _pickTask() async {
    final tasks = Get.find<TaskStore>().tasks.where((t) => !t.isDone && !t.isTrashed).toList();
    final picked = await OptionSheet.pick<String>(
      title: 'pomo_task'.tr,
      selected: p.taskId.value ?? '',
      options: [
        Option('', 'pomo_no_task'.tr, icon: Icons.block_rounded),
        for (final t in tasks.take(40)) Option(t.id, t.title, icon: Icons.check_circle_outline_rounded),
      ],
    );
    if (picked != null) p.setTask(picked.value.isEmpty ? null : picked.value);
  }

  Future<void> _settings() async {
    final s = Get.find<SettingsService>();
    await Dialogs.sheet(
      Builder(
        builder: (context) => Padding(
          padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.xl),
          child: Obx(
            () => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('pomo_settings'.tr, style: context.text.titleLarge),
                const SizedBox(height: Gap.md),
                for (final (label, value, min, max, set) in [
                  ('pomo_focus'.tr, s.pomoFocus.value, 5, 90, (int v) => s.setPomodoro(focus: v)),
                  ('pomo_short'.tr, s.pomoShort.value, 1, 30, (int v) => s.setPomodoro(short: v)),
                  ('pomo_long'.tr, s.pomoLong.value, 5, 60, (int v) => s.setPomodoro(long: v)),
                ]) ...[
                  Row(
                    children: [
                      Expanded(child: Text(label, style: context.text.titleSmall)),
                      Text('$value ${'unit_min'.tr}', style: context.text.labelLarge),
                    ],
                  ),
                  InkSlider(
                    name: label,
                    describe: (v) => '${v.round()} ${'unit_min'.tr}',
                    value: value.toDouble(),
                    min: min.toDouble(),
                    max: max.toDouble(),
                    divisions: max - min,
                    onChanged: p.started ? null : (v) => set(v.round()),
                  ),
                ],
                Row(
                  children: [
                    Expanded(child: Text('pomo_long_every'.tr, style: context.text.titleSmall)),
                    IconButton(
                      onPressed: () => s.setPomodoro(every: s.pomoLongEvery.value - 1),
                      icon: const Icon(Icons.remove_rounded),
                    ),
                    Text('${s.pomoLongEvery.value}', style: context.text.titleMedium),
                    IconButton(
                      onPressed: () => s.setPomodoro(every: s.pomoLongEvery.value + 1),
                      icon: const Icon(Icons.add_rounded),
                    ),
                  ],
                ),
                if (p.started) Text('pomo_settings_locked'.tr, style: context.text.bodySmall),
                TextButton(
                  onPressed: () => s.setPomodoro(focus: 25, short: 5, long: 15, every: 4),
                  child: Text('pomo_defaults'.tr),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Obx(() {
      final ph = p.phase.value;
      final pal = _palette(ph, t.isDark);
      final running = p.running.value;
      final every = Get.find<SettingsService>().pomoLongEvery.value;
      return Scaffold(
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: Text('pomodoro'.tr),
          actions: [
            IconButton(tooltip: 'pomo_settings'.tr, onPressed: _settings, icon: const Icon(Icons.tune_rounded)),
          ],
        ),
        body: Stack(
          children: [
            // Drifting soft blobs.
            Positioned.fill(
              child: RepaintBoundary(child: CustomPaint(painter: _Backdrop(_loop, pal.a, pal.b, pal.glow))),
            ),
            SafeArea(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.md, Gap.xl, Gap.huge),
                children: [
                  Center(
                    child: AnimatedSwitcher(
                      duration: Motion.medium,
                      child: Container(
                        key: ValueKey(ph),
                        padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.xs),
                        decoration: BoxDecoration(
                          color: pal.glow.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(Radii.pill),
                        ),
                        child: Text(_phaseLabel(ph), style: context.text.labelLarge?.copyWith(color: pal.glow)),
                      ),
                    ),
                  ),
                  const SizedBox(height: Gap.md),
                  Center(
                    child: SizedBox.square(
                      dimension: 300,
                      child: _Live(
                        active: running,
                        builder: (context) => CustomPaint(
                          painter: _ProgressRing(p.progress, pal.glow, t.isDark ? Colors.white12 : Colors.black12),
                          child: Center(
                            child: SizedBox.square(
                              dimension: 190,
                              child: RepaintBoundary(
                                child: CustomPaint(
                                  painter: _Inko(
                                    loop: _loop,
                                    party: _party,
                                    mood: ph != PomodoroPhase.focus
                                        ? (running ? _Mood.sleepy : _Mood.calm)
                                        : (running ? _Mood.focused : _Mood.calm),
                                    body: pal.glow,
                                    dark: t.isDark,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  _Live(
                    active: running,
                    builder: (context) => Text(
                      ClockMath.countdown(p.remaining),
                      textAlign: TextAlign.center,
                      style: context.text.displayLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures(), FontFeature.liningFigures()],
                        color: t.ink,
                      ),
                    ),
                  ),
                  const SizedBox(height: Gap.sm),
                  // Cycle dots: filled = focus sessions done this cycle.
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < every; i++)
                        AnimatedContainer(
                          duration: Motion.medium,
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: i < p.focusDone.value ? 22 : 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: i < p.focusDone.value ? pal.glow : pal.glow.withValues(alpha: 0.25),
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: Gap.xl),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton.outlined(
                        tooltip: 'reset'.tr,
                        onPressed: p.started || p.focusDone.value > 0 ? p.reset : null,
                        icon: const Icon(Icons.restart_alt_rounded),
                      ),
                      const SizedBox(width: Gap.xl),
                      Pressable(
                        onTap: running ? p.pause : p.start,
                        child: Container(
                          width: 84,
                          height: 84,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: pal.glow,
                            boxShadow: [
                              BoxShadow(
                                color: pal.glow.withValues(alpha: 0.45),
                                blurRadius: 24,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: Icon(
                            running ? Icons.pause_rounded : Icons.play_arrow_rounded,
                            size: 44,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: Gap.xl),
                      IconButton.outlined(
                        tooltip: 'pomo_skip'.tr,
                        onPressed: p.skip,
                        icon: const Icon(Icons.skip_next_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: Gap.lg),
                  Center(
                    child: ActionChip(
                      avatar: const Icon(Icons.link_rounded, size: 18),
                      label: Obx(() {
                        final id = p.taskId.value;
                        final task = id == null
                            ? null
                            : Get.find<TaskStore>().tasks.firstWhereOrNull((x) => x.id == id);
                        return Text(task?.title ?? 'pomo_link_task'.tr, overflow: TextOverflow.ellipsis);
                      }),
                      onPressed: _pickTask,
                    ),
                  ),
                  if (running)
                    Padding(
                      padding: const EdgeInsets.only(top: Gap.md),
                      child: Text('pomo_leave_hint'.tr, textAlign: TextAlign.center, style: context.text.bodySmall),
                    ),
                  const SizedBox(height: Gap.xxl),
                  _Stats(service: p, color: pal.glow),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }
}

class _Live extends StatefulWidget {
  const _Live({required this.active, required this.builder});
  final bool active;
  final WidgetBuilder builder;
  @override
  State<_Live> createState() => _LiveState();
}

class _LiveState extends State<_Live> with SingleTickerProviderStateMixin {
  late final _ticker = createTicker((_) => setState(() {}));
  @override
  void initState() {
    super.initState();
    if (widget.active) _ticker.start();
  }

  @override
  void didUpdateWidget(_Live old) {
    super.didUpdateWidget(old);
    if (widget.active && !_ticker.isActive) _ticker.start();
    if (!widget.active && _ticker.isActive) _ticker.stop();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

// ---------------------------------------------------------------- painters

class _Backdrop extends CustomPainter {
  _Backdrop(this.loop, this.a, this.b, this.glow) : super(repaint: loop);
  final Animation<double> loop;
  final Color a, b, glow;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          colors: [a, b],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(rect),
    );
    final v = loop.value * 2 * math.pi;
    final blob = Paint()..maskFilter = const MaskFilter.blur(BlurStyle.normal, 60);
    canvas.drawCircle(
      Offset(size.width * (0.2 + 0.08 * math.sin(v)), size.height * (0.25 + 0.05 * math.cos(v))),
      size.width * 0.35,
      blob..color = glow.withValues(alpha: 0.18),
    );
    canvas.drawCircle(
      Offset(size.width * (0.85 + 0.06 * math.cos(v)), size.height * (0.6 + 0.06 * math.sin(v))),
      size.width * 0.3,
      blob..color = glow.withValues(alpha: 0.12),
    );
    // Tiny floating stars.
    final star = Paint()..color = glow.withValues(alpha: 0.35);
    for (var i = 0; i < 12; i++) {
      final seed = i * 97.0;
      final x = (math.sin(seed) * 0.5 + 0.5) * size.width;
      final y = (1 - ((loop.value + i / 12) % 1)) * size.height;
      final r = 1.5 + (i % 3);
      _sparkle(canvas, Offset(x + 10 * math.sin(v + i), y), r, star);
    }
  }

  static void _sparkle(Canvas canvas, Offset c, double r, Paint p) {
    final path = Path()
      ..moveTo(c.dx, c.dy - r * 2)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + r * 2, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r * 2)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - r * 2, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r * 2);
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(_Backdrop o) => o.a != a || o.b != b || o.glow != glow;
}

class _ProgressRing extends CustomPainter {
  _ProgressRing(this.progress, this.color, this.track);
  final double progress;
  final Color color, track;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 14;
    // Dashed track like a clock face.
    for (var i = 0; i < 60; i++) {
      final a = i * math.pi / 30 - math.pi / 2;
      final on = i / 60 < progress;
      canvas.drawLine(
        c + Offset(math.cos(a), math.sin(a)) * (r - (i % 5 == 0 ? 10 : 6)),
        c + Offset(math.cos(a), math.sin(a)) * r,
        Paint()
          ..color = on ? color : track
          ..strokeWidth = i % 5 == 0 ? 4 : 2.5
          ..strokeCap = StrokeCap.round,
      );
    }
    final a = -math.pi / 2 + 2 * math.pi * progress;
    final head = c + Offset(math.cos(a), math.sin(a)) * (r + 8);
    canvas.drawCircle(head, 7, Paint()..color = color);
    canvas.drawCircle(head, 3, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_ProgressRing o) => o.progress != progress || o.color != color;
}

enum _Mood { calm, focused, sleepy }

/// Inko, Note It!'s ink-drop mascot, drawn as a cartoon with big glossy eyes.
class _Inko extends CustomPainter {
  _Inko({required this.loop, required this.party, required this.mood, required this.body, required this.dark})
    : super(repaint: Listenable.merge([loop, party]));
  final Animation<double> loop;
  final Animation<double> party;
  final _Mood mood;
  final Color body;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final v = loop.value * 2 * math.pi;
    final pv = party.value;
    final celebrating = pv > 0 && pv < 1;
    final jump = celebrating ? -math.sin(pv * math.pi * 3).abs() * h * 0.12 * (1 - pv) : 0.0;
    final bob = mood == _Mood.sleepy ? math.sin(v) * h * 0.015 : math.sin(v * 2) * h * 0.025;
    final squash = 1 + (mood == _Mood.sleepy ? 0.02 : 0.035) * math.sin(v * 2);

    canvas.save();
    canvas.translate(w / 2, h * 0.56 + bob + jump);
    canvas.scale(1 / squash, squash);

    // Shadow on the floor.
    canvas.drawOval(
      Rect.fromCenter(center: Offset(0, h * 0.36 - bob - jump), width: w * 0.5, height: h * 0.07),
      Paint()..color = Colors.black.withValues(alpha: dark ? 0.35 : 0.12),
    );

    // Ink-drop body.
    final r = w * 0.32;
    final drop = Path()
      ..moveTo(0, -r * 1.55)
      ..cubicTo(r * 0.35, -r * 1.05, r, -r * 0.55, r, 0)
      ..arcToPoint(Offset(-r, 0), radius: Radius.circular(r), clockwise: true)
      ..cubicTo(-r, -r * 0.55, -r * 0.35, -r * 1.05, 0, -r * 1.55)
      ..close();
    canvas.drawPath(
      drop,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.4),
          radius: 1.1,
          colors: [Color.lerp(body, Colors.white, 0.35)!, body, Color.lerp(body, Colors.black, 0.25)!],
          stops: const [0, 0.55, 1],
        ).createShader(Rect.fromCircle(center: Offset(0, -r * 0.3), radius: r * 1.3)),
    );
    // Glossy highlight.
    canvas.drawOval(
      Rect.fromCenter(center: Offset(-r * 0.45, -r * 0.55), width: r * 0.28, height: r * 0.5),
      Paint()..color = Colors.white.withValues(alpha: 0.45),
    );

    // Eyes.
    final blink = mood != _Mood.sleepy && (loop.value * 6 % 1) > 0.95;
    final eyeY = -r * 0.12;
    for (final sx in [-1.0, 1.0]) {
      final c = Offset(sx * r * 0.38, eyeY);
      if (celebrating) {
        // Happy ^ ^ eyes.
        final p = Path()
          ..moveTo(c.dx - r * 0.14, c.dy + r * 0.05)
          ..quadraticBezierTo(c.dx, c.dy - r * 0.16, c.dx + r * 0.14, c.dy + r * 0.05);
        canvas.drawPath(p, _stroke(r * 0.07));
      } else if (mood == _Mood.sleepy || blink) {
        final p = Path()
          ..moveTo(c.dx - r * 0.13, c.dy)
          ..quadraticBezierTo(c.dx, c.dy + r * 0.1, c.dx + r * 0.13, c.dy);
        canvas.drawPath(p, _stroke(r * 0.06));
      } else {
        final eh = mood == _Mood.focused ? r * 0.26 : r * 0.32;
        canvas.drawOval(
          Rect.fromCenter(center: c, width: r * 0.26, height: eh),
          Paint()..color = const Color(0xFF1B1530),
        );
        // Anime sparkle highlights.
        canvas.drawCircle(c.translate(-r * 0.04, -eh * 0.22), r * 0.06, Paint()..color = Colors.white);
        canvas.drawCircle(
          c.translate(r * 0.05, eh * 0.18),
          r * 0.03,
          Paint()..color = Colors.white.withValues(alpha: 0.9),
        );
        if (mood == _Mood.focused) {
          // Determined brows.
          canvas.drawLine(
            c.translate(-r * 0.14 * sx, -r * 0.28),
            c.translate(r * 0.12 * sx, -r * 0.22),
            _stroke(r * 0.05),
          );
        }
      }
    }
    // Blush.
    for (final sx in [-1.0, 1.0]) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(sx * r * 0.62, r * 0.12), width: r * 0.24, height: r * 0.12),
        Paint()..color = const Color(0xFFFF8FB1).withValues(alpha: 0.55),
      );
    }
    // Mouth.
    final mouth = Path();
    if (celebrating) {
      mouth
        ..moveTo(-r * 0.14, r * 0.12)
        ..quadraticBezierTo(0, r * 0.38, r * 0.14, r * 0.12)
        ..close();
      canvas.drawPath(mouth, Paint()..color = const Color(0xFF1B1530));
    } else if (mood == _Mood.sleepy) {
      canvas.drawCircle(Offset(0, r * 0.2), r * 0.05, Paint()..color = const Color(0xFF1B1530));
    } else {
      mouth
        ..moveTo(-r * 0.1, r * 0.14)
        ..quadraticBezierTo(0, r * (mood == _Mood.focused ? 0.2 : 0.26), r * 0.1, r * 0.14);
      canvas.drawPath(mouth, _stroke(r * 0.05));
    }
    canvas.restore();

    // Floating Zz while resting.
    if (mood == _Mood.sleepy) {
      for (var i = 0; i < 3; i++) {
        final p = (loop.value + i / 3) % 1;
        final tp = TextPainter(
          text: TextSpan(
            text: 'z',
            style: TextStyle(
              fontSize: 14 + 10 * p,
              fontWeight: FontWeight.w800,
              color: body.withValues(alpha: (1 - p) * 0.9),
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(w * 0.68 + p * w * 0.15, h * 0.28 - p * h * 0.25));
      }
    }

    // Confetti burst on completion.
    if (celebrating) {
      final rnd = math.Random(7);
      const colors = [Color(0xFFFF6B5B), Color(0xFFFFC93C), Color(0xFF2EC4A6), Color(0xFF8B7BFF), Color(0xFFFF8FB1)];
      for (var i = 0; i < 36; i++) {
        final ang = rnd.nextDouble() * 2 * math.pi;
        final speed = 0.35 + rnd.nextDouble() * 0.5;
        final d = Curves.easeOut.transform(pv) * w * speed;
        final pos = Offset(w / 2, h * 0.45) + Offset(math.cos(ang), math.sin(ang)) * d + Offset(0, pv * pv * h * 0.4);
        canvas.save();
        canvas.translate(pos.dx, pos.dy);
        canvas.rotate(pv * 8 + i);
        canvas.drawRect(
          Rect.fromCenter(center: Offset.zero, width: 8, height: 4),
          Paint()..color = colors[i % colors.length].withValues(alpha: 1 - pv),
        );
        canvas.restore();
      }
    }
  }

  Paint _stroke(double width) => Paint()
    ..color = const Color(0xFF1B1530)
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round;

  @override
  bool shouldRepaint(_Inko o) => o.mood != mood || o.body != body || o.dark != dark;
}

// ---------------------------------------------------------------------- stats

class _Stats extends StatelessWidget {
  const _Stats({required this.service, required this.color});
  final PomodoroService service;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.all(Gap.lg),
      decoration: BoxDecoration(
        color: t.raised.withValues(alpha: 0.85),
        borderRadius: Radii.card,
        border: Border.all(color: t.line),
      ),
      child: StreamBuilder<List<PomodoroDay>>(
        stream: service.watchDays(),
        builder: (context, snap) {
          final days = snap.data ?? const <PomodoroDay>[];
          final today = days.isEmpty ? null : days.last;
          final max = days.fold(1, (m, d) => d.focusMinutes > m ? d.focusMinutes : m);
          final week = days.fold(0, (a, d) => a + d.focusMinutes);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('pomo_stats'.tr, style: context.text.titleMedium),
              const SizedBox(height: Gap.md),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: Gap.md,
                children: [
                  _stat(context, '${today?.focusMinutes ?? 0}', 'pomo_today_min'.tr),
                  _stat(context, '${today?.sessions ?? 0}', 'pomo_today_sessions'.tr),
                  _stat(context, Fmt.minutesTotal(week), 'pomo_week'.tr),
                ],
              ),
              const SizedBox(height: Gap.lg),
              SizedBox(
                height: 90,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final d in days)
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Tooltip(
                              message: '${d.focusMinutes} ${'unit_min'.tr}',
                              child: AnimatedContainer(
                                duration: Motion.slow,
                                curve: Motion.stroke,
                                height: 4 + 56 * d.focusMinutes / max,
                                margin: const EdgeInsets.symmetric(horizontal: 6),
                                decoration: BoxDecoration(
                                  color: d == days.last ? color : color.withValues(alpha: 0.4),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(Fmt.weekdayNarrow(d.day.weekday), style: context.text.labelSmall),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: Gap.lg),
              Text('pomo_history'.tr, style: context.text.labelMedium),
              StreamBuilder<List<PomodoroSessionRow>>(
                stream: service.watchHistory(limit: 8),
                builder: (context, h) {
                  final rows = h.data ?? const <PomodoroSessionRow>[];
                  if (rows.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: Gap.md),
                      child: Text('pomo_history_empty'.tr, style: context.text.bodySmall),
                    );
                  }
                  return Column(
                    children: [
                      for (final r in rows)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            r.kind == 0 ? Icons.local_fire_department_rounded : Icons.free_breakfast_rounded,
                            color: r.completed ? color : t.inkFaint,
                          ),
                          title: Text(
                            '${[PomodoroPhase.focus, PomodoroPhase.shortBreak, PomodoroPhase.longBreak][r.kind.clamp(0, 2)] == PomodoroPhase.focus ? 'pomo_focus'.tr : 'pomo_break'.tr} · ${r.actualSeconds ~/ 60} ${'unit_min'.tr}',
                          ),
                          subtitle: Text(
                            '${Fmt.dayMonth(r.startedAt.toLocal())} ${Fmt.time(r.startedAt.toLocal())}${r.completed ? '' : ' · ${'pomo_skipped'.tr}'}',
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _stat(BuildContext context, String value, String label) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            maxLines: 1,
            style: context.text.headlineSmall?.copyWith(fontWeight: FontWeight.w800, color: color),
          ),
        ),
        Text(label, style: context.text.bodySmall),
      ],
    ),
  );
}
