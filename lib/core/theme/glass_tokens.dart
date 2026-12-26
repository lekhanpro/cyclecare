import 'package:flutter/material.dart';

import 'app_accents.dart';
import 'app_colors.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Liquid Glass tokens
//
// One place for every number the glass system paints with: the ambient
// backdrop's blobs, the fill / rim / sheen / blur of each material level, the
// outer shadows, and the rule that turns a caller's colour into a glass tint.
//
// The painter (`LiquidBackdrop`), the surfaces (`GlassDecoration`,
// `GlassPanel`, `GlassSurface`) and the contrast test
// (`test/unit/glass_tokens_test.dart`) all read these same lists, so the test
// measures what is actually painted. If a blob or a fill is retuned and text
// stops clearing 4.5:1 on the worst composite, that test names the pair.
// ─────────────────────────────────────────────────────────────────────────────

/// How heavy a glass surface is. Heavier means more fill and more legibility,
/// lighter means more of the backdrop showing through.
enum GlassMaterial {
  /// Decoration, control tracks and icon wells. Carries primary ink only —
  /// muted copy is not guaranteed 4.5:1 on it over the strongest blob.
  ultraThin,

  /// Quiet grouping: outlined cards, unselected chips.
  thin,

  /// The workhorse content card.
  regular,

  /// Lifted content: the focused card, sheets and dialogs.
  thick,

  /// Floating chrome that content scrolls under: tab bar, top bar, toasts.
  /// Always paired with a real backdrop blur.
  chrome,
}

/// How far a surface sits above the backdrop.
enum GlassElevation { none, resting, raised, floating }

/// The resolved paint values for one material in one appearance.
@immutable
class GlassSpec {
  const GlassSpec({
    required this.fill,
    required this.opaqueFill,
    required this.rimTop,
    required this.rimBottom,
    required this.sheen,
    required this.blur,
    this.glow = 0,
  });

  /// Translucent body colour.
  final Color fill;

  /// What [fill] becomes under Reduce Transparency or high contrast.
  final Color opaqueFill;

  /// The specular rim: brightest at the top-left, fading through the sides,
  /// with a fainter return at the bottom-right.
  final Color rimTop;
  final Color rimBottom;

  /// Alpha of the white sheen that falls from the top edge.
  final double sheen;

  /// Blur sigma, used only by surfaces that really blur (chrome, sheets).
  final double blur;

  /// Alpha of the soft inner glow just inside the lit top edge — the light
  /// caught inside the thickness of the pane.
  final double glow;
}

/// One fold of light across the ambient backdrop. Heights are fractions of the
/// page.
@immutable
class BackdropFold {
  const BackdropFold({
    required this.from,
    required this.to,
    required this.swing,
    required this.width,
    required this.color,
    required this.opacity,
  });

  final double from;
  final double to;
  final double swing;
  final double width;
  final Color color;
  final double opacity;
}

/// One soft colour field of the ambient backdrop.
@immutable
class BackdropBlob {
  const BackdropBlob({
    required this.center,
    required this.radius,
    required this.color,
    required this.opacity,
  });

  /// Position in the page, as an [Alignment].
  final Alignment center;

  /// Radius as a fraction of the page's longest side.
  final double radius;

  /// Colour at the blob's centre, before [opacity].
  final Color color;
  final double opacity;
}

class GlassTokens {
  GlassTokens._();

  // ── Backdrop ──────────────────────────────────────────────────────────────

  /// The colour the backdrop's fields are painted over.
  static const Color lightBase = Color(0xFFF7F4F5);
  static const Color darkBase = Color(0xFF110D13);

  static Color base(Brightness brightness) =>
      brightness == Brightness.dark ? darkBase : lightBase;

  // The wallpaper is one hue, the accent's, over a near neutral, with a cooler
  // and a warmer grey lower down to keep it from being flat. Rose, sage and
  // violet belong to cycle data and never appear here: a page that is already
  // pink cannot use pink to say anything.
  static const Color _coolGrey = Color(0xFFE9E6F0);
  static const Color _warmGrey = Color(0xFFF1E9E4);
  static const Color _darkCool = Color(0xFF1D1927);
  static const Color _darkWarm = Color(0xFF211920);

  /// The active accent as a backdrop field: its hue, held to a fixed pale
  /// (light) or dim (dark) lightness so every palette stays inside the same
  /// contrast envelope.
  static Color accentBlob(Color accent, Brightness brightness) {
    final hsl = HSLColor.fromColor(accent);
    return brightness == Brightness.dark
        ? hsl.withSaturation(0.34).withLightness(0.17).toColor()
        : hsl.withSaturation(0.42).withLightness(0.885).toColor();
  }

