import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:vibration/vibration.dart';

import '../services/settings_service.dart';
import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';

/// Subtle dotted-notebook texture used behind primary screens.
class DotGrid extends StatelessWidget {
  const DotGrid({super.key, required this.child, this.spacing = 22});
  final Widget child;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return CustomPaint(
      painter: _DotGridPainter(
        color: t.ink.withValues(alpha: t.isDark ? 0.07 : 0.075),
        spacing: spacing,
      ),
      child: child,
    );
  }
}

class _DotGridPainter extends CustomPainter {
  _DotGridPainter({required this.color, required this.spacing});
  final Color color;
  final double spacing;

  static ui.Vertices? _dots;
  static (Size, double)? _dotsFor;

  /// All dots as one mesh. A texture over the whole screen looked the same but
  /// made the phone touch every pixel again in each frame, and ~800 separate
  /// round points were slower still.
  static ui.Vertices _mesh(Size size, double spacing) {
    if (_dotsFor == (size, spacing)) return _dots!;
    // At this size a square turned on its corner looks round.
    const corners = 4, radius = 1.0;
    final cols = (size.width / spacing).ceil(), rows = (size.height / spacing).ceil();
    final points = Float32List(cols * rows * corners * 2);
    final indices = Uint16List(cols * rows * (corners - 2) * 3);
    var v = 0, i = 0;
    for (var y = 0; y < rows; y++) {
      for (var x = 0; x < cols; x++) {
        final first = v ~/ 2;
        for (var c = 0; c < corners; c++) {
          final a = c * 2 * math.pi / corners;
          points[v++] = (x + 0.5) * spacing + math.cos(a) * radius;
          points[v++] = (y + 0.5) * spacing + math.sin(a) * radius;
        }
        for (var c = 1; c < corners - 1; c++) {
          indices[i++] = first;
          indices[i++] = first + c;
          indices[i++] = first + c + 1;
        }
      }
    }
    _dots?.dispose();
    _dotsFor = (size, spacing);
    return _dots = ui.Vertices.raw(ui.VertexMode.triangles, points, indices: indices);
  }

  @override
  void paint(Canvas canvas, Size size) {
    // Indices have 16 bits; that is a screen of 16,000 dots.
    if (size.isEmpty || !size.isFinite || size.width * size.height > 16000 * spacing * spacing) return;
    canvas.drawVertices(_mesh(size, spacing), BlendMode.srcOver, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_DotGridPainter old) => old.color != color || old.spacing != spacing;
}

/// A heading with a hand-drawn highlighter swash behind its lower half -
/// the signature typographic element of Nauta.
class HighlightTitle extends StatelessWidget {
  const HighlightTitle(this.text, {super.key, this.style, this.color});
  final String text;
  final TextStyle? style;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final s = style ?? context.text.headlineMedium!;
    // Align keeps the swash hugging the text even inside Expanded.
    return Align(
      alignment: AlignmentDirectional.centerStart,
      widthFactor: 1,
      child: CustomPaint(
        painter: _SwashPainter(color: color ?? context.tokens.highlighter, rtl: context.isRtl),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Text(text, style: s),
        ),
      ),
    );
  }
}

class _SwashPainter extends CustomPainter {
  _SwashPainter({required this.color, required this.rtl});
  final Color color;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    final top = size.height * 0.52;
    final bottom = size.height * 0.92;
    final slant = 6.0;
    final path = Path()
      ..moveTo(-4, top + 3)
      ..quadraticBezierTo(size.width * 0.5, top - 2, size.width + 4, top)
      ..lineTo(size.width + 4 - slant, bottom)
      ..quadraticBezierTo(size.width * 0.5, bottom + 2, -4 + slant, bottom - 1)
      ..close();
    if (rtl) {
      canvas.save();
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    canvas.drawPath(path, Paint()..color = color);
    if (rtl) canvas.restore();
  }

  @override
  bool shouldRepaint(_SwashPainter old) => old.color != color || old.rtl != rtl;
}

/// Card with a notebook "margin rail" on its leading edge. Directional, so
/// the rail sits on the right in Arabic.
class MarginCard extends StatelessWidget {
  const MarginCard({
    super.key,
    required this.child,
    this.railColor,
    this.color,
    this.onTap,
    this.onLongPress,
    this.padding = const EdgeInsets.all(Gap.lg),
    this.selected = false,
  });

