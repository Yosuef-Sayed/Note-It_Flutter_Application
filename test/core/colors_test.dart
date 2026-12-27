import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:note_it/core/theme/app_colors.dart';

void main() {
  test('folder and tag colours are readable as text on every paper', () {
    double contrast(Color a, Color b) {
      final x = a.computeLuminance() + 0.05, y = b.computeLuminance() + 0.05;
      return x > y ? x / y : y / x;
    }

    const picked = [...AppColors.labelColors, AppColors.sun, Colors.white, Colors.black, Color(0xFF808080)];
    for (final paper in const [AppColors.paperRaised, AppColors.paper, AppColors.nightRaised, AppColors.nightHigh]) {
      for (final c in picked) {
        expect(contrast(AppColors.legible(c, paper), paper), greaterThanOrEqualTo(4.5), reason: '$c on $paper');
      }
    }
    // A colour that already reads well is left alone.
    expect(AppColors.legible(AppColors.iris, Colors.white).toARGB32(), AppColors.iris.toARGB32());
  });
}
