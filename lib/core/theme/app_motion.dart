import 'dart:math' as math;

import 'package:flutter/material.dart';

// ─────────────────────────────────────────────────────────────────────────────
// CycleCare Design System — Motion Tokens
//
// Anything a finger starts, holds or can interrupt runs on a spring from
// `app_springs.dart`. The curves here are for colour, opacity and entrances:
// movement nobody is touching. Three rules govern those:
//
//  1. Entering and exiting elements use ease-out. It starts fast, so the
//     interface answers the user in the same instant they act. `ease-in` is
//     never used for UI — it delays the initial movement, which is exactly
//     the moment the user is watching most closely, and reads as sluggish
//     even at an identical duration.
//  2. UI motion stays under ~300ms. Anything longer is either explanatory
//     (a first-run reveal, seen once) or a bug.
//  3. Nothing appears from nothing. Entrances start at ~0.96 scale, never 0 —
//     objects in the real world don't pop into existence, and the eye knows it.
//
// Flutter's built-in curves are deliberately weak. The custom cubics below are
// the stronger variants that give motion intent instead of mush.
// ─────────────────────────────────────────────────────────────────────────────

class AppCurves {
  AppCurves._();

  /// Strong ease-out. The default for anything entering, exiting, or
  /// responding to a tap. Fast off the line, long gentle settle.
  static const Curve out = Cubic(0.23, 1.0, 0.32, 1.0);

  /// Strong ease-in-out. For elements *moving* or morphing while already
  /// on screen, where symmetric acceleration reads as physical.
  static const Curve inOut = Cubic(0.77, 0.0, 0.175, 1.0);

  /// The iOS drawer curve (by way of Ionic). Near-instant response with a
  /// very long tail — the signature of a sheet that feels attached to
  /// the user's finger.
  static const Curve drawer = Cubic(0.32, 0.72, 0.0, 1.0);

  /// Gentle overshoot, for playful confirmations only (pet reactions,
  /// achievement pops, streak bumps). Kept subtle on purpose; bounce in
  /// ordinary UI is noise.
  static const Curve springy = Cubic(0.34, 1.42, 0.64, 1.0);

  /// Plain ease, for colour and opacity crossfades where there is no
  /// spatial movement to accelerate.
  static const Curve fade = Curves.ease;

  /// Liquid Glass motion: an underdamped spring (damping ratio 0.72) that
  /// settles within the duration with a ~4% overshoot — glass that moves
  /// arrives with a little give, the way iOS 26 controls do. For selection
  /// lenses, thumbs and press swells; not for content.
  static const Curve liquid = _SpringCurve();
}

/// A unit step response of a damped spring, normalised to finish at t = 1.
class _SpringCurve extends Curve {
  const _SpringCurve();

  static const double _zeta = 0.72;
  static const double _omega = 11;

  @override
  double transformInternal(double t) {
    final wd = _omega * math.sqrt(1 - _zeta * _zeta);
    final decay = math.exp(-_zeta * _omega * t);
    return 1 -
        decay *
            (math.cos(wd * t) + (_zeta * _omega / wd) * math.sin(wd * t));
  }
}

class AppDurations {
  AppDurations._();

  /// Press feedback. Must be short enough to feel like contact, not playback.
  static const Duration press = Duration(milliseconds: 120);

  /// Tooltips, small badges, icon swaps.
  static const Duration micro = Duration(milliseconds: 160);

  /// Chips, toggles, selection changes, dropdowns.
  static const Duration fast = Duration(milliseconds: 190);

  /// The workhorse: cards, list reflows, and content changes.
  static const Duration normal = Duration(milliseconds: 240);

  /// Frequent detail navigation stays especially crisp.
  static const Duration navigation = Duration(milliseconds: 220);

  /// A page sliding in from the edge, and back out. Long enough for the
  /// Cupertino curve's tail to land softly, short enough not to be waited for.
  static const Duration push = Duration(milliseconds: 380);
  static const Duration pop = Duration(milliseconds: 320);

  /// Dialogs and full-height pages travel farther but remain under 300ms.
  static const Duration modal = Duration(milliseconds: 280);

  /// Fast reversal for dismissals and back navigation.
  static const Duration exit = Duration(milliseconds: 180);

  /// First-run and once-per-session reveals (the cycle ring drawing itself).
  /// Long durations are only acceptable when the user sees them rarely.
  static const Duration reveal = Duration(milliseconds: 620);

  /// Delay between staggered siblings. Short by design — long stagger makes
  /// an interface feel like it is buffering.
  static const Duration staggerStep = Duration(milliseconds: 40);
}

/// Publishes the app's resolved motion policy to every routed screen.
///
/// The root resolves the persisted System/Play/Pause choice once. Existing
/// [Motion.of] consumers then rebuild automatically when that choice or the
/// platform accessibility setting changes.
class MotionScope extends InheritedWidget {
  const MotionScope({
    super.key,
    required this.reduced,
    required super.child,
  });

  final bool reduced;

  static MotionScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MotionScope>();

  @override
  bool updateShouldNotify(MotionScope oldWidget) =>
      reduced != oldWidget.reduced;
}

/// Resolves motion against the root app policy, then the platform's
/// "reduce motion" accessibility setting when no scope is available.
///
/// Reduced motion does not mean *no* feedback: colour and immediate state
/// changes remain. Spatial movement, scaling, and decorative delays are
/// removed.
class Motion {
  const Motion._(this.reduced);

  factory Motion.of(BuildContext context) {
    final scoped = MotionScope.maybeOf(context);
    if (scoped != null) return Motion._(scoped.reduced);

    final media = MediaQuery.maybeOf(context);
    final disable = media?.disableAnimations ??
        WidgetsBinding
            .instance.platformDispatcher.accessibilityFeatures.disableAnimations;
    return Motion._(disable);
  }

  final bool reduced;

  /// Duration, collapsed to near-zero when the user asked for less motion.
  Duration call(Duration duration) =>
      reduced ? const Duration(milliseconds: 1) : duration;

  /// Decorative delay. Staggers disappear entirely under reduced motion.
  Duration delay(Duration duration) => reduced ? Duration.zero : duration;

  /// Distance for a translate-based entrance. Zero under reduced motion, so
  /// the element can change in place instead of sliding.
  double offset(double distance) => reduced ? 0 : distance;

  /// Starting scale for an entrance. Held at 1 under reduced motion.
  double scale(double from) => reduced ? 1 : from;
}
