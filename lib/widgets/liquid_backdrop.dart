import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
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
//   * Painted once into two small images, sharp and frosted. The glass on the page
//     (`LiquidPane`) looks through to them.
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
    this.wall,
    this.establishScope = true,
    this.force = false,
  });

  final Widget child;

  /// The hue of the accent-tinted field. Defaults to the theme's primary.
  final Color? accent;

  /// A painted wall in place of the usual page, top to foot, for a page that is a
  /// room. The glass on it looks through to this.
  final List<Color>? wall;

  /// False for a root-level fallback that sits behind the navigator: it paints
  /// the wallpaper but lets each route paint (and scope) its own.
  final bool establishScope;

  /// Paint even inside another backdrop.
  final bool force;

  /// Whether a backdrop already covers this part of the tree.
  static bool coversContext(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_LiquidBackdropScope>() != null;

  /// The wallpaper under this part of the page, for glass to look through to.
  static PageWallpaper? wallpaperOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<_LiquidBackdropScope>()
      ?.wallpaper;

  @override
  Widget build(BuildContext context) {
    final nested =
        context.getInheritedWidgetOfExactType<_LiquidBackdropScope>() != null;
    if (nested && !force) return child;

    return _Backdrop(
      brightness: Theme.of(context).brightness,
      accent: accent ?? Theme.of(context).colorScheme.primary,
      wall: wall,
      plain: GlassPreferences.reduceTransparencyOf(context),
      establishScope: establishScope,
      child: child,
    );
  }
}

/// The wallpaper of one page: its two images and the box it is painted in.
class PageWallpaper {
  PageWallpaper._(this.sharp, this.soft, this._key);

  final ui.Image sharp;
  final ui.Image soft;
  final GlobalKey _key;

  RenderBox? get box => _key.currentContext?.findRenderObject() as RenderBox?;
}

class _Backdrop extends StatefulWidget {
  const _Backdrop({
    required this.brightness,
    required this.accent,
    required this.wall,
    required this.plain,
    required this.establishScope,
    required this.child,
  });

  final Brightness brightness;
  final Color accent;
  final List<Color>? wall;
  final bool plain;
  final bool establishScope;
  final Widget child;

  @override
  State<_Backdrop> createState() => _BackdropState();
}