  /// The fields the backdrop paints, in paint order.
  static List<BackdropBlob> blobs(Brightness brightness, {Color? accent}) {
    final dark = brightness == Brightness.dark;
    final tint = accentBlob(accent ?? AppColors.plum, brightness);
    return <BackdropBlob>[
      BackdropBlob(
        center: const Alignment(1.10, 0.10),
        radius: 0.58,
        color: dark ? _darkCool : _coolGrey,
        opacity: 0.90,
      ),
      BackdropBlob(
        center: const Alignment(-0.90, 1.05),
        radius: 0.56,
        color: dark ? _darkWarm : _warmGrey,
        opacity: 0.90,
      ),
      BackdropBlob(
        center: const Alignment(-0.55, -1.10),
        radius: 0.66,
        color: tint,
        opacity: 0.95,
      ),
    ];
  }

  /// The folds the backdrop paints over its fields: the accent's light, a cooler
  /// neighbour and a warmer one. Held to the same lightness as the fields, so
  /// [worstBackdrop] covers them.
  static List<BackdropFold> folds(Brightness brightness, {Color? accent}) {
    final dark = brightness == Brightness.dark;
    final hsl = HSLColor.fromColor(accent ?? AppColors.plum);
    // The same brightness to the eye whatever the hue: at one HSL lightness a
    // blue is far darker than a yellow.
    Color light(double turn, double saturation) {
      final hue = hsl
          .withHue((hsl.hue + turn) % 360)
          .withSaturation(saturation);
      var l = dark ? 0.225 : 0.80;
      var color = hue.withLightness(l).toColor();
      while (dark
          ? color.computeLuminance() > 0.030 && l > 0.05
          : color.computeLuminance() < 0.70 && l < 0.97) {
        l += dark ? -0.005 : 0.005;
        color = hue.withLightness(l).toColor();
      }
      return color;
    }

    return <BackdropFold>[
      BackdropFold(
        from: 0.20,
        to: 0.05,
        swing: 0.10,
        width: 0.20,
        color: light(0, dark ? 0.40 : 0.62),
        opacity: dark ? 0.75 : 0.85,
      ),
      BackdropFold(
        from: 0.36,
        to: 0.56,
        swing: -0.09,
        width: 0.22,
        color: light(-48, dark ? 0.36 : 0.60),
        opacity: dark ? 0.70 : 0.80,
      ),
      BackdropFold(
        from: 0.86,
        to: 0.68,
        swing: 0.12,
        width: 0.24,
        color: light(34, dark ? 0.32 : 0.66),
        opacity: dark ? 0.60 : 0.75,
      ),
    ];
  }

  /// The wallpaper's colour along the top of the page, for anything that has to
  /// blend into it there.
  static Color skyline(Brightness brightness, Color accent) => Color.lerp(
    base(brightness),
    accentBlob(accent, brightness),
    0.7,
  )!;

  /// The worst colour glass can find itself over.
  ///
  /// Every point of the wallpaper is a blend of the base, the fields and the
  /// folds. This looks through the blends of any three of them for the darkest
  /// (light mode) or brightest (dark mode), which is what decides contrast. The
  /// darkest is not always one of the colours themselves: a blend of two hues can
  /// be darker than both.
  static Color worstBackdrop(Brightness brightness, {Color? accent}) =>
      _worst[(brightness, accent)] ??= _findWorst(brightness, accent);

  static final Map<(Brightness, Color?), Color> _worst = {};

  static Color _findWorst(Brightness brightness, Color? accent) {
    final dark = brightness == Brightness.dark;
    final colors = <Color>[
      base(brightness),
      for (final blob in blobs(brightness, accent: accent)) blob.color,
      for (final fold in folds(brightness, accent: accent)) fold.color,
    ];
    const steps = 8;
    var worst = colors.first;
    var light = worst.computeLuminance();
    for (var a = 0; a < colors.length; a++) {
      for (var b = a; b < colors.length; b++) {
        for (var c = b; c < colors.length; c++) {
          for (var i = 0; i <= steps; i++) {
            for (var j = 0; j <= steps - i; j++) {
              final x = i / steps, y = j / steps, z = 1 - x - y;
              double mix(double Function(Color) of) =>
                  of(colors[a]) * x + of(colors[b]) * y + of(colors[c]) * z;
              final color = Color.from(
                alpha: 1,
                red: mix((c) => c.r),
                green: mix((c) => c.g),
                blue: mix((c) => c.b),
              );
              final l = color.computeLuminance();
              if (dark ? l > light : l < light) {
                worst = color;
                light = l;
              }
            }
          }
        }
      }
    }
    return worst;
  }

  // ── Materials ─────────────────────────────────────────────────────────────

