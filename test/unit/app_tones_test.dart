import 'package:cyclecare/core/theme/app_colors.dart';
import 'package:cyclecare/core/theme/app_contrast.dart';
import 'package:cyclecare/core/theme/app_tones.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final brightness in Brightness.values) {
    for (final tone in AppTone.values) {
      test('${tone.name} in ${brightness.name} carries its ink', () {
        final roles = tone.resolve(brightness);
        final dark = brightness == Brightness.dark;
        final card = dark ? AppColors.darkPaper : AppColors.paper;
        final ink = dark ? AppColors.darkText : AppColors.ink;
        double ratio(Color a, Color b) => AppContrast.ratio(a, b);
        expect(ratio(roles.ink, roles.surface), greaterThanOrEqualTo(4.5));
        expect(ratio(roles.ink, card), greaterThanOrEqualTo(4.5));
        expect(ratio(roles.onSolid, roles.solid), greaterThanOrEqualTo(3));
        expect(ratio(roles.border, card), greaterThanOrEqualTo(3));
        expect(ratio(ink, roles.surface), greaterThanOrEqualTo(4.5));
        for (final wash in roles.wash) {
          expect(ratio(ink, wash), greaterThanOrEqualTo(4.5));
        }
      });
    }
  }
}
