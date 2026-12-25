import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../core/theme/cyclecare_theme.dart';
import 'glass.dart';
import 'motion.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Indicators
//
//   ProgressRing      how far along something is
//   RangeBar          an estimate as a range on a scale, never as a point
//   SkeletonShimmer   one sweep of light shared by a page of placeholders
// ─────────────────────────────────────────────────────────────────────────────

/// A ring that springs to its value.
///
/// A null [value] draws the empty track only, and [semanticLabel] has to say
/// that nothing is known yet.
class ProgressRing extends StatefulWidget {
  const ProgressRing({
    super.key,
    required this.value,
    required this.semanticLabel,
    this.size = 96,
    this.strokeWidth = 9,
    this.color,
    this.child,
  });

  /// 0 to 1.
  final double? value;
  final String semanticLabel;
  final double size;
  final double strokeWidth;
  final Color? color;

  /// Centred inside the ring.
  final Widget? child;

  @override
  State<ProgressRing> createState() => _ProgressRingState();
}

class _ProgressRingState extends State<ProgressRing>
    with SingleTickerProviderStateMixin {
  late final SpringValue _sweep = SpringValue(vsync: this);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _follow();
  }

  @override
  void didUpdateWidget(ProgressRing old) {
    super.didUpdateWidget(old);
    _follow();
  }

  void _follow() {
    final target = (widget.value ?? 0).clamp(0.0, 1.0);
    if (Motion.of(context).reduced) {
      _sweep.jumpTo(target);
    } else {
      _sweep.animateTo(target, AppSprings.value);
    }
  }

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: widget.semanticLabel,
    excludeSemantics: true,
    child: SizedBox.square(
      dimension: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _RingPainter(
                  sweep: _sweep,
                  color: widget.color ?? context.accent.fill,
                  track: GlassTokens.well(Theme.of(context).brightness),
                  width: widget.strokeWidth,
                ),
              ),
            ),
          ),
          if (widget.child != null)
            Padding(
              padding: EdgeInsets.all(widget.strokeWidth + 4),
              // A number at 200% text scales down inside the ring instead of
              // running over it.
              child: FittedBox(fit: BoxFit.scaleDown, child: widget.child),
            ),
        ],
      ),
    ),
  );
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.sweep,
    required this.color,
    required this.track,
    required this.width,
  }) : super(repaint: sweep);

  final SpringValue sweep;
  final Color color;
  final Color track;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(width / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    canvas.drawOval(rect, paint..color = track);
    final t = sweep.value.clamp(0.0, 1.0);
    if (t < 0.002) return;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * t,
      false,
      paint..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.color != color || old.track != track || old.width != width;
}

/// A range on a scale: "between the 14th and the 18th, most likely the 16th".
///
/// Positions run from 0 to 1 along the scale, so the caller does the date
/// arithmetic. The labels are part of the picture, and [semanticLabel] says the
/// whole thing in words.
class RangeBar extends StatelessWidget {
  const RangeBar({
    super.key,
    required this.start,
    required this.end,
    required this.semanticLabel,
    this.likely,
    this.marker,
    this.startLabel,
    this.endLabel,
    this.color,
    this.estimated = true,
  });

  final double start;
  final double end;

  /// The most likely point inside the range.
  final double? likely;

  /// Where today is.
  final double? marker;
  final String? startLabel;
  final String? endLabel;
  final String semanticLabel;
  final Color? color;

  /// Estimates are drawn as an outlined wash, records as a solid bar: the same
  /// rule the calendar follows.
  final bool estimated;

