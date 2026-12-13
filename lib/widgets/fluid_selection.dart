import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/widgets.dart';

import '../core/theme/app_motion.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Fluid selection
//
// The moving half of a Liquid Glass control: the lens under the selected tab,
// the thumb of a segmented control. Instead of sliding as a rigid pill, the
// edge leading the move travels first and the trailing edge follows, so the
// selection stretches toward its target like a drop of liquid, thins a little
// while stretched, and settles on a spring. Under reduced motion it moves in
// one frame.
//
// It must be a direct child of a Stack (it builds a Positioned).
// ─────────────────────────────────────────────────────────────────────────────

class FluidSelection extends StatefulWidget {
  const FluidSelection({
    super.key,
    required this.start,
    required this.width,
    required this.child,
    this.top = 0,
    this.bottom = 0,
    this.duration = const Duration(milliseconds: 460),
    this.squash = 0.16,
  });

  /// Left edge of the selected slot, in the Stack's coordinates.
  final double start;

  /// Width of the selected slot.
  final double width;

  final double top;
  final double bottom;

  /// The decoration of the moving pill (glass thumb, lens).
  final Widget child;

  final Duration duration;

  /// How much the pill thins vertically at full stretch, as a fraction of
  /// its height. 0 keeps it rigid.
  final double squash;

  @override
  State<FluidSelection> createState() => _FluidSelectionState();
}

class _FluidSelectionState extends State<FluidSelection>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(vsync: this, value: 1);

  late double _fromLeft = widget.start;
  late double _fromRight = widget.start + widget.width;
  late double _toLeft = _fromLeft;
  late double _toRight = _fromRight;

  // The leading edge reaches its target early on a firm curve; the trailing
  // edge starts a beat later on the spring, which is what stretches the pill
  // mid-flight and lets it settle with a little give.
  static const Curve _lead = Interval(0, 0.62, curve: Cubic(0.2, 0.9, 0.3, 1));
  static const Curve _trail = Interval(0.14, 1, curve: AppCurves.liquid);

  @override
  void didUpdateWidget(FluidSelection old) {
    super.didUpdateWidget(old);
    final left = widget.start;
    final right = widget.start + widget.width;
    if (left == _toLeft && right == _toRight) return;
    final (l, r) = _edges(_controller.value);
    _fromLeft = l;
    _fromRight = r;
    _toLeft = left;
    _toRight = right;
    final reduced = Motion.of(context).reduced;
    if (reduced) {
      _controller.value = 1;
    } else {
      _controller
        ..duration = widget.duration
        ..forward(from: 0);
    }
  }

  (double, double) _edges(double t) {
    final movingRight = _toLeft >= _fromLeft;
    final leftCurve = movingRight ? _trail : _lead;
    final rightCurve = movingRight ? _lead : _trail;
    return (
      lerpDouble(_fromLeft, _toLeft, leftCurve.transform(t))!,
      lerpDouble(_fromRight, _toRight, rightCurve.transform(t))!,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final (left, right) = _edges(_controller.value);
        final width = math.max(0.0, right - left);
        final rest = math.max(1.0, _toRight - _toLeft);
        final stretch = ((width - rest) / rest).clamp(0.0, 1.0);
        return Positioned(
          left: left,
          width: width,
          top: widget.top,
          bottom: widget.bottom,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final inset = constraints.maxHeight * widget.squash * stretch / 2;
              return Padding(
                padding: EdgeInsets.symmetric(vertical: inset),
                child: child,
              );
            },
          ),
        );
      },
    );
  }
}
