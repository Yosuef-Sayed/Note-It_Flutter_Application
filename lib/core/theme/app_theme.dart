import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_colors.dart';
import 'app_tokens.dart';

const kBodyFont = 'Readex';

/// Headings. Drawn for Arabic and Latin together, so a title looks the same
/// in both.
const kDisplayFont = 'Kufam';

/// Code. iOS has no font called "monospace" and would fall back to letters
/// of uneven width.
final String kCodeFont = defaultTargetPlatform == TargetPlatform.iOS ? 'Menlo' : 'monospace';

/// Design tokens that Material's [ColorScheme] does not model.
@immutable
class NautaTokens extends ThemeExtension<NautaTokens> {
  const NautaTokens({
    required this.paper,
    required this.raised,
    required this.sunken,
    required this.line,
    required this.ink,
    required this.inkSoft,
    required this.inkFaint,
    required this.accent,
    required this.accentSoft,
    required this.highlighter,
    required this.success,
    required this.warning,
    required this.danger,
    required this.isDark,
  });

  final Color paper;
  final Color raised;
  final Color sunken;
  final Color line;
  final Color ink;
  final Color inkSoft;
  final Color inkFaint;
  final Color accent;
  final Color accentSoft;
  final Color highlighter;
  final Color success;
  final Color warning;
  final Color danger;
  final bool isDark;

  Color noteTint(int index) {
    if (index <= 0 || index >= AppColors.noteTints.length) return raised;
    final pair = AppColors.noteTints[index];
    return isDark ? pair.$2 : pair.$1;
  }

  /// Paper of a note: a colour the person picked, else one of the tints.
  Color noteFill(int tint, int? custom) =>
      custom == null ? noteTint(tint) : AppColors.sheet(Color(custom), dark: isDark);

  Color priorityColor(int priority) => switch (priority) {
    3 => danger,
    2 => warning,
    1 => accent,
    _ => inkFaint,
  };

  List<BoxShadow> get softShadow => isDark
      ? const []
      : [
          BoxShadow(color: ink.withValues(alpha: 0.06), blurRadius: 18, offset: const Offset(0, 8)),
          BoxShadow(color: ink.withValues(alpha: 0.04), blurRadius: 2, offset: const Offset(0, 1)),
        ];

  @override
  NautaTokens copyWith({Color? accent}) => NautaTokens(
    paper: paper,
    raised: raised,
    sunken: sunken,
    line: line,
    ink: ink,
    inkSoft: inkSoft,
    inkFaint: inkFaint,
    accent: accent ?? this.accent,
    accentSoft: accentSoft,
    highlighter: highlighter,
    success: success,
    warning: warning,
    danger: danger,
    isDark: isDark,
  );

  @override
  NautaTokens lerp(NautaTokens? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return NautaTokens(
      paper: l(paper, other.paper),
      raised: l(raised, other.raised),
      sunken: l(sunken, other.sunken),
      line: l(line, other.line),
      ink: l(ink, other.ink),
      inkSoft: l(inkSoft, other.inkSoft),
      inkFaint: l(inkFaint, other.inkFaint),
      accent: l(accent, other.accent),
      accentSoft: l(accentSoft, other.accentSoft),
      highlighter: l(highlighter, other.highlighter),
      success: l(success, other.success),
      warning: l(warning, other.warning),
      danger: l(danger, other.danger),
      isDark: t < 0.5 ? isDark : other.isDark,
    );
  }
}

/// Readable text/icon color on any filled surface: white on deep colors,
/// near-black ink on light ones (WCAG contrast decides, not the theme).
Color onColor(Color bg) {
  final l = bg.computeLuminance();
  final white = 1.05 / (l + 0.05), dark = (l + 0.05) / (AppColors.night.computeLuminance() + 0.05);
  // White reads better on saturated mid-tones, so prefer it from 3:1 up.
  return white >= 3 || white >= dark ? Colors.white : AppColors.night;
}

extension NautaThemeX on BuildContext {
  NautaTokens get tokens => Theme.of(this).extension<NautaTokens>()!;
  TextTheme get text => Theme.of(this).textTheme;
  bool get isRtl => Directionality.of(this) == TextDirection.rtl;
}

abstract final class AppTheme {
  /// [compact] is used on narrow screens (< 420 logical px, typical Android
  /// phones): display/headline type and control density are reduced
  /// slightly so proportions match larger screens; body text is unchanged.
  static ThemeData build({required Brightness brightness, required AccentOption accent, bool compact = false}) =>
      _cache[(brightness, accent, compact)] ??= _build(brightness: brightness, accent: accent, compact: compact);

