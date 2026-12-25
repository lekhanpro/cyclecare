import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_motion.dart';
import '../core/theme/app_tokens.dart';
import '../core/theme/glass_quality.dart';
import '../core/theme/glass_tokens.dart';
import 'motion.dart';
import 'refractive_pane.dart';

export '../core/theme/glass_quality.dart' show GlassTier;
export '../core/theme/glass_tokens.dart'
    show GlassElevation, GlassMaterial, GlassSpec, GlassTokens;

// ─────────────────────────────────────────────────────────────────────────────
// Liquid Glass
//
// Two kinds of glass, split by what they cost:
//
//   GlassPanel / GlassDecoration   Painted. A translucent fill, a rim lit from
//       the top left, a sheen and a shadow that falls outside the shape only.
//       Cards, lists, chips and buttons use it, because a screen shows twenty
//       of them. It never reads what is behind it, and it needs no offscreen
//       layer.
//
//   GlassSurface                   Reads what is behind it. Only for the few
//       things that float: the tab bar, a save shelf, sheets, menus, toasts,
//       buttons over scrolling content. How it is drawn depends on the
//       `GlassTier`:
//
//         refractive   `RefractivePane` (liquid_glass_widgets): the edge bends
//                      the page, a veil under the ink keeps text legible
//         frosted      blur and saturation behind the painted rim
//         painted      a heavier fill, nothing read
//         solid        opaque, a hairline instead of a rim
//
// At rest a screen has at most two refractive surfaces and three that read the
// backdrop. Glass is never put inside glass that refracts.
//
// Two rules that are easy to break:
//   * A shadow is painted outside the shape. Under a translucent fill it would
//     show through and turn the glass grey.
//   * A blur that fades must not share a capture with another one: equal
//     grouped backdrop filters ignore their parent's opacity (flutter#196726).
//     Sharing is therefore opt-in, through [GlassCluster].
//
// Contrast on every composite is held by `test/unit/glass_tokens_test.dart`.
// ─────────────────────────────────────────────────────────────────────────────

/// The user's transparency preference, published once near the app root.
///
/// Read it with [GlassPreferences.reduceTransparencyOf], which also honours the
/// platform's high-contrast setting and falls back cleanly when no
/// [GlassPreferences] is in the tree (isolated widget tests, previews).
class GlassPreferences extends InheritedWidget {
  const GlassPreferences({
    super.key,
    required this.reduceTransparency,
    this.tier = GlassTier.frosted,
    required super.child,
  });

  /// True replaces translucent glass with opaque surfaces and removes blur.
  final bool reduceTransparency;

  /// What this phone draws floating glass with, before accessibility.
  final GlassTier tier;

  static GlassPreferences? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GlassPreferences>();

  /// Whether glass must render as an opaque surface here.
  static bool reduceTransparencyOf(BuildContext context) {
    final scoped = maybeOf(context);
    if (scoped != null &&
        (scoped.reduceTransparency || scoped.tier == GlassTier.solid)) {
      return true;
    }
    return MediaQuery.maybeHighContrastOf(context) ?? false;
  }

  /// How a floating surface is drawn here. The accessibility choice wins over
  /// everything, including the testing override.
  static GlassTier tierOf(BuildContext context) => reduceTransparencyOf(context)
      ? GlassTier.solid
      : maybeOf(context)?.tier ?? GlassTier.frosted;

  @override
  bool updateShouldNotify(GlassPreferences oldWidget) =>
      reduceTransparency != oldWidget.reduceTransparency ||
      tier != oldWidget.tier;
}

/// How much colour a blurred glass surface is sitting on.
enum GlassTone {
  /// Over a saturated surface: a hero, a phase block, a photo. Light fill,
  /// bright rim, white ink. This is content, so it never reads the backdrop.
  onColor,

  /// Floating chrome over scrolling page content — a tab bar or top bar.
  chrome,

  /// A sheet, dialog or menu above a scrim.
  sheet,
}

// ── Outline ──────────────────────────────────────────────────────────────────

/// The one shape a glass surface's fill, rim, sheen and shadow clip all share.
///
/// Corners are Apple's continuous "squircle" (a rounded superellipse) wherever
/// that is distinguishable; a capsule or a circle is already continuous, and a
/// very small radius gains nothing from it, so those stay plain rounded rects.
class _Outline {
  _Outline(this.rect, this.radius, this.shape) {
    if (shape == BoxShape.circle) return;
    final limit = rect.shortestSide / 2;
    final radii = <Radius>[
      radius.topLeft,
      radius.topRight,
      radius.bottomLeft,
      radius.bottomRight,
    ];
    final largest = radii.fold<double>(0, (m, r) => r.x > m ? r.x : m);
    final capsule = largest >= limit - 0.5;
    if (largest >= 10 && !capsule) {
      squircle = radius.toRSuperellipse(rect);
    }
    rrect = radius.toRRect(rect);
  }

