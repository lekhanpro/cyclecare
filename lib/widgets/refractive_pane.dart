import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'glass_outline.dart';

// ─────────────────────────────────────────────────────────────────────────────
// The lens
//
// Clear glass is one fragment shader (shaders/glass_lens.frag) that frosts,
// bends, tints and lights the page behind a pane in a single pass. It costs
// less than a plain blur, which needs three passes of its own.
//
// The frosted tier uses the same shader without the bend. It runs only where
// shader image filters do (Impeller); elsewhere, and until it has loaded, glass
// is an ordinary blur.
// ─────────────────────────────────────────────────────────────────────────────

/// The compiled lens, loaded once at start-up.
abstract final class LensProgram {
  static const String asset = 'shaders/glass_lens.frag';
  static const String dropAsset = 'shaders/liquid_lens.frag';
  static const String paneAsset = 'shaders/liquid_pane.frag';

  static final ValueNotifier<ui.FragmentProgram?> _program = ValueNotifier(
    null,
  );
  static final ValueNotifier<ui.FragmentProgram?> _drop = ValueNotifier(null);
  static final ValueNotifier<ui.FragmentProgram?> _pane = ValueNotifier(null);
  static bool _asked = false;

  /// Null until the shader is ready, and for good if it cannot be.
  static ValueListenable<ui.FragmentProgram?> get program => _program;

  /// The moving lens of `LiquidTrack`. Null on the same terms.
  static ValueListenable<ui.FragmentProgram?> get drop => _drop;

  /// Glass on the page, for `LiquidPane`. An ordinary shader, so it runs on
  /// every renderer.
  static ValueListenable<ui.FragmentProgram?> get pane => _pane;

  /// Starts loading. Never throws: without the lens, glass is frosted.
  static void ensureLoaded() {
    if (_asked) return;
    _asked = true;
    for (final (asset, slot, needsFilter) in [
      (paneAsset, _pane, false),
      (asset, _program, true),
      (dropAsset, _drop, true),
    ]) {
      if (needsFilter && !ui.ImageFilter.isShaderFilterSupported) continue;
      unawaited(
        ui.FragmentProgram.fromAsset(asset).then<void>(
          (program) => slot.value = program,
          onError: (Object _) {},
        ),
      );
    }
  }
}

/// Marks everything drawn inside a pane that reads the page. A second reader in
/// there would see the pane's own layer and not the screen, so a moving lens
/// paints itself instead.
class InsideGlass extends InheritedWidget {
  const InsideGlass({super.key, required this.reads, required super.child});

  /// Whether the pane is reading the page now.
  final bool reads;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<InsideGlass>()?.reads ?? false;

  @override
  bool updateShouldNotify(InsideGlass oldWidget) => reads != oldWidget.reads;
}

/// The clear pane a lens draws: its outline, and the glass colour it lays over
/// the page, thinner toward the rim.
@immutable
class LensShape {
  const LensShape({
    required this.radius,
    required this.fill,
    this.circle = false,
    this.frost = 20,
  });

  final BorderRadius radius;
  final Color fill;
  final bool circle;

  /// How far the frost reaches, in logical pixels. Less for a small bar, which
  /// should show the page passing under it, than for a sheet full of text.
  final double frost;
}

/// Frosts the page behind its child, and with a [lens] bends it at the edge.
/// Clip it to the pane's shape.
///
/// [builder] is told whether the lens is drawing the pane's face. If not (no
/// lens was asked for, or it cannot run here) the child has to paint its own.
class GlassBackdrop extends StatelessWidget {
  const GlassBackdrop({
    super.key,
    required this.enabled,
    required this.sigma,
    required this.builder,
    this.lens,
  });

  /// False reads nothing and draws only the child.
  final bool enabled;

  /// Strength of the ordinary blur, where the shader cannot run.
  final double sigma;
  final LensShape? lens;
  final Widget Function(BuildContext context, bool lensed) builder;

  Widget _inside(Widget child) => InsideGlass(reads: enabled, child: child);

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<ui.FragmentProgram?>(
        valueListenable: LensProgram.program,
        builder: (context, program, _) {
          if (program == null) {
            // The blur alone. Adding a colour filter to it costs another full
            // pass, and under this much fill it could not be seen.
            final filter = ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma);
            final child = _inside(builder(context, false));
            return BackdropGroup.of(context) != null
                ? BackdropFilter.grouped(
                    filter: filter,
                    enabled: enabled,
                    child: child,
                  )
                : BackdropFilter(
                    filter: filter,
                    enabled: enabled,
                    child: child,
                  );
          }
          return _Lens(
            program: program,
            enabled: enabled,
            shape: lens,
            dark: Theme.of(context).brightness == Brightness.dark,
            ratio: MediaQuery.devicePixelRatioOf(context),
            screen: View.of(context).physicalSize,
            child: _inside(builder(context, enabled && lens != null)),
          );
        },
      );
}

