import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

import '../core/theme/app_motion.dart';

/// One number on a spring.
///
/// Listen to it from a painter or a render object, never from a widget that
/// rebuilds a screen. Retargeting in mid flight keeps the current speed, so an
/// interrupted movement bends toward its new target instead of stopping first.
class SpringValue extends ChangeNotifier {
  SpringValue({
    required TickerProvider vsync,
    double initial = 0,
    double tolerance = 0.001,
  }) : _target = initial,
       _tolerance = Tolerance(distance: tolerance, velocity: tolerance * 10),
       _controller = AnimationController.unbounded(
         vsync: vsync,
         value: initial,
       ) {
    _controller.addListener(notifyListeners);
  }

  final AnimationController _controller;
  final Tolerance _tolerance;
  double _target;

  double get value => _controller.value;
  double get target => _target;
  bool get isAnimating => _controller.isAnimating;

  /// Units per second, zero at rest.
  double get velocity => _controller.isAnimating ? _controller.velocity : 0;

  /// Moves without animating.
  void jumpTo(double value) {
    _target = value;
    if (_controller.isAnimating || _controller.value != value) {
      _controller.value = value;
    }
  }

  /// Springs to [target]. Pass [velocity] when a finger just let go, otherwise
  /// the speed already in the spring is kept.
  void animateTo(double target, SpringDescription spring, {double? velocity}) {
    final speed = velocity ?? this.velocity;
    if (target == _target && _controller.isAnimating && velocity == null) {
      return;
    }
    _target = target;
    if (value == target && speed == 0) {
      // Also ends a movement toward somewhere else that has yet to start.
      _controller.stop();
      return;
    }
    _controller.animateWith(
      SpringSimulation(
        spring,
        value,
        target,
        speed,
        tolerance: _tolerance,
        snapToEnd: true,
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}

/// Rebuilds a small subtree while [value] springs to a new target.
///
/// The spring version of `TweenAnimationBuilder`. Keep what it builds small and
/// pass the still part as [child]; for a painter, give it a [SpringValue].
class SpringBuilder extends StatefulWidget {
  const SpringBuilder({
    super.key,
    required this.value,
    required this.spring,
    required this.builder,
    this.from,
    this.child,
  });

  final double value;
  final SpringDescription spring;

  /// Where to start on first build. Null starts at rest on [value].
  final double? from;
  final Widget? child;
  final Widget Function(BuildContext context, double value, Widget? child)
  builder;

  @override
  State<SpringBuilder> createState() => _SpringBuilderState();
}

class _SpringBuilderState extends State<SpringBuilder>
    with SingleTickerProviderStateMixin {
  late final SpringValue _value = SpringValue(
    vsync: this,
    initial: widget.from ?? widget.value,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _follow();
  }

  @override
  void didUpdateWidget(SpringBuilder old) {
    super.didUpdateWidget(old);
    if (widget.value != old.value) _follow();
  }

  void _follow() {
    if (Motion.of(context).reduced) {
      _value.jumpTo(widget.value);
    } else {
      _value.animateTo(widget.value, widget.spring);
    }
  }

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _value,
    child: widget.child,
    builder: (context, child) => widget.builder(context, _value.value, child),
  );
}