  final Rect rect;
  final BorderRadius radius;
  final BoxShape shape;
  RRect? rrect;
  RSuperellipse? squircle;

  void draw(Canvas canvas, Paint paint) {
    if (shape == BoxShape.circle) {
      canvas.drawOval(_circleRect, paint);
    } else if (squircle != null) {
      canvas.drawRSuperellipse(squircle!, paint);
    } else {
      canvas.drawRRect(rrect!, paint);
    }
  }

  Rect get _circleRect =>
      Rect.fromCircle(center: rect.center, radius: rect.shortestSide / 2);

  void addTo(Path path) {
    if (shape == BoxShape.circle) {
      path.addOval(_circleRect);
    } else if (squircle != null) {
      path.addRSuperellipse(squircle!);
    } else {
      path.addRRect(rrect!);
    }
  }

  _Outline deflate(double delta) => _Outline(
    rect.deflate(delta),
    BorderRadius.only(
      topLeft: _shrink(radius.topLeft, delta),
      topRight: _shrink(radius.topRight, delta),
      bottomLeft: _shrink(radius.bottomLeft, delta),
      bottomRight: _shrink(radius.bottomRight, delta),
    ),
    shape,
  );

  static Radius _shrink(Radius r, double delta) => Radius.elliptical(
    (r.x - delta).clamp(0.0, double.infinity),
    (r.y - delta).clamp(0.0, double.infinity),
  );
}

/// Paints [shadows] around [outline], outside it only.
void _paintOuterShadows(
  Canvas canvas,
  _Outline outline,
  List<BoxShadow> shadows,
) {
  if (shadows.isEmpty) return;
  var reach = 0.0;
  for (final shadow in shadows) {
    final extent =
        shadow.blurRadius * 1.5 + shadow.spreadRadius + shadow.offset.distance;
    if (extent > reach) reach = extent;
  }
  // Even-odd: the big rect minus the shape, so nothing lands under the pane.
  final outside = Path()
    ..fillType = PathFillType.evenOdd
    ..addRect(outline.rect.inflate(reach + 2));
  outline.addTo(outside);

  canvas.save();
  canvas.clipPath(outside);
  for (final shadow in shadows) {
    final bounds = outline.rect
        .shift(shadow.offset)
        .inflate(shadow.spreadRadius);
    final paint = Paint()
      ..color = shadow.color
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, shadow.blurSigma);
    // Always a rounded rect: a blurred rounded rect has an analytic fast path,
    // and under the blur the corner profile is not visible anyway.
    if (outline.shape == BoxShape.circle) {
      canvas.drawCircle(bounds.center, bounds.shortestSide / 2, paint);
    } else {
      canvas.drawRRect(outline.radius.toRRect(bounds), paint);
    }
  }
  canvas.restore();
}

// ── Decoration ───────────────────────────────────────────────────────────────

/// A glass surface as a [Decoration], so any `Container`, `DecoratedBox` or
/// `AnimatedContainer` can be glass without a wrapper widget.
///
/// Paints, in order: outside-only shadows, the fill (or [gradient]), a sheen,
/// and the specular rim (or a uniform [stroke]). No backdrop blur — see the
/// file header for why content does not blur.
///
/// Build one with [GlassDecoration.of], which resolves the material for the
/// current appearance and honours Reduce Transparency. The plain constructor
/// is for the rare surface that needs its own values.
@immutable
class GlassDecoration extends Decoration {
  const GlassDecoration({
    required this.fill,
    this.borderRadius = BorderRadius.zero,
    this.shape = BoxShape.rectangle,
    this.gradient,
    this.rimTop = const Color(0x00FFFFFF),
    this.rimBottom = const Color(0x00FFFFFF),
    this.rimWidth = 1,
    this.stroke,
    this.sheen = 0,
    this.shadows = const <BoxShadow>[],
    this.litTop,
    this.glow = 0,
  });

