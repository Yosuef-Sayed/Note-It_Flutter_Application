import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/services/settings_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/paper.dart';
import '../../routes/app_routes.dart';
import '../model_management/model_manager.dart';
import 'capture_pipeline.dart';
import 'recorder_service.dart';

class CaptureController extends GetxController {
  final rec = Get.find<RecorderService>();
  final models = Get.find<ModelManager>();
  final settings = Get.find<SettingsService>();
  final denied = false.obs;

  bool get hasSpeechModel => models.activeSpeech != null;

  @override
  void onReady() {
    super.onReady();
    final args = Get.arguments;
    if (args is Map && args['autostart'] == true && !rec.isActive) start();
  }

  Future<void> start() async {
    final r = await rec.start();
    if (r == RecordStartResult.permissionDenied) {
      denied.value = true;
    } else if (r == RecordStartResult.failed) {
      Toast.show('something_wrong'.tr);
    } else {
      Haptics.medium();
    }
  }

  Future<void> finish() async {
    final id = await rec.stop();
    if (id == null) return;
    Haptics.success();
    unawaited(Get.find<CapturePipeline>().kick());
    await Get.offNamed(Routes.captureResult, arguments: id);
  }

  Future<void> discard() async {
    if (rec.isActive && rec.elapsed.value.inSeconds > 3) {
      if (!await Dialogs.confirm(
        title: 'capture_cancel_confirm'.tr,
        confirmLabel: 'discard'.tr,
        destructive: true,
      ))
        return;
    }
    await rec.cancel();
    Get.back();
  }
}

class CaptureView extends StatelessWidget {
  const CaptureView({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.put(CaptureController());
    final t = context.tokens;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) c.discard();
      },
      child: Scaffold(
        backgroundColor: t.isDark ? t.paper : const Color(0xFF16151D),
        body: SafeArea(
          child: Obx(() {
            final state = c.rec.state.value;
            final active = state != RecorderState.idle;
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(Gap.md),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'close'.tr,
                        onPressed: c.discard,
                        icon: const Icon(
                          Icons.close_rounded,
                          color: Colors.white70,
                        ),
                      ),
                      const Spacer(),
                      if (!active) _LanguageChip(settings: c.settings),
                    ],
                  ),
                ),
                if (!c.hasSpeechModel && !active)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Gap.xl),
                    child: _ModelBanner(
                      onTap: () => Get.toNamed(Routes.models),
                    ),
                  ),
                const SizedBox(height: Gap.xl),
                Text(
                  active
                      ? (state == RecorderState.paused
                            ? 'capture_paused'.tr
                            : 'capture_recording'.tr)
                      : 'capture_title'.tr,
                  style: context.text.headlineMedium?.copyWith(
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: Gap.sm),
                Text(
                  active
                      ? Fmt.duration(c.rec.elapsed.value)
                      : 'capture_tap_start'.tr,
                  style: context.text.titleLarge?.copyWith(
                    color: Colors.white60,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: Gap.lg),
                // Flexible so the screen fits short devices and the model banner.
                Expanded(
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: _InkOrb(
                        levels: c.rec.levels,
                        active: state == RecorderState.recording,
                        color: t.accent,
                        onTap: active ? null : c.start,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: Gap.xl),
                SizedBox(
                  height: 56,
                  child: _Waveform(
                    levels: c.rec.levels.toList(),
                    color: t.accent,
                  ),
                ),
                const SizedBox(height: Gap.lg),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Gap.xxxl),
                  child: Text(
                    c.denied.value
                        ? 'capture_mic_denied_body'.tr
                        : 'capture_hint'.tr,
                    textAlign: TextAlign.center,
                    style: context.text.bodyMedium?.copyWith(
                      color: Colors.white54,
                    ),
                  ),
                ),
                if (c.denied.value) ...[
                  const SizedBox(height: Gap.md),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white30),
                    ),
                    onPressed: openAppSettings,
                    child: Text('open_settings'.tr),
                  ),
                ],
                const SizedBox(height: Gap.xl),
                AnimatedOpacity(
                  duration: Motion.medium,
                  opacity: active ? 1 : 0,
                  child: IgnorePointer(
                    ignoring: !active,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _RoundBtn(
                          icon: Icons.delete_outline_rounded,
                          label: 'discard'.tr,
                          onTap: c.discard,
                        ),
                        _RoundBtn(
                          icon: state == RecorderState.paused
                              ? Icons.play_arrow_rounded
                              : Icons.pause_rounded,
                          label: state == RecorderState.paused
                              ? 'model_resume'.tr
                              : 'model_pause'.tr,
                          onTap: state == RecorderState.paused
                              ? c.rec.resume
                              : c.rec.pause,
                        ),
                        _RoundBtn(
                          icon: Icons.check_rounded,
                          label: 'capture_stop'.tr,
                          primary: true,
                          color: t.accent,
                          onTap: c.finish,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: Gap.xxl),
              ],
            );
          }),
        ),
      ),
    );
  }
}

