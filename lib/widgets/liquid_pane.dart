import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../core/platform/platform_parts.dart';
import '../core/theme/app_motion.dart';
import 'glass.dart';
import 'glass_outline.dart';
import 'liquid_backdrop.dart';
import 'refractive_pane.dart';
import 'soft_shadow.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Liquid pane
//
// A `GlassDecoration` that is really glass: it shows the page's wallpaper bent
// at its edge, under a light that stands still while the page scrolls. Every
// card, button and chip is one. See shaders/liquid_pane.frag.
//
// Its picture depends on where it lies on the page, which changes at every frame
// of a scroll. Repainting for that would mean repainting every card, so the pane
// is a layer that draws its one rectangle as the scene is put together. Nothing
// is rebuilt, laid out or repainted.
//
// Where there is no wallpaper to look at (inside a sheet), no shader yet, or the
// person asked for plain surfaces, it paints the same decoration as before.
// ─────────────────────────────────────────────────────────────────────────────

class LiquidPane extends ImplicitlyAnimatedWidget {
  LiquidPane({
    super.key,
    required this.decoration,
    this.child,
    Duration? duration,
  }) : super(duration: duration ?? AppDurations.fast, curve: AppCurves.out);

  final GlassDecoration decoration;
  final Widget? child;

  @override
  AnimatedWidgetBaseState<LiquidPane> createState() => _LiquidPaneState();
}

/// A [LiquidPane] with room inside it, in place of a decorated `Container`.
class LiquidBox extends StatelessWidget {
  const LiquidBox({
    super.key,
    required this.decoration,
    this.child,
    this.width,
    this.height,
    this.constraints,
    this.padding,
    this.margin,
    this.alignment,
    this.foregroundDecoration,
  });

  final GlassDecoration decoration;
  final Widget? child;
  final double? width;
  final double? height;
  final BoxConstraints? constraints;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final AlignmentGeometry? alignment;
  final Decoration? foregroundDecoration;

  @override
  Widget build(BuildContext context) {
    final pane = LiquidPane(
      decoration: decoration,
      child: Container(
        width: width,
        height: height,
        constraints: constraints,
        padding: padding,
        alignment: alignment,
        foregroundDecoration: foregroundDecoration,
        child: child,
      ),
    );
    return margin == null ? pane : Padding(padding: margin!, child: pane);
  }
}

class _LiquidPaneState extends AnimatedWidgetBaseState<LiquidPane> {
  _GlassTween? _decoration;

  @override
  void forEachTween(TweenVisitor<dynamic> visitor) {
    _decoration =
        visitor(
              _decoration,
              widget.decoration,
              (dynamic value) => _GlassTween(begin: value as GlassDecoration),
            )
            as _GlassTween?;
  }

  @override
  Widget build(BuildContext context) {
    final decoration = Motion.of(context).reduced
        ? widget.decoration
        : _decoration!.evaluate(animation);
    final wallpaper = LiquidBackdrop.wallpaperOf(context);
    final tier = GlassPreferences.tierOf(context);
    return ValueListenableBuilder<ui.FragmentProgram?>(
      valueListenable: LensProgram.pane,
      child: widget.child,
      builder: (context, program, child) {
        final clear =
            program != null &&
            wallpaper != null &&
            tier.index >= GlassTier.frosted.index &&
            !InsideGlass.of(context);
        return _Pane(
          program: clear ? program : null,
          wallpaper: clear ? wallpaper : null,
          decoration: decoration,
          dark: Theme.of(context).brightness == Brightness.dark,
          ratio: MediaQuery.devicePixelRatioOf(context),
          child: child,
        );
      },
    );
  }
}

class _GlassTween extends Tween<GlassDecoration> {
  _GlassTween({super.begin});

  @override
  GlassDecoration lerp(double t) => GlassDecoration.lerp(begin!, end!, t);
}

class _Pane extends SingleChildRenderObjectWidget {
  const _Pane({
    required this.program,
    required this.wallpaper,
    required this.decoration,
    required this.dark,
    required this.ratio,
    required super.child,
  });

  final ui.FragmentProgram? program;
  final PageWallpaper? wallpaper;
  final GlassDecoration decoration;
  final bool dark;
  final double ratio;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderPane(this);

  @override
  void updateRenderObject(BuildContext context, _RenderPane render) =>
      render.config = this;
}

class _RenderPane extends RenderProxyBox {
  _RenderPane(this._config) : _shader = _config.program?.fragmentShader();

  _Pane _config;
  ui.FragmentShader? _shader;
  BoxPainter? _painter;
  final LayerHandle<_PaneLayer> _layer = LayerHandle();

