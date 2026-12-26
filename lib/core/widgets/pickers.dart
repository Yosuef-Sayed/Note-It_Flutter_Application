import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';
import 'common.dart';
import 'paper.dart';

class Option<T> {
  const Option(this.value, this.label, {this.icon, this.subtitle});
  final T value;
  final String label;
  final IconData? icon;
  final String? subtitle;
}

/// Consistent, roomy replacement for dropdown menus: a titled sheet with a
/// clear selected state. Returns null when dismissed.
abstract final class OptionSheet {
  static Future<T?> pick<T>({required String title, required List<Option<T>> options, T? selected, String? help}) =>
      Dialogs.sheet<T>(
        Builder(
          builder: (context) {
            final t = context.tokens;
            return Padding(
              padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.xl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Gap.sm),
                    child: Text(title, style: context.text.titleLarge),
                  ),
                  if (help != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(Gap.sm, Gap.xs, Gap.sm, 0),
                      child: Text(help, style: context.text.bodySmall),
                    ),
                  const SizedBox(height: Gap.md),
                  for (final o in options)
                    Padding(
                      padding: const EdgeInsets.only(bottom: Gap.xs),
                      child: Material(
                        color: o.value == selected ? t.accentSoft : Colors.transparent,
                        borderRadius: BorderRadius.circular(Radii.md),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(Radii.md),
                          onTap: () {
                            Haptics.light();
                            Get.back(result: o.value);
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: Gap.md, vertical: Gap.md),
                            child: Row(
                              children: [
                                if (o.icon != null) ...[
                                  Icon(o.icon, color: o.value == selected ? t.accent : t.inkSoft),
                                  const SizedBox(width: Gap.md),
                                ],
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        o.label,
                                        style: context.text.bodyLarge?.copyWith(
                                          fontWeight: o.value == selected ? FontWeight.w600 : null,
                                        ),
                                      ),
                                      if (o.subtitle != null) Text(o.subtitle!, style: context.text.bodySmall),
                                    ],
                                  ),
                                ),
                                AnimatedOpacity(
                                  duration: Motion.fast,
                                  opacity: o.value == selected ? 1 : 0,
                                  child: Icon(Icons.check_circle_rounded, color: t.accent),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      );
}

/// Settings row whose title always wraps (never clipped by a trailing
/// control); the current value is shown beneath it.
class ChoiceTile<T> extends StatelessWidget {
  const ChoiceTile({
    super.key,
    required this.title,
    required this.options,
    required this.value,
    required this.onChanged,
    this.icon,
    this.help,
  });
  final String title;
  final List<Option<T>> options;
  final T value;
  final ValueChanged<T> onChanged;
  final IconData? icon;
  final String? help;

  @override
  Widget build(BuildContext context) {
    final current = options.where((o) => o.value == value).firstOrNull;
    return ListTile(
      leading: icon == null ? null : Icon(icon),
      title: Text(title),
      subtitle: Text(current?.label ?? '—', style: context.text.bodySmall?.copyWith(color: context.tokens.accent)),
      trailing: const Icon(Icons.unfold_more_rounded),
      onTap: () async {
        final v = await OptionSheet.pick<T>(title: title, options: options, selected: value, help: help);
        if (v != null) onChanged(v);
      },
    );
  }
}

/// Pill segmented control. Labels shrink to fit instead of clipping.
class InkSegmented<T> extends StatelessWidget {
  const InkSegmented({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.height = 44,
  });
  final T value;
  final List<Option<T>> options;
  final ValueChanged<T> onChanged;
  final double height;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final index = options.indexWhere((o) => o.value == value).clamp(0, options.length - 1);
    return Container(
      height: height,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: t.sunken, borderRadius: BorderRadius.circular(Radii.pill)),
      child: LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth / options.length;
          return Stack(
            children: [
              AnimatedPositionedDirectional(
                duration: Motion.medium,
                curve: Motion.stroke,
                start: w * index,
                top: 0,
                bottom: 0,
                width: w,
                child: Container(
                  decoration: BoxDecoration(
                    color: t.raised,
                    borderRadius: BorderRadius.circular(Radii.pill),
                    boxShadow: t.softShadow,
                  ),
                ),
              ),
              Positioned.fill(
                child: Row(
                  children: [
                    for (var i = 0; i < options.length; i++)
                      Expanded(
                        child: Semantics(
                          selected: i == index,
                          button: true,
                          label: options[i].label,
                          excludeSemantics: true,
                          onTap: () => onChanged(options[i].value),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(Radii.pill),
                            onTap: () {
                              Haptics.light();
                              onChanged(options[i].value);
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: Gap.sm),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (options[i].icon != null) ...[
                                      Icon(options[i].icon, size: 17, color: i == index ? t.accent : t.inkSoft),
                                      const SizedBox(width: 6),
                                    ],
                                    Text(
                                      options[i].label,
                                      style: context.text.labelLarge?.copyWith(color: i == index ? t.ink : t.inkSoft),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
