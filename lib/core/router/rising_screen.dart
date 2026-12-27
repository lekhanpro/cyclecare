import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../widgets/liquid_backdrop.dart';
import '../platform/system_appearance_sync.dart';
import '../theme/app_motion.dart';
import '../theme/app_springs.dart';

// ─────────────────────────────────────────────────────────────────────────────
// A screen that rises over the one in view
//
// For a task done and left again: it comes up from below with rounded corners,
// the page behind steps back and dims, and it goes the way it came, by a pull,
// a button or the system's back. The page behind is never rebuilt, so it is
// exactly where it was left.
//
// Pulling follows the finger, on the header ([RisingScreenHandle]) or on a list
// already at its top ([RisingScrollController]). Let go and it carries on at the
// speed it was moving, either shut or back up.
// ─────────────────────────────────────────────────────────────────────────────

Page<T> risingScreenPage<T>({
  required Widget child,
  LocalKey? key,
  String? name,
}) => _RisingScreenPage<T>(key: key, name: name, child: child);

class _RisingScreenPage<T> extends Page<T> {
  const _RisingScreenPage({required this.child, super.key, super.name});

  final Widget child;

  @override
  Route<T> createRoute(BuildContext context) => RisingScreenRoute<T>(this);
}

class RisingScreenRoute<T> extends PageRoute<T> {
  RisingScreenRoute(Page<T> page) : super(settings: page);

  /// How much of the page behind shows above the screen, under the status bar.
  static const double peek = 10;
  static const double radius = 28;
  static const double _behindScale = 0.94;

  static double _top(BuildContext context) =>
      MediaQuery.viewPaddingOf(context).top + peek;

  bool get _reduced {
    final context = navigator?.context;
    return context != null && Motion.of(context).reduced;
  }

  /// The page behind stays drawn, or there would be nothing to step back.
  @override
  bool get opaque => false;

  @override
  Color? get barrierColor => Colors.black.withValues(alpha: 0.32);

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration =>
      Duration(milliseconds: _reduced ? 150 : 420);

  @override
  Duration get reverseTransitionDuration =>
      Duration(milliseconds: _reduced ? 150 : 300);

  /// Speed of the pull that just ended, in screen heights per second.
  double _flick = 0;

  @override
  Simulation? createSimulation({required bool forward}) {
    if (_reduced) return null;
    final speed = _flick;
    _flick = 0;
    return AppSprings.route(
      forward: forward,
      controller: controller,
      speed: speed,
    );
  }

  /// True from the first pull until the finger lifts. The screen is also short
  /// of fully up while it opens, which is not the finger's doing.
  bool get isHeld => _held;
  bool _held = false;

  /// Moves the screen down by [points].
  void pull(double points, double height) {
    final c = controller;
    if (c == null || !isActive || height <= 0) return;
    _held = true;
    c.value = (c.value - points / height).clamp(0.0, 1.0);
  }

  /// Points the screen can still move up before it is fully up again.
  double roomUp(double height) {
    final c = controller;
    return c == null ? 0 : (1 - c.value) * height;
  }

  /// The finger brought the screen all the way back up: it is no longer held,
  /// and what the finger does next belongs to the list again.
  void handBack() {
    final c = controller;
    if (!_held || c == null) return;
    _held = false;
    c.value = 1;
  }

  /// Lets go at [speed] points per second, downward positive: shuts on a flick
  /// or past a third of the way, otherwise springs back.
  void release(double speed, double height) {
    if (!_held) return;
    _held = false;
    final c = controller;
    final navigator = this.navigator;
    if (c == null || navigator == null || !isCurrent || height <= 0) return;
    final flick = speed / height;
    final shut = flick > 1.1 || (flick > -0.4 && c.value < 0.68);
    _flick = -flick;
    if (shut && popDisposition != RoutePopDisposition.doNotPop) {
      navigator.pop();
      return;
    }
    final spring = createSimulation(forward: true);
    if (spring == null) {
      c.value = 1;
    } else {
      c.animateWith(spring);
    }
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => Semantics(
    scopesRoute: true,
    explicitChildNodes: true,
    child: Padding(
      padding: EdgeInsets.only(top: _top(context)),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(radius)),
        child: MediaQuery.removePadding(
          context: context,
          removeTop: true,
          child: LiquidPage(
            force: true,
            child: (settings as _RisingScreenPage<T>).child,
          ),
        ),
      ),
    ),
  );

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final reduced = Motion.of(context).reduced;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // The status bar stands on the dark behind both pages.
      value:
          SystemAppearanceSync.styleFor(
            dark: Theme.of(context).brightness == Brightness.dark,
          ).copyWith(
            statusBarIconBrightness: Brightness.light,
            statusBarBrightness: Brightness.dark,
          ),
      child: reduced
          ? FadeTransition(opacity: animation, child: child)
          : SlideTransition(
              position: animation.drive(
                Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero),
              ),
              child: child,
            ),
    );
  }

  @override
  DelegatedTransitionBuilder? get delegatedTransition => _stepBack;

  static Widget? _stepBack(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    bool allowSnapshotting,
    Widget? child,
  ) => _SteppedBack(
    animation: secondaryAnimation,
    status: MediaQuery.viewPaddingOf(context).top,
    still: Motion.of(context).reduced,
    child: child ?? const SizedBox.shrink(),
  );
}

