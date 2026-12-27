// Text on Liquid Glass must stay legible over the worst point of the ambient
// backdrop, for every palette, in both appearances. The composite measured
// here is what GlassDecoration paints: the backdrop's darkest (light mode) or
// brightest (dark mode) blend, then the material's fill at its lit top edge
// and at its body, alpha-blended on top.
import 'package:cyclecare/core/theme/cyclecare_theme.dart';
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
        final worst = GlassTokens.worstBackdrop(
          brightness,
          accent: palette.seed,
        );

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
                reason:
                    '${material.name} ($where) over the worst '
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

      for (final palette in AppPalette.values) {
        test('${palette.label} tab bar over anything', () {
          // Black content behind the bar in light, white in dark, on whichever
          // tier comes out worse.
          final accent = AccentRoles.resolve(palette.seed, brightness);
          final chrome = GlassTokens.worstChrome(brightness);
          final pill = _over(
            GlassTokens.chromeSelection(brightness),
            chrome,
          );
          expect(AppContrast.ratio(ink, chrome), greaterThanOrEqualTo(4.5));
          final selected = GlassTokens.chromeAccentInk(accent, brightness);
          expect(AppContrast.ratio(selected, pill), greaterThanOrEqualTo(4.5));
          expect(
            AppContrast.ratio(selected, chrome),
            greaterThanOrEqualTo(4.5),
          );
        });

        test('${palette.label} captions on cards', () {
          final card = _over(
            GlassTokens.spec(GlassMaterial.regular, brightness).fill,
            GlassTokens.worstBackdrop(brightness, accent: palette.seed),
          );
          final caption = dark ? AppColors.darkSubtle : AppColors.subtle;
          expect(AppContrast.ratio(caption, card), greaterThanOrEqualTo(4.5));
        });

        test('${palette.label} accent ink on cards', () {
          final accent = AccentRoles.resolve(palette.seed, brightness);
          final card = _over(
            GlassTokens.spec(GlassMaterial.regular, brightness).fill,
            GlassTokens.worstBackdrop(brightness, accent: palette.seed),
          );
          expect(
            AppContrast.ratio(accent.text, card),
            greaterThanOrEqualTo(4.5),
          );
        });

        test('${palette.label} selected glass carries its ink', () {
          final accent = AccentRoles.resolve(palette.seed, brightness);
          final chip = _over(
            GlassTokens.tintedFill(accent.surface, brightness),
            GlassTokens.worstBackdrop(brightness, accent: palette.seed),
          );
          expect(
            AppContrast.ratio(accent.onSurface, chip),
            greaterThanOrEqualTo(4.5),
          );
        });
      }

      test('the clearer lens is never worse than the frosted bar', () {
        // glass_lens.frag keeps the light of what it shows inside this range.
        final held = dark
            ? const Color(0xFF7A7A7A) // 0.48
            : const Color(0xFF8F8F8F); // 0.56
        final lens = _over(GlassTokens.lensChromeFill(brightness), held);
        expect(
          AppContrast.ratio(ink, lens),
          greaterThanOrEqualTo(
            AppContrast.ratio(ink, GlassTokens.worstChrome(brightness)) - 0.05,
          ),
        );
      });

      test('the painted tier holds ink with nothing blurred behind it', () {
        final fill = GlassTokens.paintedFill(
          GlassTokens.spec(GlassMaterial.chrome, brightness).fill,
        );
        final behind = dark ? Colors.white : Colors.black;
        expect(
          AppContrast.ratio(muted, _over(fill, behind)),
          greaterThanOrEqualTo(4.5),
        );
      });
    });
  }

  test('no text style is set under 12 points', () {
    expect(AppTextStyles.body(fontSize: 10).fontSize, 12);
    expect(AppTextStyles.overline.fontSize, 12);
    expect(AppTextStyles.caption2.fontSize, 12);
  });
}
