import '../../features/plans/plan.dart';

/// How a texture moves. Movement stops with "reduce motion", off screen and
/// in the background.
enum EdgeMotion { still, drift, fall, twinkle, glow }

/// The edge of a note card: a texture that rises from the bottom.
///
/// The first six follow the reference designs and are free. New ones only
/// need a texture (tool/textures/make_textures.py) and a line here.
enum CardStyle {
  fractured('fractured', tile: 270),
  lace('lace', tile: 210),
  bubbles('bubbles', tile: 200, strength: 0.85),
  satin('satin', tile: 170, strength: 0.9),
  haze('haze', tile: 230),
  grain('grain', tile: 200, strength: 1.25),

  tide('tide', tile: 200, perk: Perk.cardStyles),
  rings('rings', tile: 220, perk: Perk.cardStyles),
  arabesque('arabesque', tile: 200, perk: Perk.cardStyles),
  hatch('hatch', tile: 190, perk: Perk.cardStyles),

  aurora('aurora', tile: 420, motion: EdgeMotion.drift, perk: Perk.animatedStyles, strength: 1.3),
  rain('rain', tile: 200, motion: EdgeMotion.fall, perk: Perk.animatedStyles, strength: 1.1),
  stars('stars', tile: 230, motion: EdgeMotion.twinkle, perk: Perk.animatedStyles, strength: 2),
  shimmer('satin', tile: 170, motion: EdgeMotion.glow, perk: Perk.animatedStyles, strength: 0.9);

  const CardStyle(this.texture, {required this.tile, this.motion = EdgeMotion.still, this.perk, this.strength = 1});

  final String texture;

  /// Width of one repeat of the texture, in logical pixels.
  final double tile;
  final EdgeMotion motion;
  final double strength;

  /// The plan benefit it belongs to; null for everyone.
  final Perk? perk;

  String get labelKey => 'edge_$name';

  bool allowedOn(Plan plan) => perk == null || plan.includes(perk!);

  /// Stored name to style. 'none' means deliberately plain; null means no
  /// choice was made.
  static CardStyle? parse(String? name) {
    for (final s in values) {
      if (s.name == name) return s;
    }
    return null;
  }

  static const plain = 'none';

  /// What to draw for a note: its own choice, else the general one. A style
  /// the plan no longer includes is drawn plain; the choice itself is kept.
  static CardStyle? resolve(String? own, String? general, Plan plan) {
    final s = parse(own ?? general);
    return s != null && s.allowedOn(plan) ? s : null;
  }
}
