import 'package:flutter/material.dart';

/// Shared spacing values. Prefer the semantic inset roles below when a
/// component has a well-known layout responsibility.
class AppSpacing {
  AppSpacing._();

  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;
  static const double huge = 40;
}

/// One radius vocabulary keeps controls related without making every surface
/// the same shape.
class AppRadii {
  AppRadii._();

  static const double connected = 4;
  static const double compact = 10;
  static const double control = 14;
  static const double calendarDay = 15;
  static const double card = 22;
  static const double sheet = 28;

  /// Bottom corners of the full-bleed hero. Larger than [sheet] because the
  /// curve is read across the full width of the window rather than a card.
  static const double hero = 34;

  static const double pill = 999;
}

/// Layout roles shared by themes and custom widgets.
class AppLayout {
  AppLayout._();

  static const double minTouchTarget = 48;
  static const double buttonHeight = 52;
  static const double navigationBarHeight = 76;
  static const double compactNavigationBarHeight = 72;
  static const double narrowWidth = 360;
  static const double maxContentWidth = 720;

  static double pageGutterFor(double width) =>
      width < narrowWidth ? AppSpacing.lg : AppSpacing.xl;
}

/// Reusable component insets. Screen-specific composition can still combine
/// spacing tokens without inventing a parallel scale.
class AppInsets {
  AppInsets._();

  static const EdgeInsets card = EdgeInsets.all(18);
  static const EdgeInsets compactCard = EdgeInsets.all(14);
  static const EdgeInsets control = EdgeInsets.symmetric(
    horizontal: AppSpacing.lg,
    vertical: AppSpacing.md,
  );
  static const EdgeInsets sheet = EdgeInsets.fromLTRB(
    AppSpacing.xl,
    AppSpacing.md,
    AppSpacing.xl,
    AppSpacing.xxl,
  );
}

class AppStrokes {
  AppStrokes._();

  static const double hairline = 1;
  static const double selected = 1.5;
  static const double focus = 2;
}

/// Shadow scale.
///
/// One shadow for every surface is what makes a page read as flat: six cards
/// at the same depth are six equal priorities, which is the same as none. So
/// depth is a scale with four rungs, and a screen is expected to use two or
/// three of them, never all four.
///
/// Every rung is two shadows, not one. A single large blur reads as fog; the
/// tight contact shadow is what tells the eye the surface has an edge resting
/// on something, and the wide ambient shadow is what gives it height. Removing
/// either one is what makes a card look printed on rather than placed.
///
/// Opacities are ~4x heavier in dark mode. A 4% black shadow over a near-black
/// canvas is arithmetically present and visually absent, so dark surfaces are
/// separated by shadow *and* a lifted fill rather than shadow alone.
class AppElevation {
  AppElevation._();

  /// Flat. Hairline-bordered surfaces that group content without lifting it.
  static const List<BoxShadow> none = <BoxShadow>[];

  /// Resting cards. The workhorse.
  static List<BoxShadow> low(bool isDark) => [
        BoxShadow(
          color: _ink.withOpacity(isDark ? 0.22 : 0.035),
          blurRadius: 2,
          offset: const Offset(0, 1),
        ),
        BoxShadow(
          color: _ink.withOpacity(isDark ? 0.20 : 0.045),
          blurRadius: 16,
          offset: const Offset(0, 6),
        ),
      ];

  /// Interactive surfaces that sit above the page: sheets, the hero, a pressed
  /// card's rest state.
  static List<BoxShadow> medium(bool isDark) => [
        BoxShadow(
          color: _ink.withOpacity(isDark ? 0.26 : 0.045),
          blurRadius: 3,
          offset: const Offset(0, 1),
        ),
        BoxShadow(
          color: _ink.withOpacity(isDark ? 0.30 : 0.07),
          blurRadius: 28,
          offset: const Offset(0, 12),
        ),
      ];

  /// Floating: dialogs, menus, the nav bar's own lift.
  static List<BoxShadow> high(bool isDark) => [
        BoxShadow(
          color: _ink.withOpacity(isDark ? 0.30 : 0.05),
          blurRadius: 4,
          offset: const Offset(0, 2),
        ),
        BoxShadow(
          color: _ink.withOpacity(isDark ? 0.40 : 0.10),
          blurRadius: 40,
          offset: const Offset(0, 18),
        ),
      ];

  /// A coloured glow, for saturated surfaces only.
  ///
  /// A black shadow under a saturated gradient turns the colour muddy where it
  /// matters most — the bottom edge, against the page. Tinting the shadow with
  /// the surface's own hue is what makes a colour block look lit rather than
  /// dirty, and it is most of why the hero reads as premium.
  static List<BoxShadow> glow(Color color, bool isDark) => [
        BoxShadow(
          color: color.withOpacity(isDark ? 0.22 : 0.26),
          blurRadius: 24,
          offset: const Offset(0, 10),
        ),
        BoxShadow(
          color: color.withOpacity(isDark ? 0.12 : 0.16),
          blurRadius: 48,
          offset: const Offset(0, 22),
        ),
      ];

  /// Shadows are cast by the app's warm near-black, not pure black. Pure black
  /// over a warm cream canvas greys it out; the ink keeps the shade in family.
  static const Color _ink = Color(0xFF2D2530);
}
