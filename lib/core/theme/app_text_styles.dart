import 'package:flutter/material.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Typography
//
// The Liquid Glass direction sets the whole interface in one family, the way
// Apple's system UI does: DM Sans carries everything, and hierarchy comes from
// size, weight and tight tracking rather than from a second typeface.
//
//   Large title   34 / 700 / -0.9     page titles, collapsing into the top bar
//   Title 1       28 / 700 / -0.6
//   Title 2       22 / 700 / -0.4
//   Title 3       20 / 600 / -0.3
//   Headline      17 / 600 / -0.3     row titles, card titles, buttons
//   Body          17 / 400 / -0.2
//   Callout       16 / 400 / -0.2
//   Subheadline   15 / 400 / -0.1
//   Footnote      13 / 400
//   Caption       12 / 400
//   Caption 2     12 / 500            the floor: nothing in the app is smaller
//
// Both bundled families still ship in `assets/fonts` and are declared in
// pubspec — they are not loaded through `google_fonts`, because that package
// downloads a family on first use and "core tracking remains useful offline"
// is a product invariant. Fraunces stays bundled and addressable through
// `AppFonts.serif` for a deliberate editorial moment (the article reader), but
// no shared component or theme style uses it any more.
//
// `AppTextStyles.heading` is the old Fraunces entry point, kept because about
// two hundred call sites use it. It now returns DM Sans: the serif's 400/500
// weights are mapped to bold, since weight is how this system makes a heading.
//
// Every style is a logical size. Text scaling is applied by the framework, so
// nothing here clamps it; the one exception is the page's large title, which
// `PageHeader` caps so a 34pt bold word still fits a 320pt screen at 200%.
// ─────────────────────────────────────────────────────────────────────────────

class AppFonts {
  AppFonts._();

  /// Headings and major numerals. DM Sans since the Liquid Glass direction.
  static const String heading = 'DM Sans';

  /// Everything else: body, controls, values, navigation.
  static const String body = 'DM Sans';

  /// The bundled serif, for a deliberate editorial moment only.
  static const String serif = 'Fraunces';
}

class AppTextStyles {
  AppTextStyles._();

  /// A heading. DM Sans, bold, tightly tracked.
  ///
  /// Call sites written for the old serif pass 400 or 500; those become 700,
  /// because a regular-weight DM Sans heading does not read as a heading. An
  /// explicit 600 or heavier is respected.
  static TextStyle heading({
    required double fontSize,
    double height = 1.12,
    double letterSpacing = -0.9,
    FontWeight fontWeight = FontWeight.w400,
  }) =>
      TextStyle(
        fontFamily: AppFonts.heading,
        fontSize: fontSize,
        height: height < 1.16 ? 1.16 : height,
        // The serif's display tracking is too tight for a bold grotesque at
        // text sizes, so it is limited in proportion to the size.
        letterSpacing: _headingTracking(fontSize, letterSpacing),
        fontWeight: fontWeight.index < FontWeight.w600.index
            ? FontWeight.w700
            : fontWeight,
      );

  static double _headingTracking(double fontSize, double requested) {
    final floor = -fontSize * 0.028;
    return requested < floor ? floor : requested;
  }

  /// The smallest size any text is set in.
  static const double floor = 12;

  /// A DM Sans style. Default 400 for copy; 500/600 for values and controls.
  ///
  /// Sizes under [floor] are raised to it. Older call sites ask for 10 and 11,
  /// which are hard to read on a phone held at arm's length.
  static TextStyle body({
    required double fontSize,
    double height = 1.5,
    double letterSpacing = 0,
    FontWeight fontWeight = FontWeight.w400,
  }) =>
      TextStyle(
        fontFamily: AppFonts.body,
        fontSize: fontSize < floor ? floor : fontSize,
        height: height,
        letterSpacing: letterSpacing,
        fontWeight: fontWeight,
      );

  /// Small uppercase eyebrow above a page title or section.
  ///
  /// Set at the floor; the tracking keeps capitals legible at that size.
  static TextStyle get overline => body(
        fontSize: 12,
        height: 1.4,
        letterSpacing: 1.1,
        fontWeight: FontWeight.w700,
      );

  // ── The Apple-like scale ─────────────────────────────────────────────────

  static TextStyle get largeTitle => body(
        fontSize: 34,
        height: 1.18,
        letterSpacing: -0.9,
        fontWeight: FontWeight.w700,
      );

  static TextStyle get title1 => body(
        fontSize: 28,
        height: 1.2,
        letterSpacing: -0.6,
        fontWeight: FontWeight.w700,
      );

  static TextStyle get title2 => body(
        fontSize: 22,
        height: 1.25,
        letterSpacing: -0.4,
        fontWeight: FontWeight.w700,
      );

  static TextStyle get title3 => body(
        fontSize: 20,
        height: 1.25,
        letterSpacing: -0.3,
        fontWeight: FontWeight.w600,
      );

  static TextStyle get headline => body(
        fontSize: 17,
        height: 1.3,
        letterSpacing: -0.3,
        fontWeight: FontWeight.w600,
      );

  static TextStyle get bodyText =>
      body(fontSize: 17, height: 1.4, letterSpacing: -0.2);

  static TextStyle get callout =>
      body(fontSize: 16, height: 1.4, letterSpacing: -0.2);

  static TextStyle get subheadline =>
      body(fontSize: 15, height: 1.4, letterSpacing: -0.1);

  static TextStyle get footnote => body(fontSize: 13, height: 1.4);

  static TextStyle get caption => body(fontSize: 12, height: 1.35);

  static TextStyle get caption2 =>
      body(fontSize: 12, height: 1.3, fontWeight: FontWeight.w500);

  static TextTheme get textTheme => TextTheme(
        // ── Display: welcome and celebration moments ────────────────────────
        displayLarge: heading(fontSize: 48, height: 1.1, letterSpacing: -1.6),
        displayMedium: heading(fontSize: 38, height: 1.12, letterSpacing: -1.1),
        displaySmall: largeTitle,

        // ── Headline: page titles and the big number ────────────────────────
        headlineLarge: largeTitle,
        headlineMedium: title1,
        headlineSmall: title2,

        // ── Title: section headers and card titles ──────────────────────────
        titleLarge: title3,
        titleMedium: headline,
        titleSmall: body(
          fontSize: 15,
          height: 1.35,
          letterSpacing: -0.1,
          fontWeight: FontWeight.w600,
        ),

        // ── Body ────────────────────────────────────────────────────────────
        bodyLarge: bodyText,
        bodyMedium: subheadline,
        bodySmall: footnote,

        // ── Label: controls and values ──────────────────────────────────────
        labelLarge: body(
          fontSize: 15,
          height: 1.25,
          letterSpacing: -0.1,
          fontWeight: FontWeight.w600,
        ),
        labelMedium: body(
          fontSize: 13,
          height: 1.3,
          fontWeight: FontWeight.w600,
        ),
        labelSmall: body(
          fontSize: 12,
          height: 1.3,
          letterSpacing: 0.1,
          fontWeight: FontWeight.w600,
        ),
      );
}
