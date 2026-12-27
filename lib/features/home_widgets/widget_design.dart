import 'dart:ui';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart' show onColor;
import '../plans/plan.dart';

/// The colours of a home-screen widget, for one of the system's two themes.
class WidgetPalette {
  const WidgetPalette({
    required this.background,
    required this.ink,
    required this.soft,
    required this.line,
    required this.accent,
    required this.onAccent,
    required this.warning,
    required this.danger,
  });

  final Color background, ink, soft, line, accent, onAccent, warning, danger;

  Map<String, int> toJson() => {
    'background': background.toARGB32(),
    'ink': ink.toARGB32(),
    'soft': soft.toARGB32(),
    'line': line.toARGB32(),
    'accent': accent.toARGB32(),
    'onAccent': onAccent.toARGB32(),
    'warning': warning.toARGB32(),
    'danger': danger.toARGB32(),
  };
}

/// Looks for the home-screen widgets. All use the app's accent colour.
enum WidgetDesign {
  /// Light by day, dark by night, like the app.
  paper(null),
  glass(Perk.widgetThemes),
  night(Perk.widgetThemes),
  bold(Perk.widgetThemes),
  highlighter(Perk.widgetThemes);

  const WidgetDesign(this.perk);
  final Perk? perk;

  static WidgetDesign parse(String? name) => values.firstWhere((d) => d.name == name, orElse: () => paper);

  WidgetPalette palette(AccentOption accent, {required bool dark}) {
    final tint = dark ? accent.dark : accent.light;
    WidgetPalette plain({Color? background, required bool dark}) => WidgetPalette(
      background: background ?? (dark ? AppColors.nightRaised : AppColors.paperRaised),
      ink: dark ? AppColors.moon : AppColors.ink,
      soft: dark ? AppColors.moonSoft : AppColors.inkSoft,
      line: dark ? AppColors.nightLine : AppColors.paperLine,
      accent: dark ? accent.dark : accent.light,
      onAccent: dark ? AppColors.night : const Color(0xFFFFFFFF),
      warning: dark ? const Color(0xFFF2B04C) : const Color(0xFFA5660A),
      danger: dark ? const Color(0xFFFF8A8D) : const Color(0xFFC4282E),
    );
    switch (this) {
      case paper:
        return plain(dark: dark);
      case glass:
        final base = dark ? AppColors.nightRaised : AppColors.paperRaised;
        return plain(background: base.withValues(alpha: 0.78), dark: dark);
      case night:
        return plain(background: AppColors.night, dark: true);
      case bold:
        final on = onColor(tint);
        return WidgetPalette(
          background: tint,
          ink: on,
          soft: on.withValues(alpha: 0.86),
          line: on.withValues(alpha: 0.28),
          accent: on,
          onAccent: tint,
          warning: on,
          danger: on,
        );
      case highlighter:
        final (light, night) = AppColors.noteTints[1];
        return plain(background: dark ? night : light, dark: dark);
    }
  }
}