/// The page behind: a little smaller, below the status bar, with round corners.
///
/// Once it is covered only the strip that still shows is drawn, so a long list
/// scrolling above it costs nothing extra.
class _SteppedBack extends StatelessWidget {
  const _SteppedBack({
    required this.animation,
    required this.status,
    required this.still,
    required this.child,
  });

  final Animation<double> animation;
  final double status;
  final bool still;
  final Widget child;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Colors.black,
    child: AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final t = animation.value.clamp(0.0, 1.0);
        final covered = animation.isCompleted;
        final shape = ClipPath(
          clipper: _StripClipper(
            radius: still ? 0 : RisingScreenRoute.radius * math.min(1, t * 3),
            height: covered
                ? status + RisingScreenRoute.peek + RisingScreenRoute.radius * 2
                : null,
          ),
          child: child,
        );
        return Transform(
          alignment: Alignment.topCenter,
          transform: still
              ? Matrix4.identity()
              : (Matrix4.translationValues(0, status * t, 0)..scaleByDouble(
                  1 - (1 - RisingScreenRoute._behindScale) * t,
                  1 - (1 - RisingScreenRoute._behindScale) * t,
                  1,
                  1,
                )),
          child: shape,
        );
      },
    ),
  );
}

class _StripClipper extends CustomClipper<Path> {
  const _StripClipper({required this.radius, required this.height});

  final double radius;
  final double? height;

  @override
  Path getClip(Size size) => Path()
    ..addRRect(
      RRect.fromRectAndCorners(
        Offset.zero &
            Size(size.width, math.min(size.height, height ?? size.height)),
        topLeft: Radius.circular(radius),
        topRight: Radius.circular(radius),
      ),
    );

  @override
  bool shouldReclip(_StripClipper old) =>
      old.radius != radius || old.height != height;
}

RisingScreenRoute<Object?>? _routeOf(BuildContext context) {
  final route = ModalRoute.of(context);
  return route is RisingScreenRoute ? route : null;
}

/// Lets its [child] be pulled down to close the screen it is on. On any other
/// route it does nothing.
class RisingScreenHandle extends StatelessWidget {
  const RisingScreenHandle({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final route = _routeOf(context);
    if (route == null) return child;
    double height() => MediaQuery.sizeOf(context).height;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onVerticalDragUpdate: (d) => route.pull(d.delta.dy, height()),
      onVerticalDragEnd: (d) =>
          route.release(d.velocity.pixelsPerSecond.dy, height()),
      onVerticalDragCancel: () => route.release(0, height()),
      child: child,
    );
  }
}

/// Hands a downward drag to the screen once the list is at its top, and takes
/// it back when the finger returns.
class RisingScrollController extends ScrollController {
  RisingScrollController({super.initialScrollOffset});

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) => _RisingScrollPosition(
    // A short list still has to be able to pull the screen.
    physics: const AlwaysScrollableScrollPhysics().applyTo(physics),
    context: context,
    oldPosition: oldPosition,
    initialPixels: initialScrollOffset,
  );
}

class _RisingScrollPosition extends ScrollPositionWithSingleContext {
  _RisingScrollPosition({
    required super.physics,
    required super.context,
    super.oldPosition,
    super.initialPixels,
  });

  RisingScreenRoute<Object?>? get _route {
    final context = this.context.notificationContext;
    return context == null || !context.mounted ? null : _routeOf(context);
  }

  double get _height => MediaQuery.sizeOf(context.notificationContext!).height;

  @override
  void applyUserOffset(double delta) {
    final route = _route;
    if (route != null && route.isHeld && delta < 0) {
      // Upward: the screen first goes back up, then the list scrolls.
      final room = route.roomUp(_height);
      if (-delta < room) {
        route.pull(delta, _height);
        return;
      }
      route.handBack();
      final rest = delta + room;
      if (rest < 0) super.applyUserOffset(rest);
      return;
    }
    if (route != null &&
        (route.isHeld || (pixels <= minScrollExtent && delta > 0))) {
      route.pull(delta, _height);
      return;
    }
    super.applyUserOffset(delta);
  }

  @override
  void goBallistic(double velocity) {
    final route = _route;
    if (route != null && route.isHeld) {
      // Scroll velocity points the other way from the finger's.
      route.release(-velocity, _height);
      super.goBallistic(0);
      return;
    }
    super.goBallistic(velocity);
  }
}