  /// Building a theme runs Material's HCT color solver; the app asks for the
  /// same few themes on every rebuild, so each is built once.
  static final _cache = <(Brightness, AccentOption, bool), ThemeData>{};

  static ThemeData _build({required Brightness brightness, required AccentOption accent, required bool compact}) {
    final dark = brightness == Brightness.dark;
    final accentColor = dark ? accent.dark : accent.light;
    final tokens = NautaTokens(
      paper: dark ? AppColors.night : AppColors.paper,
      raised: dark ? AppColors.nightRaised : AppColors.paperRaised,
      sunken: dark ? AppColors.nightHigh : AppColors.paperSunken,
      line: dark ? AppColors.nightLine : AppColors.paperLine,
      ink: dark ? AppColors.moon : AppColors.ink,
      inkSoft: dark ? AppColors.moonSoft : AppColors.inkSoft,
      inkFaint: dark ? AppColors.moonFaint : AppColors.inkFaint,
      accent: accentColor,
      accentSoft: accentColor.withValues(alpha: dark ? 0.22 : 0.12),
      highlighter: AppColors.sun.withValues(alpha: dark ? 0.3 : 0.62),
      success: AppColors.success,
      warning: AppColors.warning,
      danger: AppColors.danger,
      isDark: dark,
    );

    final scheme = ColorScheme.fromSeed(seedColor: accentColor, brightness: brightness).copyWith(
      primary: accentColor,
      onPrimary: dark ? AppColors.night : Colors.white,
      surface: tokens.raised,
      onSurface: tokens.ink,
      onSurfaceVariant: tokens.inkSoft,
      outline: tokens.line,
      outlineVariant: tokens.line,
      error: AppColors.danger,
      surfaceContainerLowest: tokens.paper,
      surfaceContainerLow: tokens.raised,
      surfaceContainer: tokens.raised,
      surfaceContainerHigh: tokens.sunken,
      surfaceContainerHighest: tokens.sunken,
    );

    final textTheme = _textTheme(tokens, compact: compact);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: tokens.paper,
      canvasColor: tokens.paper,
      fontFamily: kBodyFont,
      textTheme: textTheme,
      extensions: [tokens],
      splashFactory: InkSparkle.splashFactory,
      visualDensity: compact ? const VisualDensity(horizontal: -1, vertical: -1) : VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: tokens.paper,
        surfaceTintColor: Colors.transparent,
        foregroundColor: tokens.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.headlineSmall?.copyWith(fontSize: compact ? 18.5 : 20),
        systemOverlayStyle: dark
            ? SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent)
            : SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent),
      ),
      cardTheme: CardThemeData(
        color: tokens.raised,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: Radii.card,
          side: BorderSide(color: tokens.line),
        ),
      ),
      dividerTheme: DividerThemeData(color: tokens.line, thickness: 1, space: 1),
      iconTheme: IconThemeData(color: tokens.ink, size: 22),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: tokens.sunken,
        hintStyle: textTheme.bodyLarge?.copyWith(color: tokens.inkFaint),
        contentPadding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.md + 2),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(Radii.md), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(Radii.md), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.md),
          borderSide: BorderSide(color: accentColor, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.md),
          borderSide: const BorderSide(color: AppColors.danger),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 52),
          textStyle: textTheme.labelLarge,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.md)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 52),
          foregroundColor: tokens.ink,
          side: BorderSide(color: tokens.line, width: 1.2),
          textStyle: textTheme.labelLarge,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.md)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(minimumSize: const Size(48, 44), textStyle: textTheme.labelLarge),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: tokens.sunken,
        selectedColor: tokens.accentSoft,
        side: BorderSide.none,
        labelStyle: textTheme.labelMedium?.copyWith(color: tokens.ink),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: Gap.sm, vertical: 2),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: tokens.raised,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: tokens.line,
        shape: const RoundedRectangleBorder(borderRadius: Radii.sheet),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: tokens.raised,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.xl)),
        titleTextStyle: textTheme.titleLarge,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: tokens.raised,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.md),
          side: BorderSide(color: tokens.line),
        ),
        textStyle: textTheme.bodyMedium,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: tokens.ink,
        foregroundColor: tokens.paper,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: tokens.ink,
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: tokens.paper),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.md)),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        side: BorderSide(color: tokens.inkFaint, width: 1.6),
      ),
      switchTheme: SwitchThemeData(trackOutlineColor: WidgetStateProperty.all(Colors.transparent)),
      listTileTheme: ListTileThemeData(
        iconColor: tokens.inkSoft,
        titleTextStyle: textTheme.bodyLarge,
        subtitleTextStyle: textTheme.bodySmall,
        contentPadding: const EdgeInsets.symmetric(horizontal: Gap.lg),
        minVerticalPadding: Gap.md,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: accentColor,
        linearTrackColor: tokens.sunken,
        circularTrackColor: tokens.sunken,
      ),
      cupertinoOverrideTheme: CupertinoThemeData(primaryColor: accentColor),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: tokens.raised,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.xl)),
        hourMinuteShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.lg)),
        hourMinuteColor: WidgetStateColor.resolveWith(
          (s) => s.contains(WidgetState.selected) ? tokens.accentSoft : tokens.sunken,
        ),
        hourMinuteTextColor: WidgetStateColor.resolveWith(
          (s) => s.contains(WidgetState.selected) ? accentColor : tokens.ink,
        ),
        hourMinuteTextStyle: textTheme.displayMedium?.copyWith(fontFamily: kBodyFont, fontWeight: FontWeight.w500),
        // AM/PM follows the theme + accent (was the default lavender).
        dayPeriodShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.md)),
        dayPeriodBorderSide: BorderSide(color: tokens.line),
        dayPeriodColor: WidgetStateColor.resolveWith(
          (s) => s.contains(WidgetState.selected) ? accentColor : tokens.raised,
        ),
        dayPeriodTextColor: WidgetStateColor.resolveWith(
          (s) => s.contains(WidgetState.selected) ? scheme.onPrimary : tokens.inkSoft,
        ),
        dialBackgroundColor: tokens.sunken,
        dialHandColor: accentColor,
        dialTextColor: WidgetStateColor.resolveWith(
          (s) => s.contains(WidgetState.selected) ? scheme.onPrimary : tokens.ink,
        ),
        entryModeIconColor: tokens.inkSoft,
        helpTextStyle: textTheme.labelMedium,
        confirmButtonStyle: FilledButton.styleFrom(minimumSize: const Size(88, 44)),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: tokens.raised,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.xl)),
        headerBackgroundColor: tokens.paper,
        headerForegroundColor: tokens.ink,
        todayBorder: BorderSide(color: accentColor, width: 1.5),
        dayShape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.sm))),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        menuStyle: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(tokens.raised),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(Radii.md),
              side: BorderSide(color: tokens.line),
            ),
          ),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          visualDensity: VisualDensity.compact,
          textStyle: WidgetStatePropertyAll(textTheme.labelMedium),
        ),
      ),
    );
  }

  static TextTheme _textTheme(NautaTokens t, {bool compact = false}) {
    final k = compact ? 0.9 : 1.0;
    const fallback = [kBodyFont];
    TextStyle display(double size, FontWeight w, {double h = 1.12}) => TextStyle(
      fontFamily: kDisplayFont,
      fontFamilyFallback: fallback,
      fontSize: size,
      fontWeight: w,
      height: h,
      color: t.ink,
      fontVariations: [FontVariation('wght', w.value.toDouble())],
    );
    TextStyle body(double size, FontWeight w, Color c, {double h = 1.45}) => TextStyle(
      fontFamily: kBodyFont,
      fontSize: size,
      fontWeight: w,
      height: h,
      color: c,
      fontVariations: [FontVariation('wght', w.value.toDouble())],
    );
    return TextTheme(
      displayLarge: display(44 * k, FontWeight.w700),
      displayMedium: display(36 * k, FontWeight.w700),
      displaySmall: display(29 * k, FontWeight.w700),
      headlineLarge: display(27 * k, FontWeight.w700, h: 1.18),
      headlineMedium: display(23 * k, FontWeight.w700, h: 1.2),
      headlineSmall: display(20 * (compact ? 0.94 : 1.0), FontWeight.w600, h: 1.22),
      titleLarge: body(compact ? 18 : 19, FontWeight.w600, t.ink, h: 1.3),
      titleMedium: body(16, FontWeight.w600, t.ink, h: 1.35),
      titleSmall: body(14, FontWeight.w600, t.ink, h: 1.35),
      bodyLarge: body(16, FontWeight.w400, t.ink),
      bodyMedium: body(14.5, FontWeight.w400, t.ink),
      bodySmall: body(12.5, FontWeight.w400, t.inkSoft),
      labelLarge: body(15, FontWeight.w600, t.ink, h: 1.2),
      labelMedium: body(13, FontWeight.w500, t.inkSoft, h: 1.2),
      labelSmall: body(11.5, FontWeight.w500, t.inkFaint, h: 1.2),
    );
  }
}
