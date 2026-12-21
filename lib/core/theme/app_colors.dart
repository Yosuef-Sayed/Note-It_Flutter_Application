import 'package:flutter/material.dart';

/// Raw palette for the "Ink & Margin" design language.
///
/// Widgets should not read these directly; use [Theme.of] and the
/// [NoteItTokens] theme extension so light/dark/accent switching works.
abstract final class AppColors {
  // Paper (light)
  static const paper = Color(0xFFF6F2E9);
  static const paperRaised = Color(0xFFFFFDF8);
  static const paperSunken = Color(0xFFEDE7DA);
  static const paperLine = Color(0xFFE2DACB);
  static const ink = Color(0xFF1D1B24);
  static const inkSoft = Color(0xFF5E5A69);
  static const inkFaint = Color(0xFF928D9C);

  // Night (dark)
  static const night = Color(0xFF111018);
  static const nightRaised = Color(0xFF1A1922);
  static const nightHigh = Color(0xFF23222D);
  static const nightLine = Color(0xFF2F2D3A);
  static const moon = Color(0xFFEFEBF4);
  static const moonSoft = Color(0xFFB2ADBD);
  static const moonFaint = Color(0xFF7D7889);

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
  ];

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
/// button glow and the highlighter swash.
enum AccentOption {
  iris(Color(0xFF5B4CF0), Color(0xFFA79CFF), 'accent_iris'),
  ember(Color(0xFFE5532D), Color(0xFFFF9A7E), 'accent_ember'),
  lagoon(Color(0xFF0E8F84), Color(0xFF5ED6C8), 'accent_lagoon'),
  orchid(Color(0xFFC2367A), Color(0xFFFF8CC0), 'accent_orchid'),
  saffron(Color(0xFFB7791F), Color(0xFFF6C25B), 'accent_saffron'),
  cobalt(Color(0xFF2563EB), Color(0xFF8AB4FF), 'accent_cobalt');

  const AccentOption(this.light, this.dark, this.labelKey);

  /// Accent used on light surfaces (meets 4.5:1 against white text).
  final Color light;

  /// Accent used on dark surfaces.
  final Color dark;
  final String labelKey;

  static AccentOption fromName(String? name) =>
      AccentOption.values.firstWhere((a) => a.name == name, orElse: () => AccentOption.iris);
}