  /// The glass for [material] in the current appearance.
  ///
  /// [tint] washes the glass with a colour (see `GlassTokens.tintedFill` for
  /// how a caller's colour becomes a legible tint). [borderColor] replaces the
  /// specular rim with a uniform hairline, for a surface whose edge carries
  /// meaning — a selected chip, a phase card.
  factory GlassDecoration.of(
    BuildContext context, {
    GlassMaterial material = GlassMaterial.regular,
    GlassElevation elevation = GlassElevation.none,
    BorderRadius? borderRadius,
    BoxShape shape = BoxShape.rectangle,
    Color? tint,
    Color? borderColor,
  }) {
    final brightness = Theme.of(context).brightness;
    final spec = GlassTokens.spec(material, brightness);
    final plain = GlassPreferences.reduceTransparencyOf(context);
    final Color fill;
    if (tint != null) {
      fill = plain
          ? GlassTokens.tintedOpaque(tint, brightness)
          : GlassTokens.tintedFill(tint, brightness, material: material);
    } else {
      fill = plain ? spec.opaqueFill : spec.fill;
    }
    return GlassDecoration(
      fill: fill,
      borderRadius: borderRadius ?? BorderRadius.circular(AppRadii.card),
      shape: shape,
      rimTop: spec.rimTop,
      rimBottom: spec.rimBottom,
      // An opaque surface on an opaque page needs a visible edge instead of a
      // highlight, so Reduce Transparency draws the hairline.
      stroke: borderColor ?? (plain ? _solidEdge(brightness) : null),
      sheen: plain ? 0 : spec.sheen,
      shadows: GlassTokens.shadow(elevation, brightness),
      // Light gathers at the top of an untinted pane; a tint keeps its flat
      // colour so its measured contrast is what is painted.
      litTop: plain || tint != null
          ? null
          : GlassTokens.litFill(fill, brightness),
      glow: plain ? 0 : spec.glow,
    );
  }

  /// Body colour. Ignored where [gradient] is set.
  final Color fill;
  final BorderRadius borderRadius;
  final BoxShape shape;

  /// Replaces [fill] — the prominent button's lit accent, for example.
  final Gradient? gradient;

  final Color rimTop;
  final Color rimBottom;
  final double rimWidth;

  /// A uniform edge colour, painted instead of the specular rim.
  final Color? stroke;

  /// Alpha of the white sheen at the top edge; it fades out by mid-height.
  final double sheen;

  /// Painted outside the shape only.
  final List<BoxShadow> shadows;

  /// The fill at the top edge; the body fades from it to [fill] by
  /// mid-height. Null paints [fill] flat.
  final Color? litTop;

  /// Alpha of the soft white glow just inside the lit top edge.
  final double glow;

  GlassDecoration copyWith({
    Color? fill,
    BorderRadius? borderRadius,
    BoxShape? shape,
    Gradient? gradient,
    Color? rimTop,
    Color? rimBottom,
    double? rimWidth,
    Color? stroke,
    double? sheen,
    List<BoxShadow>? shadows,
    Color? litTop,
    double? glow,
  }) => GlassDecoration(
    fill: fill ?? this.fill,
    borderRadius: borderRadius ?? this.borderRadius,
    shape: shape ?? this.shape,
    gradient: gradient ?? this.gradient,
    rimTop: rimTop ?? this.rimTop,
    rimBottom: rimBottom ?? this.rimBottom,
    rimWidth: rimWidth ?? this.rimWidth,
    stroke: stroke ?? this.stroke,
    sheen: sheen ?? this.sheen,
    shadows: shadows ?? this.shadows,
    litTop: litTop ?? this.litTop,
    glow: glow ?? this.glow,
  );

  @override
  bool get isComplex => shadows.isNotEmpty;

  @override
  Path getClipPath(Rect rect, TextDirection textDirection) {
    final path = Path();
    _Outline(rect, borderRadius, shape).addTo(path);
    return path;
  }

  @override
  bool hitTest(Size size, Offset position, {TextDirection? textDirection}) {
    if (shape == BoxShape.circle) {
      final center = size.center(Offset.zero);
      return (position - center).distance <= size.shortestSide / 2;
    }
    return borderRadius.toRRect(Offset.zero & size).contains(position);
  }

  @override
  GlassDecoration? lerpFrom(Decoration? a, double t) =>
      a is GlassDecoration ? lerp(a, this, t) : null;

  @override
  GlassDecoration? lerpTo(Decoration? b, double t) =>
      b is GlassDecoration ? lerp(this, b, t) : null;