  final Widget child;
  final Color? railColor;
  final Color? color;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final EdgeInsetsGeometry padding;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Pressable(
      onTap: onTap,
      onLongPress: onLongPress,
      child: AnimatedContainer(
        duration: Motion.fast,
        decoration: BoxDecoration(
          color: color ?? t.raised,
          borderRadius: Radii.card,
          border: Border.all(color: selected ? t.accent : t.line, width: selected ? 1.6 : 1),
          boxShadow: t.softShadow,
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            if (railColor != null)
              PositionedDirectional(start: 0, top: 0, bottom: 0, child: Container(width: 4, color: railColor)),
            Padding(padding: padding, child: child),
          ],
        ),
      ),
    );
  }
}

/// Scales down slightly while pressed and gives a light haptic tick.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scale = 0.97,
    this.semanticLabel,
  });
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;
  final String? semanticLabel;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool v) {
    if (widget.onTap == null && widget.onLongPress == null) return;
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: widget.onTap != null,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _set(true),
        onTapUp: (_) => _set(false),
        onTapCancel: () => _set(false),
        onTap: widget.onTap == null
            ? null
            : () {
                Haptics.light();
                widget.onTap!();
              },
        onLongPress: widget.onLongPress == null
            ? null
            : () {
                Haptics.medium();
                widget.onLongPress!();
              },
        child: AnimatedScale(
          scale: _down ? widget.scale : 1,
          duration: Motion.fast,
          curve: Motion.stroke,
          // A label replaces what the child would say, so it is not read twice.
          child: ExcludeSemantics(excluding: widget.semanticLabel != null, child: widget.child),
        ),
      ),
    );
  }
}

/// Haptic feedback that follows the user's vibration preset:
/// * normal - subtle system haptics;
/// * important - stronger, longer pulses (counters, completions, alarms);
/// * off - nothing.
/// Uses platform haptic APIs, which already respect silent/DND rules.
abstract final class Haptics {
  static String get _mode {
    if (!Get.isRegistered<SettingsService>()) return 'normal';
    final s = Get.find<SettingsService>();
    return s.haptics.value ? s.vibration.value : 'off';
  }

  static bool? _hasVibrator;

  static void light() {
    switch (_mode) {
      case 'off':
        return;
      case 'important':
        HapticFeedback.lightImpact();
      default:
        HapticFeedback.selectionClick();
    }
  }

  static void medium() {
    if (_mode == 'off') return;
    _mode == 'important' ? HapticFeedback.heavyImpact() : HapticFeedback.mediumImpact();
  }

  static void success() {
    if (_mode == 'off') return;
    _mode == 'important' ? _pulse(70, 255) : HapticFeedback.lightImpact();
  }

  /// A deliberate tap the person should feel (counter increments, timers).
  static void tick() {
    if (_mode == 'off') return;
    _mode == 'important' ? _pulse(45, 220) : HapticFeedback.selectionClick();
  }

  /// Goal reached / session finished.
  static void celebrate() {
    if (_mode == 'off') return;
    _pattern(_mode == 'important' ? const [0, 90, 70, 90, 70, 160] : const [0, 40, 60, 40]);
  }

  static Future<void> _pulse(int ms, int amplitude) async {
    try {
      _hasVibrator ??= await Vibration.hasVibrator();
      if (_hasVibrator!) {
        await Vibration.vibrate(duration: ms, amplitude: amplitude);
        return;
      }
    } catch (_) {}
    await HapticFeedback.heavyImpact();
  }

  static Future<void> _pattern(List<int> pattern) async {
    try {
      _hasVibrator ??= await Vibration.hasVibrator();
      if (_hasVibrator!) {
        await Vibration.vibrate(pattern: pattern);
        return;
      }
    } catch (_) {}
    await HapticFeedback.heavyImpact();
  }
}

/// Whether decorative animation should be reduced (system setting or the
/// in-app "Reduce motion" switch).
bool reduceMotion(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context) ||
    (Get.isRegistered<SettingsService>() && Get.find<SettingsService>().reduceMotion.value);

