import 'package:flutter/material.dart';

/// Spacing scale (4pt grid).
abstract final class Gap {
  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;
  static const double huge = 48;
}

abstract final class Radii {
  static const double sm = 10;
  static const double md = 14;
  static const double lg = 20;
  static const double xl = 28;
  static const double pill = 999;

  static const BorderRadius card = BorderRadius.all(Radius.circular(lg));
  static const BorderRadius sheet = BorderRadius.vertical(top: Radius.circular(xl));
}

abstract final class Motion {
  static const Duration fast = Duration(milliseconds: 160);
  static const Duration medium = Duration(milliseconds: 280);
  static const Duration slow = Duration(milliseconds: 460);

  /// Signature ease: quick start, soft settle - like a pen stroke.
  static const Curve stroke = Cubic(0.2, 0.8, 0.2, 1);
  static const Curve emphasized = Curves.easeOutBack;
}

/// Minimum accessible touch target (Material & HIG both ~44-48).
const double kMinTouch = 48;
