import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import 'package:flutter/material.dart';

import '../core/theme/app_motion.dart';
import 'glass.dart';
import 'page_header.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Liquid backdrop
//
// The ambient wallpaper every route paints: a soft mesh of pastel fields in
// light, dim glows on plum-black in dark. Glass needs something luminous
// beneath it or it reads as a grey box, so this is the floor the whole glass
// system stands on.
//
// It is opaque, slow and cheap:
//   * opaque, so a route transition never shows two pages through each other;
//   * drifting — the fields wander a few pixels a second, so the glass above
//     them is never quite still. A 4 Hz timer (not a ticker: nothing runs at
//     the display rate) repaints it; at that speed a step is under a pixel.
//     The drift stops when motion is reduced, transparency is reduced, the
//     route is covered (TickerMode), or the app is in the background, and it
//     never runs under a test binding, so pumpAndSettle still settles;
//   * a handful of radial gradients behind a RepaintBoundary, no blur at all.
//
// Coverage is structural rather than per-screen:
//   * `LiquidPageTransitionsBuilder` (the theme's page transition on every
//     platform) wraps every MaterialPageRoute and MaterialPage — go_router
//     `builder:` routes, the error page, nested shell branches, raw
//     `Navigator.push(MaterialPageRoute(...))` and `MaterialApp(home:)`;
//   * the custom pages in `core/router/app_transitions.dart` wrap their child;
//   * the app root paints one more, unscoped, behind the navigator, for the
//     lock screen and anything else drawn outside a route.
// A screen does not add a backdrop itself; it just leaves its Scaffold
// transparent.
// ─────────────────────────────────────────────────────────────────────────────

/// Paints the ambient backdrop behind [child].
///
/// Nesting is deduplicated: a [LiquidBackdrop] inside another one paints
/// nothing and returns its child, so a branch page inside the main shell does
/// not pay for a second wallpaper. Pass [force] where the page must be opaque
/// on its own anyway — a route pushed on top of another inside the same
/// navigator, which would otherwise show the page beneath it.
class LiquidBackdrop extends StatefulWidget {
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
  State<LiquidBackdrop> createState() => _LiquidBackdropState();
}

class _LiquidBackdropState extends State<LiquidBackdrop>
    with WidgetsBindingObserver {
  // One key for the life of the page, so every grouped blur beneath it shares
  // a single backdrop capture.
  final BackdropKey _backdropKey = BackdropKey();

  final ValueNotifier<double> _phase = ValueNotifier<double>(0);
  final Stopwatch _clock = Stopwatch();
  Timer? _drift;
  bool _wantsDrift = false;
  bool _resumed = true;

  /// Only the real app binding drifts; test bindings must be able to settle.
  static bool get _liveBinding =>
      WidgetsBinding.instance is WidgetsFlutterBinding;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _resumed = state == AppLifecycleState.resumed;
    _syncDrift();
  }

  void _syncDrift() {
    final run = _wantsDrift && _resumed && _liveBinding;
    if (run && _drift == null) {
      _clock.start();
      _drift = Timer.periodic(const Duration(milliseconds: 250), (_) {
        _phase.value = _clock.elapsedMilliseconds / 1000;
      });
    } else if (!run && _drift != null) {
      _drift!.cancel();
      _drift = null;
      _clock.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _drift?.cancel();
    _phase.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nested =
        context.dependOnInheritedWidgetOfExactType<_LiquidBackdropScope>() !=
        null;
    if (nested && !widget.force) return widget.child;

    final theme = Theme.of(context);
    final plain = GlassPreferences.reduceTransparencyOf(context);
    _wantsDrift =
        !plain && !Motion.of(context).reduced && TickerMode.of(context);
    _syncDrift();

    final wallpaper = RepaintBoundary(
      child: CustomPaint(
        isComplex: true,
        painter: _BackdropPainter(
          brightness: theme.brightness,
          accent: widget.accent ?? theme.colorScheme.primary,
          plain: plain,
          phase: _phase,
        ),
        child: const SizedBox.expand(),
      ),
    );

    final content = widget.establishScope
        ? _LiquidBackdropScope(
            child: BackdropGroup(
              backdropKey: _backdropKey,
              child: widget.child,
            ),
          )
        : widget.child;

    return Stack(
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(child: ExcludeSemantics(child: wallpaper)),
        content,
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
  _BackdropPainter({
    required this.brightness,
    required this.accent,
    required this.plain,
    required this.phase,
  }) : super(repaint: phase);

  /// Seconds of drift. Each field orbits its home on its own slow period.
  final ValueListenable<double> phase;

  static const List<double> _periods = [47, 61, 53, 71, 43];
  static const double _amplitude = 0.035;

  final Brightness brightness;
  final Color accent;

  /// Reduce Transparency / high contrast: the flat base colour, nothing else.
  final bool plain;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = GlassTokens.base(brightness));
    if (plain) return;

    final longest = size.longestSide;
    canvas.save();
    canvas.clipRect(rect);
    final seconds = phase.value;
    final blobs = GlassTokens.blobs(brightness, accent: accent);
    for (var i = 0; i < blobs.length; i++) {
      final blob = blobs[i];
      final period = _periods[i % _periods.length];
      final angle = 2 * math.pi * seconds / period + i * 1.7;
      final center =
          blob.center.alongSize(size) +
          Offset(math.cos(angle), math.sin(angle * 0.8)) *
              (_amplitude * longest);
      final radius = blob.radius * longest;
      final color = blob.color;
      final paint = Paint()
        ..shader = ui.Gradient.radial(
          center,
          radius,
          // Fades to the same hue at zero alpha. Fading to transparent black
          // would drag a grey ring through the middle of every field.
          <Color>[
            color.withValues(alpha: blob.opacity),
            color.withValues(alpha: blob.opacity * 0.55),
            color.withValues(alpha: 0),
          ],
          const <double>[0, 0.45, 1],
        );
      // A circle, not the full rect: only the pixels the field reaches are
      // shaded.
      canvas.drawCircle(center, radius, paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BackdropPainter oldDelegate) =>
      oldDelegate.brightness != brightness ||
      oldDelegate.accent != accent ||
      oldDelegate.plain != plain;
}

/// What every routed page is wrapped in: the backdrop, a shared backdrop group
/// for the page's blurred chrome, and the host for the collapsing glass top
/// bar that [PageHeader] drives.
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
  Duration get transitionDuration => AppDurations.modal;

  @override
  Duration get reverseTransitionDuration => AppDurations.navigation;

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
