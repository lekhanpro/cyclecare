import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../widgets/liquid_backdrop.dart';
import '../theme/app_motion.dart';
import '../theme/app_springs.dart';

// Route transitions for pages outside the stable navigation shell. Frequent
// branch changes remain unanimated inside StatefulNavigationShell.
//
// Every page here is wrapped in a `LiquidPage`, so it paints its own opaque
// ambient backdrop: a transition never shows one page through another, and
// glass on the page always has something luminous beneath it.

/// A drill-down: the iOS push, with the parallax of the page beneath and the
/// edge back-swipe. A [MaterialPage] whose route transition comes from the
/// theme's `LiquidPageTransitionsBuilder`, so `pushPage` routes and plain
/// `Navigator.push(MaterialPageRoute(...))` routes move identically. Reduced
/// motion turns the slide into a crossfade.
Page<T> pushPage<T>({
  required Widget child,
  String? name,
}) {
  return MaterialPage<T>(name: name, child: child);
}

/// An interrupting task rises from the bottom on a spring, like a sheet.
Page<T> modalPage<T>({required Widget child, String? name}) =>
    _RisingPage<T>(name: name, child: LiquidPage(force: true, child: child));

class _RisingPage<T> extends Page<T> {
  const _RisingPage({required this.child, super.name});

  final Widget child;

  @override
  Route<T> createRoute(BuildContext context) => _RisingRoute<T>(this);
}

class _RisingRoute<T> extends PageRoute<T> {
  _RisingRoute(_RisingPage<T> page) : super(settings: page);

  _RisingPage<T> get _page => settings as _RisingPage<T>;

  bool get _reduced {
    final context = navigator?.context;
    return context != null && Motion.of(context).reduced;
  }

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 420);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 300);

  @override
  Simulation? createSimulation({required bool forward}) => _reduced
      ? null
      : AppSprings.route(forward: forward, controller: controller);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => Semantics(
    scopesRoute: true,
    explicitChildNodes: true,
    child: _page.child,
  );

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => Motion.of(context).reduced
      ? FadeTransition(opacity: animation, child: child)
      : SlideTransition(
          position: animation.drive(
            Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero),
          ),
          child: child,
        );
}

/// Root-level swap with no spatial relationship to imply. Both pages are
/// opaque, so this is a true crossfade.
CustomTransitionPage<T> fadePage<T>({
  required Widget child,
  String? name,
}) {
  return CustomTransitionPage<T>(
    name: name,
    child: LiquidPage(force: true, child: child),
    transitionDuration: AppDurations.normal,
    reverseTransitionDuration: AppDurations.exit,
    transitionsBuilder: (context, animation, secondary, child) {
      final eased = CurvedAnimation(parent: animation, curve: AppCurves.out);
      return FadeTransition(opacity: eased, child: child);
    },
  );
}