  static GlassDecoration lerp(GlassDecoration a, GlassDecoration b, double t) {
    if (t <= 0) return a;
    if (t >= 1) return b;
    final stroke = a.stroke == null && b.stroke == null
        ? null
        : Color.lerp(
            a.stroke ?? b.stroke!.withValues(alpha: 0),
            b.stroke ?? a.stroke!.withValues(alpha: 0),
            t,
          );
    return GlassDecoration(
      fill: Color.lerp(a.fill, b.fill, t)!,
      borderRadius: BorderRadius.lerp(a.borderRadius, b.borderRadius, t)!,
      shape: t < 0.5 ? a.shape : b.shape,
      gradient: Gradient.lerp(a.gradient, b.gradient, t),
      rimTop: Color.lerp(a.rimTop, b.rimTop, t)!,
      rimBottom: Color.lerp(a.rimBottom, b.rimBottom, t)!,
      rimWidth: ui.lerpDouble(a.rimWidth, b.rimWidth, t)!,
      stroke: stroke,
      sheen: ui.lerpDouble(a.sheen, b.sheen, t)!,
      shadows: BoxShadow.lerpList(a.shadows, b.shadows, t) ?? const [],
      litTop: a.litTop == null && b.litTop == null
          ? null
          : Color.lerp(a.litTop ?? a.fill, b.litTop ?? b.fill, t),
      glow: ui.lerpDouble(a.glow, b.glow, t)!,
    );
  }

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) =>
      _GlassBoxPainter(this);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GlassDecoration &&
          other.fill == fill &&
          other.borderRadius == borderRadius &&
          other.shape == shape &&
          other.gradient == gradient &&
          other.rimTop == rimTop &&
          other.rimBottom == rimBottom &&
          other.rimWidth == rimWidth &&
          other.stroke == stroke &&
          other.sheen == sheen &&
          other.litTop == litTop &&
          other.glow == glow &&
          _sameShadows(other.shadows, shadows);

  static bool _sameShadows(List<BoxShadow> a, List<BoxShadow> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    fill,
    borderRadius,
    shape,
    gradient,
    rimTop,
    rimBottom,
    rimWidth,
    stroke,
    sheen,
    Object.hashAll(shadows),
    litTop,
    glow,
  );
}

class _GlassBoxPainter extends BoxPainter {
  _GlassBoxPainter(this.decoration);

  final GlassDecoration decoration;

  // Everything below depends only on the rect, so a panel that repaints
  // without resizing (a scroll, a press) rebuilds none of it.
  Rect? _rect;
  late _Outline _outline;
  late _Outline _rimOutline;
  ui.Shader? _sheen;
  ui.Shader? _rim;
  ui.Shader? _gradient;
  ui.Shader? _body;
  ui.Shader? _glow;

  /// Inset, width and strength of the inner light, brightest at the edge.
  static const List<(double, double, double)> _innerLight = [
    (1.2, 1.0, 0.60),
    (2.4, 1.6, 0.24),
  ];

  void _prepare(Rect rect, TextDirection? direction) {
    if (_rect == rect) return;
    _rect = rect;
    final d = decoration;
    _outline = _Outline(rect, d.borderRadius, d.shape);
    _rimOutline = _outline.deflate(d.rimWidth / 2);
    _gradient = d.gradient?.createShader(rect, textDirection: direction);
    _body = d.litTop == null || d.gradient != null
        ? null
        : ui.Gradient.linear(
            rect.topCenter,
            Offset(rect.center.dx, rect.top + math.min(rect.height, 220) * 0.6),
            <Color>[d.litTop!, d.fill],
          );
    _glow = d.glow <= 0
        ? null
        : ui.Gradient.linear(
            rect.topCenter,
            Offset(rect.center.dx, rect.top + math.min(rect.height * 0.5, 64)),
            <Color>[
              Colors.white.withValues(alpha: d.glow),
              Colors.white.withValues(alpha: 0),
            ],
          );
    _sheen = d.sheen <= 0
        ? null
        : ui.Gradient.linear(
            rect.topCenter,
            Offset(rect.center.dx, rect.top + rect.height * 0.58),
            <Color>[
              Colors.white.withValues(alpha: d.sheen),
              Colors.white.withValues(alpha: 0),
            ],
          );
    // The rim is lit from the top-left, the way iOS glass catches light:
    // brightest where the edge faces the light, a soft return at the
    // bottom-right, dimmest along the shaded sides. A sweep around the centre
    // follows the light's angle along every edge of any aspect ratio.
    // Angles run clockwise from 3 o'clock: 0.625 is top-left, 0.125 is
    // bottom-right.
    final ret = Color.lerp(d.rimBottom, d.rimTop, 0.42)!;
    final side = Color.lerp(d.rimBottom, d.rimTop, 0.18)!;
    _rim = d.stroke != null
        ? null
        : ui.Gradient.sweep(
            rect.center,
            <Color>[
              side, // 3 o'clock
              ret, // bottom-right return
              d.rimBottom, // 6 o'clock
              d.rimBottom,
              Color.lerp(d.rimBottom, d.rimTop, 0.55)!, // 9 o'clock
              d.rimTop, // top-left
              Color.lerp(d.rimTop, side, 0.25)!, // 12 o'clock
              Color.lerp(d.rimTop, side, 0.7)!,
              side, // back to 3 o'clock
            ],
            const <double>[0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1],
          );
  }

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final size = configuration.size;
    if (size == null || size.isEmpty) return;
    _prepare(offset & size, configuration.textDirection);
    final d = decoration;