  /// The tinted smoke dark glass is made of. Lighter than the backdrop, so a
  /// dark panel lifts off it the way a shadow alone cannot.
  static const Color darkSmoke = Color(0xFF2C2433);

  /// The body colour a tint is mixed into.
  static Color body(Brightness brightness) =>
      brightness == Brightness.dark ? darkSmoke : Colors.white;

  static double _fillAlpha(GlassMaterial material, bool dark) =>
      switch (material) {
        GlassMaterial.ultraThin => dark ? 0.34 : 0.30,
        GlassMaterial.thin => dark ? 0.52 : 0.58,
        GlassMaterial.regular => dark ? 0.58 : 0.66,
        GlassMaterial.thick => dark ? 0.70 : 0.76,
        GlassMaterial.chrome => dark ? 0.78 : 0.74,
      };

  static GlassSpec spec(GlassMaterial material, Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final alpha = _fillAlpha(material, dark);
    final fill = body(brightness).withValues(alpha: alpha);
    final heavy =
        material == GlassMaterial.thick || material == GlassMaterial.chrome;
    return GlassSpec(
      fill: fill,
      opaqueFill: dark
          ? (heavy ? AppColors.darkCardElevated : AppColors.darkPaper)
          : AppColors.paper,
      rimTop: Colors.white.withValues(alpha: dark ? 0.34 : 1.0),
      rimBottom: Colors.white.withValues(alpha: dark ? 0.08 : 0.42),
      sheen: dark ? 0.06 : (heavy ? 0.26 : 0.20),
      glow: dark ? 0.10 : 0.70,
      blur: switch (material) {
        GlassMaterial.ultraThin => 10,
        GlassMaterial.thin => 14,
        GlassMaterial.regular => 20,
        GlassMaterial.thick => 30,
        GlassMaterial.chrome => 24,
      },
    );
  }

  // ── Chrome over live content ──────────────────────────────────────────────

  /// The fill of chrome that reads nothing behind it (the painted tier). With
  /// no blur to calm what is underneath, only a heavier pane keeps ink legible.
  /// Near opaque: sharp text showing through a pane reads as a mistake, and in
  /// the dark appearance white text shows through very little.
  static Color paintedFill(Color fill) {
    final least = fill.computeLuminance() < 0.5 ? 0.985 : 0.97;
    return fill.withValues(alpha: fill.a < least ? least : fill.a);
  }

  /// The worst surface ink on floating chrome can land on, whatever scrolls
  /// underneath: black content in the light appearance, white in the dark. The
  /// lens lays the same fill over the page as the frosted tier does wherever
  /// there is text, and thins it only at the rim.
  static Color worstChrome(Brightness brightness) => Color.alphaBlend(
    spec(GlassMaterial.chrome, brightness).fill,
    brightness == Brightness.dark ? Colors.white : Colors.black,
  );

  /// The selection pill on floating chrome: neutral, as on iOS. The accent is in
  /// the icon and the word.
  static Color chromeSelection(Brightness brightness) =>
      brightness == Brightness.dark
      ? const Color(0x24FFFFFF)
      : const Color(0x12201018);

  /// The fill of chrome drawn by the lens. Clearer than the frosted tier's: the
  /// lens holds what it shows between two levels (`u_range` in
  /// glass_lens.frag), so ink on it is never worse off than on [worstChrome].
  static Color lensChromeFill(Brightness brightness) => spec(
    GlassMaterial.chrome,
    brightness,
  ).fill.withValues(alpha: brightness == Brightness.dark ? 0.50 : 0.48);

  /// The accent as ink on floating chrome, deepened or lifted until it holds
  /// 4.5:1 on [worstChrome] with the selection pill under it.
  static Color chromeAccentInk(AccentRoles accent, Brightness brightness) =>
      _chromeInk[(accent.text, accent.fill, brightness)] ??=
          AccentRoles.readableOn(
            Color.alphaBlend(
              chromeSelection(brightness),
              worstChrome(brightness),
            ),
            accent.text,
          );

  static final Map<(Color, Color, Brightness), Color> _chromeInk = {};

  /// [fill] as it is painted at a pane's top edge: light gathers there, so
  /// the top is brighter than the body. Same alpha, so legibility is measured
  /// on both (see test/unit/glass_tokens_test.dart).
  static Color litFill(Color fill, Brightness brightness) {
    final lifted = Color.lerp(
      fill.withValues(alpha: 1),
      Colors.white,
      brightness == Brightness.dark ? _darkLift : _lightLift,
    )!;
    return lifted.withValues(alpha: fill.a);
  }

  static const double _lightLift = 0.45;
  static const double _darkLift = 0.04;

