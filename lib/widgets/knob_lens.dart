import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../core/theme/app_springs.dart';
import '../core/theme/app_tokens.dart';
import 'glass.dart';
import 'liquid_lens.dart';
import 'refractive_pane.dart';
import 'spring_value.dart';

// ─────────────────────────────────────────────────────────────────────────────
// The lens in a knob
//
// Under a finger the white knob of a switch or a slider lifts into a clear drop
// larger than its track, the way it does on iOS 26, and shows the track bending
// through it. Let go, it travels to where it belongs and only then lands white.
//
// The optics are the tab bar's (liquid_lens.dart). The place comes from the
// control's own springs, so the drop is never anywhere the knob is not. The drop
// is in the tree only while it is up: a page full of switches at rest pays for a
// painted capsule each and nothing else.
// ─────────────────────────────────────────────────────────────────────────────

class KnobLens implements LensSource {
  KnobLens({
    required TickerProvider vsync,
    required this.knob,
    required this.shape,
  }) : lift = SpringValue(vsync: vsync) {
    knob.addListener(_landIfThere);
    lift.addListener(_hideIfDown);
  }

  /// Where the knob is, 0 to 1 along its track.
  final SpringValue knob;

  /// 0 lying in the track, 1 lifted out of it.
  final SpringValue lift;

  /// Where the drop is for how far it has lifted. Set by the control on layout.
  Rect Function(double lift) shape;

  final ValueNotifier<bool> _up = ValueNotifier(false);
  ValueNotifier<bool> get up => _up;
  bool _landing = false;

  /// How near its place the knob must be before the drop comes down.
  static const double _near = 0.12;

  void raise({bool animate = true}) {
    _landing = false;
    if (!animate) return;
    _up.value = true;
    lift.animateTo(1, AppSprings.press);
  }

  /// Lands once the knob has arrived.
  void lower() {
    _landing = true;
    _landIfThere();
  }

  void _landIfThere() {
    if (!_landing || (knob.value - knob.target).abs() > _near) return;
    _landing = false;
    lift.animateTo(0, AppSprings.release);
  }

  void _hideIfDown() {
    if (lift.target == 0 && !lift.isAnimating) _up.value = false;
  }

  /// What is left of the white knob while the drop is up.
  double get solid => (1 - lift.value * 1.6).clamp(0.0, 1.0);

  @override
  LensPose get pose {
    final up = lift.value.clamp(0.0, 1.15);
    return LensPose(
      rect: shape(up),
      lift: up,
      flat: 0,
      motion: (knob.velocity.abs() / 18).clamp(0.0, 1.0),
      press: 0,
    );
  }

  @override
  void addListener(VoidCallback listener) {
    knob.addListener(listener);
    lift.addListener(listener);
  }

  @override
  void removeListener(VoidCallback listener) {
    knob.removeListener(listener);
    lift.removeListener(listener);
  }

  void dispose() {
    knob.removeListener(_landIfThere);
    lift.dispose();
    _up.dispose();
  }

  /// Whether a knob turns clear here. Where nothing may be see-through it stays
  /// solid, and only grows a little.
  static bool clearIn(BuildContext context) =>
      GlassPreferences.tierOf(context) != GlassTier.solid;

  /// A knob between [rest] and [held] around the same middle.
  static Rect grow(Offset middle, Size rest, Size held, double lift) =>
      Rect.fromCenter(
        center: middle,
        width: lerpDouble(rest.width, held.width, lift)!,
        height: lerpDouble(rest.height, held.height, lift)!,
      );
}

/// Draws the drop of [lens] over its control. Fill the control with it.
class KnobLensView extends StatelessWidget {
  const KnobLensView({
    super.key,
    required this.lens,
    required this.trackHeight,
  });

  final KnobLens lens;
  final double trackHeight;

  static final LensLook _look = LensLook(
    pill: GlassDecoration(
      fill: Colors.white,
      borderRadius: BorderRadius.circular(AppRadii.pill),
    ),
    ink: Colors.white,
    // There are no icons to colour, only the track.
    inkStrength: 0,
  );

  @override
  Widget build(BuildContext context) {
    final refracts =
        GlassPreferences.tierOf(context) == GlassTier.refractive &&
        LensProgram.drop.value != null &&
        !InsideGlass.of(context);
    return IgnorePointer(
      child: ValueListenableBuilder<bool>(
        valueListenable: lens.up,
        builder: (context, up, _) => up
            ? LiquidLens(
                motion: lens,
                look: _look,
                barHeight: trackHeight,
                refracts: refracts,
              )
            : const SizedBox.shrink(),
      ),
    );
  }
}
