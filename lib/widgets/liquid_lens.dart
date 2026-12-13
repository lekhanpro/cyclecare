import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'glass.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Liquid lens
//
// The refractive half of Liquid Glass. A blurred glass surface (GlassSurface,
// GlassBar) frosts what is behind it; a lens on top of that frost bends it at
// the rim, splits it faintly into colour and catches the light along the edge
// facing the top-left — what makes a floating control read as a thick pane of
// glass rather than a translucent sticker.
//
// It is a BackdropFilter running `shaders/liquid_glass.frag` through
// `ImageFilter.shader`, which only exists on Impeller. Everywhere else — Skia,
// the web, the flutter_tester renderer used by widget and screenshot tests —
// and whenever Reduce Transparency or high contrast is on, the lens is not
// built at all and the frosted glass beneath it is the whole surface. The
// shader is written so that a coordinate mismatch passes the frost through
// unchanged; it can only add to the glass, never break it.
//
// Lenses are for floating chrome only (tab bar, top bar, sheets, dialogs,
// floating buttons). Each one is an extra backdrop read, so content cards —
// of which a screen can show twenty — never carry one.
// ─────────────────────────────────────────────────────────────────────────────

/// Loads the lens program once and says whether lenses can run here.
class LiquidGlassProgram {
  LiquidGlassProgram._();

  static const String asset = 'shaders/liquid_glass.frag';

  /// Flips to true once the program has loaded on a backend that supports
  /// shader image filters. Lenses rebuild when it changes.
  static final ValueNotifier<bool> ready = ValueNotifier<bool>(false);

  static ui.FragmentProgram? _program;
  static Future<void>? _loading;

  /// Whether a lens can be drawn right now.
  static bool get available => ready.value && _program != null;

  /// Starts loading the program. Safe to call repeatedly; never throws.
  static Future<void> ensureLoaded() => _loading ??= _load();

  static Future<void> _load() async {
    if (kIsWeb || !ui.ImageFilter.isShaderFilterSupported) return;
    try {
      _program = await ui.FragmentProgram.fromAsset(asset);
      ready.value = true;
    } catch (error) {
      // A device that cannot compile the program keeps the frosted glass.
      debugPrint('Liquid lens unavailable: $error');
    }
  }

  static ui.FragmentShader? _shader() => _program?.fragmentShader();
}

/// How strongly a lens bends and lights the glass, in logical pixels.
@immutable
class LensSpec {
  const LensSpec({
    this.bevel = 14,
    this.strength = 5,
    this.dispersion = 0.2,
    this.specular = 0.3,
  });

  /// Width of the refracting band along the inside of the rim.
  final double bevel;

  /// How far the backdrop is displaced at the very rim.
  final double strength;

  /// Prismatic spread inside the band, 0..1.
  final double dispersion;

  /// Rim highlight strength, 0..1.
  final double specular;

  /// The floating tab bar: a pronounced rim, visible bending.
  static const LensSpec chrome = LensSpec(
    bevel: 16,
    strength: 7,
    dispersion: 0.28,
    specular: 0.34,
  );

  /// Sheets and dialogs: large panes, gentler edge.
  static const LensSpec sheet = LensSpec(
    bevel: 20,
    strength: 5,
    dispersion: 0.16,
    specular: 0.24,
  );

  /// Small round controls.
  static const LensSpec button = LensSpec(
    bevel: 10,
    strength: 4,
    dispersion: 0.22,
    specular: 0.4,
  );

  /// Full-width top bar: only the lower edge shows, so a soft band.
  static const LensSpec bar = LensSpec(
    bevel: 10,
    strength: 3,
    dispersion: 0.12,
    specular: 0.16,
  );
}

/// Bends and lights the backdrop at the rim of [child]'s rounded shape.
///
/// Place it inside the same clip as the surface's blur, above the blur and
/// below the surface's fill, so it refracts the frost. Returns [child]
/// unchanged where lenses cannot run (see the file header) or when
/// [enabled] is false.
class LiquidLens extends StatelessWidget {
  const LiquidLens({
    super.key,
    required this.child,
    this.radius = 0,
    this.circle = false,
    this.spec = LensSpec.chrome,
    this.enabled = true,
  });