    // A nearly opaque fill hides whatever is under it, so the clip that keeps
    // shadows outside the shape is only worth paying for on translucent glass.
    if (d.shadows.isNotEmpty) {
      if (d.gradient == null && d.fill.a < 0.9) {
        _paintOuterShadows(canvas, _outline, d.shadows);
      } else {
        for (final shadow in d.shadows) {
          final bounds = _outline.rect
              .shift(shadow.offset)
              .inflate(shadow.spreadRadius);
          final paint = Paint()
            ..color = shadow.color
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, shadow.blurSigma);
          if (d.shape == BoxShape.circle) {
            canvas.drawCircle(bounds.center, bounds.shortestSide / 2, paint);
          } else {
            canvas.drawRRect(d.borderRadius.toRRect(bounds), paint);
          }
        }
      }
    }

    final fill = Paint();
    if (_gradient != null) {
      fill.shader = _gradient;
    } else if (_body != null) {
      fill.shader = _body;
    } else {
      fill.color = d.fill;
    }
    _outline.draw(canvas, fill);

    if (_sheen != null) {
      _outline.draw(canvas, Paint()..shader = _sheen);
    }

    // Light caught inside the pane's thickness: two soft inner strokes. A
    // blurred stroke would look the same and cost an offscreen pass per card.
    if (_glow != null) {
      for (final (inset, width, alpha) in _innerLight) {
        _rimOutline
            .deflate(inset)
            .draw(
              canvas,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = width
                // With a shader set, only the alpha of the colour counts.
                ..color = Colors.white.withValues(alpha: alpha)
                ..shader = _glow,
            );
      }
    }

    if (d.rimWidth > 0) {
      final rim = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = d.rimWidth;
      if (d.stroke != null) {
        rim.color = d.stroke!;
      } else {
        rim.shader = _rim;
      }
      _rimOutline.draw(canvas, rim);
    }
  }
}

// ── Panel (no blur) ──────────────────────────────────────────────────────────

/// A frosted glass panel for content. No backdrop blur.
///
/// The default surface for anything that sits *on* the page: cards, list
/// groups, stat tiles, form sections. Use [GlassSurface] instead only for
/// chrome that floats over scrolling content or a scrim.
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.material = GlassMaterial.regular,
    this.elevation = GlassElevation.resting,
    this.padding,
    this.margin,
    this.borderRadius,
    this.shape = BoxShape.rectangle,
    this.tint,
    this.borderColor,
    this.onTap,
    this.onLongPress,
    this.clipBehavior = Clip.none,
  });

  final Widget child;
  final GlassMaterial material;
  final GlassElevation elevation;

  /// Defaults to the card inset. Pass `EdgeInsets.zero` for a list group.
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;

  /// Defaults to the card radius.
  final BorderRadius? borderRadius;
  final BoxShape shape;

  /// A colour wash. A phase `surface`, an accent at low alpha, a status hue.
  final Color? tint;

  /// A uniform hairline instead of the specular rim.
  final Color? borderColor;

  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// Set to clip a child that paints to the panel's edge (an image, a
  /// full-bleed leading bar).
  final Clip clipBehavior;

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    final radius = borderRadius ?? BorderRadius.circular(AppRadii.card);

    Widget content = Padding(padding: padding ?? AppInsets.card, child: child);
    if (clipBehavior != Clip.none) {
      content = shape == BoxShape.circle
          ? ClipOval(clipBehavior: clipBehavior, child: content)
          : ClipRRect(
              borderRadius: radius,
              clipBehavior: clipBehavior,
              child: content,
            );
    }

    final decoration = GlassDecoration.of(
      context,
      material: material,
      elevation: elevation,
      borderRadius: radius,
      shape: shape,
      tint: tint,
      borderColor: borderColor,
    );
    final interactive = onTap != null || onLongPress != null;

    Widget surface = AnimatedContainer(
      duration: motion(AppDurations.fast),
      curve: AppCurves.out,
      decoration: decoration,
      child: content,
    );

    if (interactive) {
      surface = SpringPressable(
        onTap: onTap,
        onLongPress: onLongPress,
        growth: -4,
        borderRadius: shape == BoxShape.circle
            ? BorderRadius.circular(AppRadii.pill)
            : radius,
        child: surface,
      );
    }

    return margin == null ? surface : Padding(padding: margin!, child: surface);
  }
}

// ── Surface (reads the backdrop) ─────────────────────────────────────────────

