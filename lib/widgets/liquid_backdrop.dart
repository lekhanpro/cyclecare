import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../core/theme/app_motion.dart';
import '../core/theme/glass_tokens.dart';
import 'glass.dart';
import 'page_header.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Liquid backdrop
//
// The wallpaper every route paints: a near neutral page with the accent's own
// light falling from the top. Glass needs a little light and shade beneath it
// or it reads as a grey box, but the page has to stay quiet enough for a small
// phase colour to be noticed.
//
//   * Opaque, so a transition never shows two pages through each other.
//   * Still. A moving wallpaper makes every blur above it run again for a
//     change nobody can see.
//   * Three radial gradients, painted once into a small image.
//
// Coverage is structural rather than per screen:
//   * `LiquidPageTransitionsBuilder` (the theme's page transition on every
//     platform) wraps every MaterialPageRoute and MaterialPage;
//   * the custom pages in `core/router/app_transitions.dart` wrap their child;
//   * the app root paints one more, unscoped, behind the navigator, for the
//     lock screen and anything else drawn outside a route.
// A screen does not add a backdrop itself; it leaves its Scaffold transparent.
// ─────────────────────────────────────────────────────────────────────────────

/// Paints the ambient backdrop behind [child].
///
/// Nesting is deduplicated: a [LiquidBackdrop] inside another one paints
/// nothing and returns its child, so a branch page inside the main shell does
/// not pay for a second wallpaper. Pass [force] where the page must be opaque
/// on its own anyway — a route pushed on top of another inside the same
/// navigator, which would otherwise show the page beneath it.
class LiquidBackdrop extends StatelessWidget {
  const LiquidBackdrop({
    super.key,
    required this.child,
    this.accent,
    this.establishScope = true,
    this.force = false,
  });

  final Widget child;

  /// The hue of the accent-tinted field. Defaults to the theme's primary.
  final Color? accent;

  /// False for a root-level fallback that sits behind the navigator: it paints
  /// the wallpaper but lets each route paint (and scope) its own.
  final bool establishScope;

  /// Paint even inside another backdrop.
  final bool force;

  /// Whether a backdrop already covers this part of the tree.
  static bool coversContext(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_LiquidBackdropScope>() != null;

  @override
  Widget build(BuildContext context) {
    final nested =
        context.dependOnInheritedWidgetOfExactType<_LiquidBackdropScope>() !=
        null;
    if (nested && !force) return child;

    final theme = Theme.of(context);
    final wallpaper = RepaintBoundary(
      child: CustomPaint(
        isComplex: true,
        painter: _BackdropPainter(
          brightness: theme.brightness,
          accent: accent ?? theme.colorScheme.primary,
          plain: GlassPreferences.reduceTransparencyOf(context),
        ),
        child: const SizedBox.expand(),
      ),
    );

    return Stack(
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(child: ExcludeSemantics(child: wallpaper)),
        establishScope ? _LiquidBackdropScope(child: child) : child,
      ],
    );
  }
}

class _LiquidBackdropScope extends InheritedWidget {
  const _LiquidBackdropScope({required super.child});

  @override
  bool updateShouldNotify(_LiquidBackdropScope oldWidget) => false;
}

class _BackdropPainter extends CustomPainter {
  const _BackdropPainter({
    required this.brightness,
    required this.accent,
    required this.plain,
  });

  final Brightness brightness;
  final Color accent;

  /// Reduce Transparency / high contrast: the flat base colour, nothing else.
  final bool plain;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    if (plain) {
      canvas.drawRect(rect, Paint()..color = GlassTokens.base(brightness));
      return;
    }
    final image = _Wallpaper.of(size, brightness, accent);
    canvas.drawImageRect(
      image,
      Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
      rect,
      Paint()..filterQuality = FilterQuality.low,
    );
  }

  @override
  bool shouldRepaint(_BackdropPainter oldDelegate) =>
      oldDelegate.brightness != brightness ||
      oldDelegate.accent != accent ||
      oldDelegate.plain != plain;
}

