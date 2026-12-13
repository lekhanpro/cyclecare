import 'package:flutter/material.dart';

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
    required this.saturation,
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

  /// Saturation boost applied to the sampled backdrop before blurring.
  final double saturation;

  /// Alpha of the soft inner glow just inside the lit top edge — the light
  /// caught inside the thickness of the pane.
  final double glow;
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

  /// The colour the backdrop's blobs are painted over.
  static const Color lightBase = Color(0xFFFBF7F4);
  static const Color darkBase = Color(0xFF120D14);

  static Color base(Brightness brightness) =>
      brightness == Brightness.dark ? darkBase : lightBase;

  // Light: blush, peach, lilac and sage, saturated enough that glass has real
  // colour to bend and frost — a pastel wash gives it nothing and the panes
  // read as grey. No channel of any blob drops below 180, and the panes'
  // fills are calibrated against the per-channel worst blend of all of them
  // (worstBackdrop), so muted copy holds 4.5:1 everywhere.
  static const Color _blush = Color(0xFFF6C3D4);
  static const Color _peach = Color(0xFFF8D2B4);
  static const Color _lilac = Color(0xFFD4C8F6);
  static const Color _sage = Color(0xFFC3E5D1);

  // Dark: jewel glows on plum-black. Green is held at or under 69 in every
  // glow, because green carries most of a colour's luminance and a brighter
  // glow would pull muted copy on glass under 4.5:1.
  static const Color _plumGlow = Color(0xFF52264A);
  static const Color _violetGlow = Color(0xFF36295E);
  static const Color _tealGlow = Color(0xFF193F35);
  static const Color _amberGlow = Color(0xFF4D311E);

  /// The active accent as a backdrop blob: its hue, held to a fixed pastel
  /// (light) or dim (dark) lightness so every palette stays inside the same
  /// contrast envelope as the fixed blobs.
  static Color accentBlob(Color accent, Brightness brightness) {
    final hsl = HSLColor.fromColor(accent);
    return brightness == Brightness.dark
        ? hsl.withSaturation(0.45).withLightness(0.18).toColor()
        : hsl.withSaturation(0.62).withLightness(0.86).toColor();
  }

  /// The blobs the backdrop paints, in paint order.
  static List<BackdropBlob> blobs(Brightness brightness, {Color? accent}) {
    final dark = brightness == Brightness.dark;
    final tint = accentBlob(accent ?? AppColors.plum, brightness);
    return dark
        ? <BackdropBlob>[
            BackdropBlob(
              center: const Alignment(-0.95, -0.90),
              radius: 0.62,
              color: _plumGlow,
              opacity: 0.95,
            ),
            BackdropBlob(
              center: const Alignment(1.05, -0.35),
              radius: 0.52,
              color: _violetGlow,
              opacity: 0.90,
            ),
            BackdropBlob(
              center: const Alignment(-0.85, 0.45),
              radius: 0.50,
              color: _tealGlow,
              opacity: 0.80,
            ),
            BackdropBlob(
              center: const Alignment(0.95, 0.95),
              radius: 0.58,
              color: _amberGlow,
              opacity: 0.80,
            ),
            BackdropBlob(
              center: const Alignment(0.10, -1.05),
              radius: 0.42,
              color: tint,
              opacity: 0.85,
            ),
          ]
        : <BackdropBlob>[
            BackdropBlob(
              center: const Alignment(-0.95, -0.92),
              radius: 0.60,
              color: _blush,
              opacity: 0.95,
            ),
            BackdropBlob(
              center: const Alignment(1.05, -0.40),
              radius: 0.54,
              color: _lilac,
              opacity: 0.90,
            ),
            BackdropBlob(
              center: const Alignment(-0.90, 0.40),
              radius: 0.52,
              color: _sage,
              opacity: 0.85,
            ),
            BackdropBlob(
              center: const Alignment(0.95, 0.95),
              radius: 0.60,
              color: _peach,
              opacity: 0.95,
            ),
            BackdropBlob(
              center: const Alignment(0.10, -1.05),
              radius: 0.42,
              color: tint,
              opacity: 0.80,
            ),
          ];
  }

  /// The worst colour glass can find itself over.
  ///
  /// Blobs overlap and alpha-blend, so the darkest (light mode) or brightest
  /// (dark mode) point of the backdrop is not any single blob. Every channel
  /// of a blend lies between the channels blended, so taking the per-channel
  /// minimum (light) or maximum (dark) across the base and every blob bounds
  /// every point the painter can produce. It is deliberately pessimistic:
  /// passing against it means passing everywhere.
  static Color worstBackdrop(Brightness brightness, {Color? accent}) {
    final dark = brightness == Brightness.dark;
    final colors = <Color>[
      base(brightness),
      for (final blob in blobs(brightness, accent: accent)) blob.color,
    ];
    double pick(double Function(Color) channel) => colors
        .map(channel)
        .reduce((a, b) => dark ? (a > b ? a : b) : (a < b ? a : b));
    return Color.from(
      alpha: 1,
      red: pick((c) => c.r),
      green: pick((c) => c.g),
      blue: pick((c) => c.b),
    );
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
        GlassMaterial.thin => dark ? 0.48 : 0.62,
        GlassMaterial.regular => dark ? 0.58 : 0.66,
        GlassMaterial.thick => dark ? 0.72 : 0.80,
        GlassMaterial.chrome => dark ? 0.64 : 0.72,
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
      glow: dark ? 0.12 : 0.70,
      blur: switch (material) {
        GlassMaterial.ultraThin => 10,
        GlassMaterial.thin => 14,
        GlassMaterial.regular => 20,
        GlassMaterial.thick => 30,
        GlassMaterial.chrome => 24,
      },
      saturation: dark ? 1.4 : 1.7,
    );
  }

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
