import 'dart:async';

import 'package:flutter/material.dart';

import '../core/theme/app_motion.dart';

export 'spring_press.dart' show Pressable, SpringPressable;
export 'spring_value.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Motion primitives
//
// Presses live in `spring_press.dart`. This file holds the entrances and the
// swaps: movement that nobody is holding, so it can run on a curve.
// ─────────────────────────────────────────────────────────────────────────────

/// Fades and lifts a widget into place on first build.
class Reveal extends StatefulWidget {
  const Reveal({
    super.key,
    required this.child,
    this.index = 0,
    this.duration,
    this.offsetY = 14,
    this.scaleFrom = 0.98,
    this.enabled = true,
  });

  final Widget child;

  /// Position in the cascade. Delay is [index] × [AppDurations.staggerStep],
  /// capped so long lists never leave the last item visibly waiting.
  final int index;

  final Duration? duration;
  final double offsetY;
  final double scaleFrom;

  /// Set false to render at rest immediately.
  final bool enabled;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _eased = CurvedAnimation(
    parent: _controller,
    curve: AppCurves.out,
  );
  Timer? _delay;
  bool _scheduled = false;
  bool? _reduced;

  static const _maxStaggerSlots = 8;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration ?? AppDurations.normal,
      value: widget.enabled ? 0 : 1,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _configureMotion();
  }

  @override
  void didUpdateWidget(Reveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    final configurationChanged = oldWidget.enabled != widget.enabled ||
        oldWidget.index != widget.index ||
        oldWidget.duration != widget.duration;
    if (!configurationChanged) return;

    _delay?.cancel();
    _delay = null;
    _scheduled = false;
    _controller.value = widget.enabled ? 0 : 1;
    _configureMotion();
  }

  void _configureMotion() {
    final motion = Motion.of(context);
    _controller.duration = motion(widget.duration ?? AppDurations.normal);

    if (!widget.enabled) {
      _delay?.cancel();
      _controller.value = 1;
      _scheduled = true;
      _reduced = motion.reduced;
      return;
    }

    // If reduce-motion is enabled while a stagger is waiting, release it
    // immediately rather than preserving a decorative delay.
    if (_scheduled) {
      if (motion.reduced && _reduced != true && _delay?.isActive == true) {
        _delay?.cancel();
        _delay = null;
        _controller.forward();
      }
      _reduced = motion.reduced;
      return;
    }

    _scheduled = true;
    _reduced = motion.reduced;
    final slots = widget.index.clamp(0, _maxStaggerSlots);
    final delay = motion.delay(AppDurations.staggerStep * slots);
    if (delay == Duration.zero) {
      _controller.forward();
      return;
    }

    _delay = Timer(delay, () {
      _delay = null;
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _delay?.cancel();
    _eased.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);

    if (motion.reduced) {
      return FadeTransition(opacity: _eased, child: widget.child);
    }

    // Opacity and transform only, both applied while compositing: the child is
    // neither rebuilt nor laid out again on the way in.
    return FadeTransition(
      opacity: _eased,
      child: MatrixTransition(
        animation: _eased,
        onTransform: (t) {
          final scale = widget.scaleFrom + (1 - widget.scaleFrom) * t;
          return Matrix4.identity()
            ..translateByDouble(0, widget.offsetY * (1 - t), 0, 1)
            ..scaleByDouble(scale, scale, 1, 1);
        },
        child: widget.child,
      ),
    );
  }
}

/// Cross-fades between two children with a subtle scale handover.
class BlurSwap extends StatelessWidget {
  const BlurSwap({
    super.key,
    required this.child,
    this.duration,
  });

  final Widget child;
  final Duration? duration;

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    return AnimatedSwitcher(
      duration: motion(duration ?? AppDurations.fast),
      switchInCurve: AppCurves.out,
      switchOutCurve: AppCurves.out,
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.center,
        children: [...previous, if (current != null) current],
      ),
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: motion.reduced
            ? child
            : ScaleTransition(
                scale: Tween<double>(begin: 0.96, end: 1).animate(animation),
                child: child,
              ),
      ),
      child: child,
    );
  }
}

/// Animates a number toward its new value instead of hard-cutting.
class AnimatedCount extends StatelessWidget {
  const AnimatedCount({
    super.key,
    required this.value,
    this.style,
    this.duration,
    this.suffix,
  });

  final int value;
  final TextStyle? style;
  final Duration? duration;
  final String? suffix;

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: value.toDouble()),
      duration: motion(duration ?? AppDurations.normal),
      curve: AppCurves.inOut,
      builder: (context, animated, _) => Text(
        '${animated.round()}${suffix ?? ''}',
        style: style,
      ),
    );
  }
}
