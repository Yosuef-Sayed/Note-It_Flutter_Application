import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/services/settings_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/color_picker.dart';
import '../../core/widgets/paper.dart';
import '../plans/plan.dart';
import '../plans/plan_service.dart';

/// The accent colours. The last one is any colour the person likes, which
/// comes with a plan; [custom] leaves it out where plans aren't the topic.
class AccentRow extends StatelessWidget {
  const AccentRow({super.key, this.custom = true});
  final bool custom;

  Future<void> _pick(SettingsService s) async {
    if (!await PlanService.to.require(Perk.customColor)) return;
    final c = await ColorPicker.show(
      initial: s.accent.value.seed ?? s.accent.value.light,
      preview: (c) => _Sample(AccentOption.custom(c)),
    );
    if (c != null) await s.setAccent(AccentOption.custom(c));
  }

  @override
  Widget build(BuildContext context) {
    final s = Get.find<SettingsService>();
    return Obx(() {
      final t = context.tokens;
      final now = PlanService.to.accent(s.accent.value);
      Widget dot({required String label, required bool on, required VoidCallback onTap, Color? color}) => Semantics(
        button: true,
        selected: on,
        label: label,
        child: GestureDetector(
          onTap: () {
            Haptics.light();
            onTap();
          },
          child: AnimatedContainer(
            duration: Motion.fast,
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color,
              gradient: color == null
                  ? SweepGradient(
                      colors: [for (var h = 0; h <= 360; h += 45) HSLColor.fromAHSL(1, h % 360, 0.8, 0.6).toColor()],
                    )
                  : null,
              border: Border.all(color: on ? t.ink : Colors.transparent, width: 3),
            ),
            child: on
                ? Icon(Icons.check_rounded, color: color == null ? Colors.white : onColor(color))
                : (color == null ? const Icon(Icons.colorize_rounded, size: 18, color: Colors.white) : null),
          ),
        ),
      );
      return Wrap(
        spacing: Gap.md,
        runSpacing: Gap.sm,
        children: [
          for (final a in AccentOption.values)
            dot(label: a.labelKey.tr, on: now == a, color: t.isDark ? a.dark : a.light, onTap: () => s.setAccent(a)),
          if (custom)
            dot(
              label: 'custom_color'.tr,
              on: now.isCustom,
              color: now.isCustom ? (t.isDark ? now.dark : now.light) : null,
              onTap: () => _pick(s),
            ),
        ],
      );
    });
  }
}

/// The colour in use on both themes: a button on paper and one at night.
class _Sample extends StatelessWidget {
  const _Sample(this.accent);
  final AccentOption accent;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final (paper, color) in [(AppColors.paper, accent.light), (AppColors.night, accent.dark)])
        Expanded(
          child: Container(
            height: 92,
            margin: const EdgeInsets.symmetric(horizontal: Gap.xs),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(Radii.md)),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.sm),
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(Radii.pill)),
              child: Text('save'.tr, style: context.text.labelLarge?.copyWith(color: onColor(color))),
            ),
          ),
        ),
    ],
  );
}