/// A floating Liquid Glass surface.
///
/// For chrome, sheets and other things that float over the page. See the file
/// header for how each [GlassTier] draws it.
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.tone = GlassTone.onColor,
    this.material,
    this.elevation,
    this.padding,
    this.margin,
    this.borderRadius,
    this.shape = BoxShape.rectangle,
    this.onTap,
    this.blur,
    this.tint,
    this.borderColor,
    this.refracts = true,
  });

  final Widget child;
  final GlassTone tone;

  /// Overrides the material [tone] implies.
  final GlassMaterial? material;

  /// Overrides the shadow [tone] implies.
  final GlassElevation? elevation;

  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final BorderRadius? borderRadius;
  final BoxShape shape;
  final VoidCallback? onTap;

  /// Blur sigma of the frosted tier. Defaults to the material's own.
  final double? blur;

  /// Optional colour wash, usually an accent or a phase hue.
  final Color? tint;

  /// A uniform hairline instead of the specular rim.
  final Color? borderColor;

  /// False keeps a short-lived or fading surface at frosted on every phone: a
  /// toast is not worth a second read of the backdrop.
  final bool refracts;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final dark = brightness == Brightness.dark;
    final radius = borderRadius ?? BorderRadius.circular(AppRadii.card);
    final onColor = tone == GlassTone.onColor;
    var tier = GlassPreferences.tierOf(context);
    if (onColor && tier != GlassTier.solid) {
      tier = GlassTier.painted;
    } else if (tier == GlassTier.refractive && !refracts) {
      tier = GlassTier.frosted;
    }
    final plain = tier == GlassTier.solid;

    final resolved =
        material ??
        switch (tone) {
          GlassTone.onColor => GlassMaterial.ultraThin,
          GlassTone.chrome => GlassMaterial.chrome,
          GlassTone.sheet => GlassMaterial.thick,
        };
    final spec = GlassTokens.spec(resolved, brightness);

    Color fill;
    if (tint != null) {
      fill = plain
          ? GlassTokens.tintedOpaque(tint!, brightness)
          : GlassTokens.tintedFill(tint!, brightness, material: resolved);
    } else if (onColor && material == null) {
      // Over a saturated surface the pane is always a white veil, in both
      // appearances: it carries white ink, and dark smoke would mud the hue.
      fill = Colors.white.withValues(
        alpha: plain ? 0.30 : (dark ? 0.16 : 0.22),
      );
    } else {
      fill = plain ? spec.opaqueFill : spec.fill;
    }
    if (tier == GlassTier.painted && !onColor) {
      fill = GlassTokens.paintedFill(fill);
    }

    final shadows = GlassTokens.shadow(
      elevation ??
          switch (tone) {
            GlassTone.onColor => GlassElevation.none,
            GlassTone.chrome => GlassElevation.raised,
            GlassTone.sheet => GlassElevation.floating,
          },
      brightness,
    );
    final content = Padding(padding: padding ?? AppInsets.card, child: child);

    Widget body;
    if (tier == GlassTier.refractive) {
      body = RefractivePane(
        borderRadius: radius,
        circle: shape == BoxShape.circle,
        platter: tone == GlassTone.sheet,
        tint: tint == null ? null : fill,
        child: content,
      );
    } else {
      body = DecoratedBox(
        decoration: GlassDecoration(
          fill: fill,
          borderRadius: radius,
          shape: shape,
          rimTop: onColor
              ? Colors.white.withValues(alpha: dark ? 0.36 : 0.66)
              : spec.rimTop,
          rimBottom: onColor
              ? Colors.white.withValues(alpha: dark ? 0.05 : 0.16)
              : spec.rimBottom,
          stroke: borderColor ?? (plain ? _solidEdge(brightness) : null),
          sheen: plain ? 0 : spec.sheen,
        ),
        child: content,
      );
      if (tier == GlassTier.frosted) {
        body = GlassBlur(material: resolved, sigma: blur, child: body);
      }
      // The clip is the same outline the fill and rim are drawn with, so no
      // sliver of unfilled blur shows at a corner.
      body = ClipPath(
        clipper: _OutlineClipper(radius: radius, shape: shape),
        child: body,
      );
    }

    if (shadows.isNotEmpty) {
      body = GlassShadow(
        shadows: shadows,
        borderRadius: radius,
        shape: shape,
        child: body,
      );
    }

    // Outermost, so the shadow moves with the pane under a press.
    if (onTap != null) {
      body = SpringPressable(
        onTap: onTap,
        growth: -4,
        borderRadius: shape == BoxShape.circle
            ? BorderRadius.circular(AppRadii.pill)
            : radius,
        child: body,
      );
    }

    return margin == null ? body : Padding(padding: margin!, child: body);
  }
}

/// The edge of an opaque surface on an opaque page, which has no highlight to
/// separate it.
Color _solidEdge(Brightness brightness) => brightness == Brightness.dark
    ? const Color(0xFF5A4D59)
    : const Color(0xFFD9CFCC);

