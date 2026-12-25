import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as lg;

import '../core/theme/glass_tokens.dart';

/// The refractive body of a floating surface.
///
/// `GlassSurface` uses this on the refractive tier; nothing else should. It is
/// the only file that imports the lens package, so replacing the package means
/// changing this file.
class RefractivePane extends StatelessWidget {
  const RefractivePane({
    super.key,
    required this.child,
    required this.borderRadius,
    this.circle = false,
    this.platter = false,
    this.tint,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final bool circle;

  /// Sheets and menus: full frost and a denser veil under the text.
  final bool platter;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final top = borderRadius.topLeft.x;
    final bottom = borderRadius.bottomLeft.x;
    final lg.LiquidShape shape = circle
        ? const lg.LiquidOval()
        : top == bottom
        ? lg.LiquidRoundedSuperellipse(borderRadius: top)
        : lg.LiquidVerticalRoundedSuperellipse(
            topRadius: top,
            bottomRadius: bottom,
          );
    return lg.AdaptiveGlass(
      shape: shape,
      settings: _settings(brightness, platter: platter, tint: tint),
      quality: lg.GlassQuality.premium,
      // Beside others in a cluster it joins their layer and melts into them. A
      // tint is its own colour, so it keeps its own.
      useOwnLayer: tint != null || !_ClusterScope.covers(context),
      child: CustomPaint(
        painter: VeilPainter(
          borderRadius: borderRadius,
          circle: circle,
          color: GlassTokens.veil(brightness, platter: platter),
        ),
        child: child,
      ),
    );
  }
}

/// The package's calibrated glass for this appearance.
///
/// Its own glass colour stays unless a caller tints it: a different neutral
/// switches off the calibrated face. The shadow is ours, painted by
/// `GlassShadow`, so it matches the other tiers.
lg.LiquidGlassSettings _settings(
  Brightness brightness, {
  bool platter = false,
  Color? tint,
}) =>
    (brightness == Brightness.dark
            ? lg.LiquidGlassSettings.ios27Dark
            : lg.LiquidGlassSettings.ios27Light)
        .copyWith(
          frostOpacity: platter ? 1 : null,
          glassColor: tint,
          shadow: const <BoxShadow>[],
        );

/// One lens layer for up to four panes that sit within a few points of each
/// other. They share its reads of the backdrop and blend where they nearly
/// touch. `GlassCluster` uses it on the refractive tier.
class RefractiveCluster extends StatelessWidget {
  const RefractiveCluster({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => lg.AdaptiveLiquidGlassLayer(
    settings: _settings(Theme.of(context).brightness),
    quality: lg.GlassQuality.premium,
    child: _ClusterScope(child: child),
  );
}

class _ClusterScope extends InheritedWidget {
  const _ClusterScope({required super.child});

  static bool covers(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ClusterScope>() != null;

  @override
  bool updateShouldNotify(_ClusterScope old) => false;
}

/// The soft veil under the ink of a refractive pane. It stops short of the
/// edge, so the rim keeps bending light while text gets a calm ground.
class VeilPainter extends CustomPainter {
  const VeilPainter({
    required this.borderRadius,
    required this.color,
    this.circle = false,
  });

  final BorderRadius borderRadius;
  final Color color;
  final bool circle;

  @override
  void paint(Canvas canvas, Size size) {
    final short = size.shortestSide;
    final inset = math.min(short * 0.10, 6.0);
    final rect = (Offset.zero & size).deflate(inset);
    if (rect.isEmpty) return;
    final radius = circle
        ? rect.shortestSide / 2
        : math.min(
            math.max(0.0, borderRadius.topLeft.x - inset),
            rect.shortestSide / 2,
          );
    // One radius on all corners keeps this on the renderer's analytic blur,
    // which needs no offscreen pass.
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(radius)),
      Paint()
        ..color = color
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, inset * 0.5),
    );
  }

  @override
  bool shouldRepaint(VeilPainter old) =>
      old.color != color ||
      old.borderRadius != borderRadius ||
      old.circle != circle;
}