  final Widget child;

  /// Corner radius in logical pixels. Ignored when [circle] is true.
  final double radius;
  final bool circle;
  final LensSpec spec;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    if (GlassPreferences.reduceTransparencyOf(context)) return child;
    return ValueListenableBuilder<bool>(
      valueListenable: LiquidGlassProgram.ready,
      child: child,
      builder: (context, ready, child) {
        if (!ready) return child!;
        final view = View.of(context);
        return _LensObject(
          devicePixelRatio: view.devicePixelRatio,
          screen: view.physicalSize,
          radius: radius,
          circle: circle,
          spec: spec,
          child: child,
        );
      },
    );
  }
}

class _LensObject extends SingleChildRenderObjectWidget {
  const _LensObject({
    required this.devicePixelRatio,
    required this.screen,
    required this.radius,
    required this.circle,
    required this.spec,
    required super.child,
  });

  final double devicePixelRatio;
  final Size screen;
  final double radius;
  final bool circle;
  final LensSpec spec;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderLens(
    devicePixelRatio: devicePixelRatio,
    screen: screen,
    radius: radius,
    circle: circle,
    spec: spec,
  );

  @override
  void updateRenderObject(BuildContext context, _RenderLens renderObject) {
    renderObject
      ..devicePixelRatio = devicePixelRatio
      ..screen = screen
      ..radius = radius
      ..circle = circle
      ..spec = spec;
  }
}

class _RenderLens extends RenderProxyBox {
  _RenderLens({
    required double devicePixelRatio,
    required Size screen,
    required double radius,
    required bool circle,
    required LensSpec spec,
  }) : _dpr = devicePixelRatio,
       _screen = screen,
       _radius = radius,
       _circle = circle,
       _spec = spec;

  double _dpr;
  set devicePixelRatio(double value) {
    if (value == _dpr) return;
    _dpr = value;
    markNeedsPaint();
  }

  Size _screen;
  set screen(Size value) {
    if (value == _screen) return;
    _screen = value;
    markNeedsPaint();
  }

  double _radius;
  set radius(double value) {
    if (value == _radius) return;
    _radius = value;
    markNeedsPaint();
  }

  bool _circle;
  set circle(bool value) {
    if (value == _circle) return;
    _circle = value;
    markNeedsPaint();
  }

  LensSpec _spec;
  set spec(LensSpec value) {
    if (value == _spec) return;
    _spec = value;
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => child != null;

  @override
  BackdropFilterLayer? get layer => super.layer as BackdropFilterLayer?;

  @override
  void paint(PaintingContext context, Offset offset) {
    final shader = LiquidGlassProgram.available
        ? LiquidGlassProgram._shader()
        : null;
    if (child == null || shader == null || size.isEmpty) {
      layer = null;
      super.paint(context, offset);
      return;
    }
    final origin = localToGlobal(Offset.zero) * _dpr;
    final radius = _circle ? size.shortestSide / 2 : _radius;
    var i = 0;
    void set(double v) => shader.setFloat(i++, v);
    set(_screen.width); // u_size: replaced by the engine with the input size
    set(_screen.height);
    set(_screen.width); // u_screen
    set(_screen.height);
    set(origin.dx); // u_rect
    set(origin.dy);
    set(size.width * _dpr);
    set(size.height * _dpr);
    set(radius * _dpr); // u_radius
    set(_spec.bevel * _dpr); // u_bevel
    set(_spec.strength * _dpr); // u_strength
    set(_spec.dispersion); // u_dispersion
    set(_spec.specular); // u_specular

    final filter = ui.ImageFilter.shader(shader);
    if (layer == null) {
      layer = BackdropFilterLayer(filter: filter);
    } else {
      layer!.filter = filter;
    }
    context.pushLayer(layer!, super.paint, offset);
  }
}
