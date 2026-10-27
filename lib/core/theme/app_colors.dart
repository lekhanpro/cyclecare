import 'package:flutter/material.dart';

// ─────────────────────────────────────────────────────────────────────────────
// CycleCare Design System — Color Tokens
// 8 palettes: Pink Rose (default), Lavender, Mint, Peach,
//             Sky Blue, Sunset Orange, Forest Green, Midnight
// ─────────────────────────────────────────────────────────────────────────────

enum AppPalette {
  pinkRose,
  lavender,
  mint,
  peach,
  skyBlue,
  sunsetOrange,
  forestGreen,
  midnight;

  String get label => switch (this) {
        AppPalette.pinkRose => 'Pink Rose',
        AppPalette.lavender => 'Lavender',
        AppPalette.mint => 'Mint',
        AppPalette.peach => 'Peach',
        AppPalette.skyBlue => 'Sky Blue',
        AppPalette.sunsetOrange => 'Sunset Orange',
        AppPalette.forestGreen => 'Forest Green',
        AppPalette.midnight => 'Midnight',
      };

  Color get seed => switch (this) {
        // The default brand is a deep berry with reliable white-text contrast.
        // Period rose remains a separate semantic colour below.
        AppPalette.pinkRose => const Color(0xFFA33A60),
        AppPalette.lavender => const Color(0xFF9B7FE8),
        AppPalette.mint => const Color(0xFF3DBFA0),
        AppPalette.peach => const Color(0xFFFF8C69),
        AppPalette.skyBlue => const Color(0xFF4AABDB),
        AppPalette.sunsetOrange => const Color(0xFFFF6B35),
        AppPalette.forestGreen => const Color(0xFF4CAF7D),
        AppPalette.midnight => const Color(0xFF6C63FF),
      };

  Color get swatch => switch (this) {
        AppPalette.pinkRose => const Color(0xFFFCE4EC),
        AppPalette.lavender => const Color(0xFFEDE7F6),
        AppPalette.mint => const Color(0xFFE0F2F1),
        AppPalette.peach => const Color(0xFFFFF3E0),
        AppPalette.skyBlue => const Color(0xFFE1F5FE),
        AppPalette.sunsetOrange => const Color(0xFFFBE9E7),
        AppPalette.forestGreen => const Color(0xFFE8F5E9),
        AppPalette.midnight => const Color(0xFFEDE7F6),
      };
}

class AppColors {
  AppColors._();

  // ── Semantic ──────────────────────────────────────────────────────────────
  static const Color period = Color(0xFFE86F91);
  static const Color periodLight = Color(0xFFFCE4EC);
  static const Color fertile = Color(0xFF3DBFA0);
  static const Color fertileLight = Color(0xFFE0F7F4);
  static const Color ovulation = Color(0xFF9B7FE8);
  static const Color ovulationLight = Color(0xFFEDE7F6);
  static const Color predicted = Color(0xFFFFB3C6);
  static const Color predictedLight = Color(0xFFFFF0F4);
  static const Color luteal = Color(0xFFFFB199);
  static const Color lutealLight = Color(0xFFFFF3EE);

  // ── Neutral ───────────────────────────────────────────────────────────────
  static const Color ink = Color(0xFF2D2530);
  static const Color inkLight = Color(0xFF4A3F4E);
  static const Color muted = Color(0xFF81747F);
  static const Color subtle = Color(0xFFB0A4AE);
  static const Color line = Color(0xFFF0DEE5);
  static const Color cream = Color(0xFFFFF8F6);
  static const Color white = Color(0xFFFFFFFF);

  // ── Dark mode ─────────────────────────────────────────────────────────────
  static const Color darkBg = Color(0xFF1A1520);
  static const Color darkSurface = Color(0xFF241E2A);
  static const Color darkCard = Color(0xFF2E2736);

  /// One step above [darkCard]. Dark mode cannot lift a surface with shadow
  /// alone — a black shadow on a near-black canvas is invisible — so an
  /// elevated dark surface is separated by a lighter fill as well.
  static const Color darkCardElevated = Color(0xFF3A3243);
  static const Color darkLine = Color(0xFF3D3547);
  static const Color darkMuted = Color(0xFF9E95A5);
  static const Color darkText = Color(0xFFF5F0F8);

  // ── Legacy aliases (keep old names working) ──────────────────────────────
  static const Color rose = period;
  static const Color roseDark = Color(0xFFD9577D);
  static const Color peachColor = luteal;
  static const Color lavender = ovulation;
  static const Color lavenderLight = ovulationLight;
  static const Color mintColor = fertile;
  static const Color mintLight = fertileLight;
  static const Color predictedColor = predicted;
  static const Color predictedLight2 = predictedLight;

  // ── Status ────────────────────────────────────────────────────────────────
  static const Color success = Color(0xFF4CAF7D);
  static const Color warning = Color(0xFFFFB300);
  static const Color error = Color(0xFFE53935);
  static const Color info = Color(0xFF4AABDB);

  // ── Phase gradients ───────────────────────────────────────────────────────
  static const List<Color> menstrualGradient = [
    Color(0xFFE86F91),
    Color(0xFFFF8FAB),
  ];
  static const List<Color> follicularGradient = [
    Color(0xFF4AABDB),
    Color(0xFF81D4FA),
  ];
  static const List<Color> ovulationGradient = [
    Color(0xFF9B7FE8),
    Color(0xFFCE93D8),
  ];
  static const List<Color> lutealGradient = [
    Color(0xFFFFB199),
    Color(0xFFFFCCBC),
  ];

  // ── Hero gradients ────────────────────────────────────────────────────────
  //
  // A second, deeper set of stops for the one saturated surface in the app.
  //
  // The pastel gradients above are tuned to be *behind* dark text on a pale
  // wash. Reusing them under white text gives 2.2–3.0:1, well under the 4.5:1
  // AA floor — the first cut of the hero did exactly that and the screenshot
  // showed it. These stops are chosen so that the lightest point of the
  // surface (the first stop, plus the radial highlight that lightens it
  // further) still clears 4.5:1 against white:
  //
  //   menstrual 5.10   follicular 4.56   ovulation 5.16   luteal 4.61
  //
  // Those figures assume the highlight stays at 0.10 opacity. Raising it, or
  // lightening the first stop, re-breaks contrast — so if the hero ever needs
  // to look brighter, deepen the stop to pay for it.
  static const List<Color> menstrualHero = [
    Color(0xFFB03258),
    Color(0xFF8A2449),
  ];
  static const List<Color> follicularHero = [
    Color(0xFF216F96),
    Color(0xFF164F6E),
  ];
  static const List<Color> ovulationHero = [
    Color(0xFF6A4BB0),
    Color(0xFF4E358C),
  ];
  static const List<Color> lutealHero = [
    Color(0xFFAC4A2E),
    Color(0xFF8A3A22),
  ];
}