/// The wallpaper as a small image, stretched over the page.
///
/// It is three gradients the size of the screen, under every page and every
/// frame of a scroll. They have no detail, so a quarter of the points across
/// holds all of them, and drawing it is one copy.
abstract final class _Wallpaper {
  static const double _scale = 0.25;

  /// Both appearances, or one page rotated. Anything older is let go.
  static const int _keep = 2;
  static final Map<(Size, Brightness, Color), ui.Image> _images = {};

  static ui.Image of(Size size, Brightness brightness, Color accent) {
    final key = (size, brightness, accent);
    final found = _images.remove(key);
    if (found != null) return _images[key] = found;
    while (_images.length >= _keep) {
      _images.remove(_images.keys.first)!.dispose();
    }
    return _images[key] = _paint(size, brightness, accent);
  }

  static ui.Image _paint(Size size, Brightness brightness, Color accent) {
    final width = math.max(1, (size.width * _scale).ceil());
    final height = math.max(1, (size.height * _scale).ceil());
    final recorder = ui.PictureRecorder();
    // Fills the image exactly, or its last column would let the page through.
    final canvas = Canvas(recorder)
      ..scale(width / size.width, height / size.height);
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = GlassTokens.base(brightness),
    );
    for (final blob in GlassTokens.blobs(brightness, accent: accent)) {
      final centre = blob.center.alongSize(size);
      final radius = blob.radius * size.longestSide;
      final color = blob.color;
      canvas.drawCircle(
        centre,
        radius,
        Paint()
          ..shader = ui.Gradient.radial(
            centre,
            radius,
            // Fades to the same hue at zero alpha. Fading to transparent black
            // would drag a grey ring through the middle of every field.
            <Color>[
              color.withValues(alpha: blob.opacity),
              color.withValues(alpha: blob.opacity * 0.55),
              color.withValues(alpha: 0),
            ],
            const <double>[0, 0.45, 1],
          ),
      );
    }
    final picture = recorder.endRecording();
    final image = picture.toImageSync(width, height);
    picture.dispose();
    return image;
  }
}

/// What every routed page is wrapped in: the backdrop and the host for the
/// collapsing glass top bar that [PageHeader] drives.
///
/// Applied by the routing layer — see the file header. Wrap a screen in this
/// by hand only when it is shown outside a route (an isolated test, a preview).
class LiquidPage extends StatelessWidget {
  const LiquidPage({super.key, required this.child, this.force = false});

  final Widget child;

  /// Paint the backdrop even inside another one (see [LiquidBackdrop.force]).
  final bool force;

  @override
  Widget build(BuildContext context) => LiquidBackdrop(
    force: force,
    child: GlassTopBarHost(child: child),
  );
}

/// The app's page transition: every [MaterialPageRoute] and go_router
/// `MaterialPage` is wrapped in a [LiquidPage] and slides in the iOS way, with
/// the parallax of the page beneath and the edge back-swipe.
///
/// Both pages are opaque (each paints its own backdrop), so the slide never
/// shows one page through another. Under reduced motion the slide becomes a
/// plain crossfade.
class LiquidPageTransitionsBuilder extends PageTransitionsBuilder {
  const LiquidPageTransitionsBuilder();

  static const CupertinoPageTransitionsBuilder _slide =
      CupertinoPageTransitionsBuilder();

  @override
  Duration get transitionDuration => AppDurations.push;

  @override
  Duration get reverseTransitionDuration => AppDurations.pop;

  @override
  DelegatedTransitionBuilder? get delegatedTransition =>
      _slide.delegatedTransition;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    // The first route of a nested navigator (a main-shell branch) sits inside
    // the shell's backdrop; anything pushed above it must be opaque itself.
    final page = LiquidPage(force: !route.isFirst, child: child);
    if (Motion.of(context).reduced) {
      return FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: AppCurves.fade),
        child: page,
      );
    }
    return _slide.buildTransitions<T>(
      route,
      context,
      animation,
      secondaryAnimation,
      page,
    );
  }
}