  @override
  Widget build(BuildContext context) {
    final caption = AppTextStyles.footnote.copyWith(color: context.mutedColor);
    return Semantics(
      container: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          CustomPaint(
            size: const Size(double.infinity, 30),
            painter: _RangePainter(
              start: start.clamp(0.0, 1.0),
              end: end.clamp(0.0, 1.0),
              likely: likely?.clamp(0.0, 1.0),
              marker: marker?.clamp(0.0, 1.0),
              color: color ?? context.accent.fill,
              track: GlassTokens.well(Theme.of(context).brightness),
              ink: context.inkColor,
              paper: context.cardColor,
              estimated: estimated,
              direction: Directionality.of(context),
            ),
          ),
          if (startLabel != null || endLabel != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: AppSpacing.md,
                children: [
                  Text(startLabel ?? '', style: caption),
                  Text(endLabel ?? '', style: caption),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _RangePainter extends CustomPainter {
  const _RangePainter({
    required this.start,
    required this.end,
    required this.likely,
    required this.marker,
    required this.color,
    required this.track,
    required this.ink,
    required this.paper,
    required this.estimated,
    required this.direction,
  });

  final double start;
  final double end;
  final double? likely;
  final double? marker;
  final Color color;
  final Color track;
  final Color ink;
  final Color paper;
  final bool estimated;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    if (direction == TextDirection.rtl) {
      canvas
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    final y = size.height / 2;
    const inset = 8.0;
    double at(double t) => inset + (size.width - inset * 2) * t;
    canvas.drawRRect(
      RRect.fromLTRBR(0, y - 3, size.width, y + 3, const Radius.circular(3)),
      Paint()..color = track,
    );
    // A one-day range is still wide enough to see.
    final from = at(math.min(start, end)) - 7;
    final to = at(math.max(start, end)) + 7;
    final band = RRect.fromLTRBR(
      from,
      y - 9,
      to,
      y + 9,
      const Radius.circular(9),
    );
    canvas
      ..drawRRect(band, Paint()..color = paper)
      ..drawRRect(
        band,
        Paint()..color = color.withValues(alpha: estimated ? 0.24 : 1),
      );
    if (estimated) {
      canvas.drawRRect(
        band.deflate(0.75),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = color,
      );
    }
    final likely = this.likely;
    if (likely != null) {
      canvas.drawCircle(
        Offset(at(likely), y),
        4.5,
        Paint()..color = estimated ? color : paper,
      );
    }
    final marker = this.marker;
    if (marker != null) {
      final line = Rect.fromCenter(
        center: Offset(at(marker), y),
        width: 3,
        height: size.height,
      );
      canvas
        ..drawRRect(
          RRect.fromRectAndRadius(line.inflate(1.5), const Radius.circular(3)),
          Paint()..color = paper,
        )
        ..drawRRect(
          RRect.fromRectAndRadius(line, const Radius.circular(2)),
          Paint()..color = ink,
        );
    }
  }

  @override
  bool shouldRepaint(_RangePainter old) =>
      old.start != start ||
      old.end != end ||
      old.likely != likely ||
      old.marker != marker ||
      old.color != color ||
      old.track != track ||
      old.ink != ink ||
      old.paper != paper ||
      old.estimated != estimated ||
      old.direction != direction;
}

/// Shares one sweep of light between every [ShimmerBlock] (and so every
/// `LoadingSkeleton`) beneath it, so a page of placeholders shines as a page.
///
/// Honours reduced motion: the blocks are still and flat. Drawn with a gradient
/// inside each block, so it needs no mask layer.
class SkeletonShimmer extends StatefulWidget {
  const SkeletonShimmer({super.key, required this.child, this.animate = true});

  final Widget child;
  final bool animate;

  static Animation<double>? _sweepOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ShimmerScope>()?.sweep;

  @override
  State<SkeletonShimmer> createState() => _SkeletonShimmerState();
}

class _SkeletonShimmerState extends State<SkeletonShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _sweep = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );
  bool _runs = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(SkeletonShimmer old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    // Inside another shimmer, the outer sweep is the one everything follows.
    _runs =
        widget.animate &&
        !Motion.of(context).reduced &&
        SkeletonShimmer._sweepOf(context) == null;
    if (_runs && !_sweep.isAnimating) {
      _sweep.repeat();
    } else if (!_runs) {
      _sweep.stop();
    }
  }

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _runs ? _ShimmerScope(sweep: _sweep, child: widget.child) : widget.child;
}

class _ShimmerScope extends InheritedWidget {
  const _ShimmerScope({required this.sweep, required super.child});

  final Animation<double> sweep;

  @override
  bool updateShouldNotify(_ShimmerScope old) => old.sweep != sweep;
}

/// One placeholder shape. Shines inside a [SkeletonShimmer], still outside one.
class ShimmerBlock extends StatelessWidget {
  const ShimmerBlock({
    super.key,
    this.width,
    this.height = 14,
    this.radius = 7,
    this.circle = false,
  });

  final double? width;
  final double height;
  final double radius;
  final bool circle;

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    return RepaintBoundary(
      child: CustomPaint(
        size: Size(width ?? double.infinity, height),
        painter: _ShimmerPainter(
          sweep: SkeletonShimmer._sweepOf(context),
          base: GlassTokens.well(Theme.of(context).brightness),
          shine: Colors.white.withValues(alpha: dark ? 0.10 : 0.62),
          radius: circle ? height / 2 : radius,
        ),
        child: SizedBox(width: width, height: height),
      ),
    );
  }
}

class _ShimmerPainter extends CustomPainter {
  const _ShimmerPainter({
    required this.sweep,
    required this.base,
    required this.shine,
    required this.radius,
  }) : super(repaint: sweep);

  final Animation<double>? sweep;
  final Color base;
  final Color shine;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final block = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    canvas.drawRRect(block, Paint()..color = base);
    final sweep = this.sweep;
    if (sweep == null) return;
    // A band 180 wide crossing 420 points, whatever the block's own width, so
    // short and long lines light up together.
    final x = -180 + 600 * Curves.easeInOut.transform(sweep.value);
    canvas.drawRRect(
      block,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(x, 0),
          Offset(x + 180, 36),
          <Color>[
            shine.withValues(alpha: 0),
            shine,
            shine.withValues(alpha: 0),
          ],
          const <double>[0, 0.5, 1],
        ),
    );
  }

  @override
  bool shouldRepaint(_ShimmerPainter old) =>
      old.sweep != sweep ||
      old.base != base ||
      old.shine != shine ||
      old.radius != radius;
}
