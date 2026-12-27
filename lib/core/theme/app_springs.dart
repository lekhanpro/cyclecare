import 'package:flutter/animation.dart';
import 'package:flutter/physics.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Springs
//
// Every movement a finger can start or interrupt runs on one of these. A curve
// has to restart from rest when it is interrupted; a spring carries the speed
// it already has into its new target, which is most of what "smooth" means.
//
// `_spring` takes the perceptual duration and the bounce (1 - damping ratio),
// the same pair SwiftUI's `Spring(duration:bounce:)` takes. Curves in
// `app_motion.dart` remain for colour and opacity, where nothing moves.
// ─────────────────────────────────────────────────────────────────────────────

abstract final class AppSprings {
  static SpringDescription _spring(int milliseconds, double bounce) =>
      SpringDescription.withDurationAndBounce(
        duration: Duration(milliseconds: milliseconds),
        bounce: bounce,
      );

  /// Finger down: all but immediate.
  static final SpringDescription press = _spring(150, 0.10);

  /// Finger up: slower than the press, with a little life in it.
  static final SpringDescription release = _spring(320, 0.28);

  /// Following a finger. No bounce, or the control would swim under the touch.
  static final SpringDescription track = _spring(130, 0);

  /// The edge of a selection that leads the move, and the one that follows it.
  static final SpringDescription lead = _spring(280, 0.10);
  static final SpringDescription trail = _spring(400, 0.18);

  /// Switch knobs and slider thumbs.
  static final SpringDescription toggle = _spring(300, 0.22);

  /// Something let go of in mid air, settling where it belongs.
  static final SpringDescription snap = _spring(350, 0.15);

  static final SpringDescription sheetIn = _spring(420, 0.10);
  static final SpringDescription sheetOut = _spring(300, 0);

  /// Values that change on their own: rings, bars, counts.
  static final SpringDescription value = _spring(620, 0);

  /// A route's movement between shut (0) and open (1), starting wherever its
  /// [controller] is and at [speed], so a sheet caught halfway turns around
  /// instead of starting again.
  static Simulation route({
    required bool forward,
    required AnimationController? controller,
    SpringDescription? opening,
    double speed = 0,
  }) => SpringSimulation(
    forward ? opening ?? sheetIn : sheetOut,
    controller?.value ?? (forward ? 0 : 1),
    forward ? 1 : 0,
    speed,
    tolerance: const Tolerance(distance: 0.0005, velocity: 0.01),
    snapToEnd: true,
  );
}
