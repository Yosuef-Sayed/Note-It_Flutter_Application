import 'package:flutter/material.dart';

/// Raw palette: ink on cool white paper, and the sun yellow of the note in
/// the logo.
///
/// Widgets should not read these directly; use [Theme.of] and the
/// [NoteItTokens] theme extension so light/dark/accent switching works.
abstract final class AppColors {
  // Brand
  static const iris = Color(0xFF5B4CF0);
  static const sun = Color(0xFFFFC83D);

  // Paper (light)
  static const paper = Color(0xFFF5F4FB);
  static const paperRaised = Color(0xFFFFFFFF);
  static const paperSunken = Color(0xFFE9E7F4);
  static const paperLine = Color(0xFFDEDBEC);
  static const ink = Color(0xFF1A1630);
  static const inkSoft = Color(0xFF58536F);
  static const inkFaint = Color(0xFF8A85A1);

  // Night (dark)
  static const night = Color(0xFF120F20);
  static const nightRaised = Color(0xFF1C1831);
  static const nightHigh = Color(0xFF272240);
  static const nightLine = Color(0xFF363052);
  static const moon = Color(0xFFF1EEFA);
  static const moonSoft = Color(0xFFB7B1CE);
  static const moonFaint = Color(0xFF837D9C);

  // Semantic
  static const success = Color(0xFF1F9D6B);
  static const warning = Color(0xFFE0951A);
  static const danger = Color(0xFFE5484D);

  /// Paper tints a user can give a note. Index 0 means "no tint".
  /// Each entry is (light, dark).
  static const noteTints = <(Color, Color)>[
    (Color(0x00000000), Color(0x00000000)),
    (Color(0xFFFFF1B8), Color(0xFF3A3420)), // butter
    (Color(0xFFFFDCCF), Color(0xFF3D2723)), // peach
    (Color(0xFFFAD4E4), Color(0xFF3A2230)), // blush
    (Color(0xFFE3DAFF), Color(0xFF2B2541)), // lilac
    (Color(0xFFD3E8FF), Color(0xFF1F2B3D)), // sky
    (Color(0xFFCDF0E2), Color(0xFF1C3229)), // mint
    (Color(0xFFE7E2D6), Color(0xFF2E2C27)), // stone
    (Color(0xFFE6F1BD), Color(0xFF2C331B)), // lime
    (Color(0xFFC9EEF1), Color(0xFF183137)), // lagoon
    (Color(0xFFF3D9C1), Color(0xFF3A2A1E)), // clay
  ];

  /// A colour someone picked, softened into paper their text stays readable
  /// on: always light in the light theme and deep in the dark one.
  static Color sheet(Color seed, {required bool dark}) {
    final h = HSLColor.fromColor(seed);
    return dark
        ? h.withSaturation((h.saturation * 0.5).clamp(0, 0.42)).withLightness(0.165).toColor()
        : h.withSaturation((h.saturation * 0.95).clamp(0, 0.85)).withLightness(0.875).toColor();
  }

  /// [c] as text on [paper]: the same colour, made lighter or darker until it
  /// reads easily (4.5:1). Folder and tag colours are picked as dots, and many
  /// are too close to white or to the night background for small letters.
  static Color legible(Color c, Color paper) => _legible.putIfAbsent((c, paper), () {
    final under = paper.computeLuminance() + 0.05;
    bool reads(Color x) {
      final l = x.computeLuminance() + 0.05;
      return (l > under ? l / under : under / l) >= 4.5;
    }

    final step = under > 0.23 ? -0.02 : 0.02;
    var h = HSLColor.fromColor(c.withValues(alpha: 1));
    while (!reads(h.toColor()) && h.lightness + step > 0 && h.lightness + step < 1) {
      h = h.withLightness(h.lightness + step);
    }
    return h.toColor();
  });
  static final _legible = <(Color, Color), Color>{};

  /// Category/folder dot colors (work on both themes).
  static const labelColors = <Color>[
    Color(0xFF6E5BF5),
    Color(0xFFFF6B4A),
    Color(0xFF14A896),
    Color(0xFFEF4F8B),
    Color(0xFFF2A516),
    Color(0xFF3B82F6),
    Color(0xFF8B5E3C),
    Color(0xFF64748B),
  ];
}

/// User-selectable accent. The accent drives primary actions, the capture
/// button glow and the drawings.
@immutable
class AccentOption {
  const AccentOption._(this.name, this.light, this.dark, [this.seed]);

  static const iris = AccentOption._('iris', AppColors.iris, Color(0xFFA79CFF));
  static const values = [
    iris,
    AccentOption._('ember', Color(0xFFE5532D), Color(0xFFFF9A7E)),
    AccentOption._('lagoon', Color(0xFF0E8F84), Color(0xFF5ED6C8)),
    AccentOption._('orchid', Color(0xFFC2367A), Color(0xFFFF8CC0)),
    AccentOption._('saffron', Color(0xFFB7791F), Color(0xFFF6C25B)),
    AccentOption._('cobalt', Color(0xFF2563EB), Color(0xFF8AB4FF)),
    AccentOption._('forest', Color(0xFF3B7A2A), Color(0xFF9AD98A)),
    AccentOption._('plum', Color(0xFF8A2F9C), Color(0xFFDFA2EC)),
    AccentOption._('graphite', Color(0xFF4A5568), Color(0xFFB4C0D3)),
  ];

  /// Any colour, moved just far enough to stay readable in both themes.
  factory AccentOption.custom(Color seed) {
    final h = HSLColor.fromColor(seed);
    Color until(double step, bool Function(double luminance) ok) {
      var c = h;
      while (!ok(c.toColor().computeLuminance()) && c.lightness > 0.02 && c.lightness < 0.98) {
        c = c.withLightness((c.lightness + step).clamp(0, 1));
      }
      return c.toColor();
    }

    final night = AppColors.night.computeLuminance() + 0.05;
    return AccentOption._(
      hexOf(seed),
      until(-0.01, (l) => 1.05 / (l + 0.05) >= 4.5),
      until(0.01, (l) => (l + 0.05) / night >= 6.5),
      seed,
    );
  }

  /// The name of a preset, or '#RRGGBB' for a colour someone picked.
  final String name;

  /// Accent used on light surfaces (meets 4.5:1 against white text).
  final Color light;

  /// Accent used on dark surfaces.
  final Color dark;

  /// The colour as it was picked; null for presets.
  final Color? seed;

  bool get isCustom => seed != null;
  String get labelKey => isCustom ? 'custom_color' : 'accent_$name';

  static AccentOption fromName(String? name) {
    if (parseHex(name) case final c?) return AccentOption.custom(c);
    return values.firstWhere((a) => a.name == name, orElse: () => iris);
  }

  static String hexOf(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

  static Color? parseHex(String? s) {
    final m = RegExp(r'^#?([0-9a-fA-F]{6})$').firstMatch(s?.trim() ?? '');
    return m == null ? null : Color(0xFF000000 | int.parse(m[1]!, radix: 16));
  }

  @override
  bool operator ==(Object other) => other is AccentOption && other.name == name;

  @override
  int get hashCode => name.hashCode;
}