/// Round checkbox whose tick is drawn like a pen stroke.
class InkCheck extends StatelessWidget {
  const InkCheck({
    super.key,
    required this.value,
    required this.label,
    required this.onChanged,
    this.color,
    this.size = 26,
  });
  final bool value;

  /// What is ticked off, for screen readers.
  final String label;
  final ValueChanged<bool> onChanged;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = color ?? t.accent;
    return Semantics(
      checked: value,
      enabled: true,
      label: label,
      child: InkResponse(
        radius: kMinTouch / 2,
        onTap: () {
          if (!value) Haptics.success();
          onChanged(!value);
        },
        child: SizedBox(
          width: kMinTouch,
          height: kMinTouch,
          child: Center(
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: value ? 1 : 0),
              duration: Motion.medium,
              curve: Motion.stroke,
              builder: (context, v, _) => CustomPaint(
                size: Size.square(size),
                painter: _InkCheckPainter(
                  progress: v,
                  color: c,
                  border: Color.lerp(t.inkFaint, c, v)!,
                  fillBg: t.raised,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InkCheckPainter extends CustomPainter {
  _InkCheckPainter({required this.progress, required this.color, required this.border, required this.fillBg});
  final double progress;
  final Color color;
  final Color border;
  final Color fillBg;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final center = Offset(r, r);
    canvas.drawCircle(center, r - 1, Paint()..color = Color.lerp(fillBg, color, progress)!);
    canvas.drawCircle(
      center,
      r - 1,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = border,
    );
    if (progress <= 0) return;
    final path = Path()
      ..moveTo(size.width * 0.28, size.height * 0.52)
      ..lineTo(size.width * 0.44, size.height * 0.67)
      ..lineTo(size.width * 0.74, size.height * 0.36);
    final metric = path.computeMetrics().first;
    final drawn = metric.extractPath(0, metric.length * math.min(1, progress * 1.1));
    canvas.drawPath(
      drawn,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_InkCheckPainter o) => o.progress != progress || o.color != color || o.border != border;
}

/// Shimmering placeholder block for loading states.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.height = 16, this.width, this.radius = 8});
  final double height;
  final double? width;
  final double radius;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) => Container(
        height: widget.height,
        width: widget.width,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(widget.radius),
          gradient: LinearGradient(
            begin: Alignment(-1 + _c.value * 3, 0),
            end: Alignment(_c.value * 3, 0),
            colors: [t.sunken, t.line.withValues(alpha: 0.6), t.sunken],
          ),
        ),
      ),
    );
  }
}

class SkeletonList extends StatelessWidget {
  const SkeletonList({super.key, this.count = 5});
  final int count;

  @override
  Widget build(BuildContext context) => ListView.separated(
    padding: const EdgeInsets.all(Gap.xl),
    physics: const NeverScrollableScrollPhysics(),
    itemCount: count,
    separatorBuilder: (_, _) => const SizedBox(height: Gap.md),
    itemBuilder: (_, i) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Skeleton(height: 18, width: 120.0 + (i * 37) % 120),
        const SizedBox(height: Gap.sm),
        const Skeleton(height: 12),
        const SizedBox(height: Gap.xs),
        Skeleton(height: 12, width: 180.0 + (i * 23) % 80),
      ],
    ),
  );
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.trailing, this.count});
  final String title;
  final Widget? trailing;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Gap.xs, Gap.lg, Gap.xs, Gap.sm),
      child: Row(
        children: [
          Text(
            title.toUpperCase(),
            style: context.text.labelMedium?.copyWith(
              letterSpacing: context.isRtl ? 0 : 1.1,
              color: t.inkSoft,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (count != null) ...[
            const SizedBox(width: Gap.sm),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
              decoration: BoxDecoration(color: t.sunken, borderRadius: BorderRadius.circular(Radii.pill)),
              child: Text('$count', style: context.text.labelSmall),
            ),
          ],
          const Spacer(),
          ?trailing,
        ],
      ),
    );
  }
}

/// A titled block of settings.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({super.key, required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title),
        // A Material (not a coloured Container) so list tiles inside can
        // paint their own ink splashes and selection backgrounds.
        Material(
          color: t.raised,
          shape: RoundedRectangleBorder(
            borderRadius: Radii.card,
            side: BorderSide(color: t.line),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(children: children),
        ),
      ],
    );
  }
}