class _Lens extends SingleChildRenderObjectWidget {
  const _Lens({
    required this.program,
    required this.enabled,
    required this.shape,
    required this.dark,
    required this.ratio,
    required this.screen,
    required super.child,
  });

  final ui.FragmentProgram program;
  final bool enabled;
  final LensShape? shape;
  final bool dark;
  final double ratio;
  final Size screen;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderLens(this);

  @override
  void updateRenderObject(BuildContext context, _RenderLens render) =>
      render.config = this;
}

class _RenderLens extends RenderProxyBox {
  _RenderLens(this._config) : _shader = _config.program.fragmentShader();

  final ui.FragmentShader _shader;
  final LayerHandle<_LensLayer> _lens = LayerHandle<_LensLayer>();
  _Lens _config;

  set config(_Lens value) {
    if (value.enabled != _config.enabled) markNeedsCompositingBitsUpdate();
    _config = value;
    _lens.layer?.invalidate();
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => _config.enabled;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_config.enabled || size.isEmpty) {
      _lens.layer = null;
      super.paint(context, offset);
      return;
    }
    final layer = _lens.layer ??= _LensLayer(this);
    layer.invalidate();
    context.pushLayer(layer, super.paint, offset);
  }

  /// The filter for this pane at [rect], in physical pixels.
  ui.ImageFilter _filterAt(Rect rect) {
    final r = _config.ratio;
    final short = rect.shortestSide;
    final shape = _config.shape;
    final radius = shape?.radius ?? BorderRadius.zero;
    final corners = shape?.circle ?? false
        ? List<double>.filled(4, short / 2)
        : [
            radius.topLeft.x * r,
            radius.topRight.x * r,
            radius.bottomRight.x * r,
            radius.bottomLeft.x * r,
          ];
    final fill = shape?.fill ?? const Color(0x00000000);
    // A sheet's fill hides nearly all of the page, and there are many more of
    // its pixels to fill.
    final large =
        rect.width * rect.height >
        _config.screen.width * _config.screen.height / 5;
    final values = <double>[
      _config.screen.width,
      _config.screen.height,
      rect.left,
      rect.top,
      rect.width,
      rect.height,
      ...corners,
      (shape?.frost ?? 20) * r,
      shape == null ? 0 : math.min(short * 0.28, 18 * r), // bevel
      math.min(short * 0.40, 34 * r), // pull
      r,
      fill.r,
      fill.g,
      fill.b,
      fill.a,
      0.35, // fill left at the rim
      0.95, // light
      0.16, // shade
      large ? 5 : 16, // samples
      ..._config.dark ? const [0, 0.48] : const [0.56, 1],
    ];
    // The first two floats are the input size, set by the engine.
    for (var i = 0; i < values.length; i++) {
      _shader.setFloat(i + 2, values[i]);
    }
    return ui.ImageFilter.shader(_shader);
  }

  @override
  void dispose() {
    _lens.layer = null;
    _shader.dispose();
    super.dispose();
  }
}

/// A backdrop filter that finds its pane while the scene is put together, so
/// the lens stays with the pane when only a layer above it moves: a page push,
/// a sheet under a finger, a press.
///
/// Always re-adding the layer and reading the live transform follows
/// GeometryTransformTrackingLayer in liquid_glass_renderer (MIT, Tim Lehmann).
class _LensLayer extends ContainerLayer {
  _LensLayer(this._render);

  final _RenderLens _render;
  Rect? _last;
  ui.ImageFilter? _filter;

  /// Something other than the position changed.
  void invalidate() => _last = null;

  @override
  bool get alwaysNeedsAddToScene => true;

  @override
  void addToScene(ui.SceneBuilder builder) {
    if (_render.attached && _render.hasSize) {
      final rect = MatrixUtils.transformRect(
        _render.getTransformTo(null),
        Offset.zero & _render.size,
      );
      final r = _render._config.ratio;
      final physical = Rect.fromLTRB(
        rect.left * r,
        rect.top * r,
        rect.right * r,
        rect.bottom * r,
      );
      if (physical != _last) {
        _last = physical;
        _filter = _render._filterAt(physical);
      }
    }
    final filter = _filter;
    if (filter == null) {
      addChildrenToScene(builder);
      return;
    }
    engineLayer = builder.pushBackdropFilter(
      filter,
      oldLayer: engineLayer as ui.BackdropFilterEngineLayer?,
    );
    addChildrenToScene(builder);
    builder.pop();
  }
}

/// The outline a [GlassBackdrop] is clipped to.
class GlassClipper extends CustomClipper<Path> {
  const GlassClipper({required this.radius, required this.shape});

  final BorderRadius radius;
  final BoxShape shape;

  @override
  Path getClip(Size size) {
    final path = Path();
    GlassOutline(Offset.zero & size, radius, shape).addTo(path);
    return path;
  }

  @override
  bool shouldReclip(GlassClipper oldClipper) =>
      oldClipper.radius != radius || oldClipper.shape != shape;
}
