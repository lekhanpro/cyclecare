import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../widgets/liquid_backdrop.dart';
import '../theme/app_motion.dart';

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

/// An interrupting task rises from the bottom, like a sheet.
CustomTransitionPage<T> modalPage<T>({
  required Widget child,
  String? name,
}) {
  return CustomTransitionPage<T>(
    name: name,
    child: LiquidPage(force: true, child: child),
    transitionDuration: AppDurations.modal,
    reverseTransitionDuration: AppDurations.exit,
    transitionsBuilder: (context, animation, secondary, child) {
      final motion = Motion.of(context);
      final eased = CurvedAnimation(
        parent: animation,
        curve: AppCurves.drawer,
        reverseCurve: AppCurves.out,
      );

      if (motion.reduced) {
        return FadeTransition(opacity: eased, child: child);
      }

      return SlideTransition(
        position: Tween<Offset>(
          begin: Offset(0, motion.offset(1)),
          end: Offset.zero,
        ).animate(eased),
        child: child,
      );
    },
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
