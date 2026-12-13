// Text on Liquid Glass must stay legible over the worst point of the ambient
// backdrop, for every palette, in both appearances. The composite measured
// here is what GlassDecoration paints: the backdrop's darkest (light mode) or
// brightest (dark mode) blend, then the material's fill at its lit top edge
// and at its body, alpha-blended on top.
import 'package:cyclecare/core/theme/app_colors.dart';
import 'package:cyclecare/core/theme/app_contrast.dart';
import 'package:cyclecare/core/theme/glass_tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Color _over(Color top, Color bottom) => Color.alphaBlend(top, bottom);

void main() {
  for (final brightness in Brightness.values) {
    final dark = brightness == Brightness.dark;
    final ink = dark ? AppColors.darkText : AppColors.ink;
    final muted = dark ? AppColors.darkMuted : AppColors.muted;

    group('${brightness.name} glass', () {
      for (final palette in AppPalette.values) {
        final worst = GlassTokens.worstBackdrop(brightness, accent: palette.seed);

        for (final material in GlassMaterial.values) {
          final spec = GlassTokens.spec(material, brightness);
          // Muted copy is promised on every material but ultraThin, which
          // carries primary ink only (see GlassMaterial.ultraThin).
          final text = material == GlassMaterial.ultraThin ? ink : muted;
          for (final (where, fill) in [
            ('body', spec.fill),
            ('lit top', GlassTokens.litFill(spec.fill, brightness)),
          ]) {
            test('${palette.label} ${material.name} $where', () {
              final surface = _over(fill, worst);
              final ratio = AppContrast.ratio(text, surface);
              expect(
                ratio,
                greaterThanOrEqualTo(4.5),
                reason: '${material.name} ($where) over the worst '
                    '${brightness.name} backdrop measures '
                    '${ratio.toStringAsFixed(2)}:1',
              );
            });
          }
        }
      }

      test('opaque fills keep body copy legible', () {
        for (final material in GlassMaterial.values) {
          final opaque = GlassTokens.spec(material, brightness).opaqueFill;
          expect(opaque.a, 1.0);
          expect(AppContrast.ratio(muted, opaque), greaterThanOrEqualTo(4.5));
        }
      });
    });
  }
}
