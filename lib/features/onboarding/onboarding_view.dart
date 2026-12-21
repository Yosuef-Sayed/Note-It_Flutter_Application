import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/services/settings_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/paper.dart';
import '../../routes/app_routes.dart';
import 'brand_mark.dart';

/// Three calm pages, a language switch, and no forced account.
class OnboardingView extends StatefulWidget {
  const OnboardingView({super.key});
  @override
  State<OnboardingView> createState() => _OnboardingViewState();
}

class _OnboardingViewState extends State<OnboardingView> with SingleTickerProviderStateMixin {
  final _pager = PageController();
  late final _anim = AnimationController(vsync: this, duration: const Duration(seconds: 8))..repeat();
  int _page = 0;

  @override
  void dispose() {
    _pager.dispose();
    _anim.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    await Get.find<SettingsService>().completeOnboarding();
    await Get.offAllNamed(Routes.home);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final settings = Get.find<SettingsService>();
    final pages = [
      ('onb_1_title'.tr, 'onb_1_body'.tr, _Scene.notes),
      ('onb_2_title'.tr, 'onb_2_body'.tr, _Scene.voice),
      ('onb_3_title'.tr, 'onb_3_body'.tr, _Scene.privacy),
    ];
    return Scaffold(
      body: DotGrid(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.md, Gap.md, 0),
                child: Row(
                  children: [
                    const BrandMark(size: 34),
                    const SizedBox(width: Gap.sm),
                    Text('app_name'.tr, textDirection: TextDirection.ltr, style: context.text.titleLarge?.copyWith(fontFamily: kDisplayFont)),
                    const Spacer(),
                    Obx(
                      () => TextButton.icon(
                        onPressed: () =>
                            settings.setLocale(settings.effectiveLocale.languageCode == 'ar' ? 'en' : 'ar'),
                        icon: const Icon(Icons.translate_rounded, size: 18),
                        label: Text(settings.effectiveLocale.languageCode == 'ar' ? 'English' : 'العربية'),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pager,
                  itemCount: pages.length,
                  onPageChanged: (i) => setState(() => _page = i),
                  itemBuilder: (_, i) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Gap.xxl),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: SizedBox(
                            height: 280,
                            child: AnimatedBuilder(
                              animation: _anim,
                              builder: (_, _) => CustomPaint(
                                size: const Size(280, 280),
                                painter: _ScenePainter(scene: pages[i].$3, t: _anim.value, tokens: t),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: Gap.xxxl),
                        HighlightTitle(pages[i].$1, style: context.text.displaySmall),
                        const SizedBox(height: Gap.lg),
                        Text(pages[i].$2, style: context.text.bodyLarge?.copyWith(color: t.inkSoft, height: 1.6)),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(Gap.xxl, 0, Gap.xxl, Gap.xl),
                child: Row(
                  children: [
                    for (var i = 0; i < pages.length; i++)
                      AnimatedContainer(
                        duration: Motion.medium,
                        curve: Motion.stroke,
                        margin: const EdgeInsetsDirectional.only(end: 6),
                        width: i == _page ? 28 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: i == _page ? t.accent : t.line,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    const Spacer(),
                    if (_page < pages.length - 1) TextButton(onPressed: _finish, child: Text('skip'.tr)),
                    const SizedBox(width: Gap.sm),
                    FilledButton(
                      onPressed: () => _page == pages.length - 1
                          ? _finish()
                          : _pager.nextPage(duration: Motion.slow, curve: Motion.stroke),
                      child: Text(_page == pages.length - 1 ? 'onb_get_started'.tr : 'next'.tr),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _Scene { notes, voice, privacy }

/// Hand-built vector scenes (no bitmap assets) that animate gently.
class _ScenePainter extends CustomPainter {
  _ScenePainter({required this.scene, required this.t, required this.tokens});
  final _Scene scene;
  final double t;
  final NoteItTokens tokens;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final ink = Paint()
      ..color = tokens.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final paper = Paint()..color = tokens.raised;
    final accent = Paint()..color = tokens.accent;
    final soft = Paint()..color = tokens.accentSoft;
    final wave = math.sin(t * math.pi * 2);

    canvas.drawCircle(c, size.width * 0.44, soft);
    switch (scene) {
      case _Scene.notes:
        for (var i = 2; i >= 0; i--) {
          canvas.save();
          canvas.translate(c.dx, c.dy);
          canvas.rotate((i - 1) * 0.16 + wave * 0.02 * (i + 1));
          final r = RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(0, i * 6.0), width: 140, height: 170),
            const Radius.circular(18),
          );
          canvas.drawRRect(r, paper);
          canvas.drawRRect(r, ink);
          canvas.restore();
        }
        final lines = [(-40.0, 70.0), (-14.0, 90.0), (12.0, 60.0), (38.0, 80.0)];
        for (final (y, w) in lines) {
          canvas.drawLine(
            Offset(c.dx - 50, c.dy + y),
            Offset(c.dx - 50 + w * (0.85 + 0.15 * wave), c.dy + y),
            ink..color = tokens.inkFaint,
          );
        }
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(c.dx - 54, c.dy - 50, 76, 14), const Radius.circular(4)),
          Paint()..color = tokens.highlighter,
        );
      case _Scene.voice:
        final pulse = (t * 3) % 1;
        for (var k = 0; k < 3; k++) {
          final p = (pulse + k / 3) % 1;
          canvas.drawCircle(
            c,
            50 + p * 80,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3
              ..color = tokens.accent.withValues(alpha: (1 - p) * 0.6),
          );
        }
        canvas.drawCircle(c, 50, accent);
        final mic = Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: c.translate(0, -6), width: 22, height: 36),
            const Radius.circular(11),
          ),
          mic,
        );
        canvas.drawArc(
          Rect.fromCenter(center: c.translate(0, -2), width: 38, height: 40),
          0.2,
          math.pi - 0.4,
          false,
          mic,
        );
        canvas.drawLine(c.translate(0, 18), c.translate(0, 26), mic);
        // Little cards flying out = separated items.
        for (var k = 0; k < 3; k++) {
          final a = -math.pi / 2 + (k - 1) * 0.9 + wave * 0.05;
          final d = 105.0 + 6 * math.sin(t * math.pi * 2 + k);
          final o = c + Offset(math.cos(a) * d, math.sin(a) * d);
          final r = RRect.fromRectAndRadius(
            Rect.fromCenter(center: o, width: 54, height: 34),
            const Radius.circular(8),
          );
          canvas.drawRRect(r, paper);
          canvas.drawRRect(r, ink..color = tokens.ink);
          canvas.drawCircle(o.translate(-14, 0), 5, k == 2 ? (Paint()..color = tokens.warning) : accent);
          canvas.drawLine(o.translate(-4, 0), o.translate(16, 0), ink..color = tokens.inkFaint);
        }
      case _Scene.privacy:
        final phone = RRect.fromRectAndRadius(
          Rect.fromCenter(center: c, width: 120, height: 200),
          const Radius.circular(24),
        );
        canvas.drawRRect(phone, paper);
        canvas.drawRRect(phone, ink..color = tokens.ink);
        final shield = Path()
          ..moveTo(c.dx, c.dy - 46)
          ..quadraticBezierTo(c.dx + 36, c.dy - 36, c.dx + 38, c.dy - 30)
          ..quadraticBezierTo(c.dx + 38, c.dy + 30, c.dx, c.dy + 50)
          ..quadraticBezierTo(c.dx - 38, c.dy + 30, c.dx - 38, c.dy - 30)
          ..quadraticBezierTo(c.dx - 36, c.dy - 36, c.dx, c.dy - 46)
          ..close();
        canvas.drawPath(shield, accent);
        final check = Path()
          ..moveTo(c.dx - 14, c.dy + 2)
          ..lineTo(c.dx - 3, c.dy + 13)
          ..lineTo(c.dx + 17, c.dy - 9);
        canvas.drawPath(
          check,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 6
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
        final orbit = t * math.pi * 2;
        for (var k = 0; k < 3; k++) {
          final a = orbit + k * math.pi * 2 / 3;
          canvas.drawCircle(c + Offset(math.cos(a) * 112, math.sin(a) * 112), 6, Paint()..color = tokens.inkFaint);
        }
    }
  }

  @override
  bool shouldRepaint(_ScenePainter o) => o.t != t || o.scene != scene || o.tokens != tokens;
}