class _BackdropState extends State<_Backdrop> {
  final GlobalKey _box = GlobalKey();
  (ui.Image, ui.Image)? _images;
  PageWallpaper? _wallpaper;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final size = constraints.biggest;
      if (!widget.plain && size.isFinite && !size.isEmpty) {
        final images = _Wallpaper.of(
          size,
          widget.brightness,
          widget.accent,
          widget.wall,
        );
        if (images != _images) {
          _images = images;
          _wallpaper = PageWallpaper._(images.$1, images.$2, _box);
        }
      } else {
        _wallpaper = null;
        _images = null;
      }
      return Stack(
        fit: StackFit.passthrough,
        children: [
          Positioned.fill(
            child: ExcludeSemantics(
              child: RepaintBoundary(
                key: _box,
                child: CustomPaint(
                  isComplex: true,
                  painter: _BackdropPainter(
                    brightness: widget.brightness,
                    accent: widget.accent,
                    wall: widget.wall,
                    plain: widget.plain,
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
          widget.establishScope
              ? _LiquidBackdropScope(wallpaper: _wallpaper, child: widget.child)
              : widget.child,
        ],
      );
    },
  );
}

class _LiquidBackdropScope extends InheritedWidget {
  const _LiquidBackdropScope({required this.wallpaper, required super.child});

  final PageWallpaper? wallpaper;

  @override
  bool updateShouldNotify(_LiquidBackdropScope oldWidget) =>
      wallpaper != oldWidget.wallpaper;
}

class _BackdropPainter extends CustomPainter {
  const _BackdropPainter({
    required this.brightness,
    required this.accent,
    required this.wall,
    required this.plain,
  });

  final Brightness brightness;
  final Color accent;
  final List<Color>? wall;

  /// Reduce Transparency / high contrast: the flat base colour, nothing else.
  final bool plain;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    if (plain) {
      canvas.drawRect(
        rect,
        Paint()..color = wall?.last ?? GlassTokens.base(brightness),
      );
      return;
    }
    final (image, _) = _Wallpaper.of(size, brightness, accent, wall);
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
      !listEquals(oldDelegate.wall, wall) ||
      oldDelegate.plain != plain;
}

/// The wallpaper as two small images, stretched over the page.
///
/// It lies under every page and every frame of a scroll. It has no fine detail,
/// so a third of the points across holds all of it, and drawing it is one copy.
abstract final class _Wallpaper {
  static const double _scale = 0.34;
  static const double _softScale = 0.08;

  /// Both appearances, one page rotated, and one more on its way out. Anything
  /// older is let go; a page still showing it keeps its own handle.
  static const int _keep = 4;
  static final Map<(Size, Brightness, Color, int), (ui.Image, ui.Image)>
  _images = {};

  static (ui.Image, ui.Image) of(
    Size size,
    Brightness brightness,
    Color accent,
    List<Color>? wall,
  ) {
    final key = (
      size,
      brightness,
      accent,
      wall == null ? 0 : Object.hashAll(wall),
    );
    final found = _images.remove(key);
    if (found != null) return _images[key] = found;
    while (_images.length >= _keep) {
      // Not disposed here: glass on a page that is leaving may still look at it.
      _images.remove(_images.keys.first);
    }
    return _images[key] = (
      _paint(size, brightness, accent, wall, _scale, blur: 0),
      _paint(size, brightness, accent, wall, _softScale, blur: 26),
    );
  }

  static ui.Image _paint(
    Size size,
    Brightness brightness,
    Color accent,
    List<Color>? wall,
    double scale, {
    required double blur,
  }) {
    final width = math.max(1, (size.width * scale).ceil());
    final height = math.max(1, (size.height * scale).ceil());
    final recorder = ui.PictureRecorder();
    // Fills the image exactly, or its last column would let the page through.
    final canvas = Canvas(recorder)
      ..scale(width / size.width, height / size.height);
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = GlassTokens.base(brightness),
    );
    if (wall != null) {
      _paintWall(canvas, size, wall, brightness);
      final picture = recorder.endRecording();
      final image = picture.toImageSync(width, height);
      picture.dispose();
      return image;
    }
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
    // Wide folds of light, like silk. Glass needs an edge behind it to bend.
    for (final fold in GlassTokens.folds(brightness, accent: accent)) {
      final path = Path()
        ..moveTo(-0.1 * size.width, fold.from * size.height)
        ..cubicTo(
          0.35 * size.width,
          (fold.from + fold.swing) * size.height,
          0.60 * size.width,
          (fold.to - fold.swing) * size.height,
          1.1 * size.width,
          fold.to * size.height,
        )
        ..lineTo(1.1 * size.width, (fold.to + fold.width) * size.height)
        ..cubicTo(
          0.70 * size.width,
          (fold.to + fold.width * 0.4 - fold.swing) * size.height,
          0.30 * size.width,
          (fold.from + fold.width * 1.5 + fold.swing) * size.height,
          -0.1 * size.width,
          (fold.from + fold.width) * size.height,
        )
        ..close();
      final top = math.min(fold.from, fold.to) * size.height;
      canvas.drawPath(
        path,
        Paint()
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 5 + blur)
          ..shader = ui.Gradient.linear(
            Offset(0, top),
            Offset(size.width * 0.35, top + fold.width * 1.6 * size.height),
            [
              fold.color.withValues(alpha: fold.opacity),
              fold.color.withValues(alpha: 0),
            ],
          ),
      );
    }
    final picture = recorder.endRecording();
    final image = picture.toImageSync(width, height);
    picture.dispose();
    return image;
  }

  /// Plaster with a little light and shade in it, or glass would have nothing to
  /// bend.
  static void _paintWall(
    Canvas canvas,
    Size size,
    List<Color> wall,
    Brightness brightness,
  ) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: wall,
        ).createShader(rect),
    );
    final dark = brightness == Brightness.dark;
    for (final (x, y, r, light) in const [
      (.18, .42, .46, true),
      (.92, .66, .40, false),
      (.30, .94, .44, true),
    ]) {
      final at = Offset(x * size.width, y * size.height);
      final reach = r * size.longestSide;
      final color = light
          ? const Color(0xFFFFF3E4)
          : const Color(0xFF6B3A2C);
      canvas.drawCircle(
        at,
        reach,
        Paint()
          ..shader = ui.Gradient.radial(at, reach, [
            color.withValues(alpha: dark ? (light ? .05 : .12) : .16),
            color.withValues(alpha: 0),
          ]),
      );
    }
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
