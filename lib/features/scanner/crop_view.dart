import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/paper.dart';
import 'page_image.dart';
import 'scan_controller.dart';

/// The photo with the page's four corners, which can be dragged. Returns the
/// new outline, or null when nothing was changed.
class CropView extends StatefulWidget {
  const CropView({super.key, required this.page});
  final ScanPage page;

  static Future<Quad?> open(ScanPage page) =>
      Navigator.of(Get.context!)
          .push<Quad>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => CropView(page: page)));

  @override
  State<CropView> createState() => _CropViewState();
}

class _CropViewState extends State<CropView> {
  late Quad _quad = widget.page.quad;
  int? _held;

  static const _touch = 56.0;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final page = widget.page;
    return Scaffold(
      backgroundColor: const Color(0xFF101114),
      appBar: AppBar(
        backgroundColor: const Color(0xFF101114),
        foregroundColor: Colors.white,
        title: Text('scan_edges'.tr, style: context.text.titleLarge?.copyWith(color: Colors.white)),
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            onPressed: () => setState(() => _quad = Quad.whole),
            child: Text('scan_whole_photo'.tr),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(Gap.sm),
                // Positions on a photo are the same in every language.
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final k = math.min((box.maxWidth - _touch) / page.width, (box.maxHeight - _touch) / page.height);
                      final size = Size(page.width * k, page.height * k);
                      return Center(
                        child: SizedBox.fromSize(
                          size: size + const Offset(_touch, _touch),
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Positioned.fromRect(
                                rect: const Offset(_touch / 2, _touch / 2) & size,
                                child: Image.file(
                                  page.source,
                                  fit: BoxFit.fill,
                                  cacheWidth: 1400,
                                  excludeFromSemantics: true,
                                ),
                              ),
                              Positioned.fromRect(
                                rect: const Offset(_touch / 2, _touch / 2) & size,
                                child: CustomPaint(painter: _OutlinePainter(_quad, t.accent)),
                              ),
                              for (var i = 0; i < 4; i++) _handle(i, size),
                              if (_held case final i?) _loupe(i, size),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.lg),
              child: Text(
                'scan_edges_hint'.tr,
                textAlign: TextAlign.center,
                style: context.text.bodySmall?.copyWith(color: Colors.white70),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.lg),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(onPressed: () => Navigator.pop(context, _quad), child: Text('done'.tr)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _handle(int i, Size size) {
    final c = _quad.corners[i];
    return Positioned(
      left: c.x * size.width,
      top: c.y * size.height,
      width: _touch,
      height: _touch,
      child: Semantics(
        label: 'scan_corner'.tr,
        child: GestureDetector(
          key: ValueKey('corner$i'),
          behavior: HitTestBehavior.opaque,
          onPanStart: (_) {
            Haptics.light();
            setState(() => _held = i);
          },
          onPanUpdate: (d) {
            final now = _quad.corners[i];
            final moved = _quad.move(i, now.x + d.delta.dx / size.width, now.y + d.delta.dy / size.height);
            // Sides that cross don't make a page.
            if (moved.isConvex) setState(() => _quad = moved);
          },
          onPanEnd: (_) => setState(() => _held = null),
          onPanCancel: () => setState(() => _held = null),
          child: Center(
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
                border: Border.all(color: context.tokens.accent, width: 4),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Shows what the finger covers.
  Widget _loupe(int i, Size size) {
    const d = 104.0;
    final c = _quad.corners[i];
    final x = c.x * size.width + _touch / 2, y = c.y * size.height + _touch / 2;
    final left = (x - d / 2).clamp(0.0, math.max(0.0, size.width + _touch - d)).toDouble();
    final top = y > d + 40 ? y - d - 36 : y + 36;
    return Positioned(
      left: left,
      top: top,
      child: IgnorePointer(
        child: RawMagnifier(
          size: const Size.square(d),
          magnificationScale: 2,
          focalPointOffset: Offset(x - left - d / 2, y - top - d / 2),
          decoration: MagnifierDecoration(
            shape: CircleBorder(side: BorderSide(color: context.tokens.accent, width: 3)),
          ),
        ),
      ),
    );
  }
}

class _OutlinePainter extends CustomPainter {
  const _OutlinePainter(this.quad, this.color);
  final Quad quad;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final page = Path()..addPolygon([for (final c in quad.corners) Offset(c.x * size.width, c.y * size.height)], true);
    final all = Path()..addRect(Offset.zero & size);
    canvas
      ..drawPath(Path.combine(PathOperation.difference, all, page), Paint()..color = Colors.black54)
      ..drawPath(
        page,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = color,
      );
  }

  @override
  bool shouldRepaint(_OutlinePainter old) => old.quad != quad || old.color != color;
}