class _ModelBanner extends StatelessWidget {
  const _ModelBanner({required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white.withValues(alpha: 0.08),
    borderRadius: BorderRadius.circular(Radii.lg),
    child: InkWell(
      borderRadius: BorderRadius.circular(Radii.lg),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(Gap.lg),
        child: Row(
          children: [
            const Icon(
              Icons.download_for_offline_outlined,
              color: Colors.white,
            ),
            const SizedBox(width: Gap.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'capture_need_whisper'.tr,
                    style: context.text.titleSmall?.copyWith(
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'capture_need_whisper_body'.tr,
                    style: context.text.bodySmall?.copyWith(
                      color: Colors.white60,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Colors.white60),
          ],
        ),
      ),
    ),
  );
}

class _LanguageChip extends StatelessWidget {
  const _LanguageChip({required this.settings});
  final SettingsService settings;

  @override
  Widget build(BuildContext context) {
    final options = {'auto': 'lang_auto', 'ar': 'lang_ar', 'en': 'lang_en'};
    return PopupMenuButton<String>(
      tooltip: 'capture_language'.tr,
      onSelected: settings.setCaptureLanguage,
      itemBuilder: (_) => [
        for (final e in options.entries)
          CheckedPopupMenuItem(
            value: e.key,
            checked: settings.captureLanguage.value == e.key,
            child: Text(e.value.tr),
          ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white10,
          borderRadius: BorderRadius.circular(Radii.pill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.translate_rounded,
              size: 16,
              color: Colors.white70,
            ),
            const SizedBox(width: 6),
            Text(
              options[settings.captureLanguage.value]!.tr,
              style: context.text.labelMedium?.copyWith(color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoundBtn extends StatelessWidget {
  const _RoundBtn({
    required this.icon,
    required this.label,
    required this.onTap,
    this.primary = false,
    this.color,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool primary;
  final Color? color;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Pressable(
        onTap: onTap,
        semanticLabel: label,
        child: Container(
          width: primary ? 76 : 58,
          height: primary ? 76 : 58,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: primary ? color : Colors.white12,
            boxShadow: primary
                ? [
                    BoxShadow(
                      color: color!.withValues(alpha: 0.5),
                      blurRadius: 24,
                    ),
                  ]
                : null,
          ),
          child: Icon(icon, color: Colors.white, size: primary ? 34 : 26),
        ),
      ),
      const SizedBox(height: Gap.sm),
      Text(
        label,
        style: context.text.labelSmall?.copyWith(color: Colors.white60),
      ),
    ],
  );
}

/// A soft, organic blob that breathes with the voice level.
class _InkOrb extends StatefulWidget {
  const _InkOrb({
    required this.levels,
    required this.active,
    required this.color,
    this.onTap,
  });
  final RxList<double> levels;
  final bool active;
  final Color color;
  final VoidCallback? onTap;

  @override
  State<_InkOrb> createState() => _InkOrbState();
}

class _InkOrbState extends State<_InkOrb> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  )..repeat();
  double _level = 0;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: widget.onTap != null,
      label: 'capture_tap_start'.tr,
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final target = widget.active && widget.levels.isNotEmpty
                ? widget.levels.last
                : 0.0;
            _level = _level + (target - _level) * 0.25;
            return CustomPaint(
              size: const Size(260, 260),
              painter: _OrbPainter(
                phase: _c.value,
                level: _level,
                color: widget.color,
                idle: !widget.active,
              ),
              child: SizedBox(
                width: 260,
                height: 260,
                child: Center(
                  child: AnimatedSwitcher(
                    duration: Motion.medium,
                    child: widget.onTap != null
                        ? const Icon(
                            Icons.mic_rounded,
                            key: ValueKey('mic'),
                            color: Colors.white,
                            size: 54,
                          )
                        : const SizedBox.shrink(key: ValueKey('none')),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _OrbPainter extends CustomPainter {
  _OrbPainter({
    required this.phase,
    required this.level,
    required this.color,
    required this.idle,
  });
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
        final r =
            base *
            (1 + layer * 0.16 + level * (0.35 + layer * 0.12)) *
            (1 + wobble * (0.6 + level));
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
              Color.lerp(
                color,
                Colors.white,
                layer == 0 ? 0.25 : 0,
              )!.withValues(alpha: alpha),
              color.withValues(alpha: alpha * 0.85),
            ],
          ).createShader(Rect.fromCircle(center: c, radius: base * 2)),
      );
    }
  }

  @override
  bool shouldRepaint(_OrbPainter o) =>
      o.phase != phase || o.level != level || o.color != color;
}

class _Waveform extends StatelessWidget {
  const _Waveform({required this.levels, required this.color});
  final List<double> levels;
  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size(double.infinity, 56),
    painter: _WavePainter(levels, color),
  );
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.levels, this.color);
  final List<double> levels;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const bar = 3.0, gap = 3.0;
    final count = (size.width / (bar + gap)).floor();
    final data = levels.length > count
        ? levels.sublist(levels.length - count)
        : levels;
    final p = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = bar;
    final start = size.width - data.length * (bar + gap);
    for (var i = 0; i < data.length; i++) {
      final h = math.max(3.0, data[i] * size.height);
      final x = start + i * (bar + gap);
      p.color = color.withValues(
        alpha: 0.35 + 0.65 * (i / math.max(1, data.length)),
      );
      canvas.drawLine(
        Offset(x, size.height / 2 - h / 2),
        Offset(x, size.height / 2 + h / 2),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(_WavePainter o) => true;
}