/// Lets surfaces that sit side by side share one read of the backdrop.
///
/// For up to four things that appear and disappear together, such as two round
/// buttons over a photo. Where glass refracts, they also melt together as they
/// come close. Never around a surface that fades on its own, and never inside a
/// scroll view.
class GlassCluster extends StatefulWidget {
  const GlassCluster({super.key, required this.child});

  final Widget child;

  @override
  State<GlassCluster> createState() => _GlassClusterState();
}

class _GlassClusterState extends State<GlassCluster> {
  final BackdropKey _key = BackdropKey();

  @override
  Widget build(BuildContext context) =>
      GlassPreferences.tierOf(context) == GlassTier.refractive
      ? RefractiveCluster(child: widget.child)
      : BackdropGroup(backdropKey: _key, child: widget.child);
}

class _OutlineClipper extends CustomClipper<Path> {
  const _OutlineClipper({required this.radius, required this.shape});

  final BorderRadius radius;
  final BoxShape shape;

  @override
  Path getClip(Size size) {
    final path = Path();
    _Outline(Offset.zero & size, radius, shape).addTo(path);
    return path;
  }

  @override
  bool shouldReclip(_OutlineClipper oldClipper) =>
      oldClipper.radius != radius || oldClipper.shape != shape;
}

/// The saturating backdrop blur on its own, for chrome that paints its own
/// fill (a full-width bar, a custom overlay). Clip it to the shape it covers.
///
/// Shares a capture inside a [GlassCluster]. On the painted and solid tiers it
/// applies nothing and returns [child].
class GlassBlur extends StatelessWidget {
  const GlassBlur({
    super.key,
    required this.child,
    this.material = GlassMaterial.chrome,
    this.sigma,
  });

  final Widget child;
  final GlassMaterial material;

  /// Blur sigma. Defaults to the material's own.
  final double? sigma;

  @override
  Widget build(BuildContext context) {
    if (GlassPreferences.tierOf(context).index < GlassTier.frosted.index) {
      return child;
    }
    final spec = GlassTokens.spec(material, Theme.of(context).brightness);
    final blur = sigma ?? spec.blur;
    // Saturation first, then blur. System materials amplify the colour they
    // sample; a plain blur greys whatever is behind it, which is the single
    // biggest tell of fake glass.
    final filter = ui.ImageFilter.compose(
      outer: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
      inner: ui.ColorFilter.matrix(_saturate(spec.saturation)),
    );
    return BackdropGroup.of(context) != null
        ? BackdropFilter.grouped(filter: filter, child: child)
        : BackdropFilter(filter: filter, child: child);
  }

  /// Luminance-preserving saturation matrix. 1.0 is identity.
  static List<double> _saturate(double s) {
    const lr = 0.2126, lg = 0.7152, lb = 0.0722;
    return <double>[
      lr * (1 - s) + s, lg * (1 - s), lb * (1 - s), 0, 0, //
      lr * (1 - s), lg * (1 - s) + s, lb * (1 - s), 0, 0, //
      lr * (1 - s), lg * (1 - s), lb * (1 - s) + s, 0, 0, //
      0, 0, 0, 1, 0, //
    ];
  }
}

/// Paints [shadows] around [child]'s shape, outside it only. For a child that
/// is clipped to its own outline and so cannot cast a shadow itself.
class GlassShadow extends StatelessWidget {
  const GlassShadow({
    super.key,
    required this.shadows,
    required this.child,
    this.borderRadius = BorderRadius.zero,
    this.shape = BoxShape.rectangle,
  });

  final List<BoxShadow> shadows;
  final BorderRadius borderRadius;
  final BoxShape shape;
  final Widget child;

  @override
  Widget build(BuildContext context) => shadows.isEmpty
      ? child
      : CustomPaint(
          painter: _OuterShadowPainter(
            radius: borderRadius,
            shape: shape,
            shadows: shadows,
          ),
          child: child,
        );
}

class _OuterShadowPainter extends CustomPainter {
  const _OuterShadowPainter({
    required this.radius,
    required this.shape,
    required this.shadows,
  });

  final BorderRadius radius;
  final BoxShape shape;
  final List<BoxShadow> shadows;

  @override
  void paint(Canvas canvas, Size size) => _paintOuterShadows(
    canvas,
    _Outline(Offset.zero & size, radius, shape),
    shadows,
  );

  @override
  bool shouldRepaint(_OuterShadowPainter oldDelegate) =>
      oldDelegate.radius != radius ||
      oldDelegate.shape != shape ||
      !GlassDecoration._sameShadows(oldDelegate.shadows, shadows);
}

