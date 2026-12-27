import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/localization/app_translations.dart';
import '../../core/services/settings_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../shell/home_shell.dart';

/// Anchors for the product tour (attached once, on the Today tab).
abstract final class TourKeys {
  static final capture = GlobalKey(debugLabel: 'tour.capture');
  static final quickAdd = GlobalKey(debugLabel: 'tour.quickAdd');
  static final hub = GlobalKey(debugLabel: 'tour.hub');
  static final dock = GlobalKey(debugLabel: 'tour.dock');
}

class _Step {
  const _Step(this.key, this.title, this.body);
  final GlobalKey key;
  final String title;
  final String body;
}

/// A short, skippable spotlight tour of the main controls. Replayable from
/// Settings → Help.
abstract final class ProductTour {
  static OverlayEntry? _entry;

  static void start({int attempt = 0}) {
    if (_entry != null) return;
    if (Get.isRegistered<ShellController>()) Get.find<ShellController>().go(0);
    // Wait until the Today tab has laid out (after any route transition);
    // retry briefly if the targets aren't on screen yet.
    Future.delayed(Duration(milliseconds: attempt == 0 ? 450 : 300), () {
      final overlay = Get.key.currentState?.overlay;
      if (overlay == null) return;
      if (TourKeys.capture.currentContext == null && attempt < 8) {
        start(attempt: attempt + 1);
        return;
      }
      final steps = [
        _Step(TourKeys.capture, 'tour_capture_title'.tr, 'tour_capture_body'.tr),
        _Step(TourKeys.quickAdd, 'tour_quick_title'.tr, 'tour_quick_body'.tr),
        _Step(TourKeys.dock, 'tour_dock_title'.tr, 'tour_dock_body'.tr),
        _Step(TourKeys.hub, 'tour_hub_title'.tr, 'tour_hub_body'.tr),
      ].where((s) => s.key.currentContext != null).toList();
      if (steps.isEmpty) return;
      _entry = OverlayEntry(
        builder: (_) => _TourOverlay(steps: steps, onDone: _finish),
      );
      overlay.insert(_entry!);
    });
  }

  static void _finish() {
    _entry?.remove();
    _entry = null;
    Get.find<SettingsService>().setTourDone(true);
  }
}

class _TourOverlay extends StatefulWidget {
  const _TourOverlay({required this.steps, required this.onDone});
  final List<_Step> steps;
  final VoidCallback onDone;
  @override
  State<_TourOverlay> createState() => _TourOverlayState();
}

class _TourOverlayState extends State<_TourOverlay> {
  int _i = 0;

  Rect? _rectOf(GlobalKey k) {
    final box = k.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final step = widget.steps[_i];
    final rect = (_rectOf(step.key) ?? Rect.zero).inflate(8);
    final size = MediaQuery.sizeOf(context);
    final below = rect.center.dy < size.height / 2;
    final last = _i == widget.steps.length - 1;
    return Material(
      color: Colors.transparent,
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              onTap: () {},
              child: TweenAnimationBuilder<Rect?>(
                tween: RectTween(end: rect),
                duration: Motion.medium,
                curve: Motion.stroke,
                builder: (_, r, _) => CustomPaint(painter: _SpotlightPainter(r ?? rect)),
              ),
            ),
          ),
          AnimatedPositioned(
            duration: Motion.medium,
            curve: Motion.stroke,
            left: Gap.xl,
            right: Gap.xl,
            top: below ? rect.bottom + Gap.lg : null,
            bottom: below ? null : size.height - rect.top + Gap.lg,
            child: Container(
              padding: const EdgeInsets.all(Gap.lg),
              decoration: BoxDecoration(
                color: t.raised,
                borderRadius: BorderRadius.circular(Radii.xl),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 24)],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('n_of_m'.trWith({'n': _i + 1, 'm': widget.steps.length}), style: context.text.labelSmall),
                  const SizedBox(height: Gap.xs),
                  Text(step.title, style: context.text.titleLarge),
                  const SizedBox(height: Gap.xs),
                  Text(step.body, style: context.text.bodyMedium?.copyWith(color: t.inkSoft)),
                  const SizedBox(height: Gap.md),
                  Row(
                    children: [
                      TextButton(onPressed: widget.onDone, child: Text('skip'.tr)),
                      const Spacer(),
                      FilledButton(
                        onPressed: () => last ? widget.onDone() : setState(() => _i++),
                        child: Text(last ? 'done'.tr : 'next'.tr),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SpotlightPainter extends CustomPainter {
  _SpotlightPainter(this.hole);
  final Rect hole;
  @override
  void paint(Canvas canvas, Size size) {
    final bg = Path()..addRect(Offset.zero & size);
    final cut = Path()..addRRect(RRect.fromRectAndRadius(hole, const Radius.circular(Radii.xl)));
    canvas.drawPath(
      Path.combine(PathOperation.difference, bg, cut),
      Paint()..color = Colors.black.withValues(alpha: 0.62),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(hole, const Radius.circular(Radii.xl)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white.withValues(alpha: 0.8),
    );
  }

  @override
  bool shouldRepaint(_SpotlightPainter o) => o.hole != hole;
}