  set config(_Pane value) {
    if (value.program != _config.program) {
      _shader?.dispose();
      _shader = value.program?.fragmentShader();
      markNeedsCompositingBitsUpdate();
    }
    if (value.decoration != _config.decoration) {
      _painter?.dispose();
      _painter = null;
    }
    _config = value;
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => _shader != null;

  @override
  bool hitTestSelf(Offset position) =>
      _config.decoration.hitTest(size, position);

  @override
  void paint(PaintingContext context, Offset offset) {
    if (size.isEmpty) return;
    if (_shader == null) {
      _layer.layer = null;
      (_painter ??= _config.decoration.createBoxPainter(markNeedsPaint)).paint(
        context.canvas,
        offset,
        ImageConfiguration(size: size),
      );
    } else {
      final d = _config.decoration;
      paintSoftShadows(
        context.canvas,
        GlassOutline(offset & size, d.borderRadius, d.shape),
        d.shadows,
      );
      final layer = _layer.layer ??= _PaneLayer(this);
      layer.at = offset;
      context.addLayer(layer);
      final stroke = d.stroke;
      if (stroke != null && d.rimWidth > 0) {
        GlassOutline(offset & size, d.borderRadius, d.shape)
            .deflate(d.rimWidth / 2)
            .draw(
              context.canvas,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = d.rimWidth
                ..color = stroke,
            );
      }
    }
    super.paint(context, offset);
  }

  /// The pane as it lies on the page now, or null if the page is gone.
  ui.Picture? _draw(Offset at) {
    final shader = _shader;
    final wallpaper = _config.wallpaper;
    final page = wallpaper?.box;
    if (shader == null || page == null || !page.attached || !page.hasSize) {
      return null;
    }
    final d = _config.decoration;
    final onPage = MatrixUtils.transformRect(
      getTransformTo(page),
      Offset.zero & size,
    );
    final short = size.shortestSide;
    final r = d.borderRadius;
    final corners = d.shape == BoxShape.circle
        ? List<double>.filled(4, short / 2)
        : [r.topLeft.x, r.topRight.x, r.bottomRight.x, r.bottomLeft.x];
    // A small button is nearly all edge; a card only has one.
    final bevel = math.min(short * 0.34, 20.0);
    final fill = d.gradient == null ? d.fill : (d.litTop ?? d.fill);
    final top = Color.alphaBlend(
      Colors.white.withValues(alpha: d.sheen),
      (d.litTop ?? fill).withValues(alpha: 1),
    ).withValues(alpha: (d.litTop ?? fill).a);
    final values = <double>[
      at.dx,
      at.dy,
      size.width,
      size.height,
      ...corners,
      onPage.left,
      onPage.top,
      onPage.width / size.width,
      onPage.height / size.height,
      page.size.width,
      page.size.height,
      _config.ratio,
      bevel,
      math.min(short * 0.5, 46.0),
      top.r,
      top.g,
      top.b,
      top.a,
      fill.r,
      fill.g,
      fill.b,
      fill.a,
      math.max(d.rimTop.a, d.glow).clamp(0.0, 1.0),
      _config.dark ? 1 : 0,
    ];
    for (var i = 0; i < values.length; i++) {
      shader.setFloat(i, values[i]);
    }
    // The frosted wallpaper is tiny. Read without smoothing, each of its dots is
    // a faint square on the card, which an iPhone's screen shows.
    final quality = isIphone ? ui.FilterQuality.low : ui.FilterQuality.none;
    shader
      ..setImageSampler(0, wallpaper!.sharp, filterQuality: quality)
      ..setImageSampler(1, wallpaper.soft, filterQuality: quality);
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawRect(
      (at & size).inflate(0.5),
      Paint()..shader = shader,
    );
    return recorder.endRecording();
  }

  @override
  void dispose() {
    _layer.layer = null;
    _painter?.dispose();
    _shader?.dispose();
    super.dispose();
  }
}

/// Draws the pane when the scene is put together, where it is at that moment.
class _PaneLayer extends Layer {
  _PaneLayer(this._render);

  final _RenderPane _render;
  Offset at = Offset.zero;
  ui.Picture? _picture;

  @override
  bool get alwaysNeedsAddToScene => true;

  @override
  void addToScene(ui.SceneBuilder builder) {
    if (_render.attached && _render.hasSize) {
      final next = _render._draw(at);
      if (next != null) {
        _picture?.dispose();
        _picture = next;
      }
    }
    final picture = _picture;
    if (picture != null) builder.addPicture(Offset.zero, picture);
  }

  @override
  bool findAnnotations<S extends Object>(
    AnnotationResult<S> result,
    Offset localPosition, {
    required bool onlyFirst,
  }) => false;

  @override
  void dispose() {
    _picture?.dispose();
    _picture = null;
    super.dispose();
  }
}