// ── Small glass controls ─────────────────────────────────────────────────────

/// A circular glass icon button: back, close, a header action.
///
/// 44 points visible, 48 to touch. Set [blur] where the button floats over content
/// that scrolls beneath it; on the page itself the default panel glass is the
/// right (and cheaper) choice.
class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    required this.semanticLabel,
    this.size = 44,
    this.iconSize = 20,
    this.color,
    this.tint,
    this.blur = false,
    this.material = GlassMaterial.regular,
  });

  final IconData icon;

  /// Null renders the button disabled.
  final VoidCallback? onTap;
  final String semanticLabel;
  final double size;
  final double iconSize;

  /// Glyph colour. Defaults to primary ink.
  final Color? color;
  final Color? tint;
  final bool blur;
  final GlassMaterial material;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = dark ? AppColors.darkText : AppColors.ink;
    final glyph = Icon(
      icon,
      size: iconSize,
      color: onTap == null ? ink.withValues(alpha: 0.38) : (color ?? ink),
    );

    final Widget disc = blur
        ? GlassSurface(
            tone: GlassTone.chrome,
            elevation: GlassElevation.resting,
            shape: BoxShape.circle,
            padding: EdgeInsets.zero,
            tint: tint,
            child: SizedBox.square(
              dimension: size,
              child: Center(child: glyph),
            ),
          )
        : DecoratedBox(
            decoration: GlassDecoration.of(
              context,
              material: material,
              elevation: GlassElevation.resting,
              shape: BoxShape.circle,
              tint: tint,
            ),
            child: SizedBox.square(
              dimension: size,
              child: Center(child: glyph),
            ),
          );

    return SpringPressable(
      onTap: onTap,
      enabled: onTap != null,
      semanticLabel: semanticLabel,
      excludeChildSemantics: true,
      growth: 6,
      stretch: 0.2,
      glowInset: math.max(0, (AppLayout.minTouchTarget - size) / 2),
      borderRadius: BorderRadius.circular(AppRadii.pill),
      child: Center(widthFactor: 1, heightFactor: 1, child: disc),
    );
  }
}

/// The raised glass thumb that slides in a recessed well: segmented controls,
/// the tab bar's rows, the switch knob's family.
GlassDecoration glassThumbDecoration(
  BuildContext context, {
  BorderRadius borderRadius = const BorderRadius.all(Radius.circular(999)),
}) {
  final brightness = Theme.of(context).brightness;
  final dark = brightness == Brightness.dark;
  final plain = GlassPreferences.reduceTransparencyOf(context);
  return GlassDecoration(
    fill: plain
        ? (dark ? const Color(0xFF4A4250) : Colors.white)
        : GlassTokens.thumb(brightness),
    borderRadius: borderRadius,
    rimTop: Colors.white.withValues(alpha: dark ? 0.36 : 1),
    rimBottom: Colors.white.withValues(alpha: dark ? 0.08 : 0.5),
    rimWidth: 0.8,
    glow: plain ? 0 : (dark ? 0.14 : 0.9),
    shadows: <BoxShadow>[
      BoxShadow(
        color: Colors.black.withValues(alpha: dark ? 0.30 : 0.08),
        blurRadius: 8,
        offset: const Offset(0, 2),
      ),
    ],
  );
}

/// A [Border] whose colour is a gradient, so an edge can be lit at the top and
/// dark at the bottom.
///
/// Kept for surfaces that build their own `BoxDecoration`. New glass should use
/// [GlassDecoration], whose rim follows the squircle outline.
@immutable
class GradientBoxBorder extends BoxBorder {
  const GradientBoxBorder({required this.gradient, this.width = 1});

  final Gradient gradient;
  final double width;

  @override
  BorderSide get bottom => BorderSide(width: width);

  @override
  BorderSide get top => BorderSide(width: width);

  @override
  bool get isUniform => true;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(width);

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    TextDirection? textDirection,
    BoxShape shape = BoxShape.rectangle,
    BorderRadius? borderRadius,
  }) {
    final paint = Paint()
      ..strokeWidth = width
      ..shader = gradient.createShader(rect)
      ..style = PaintingStyle.stroke;

    // Inset by half the stroke so the line sits inside the clip rather than
    // being shaved in half by it.
    final inner = rect.deflate(width / 2);

    if (borderRadius != null) {
      canvas.drawRRect(borderRadius.toRRect(inner), paint);
    } else if (shape == BoxShape.circle) {
      canvas.drawCircle(inner.center, inner.shortestSide / 2, paint);
    } else {
      canvas.drawRect(inner, paint);
    }
  }

  @override
  ShapeBorder scale(double t) =>
      GradientBoxBorder(gradient: gradient, width: width * t);
}