  /// A caller's colour as a glass fill.
  ///
  /// Three cases, decided by measurement rather than by the caller:
  ///  * a translucent wash (an accent at 8–14%) is composited onto the glass
  ///    body first, then given the material's own translucency;
  ///  * a pale opaque token (a `*-soft` surface) is mixed toward the body and
  ///    kept mostly opaque, so the tint reads and muted copy stays legible;
  ///  * a saturated opaque colour that is clearly carrying its own contrasting
  ///    label (white on a hero hue) stays almost solid, because thinning it
  ///    would take that label's contrast away.
  static Color tintedFill(
    Color tint,
    Brightness brightness, {
    GlassMaterial material = GlassMaterial.regular,
  }) {
    final dark = brightness == Brightness.dark;
    final glass = body(brightness);
    if (tint.a < 1) {
      final mixed = Color.alphaBlend(tint, glass);
      final alpha = (_fillAlpha(material, dark) + 0.12).clamp(0.0, 0.92);
      return mixed.withValues(alpha: alpha);
    }
    final luminance = tint.computeLuminance();
    final carriesOwnLabel = dark ? luminance > 0.45 : luminance < 0.35;
    if (carriesOwnLabel) return tint.withValues(alpha: 0.94);
    final mixed = Color.lerp(glass, tint, dark ? 0.85 : 0.78)!;
    return mixed.withValues(alpha: dark ? 0.74 : 0.82);
  }

  /// [tintedFill] with transparency removed, for Reduce Transparency.
  static Color tintedOpaque(Color tint, Brightness brightness) {
    final surface =
        brightness == Brightness.dark ? AppColors.darkPaper : AppColors.paper;
    return tint.a < 1 ? Color.alphaBlend(tint, surface) : tint;
  }

  // ── Shadows ───────────────────────────────────────────────────────────────

  /// Shadows are cast by the palette's warm shade in light mode and by black
  /// in dark mode. Glass paints them *outside* its shape only — a shadow under
  /// a translucent fill shows through it and turns the glass grey.
  static const Color _shade = Color(0xFF46333B);

  static List<BoxShadow> shadow(GlassElevation elevation, Brightness brightness) {
    final dark = brightness == Brightness.dark;
    // Dark-mode shadows are kept light: on a near-black page a heavy black
    // shadow reads as a grey halo around the pane rather than as depth.
    final color = dark ? const Color(0xFF050307) : _shade;
    return switch (elevation) {
      GlassElevation.none => const <BoxShadow>[],
      GlassElevation.resting => <BoxShadow>[
          BoxShadow(
            color: color.withValues(alpha: dark ? 0.16 : 0.035),
            blurRadius: 3,
            offset: const Offset(0, 1),
          ),
          BoxShadow(
            color: color.withValues(alpha: dark ? 0.20 : 0.075),
            blurRadius: 28,
            offset: const Offset(0, 10),
          ),
        ],
      GlassElevation.raised => <BoxShadow>[
          BoxShadow(
            color: color.withValues(alpha: dark ? 0.20 : 0.045),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
          BoxShadow(
            color: color.withValues(alpha: dark ? 0.28 : 0.11),
            blurRadius: 38,
            offset: const Offset(0, 14),
          ),
        ],
      GlassElevation.floating => <BoxShadow>[
          BoxShadow(
            color: color.withValues(alpha: dark ? 0.30 : 0.06),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
          BoxShadow(
            color: color.withValues(alpha: dark ? 0.46 : 0.16),
            blurRadius: 48,
            offset: const Offset(0, 20),
          ),
        ],
    };
  }

  // ── Separators and wells ──────────────────────────────────────────────────

  /// Hairline separator inside a glass group.
  static Color separator(Brightness brightness) => brightness == Brightness.dark
      ? Colors.white.withValues(alpha: 0.11)
      : AppColors.ink.withValues(alpha: 0.10);

  /// A recessed track on glass: the segmented control, a switch that is off,
  /// a progress track.
  static Color well(Brightness brightness) => brightness == Brightness.dark
      ? Colors.white.withValues(alpha: 0.10)
      : AppColors.ink.withValues(alpha: 0.075);

  /// The raised thumb that slides in a [well].
  static Color thumb(Brightness brightness) => brightness == Brightness.dark
      ? Colors.white.withValues(alpha: 0.22)
      : Colors.white.withValues(alpha: 0.94);

  /// Scrim behind sheets and dialogs. Lighter than Material's, because the
  /// sheet itself is glass and a heavy scrim leaves it nothing to sample.
  static Color scrim(Brightness brightness) => brightness == Brightness.dark
      ? Colors.black.withValues(alpha: 0.50)
      : AppColors.ink.withValues(alpha: 0.16);
}
