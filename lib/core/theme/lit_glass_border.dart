import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// A continuous-corner (squircle) outline whose edge is lit from the
/// top-left, for Material surfaces the theme styles as glass: dialogs, menus,
/// toasts, date and time pickers.
///
/// A uniform hairline reads as a stroke drawn around a shape; a rim that is
/// bright where the edge faces the light and fades along the shaded sides
/// reads as the edge of a pane — the same rule `GlassDecoration` paints for
/// widgets the app draws itself.
class LitGlassBorder extends OutlinedBorder {
  const LitGlassBorder({
    required this.borderRadius,
    required this.rimTop,
    required this.rimBottom,
    this.width = 0.8,
  }) : super(side: BorderSide.none);

  final BorderRadius borderRadius;
  final Color rimTop;
  final Color rimBottom;
  final double width;

  RoundedSuperellipseBorder get _shape =>
      RoundedSuperellipseBorder(borderRadius: borderRadius);

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      _shape.getInnerPath(rect, textDirection: textDirection);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) =>
      _shape.getOuterPath(rect, textDirection: textDirection);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (width <= 0 || rect.isEmpty) return;
    final side = Color.lerp(rimBottom, rimTop, 0.2)!;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..shader = ui.Gradient.sweep(
        rect.center,
        <Color>[
          side,
          Color.lerp(rimBottom, rimTop, 0.42)!,
          rimBottom,
          rimBottom,
          Color.lerp(rimBottom, rimTop, 0.55)!,
          rimTop,
          Color.lerp(rimTop, side, 0.3)!,
          side,
        ],
        const <double>[0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.8, 1],
      );
    canvas.drawPath(
      _shape.getOuterPath(rect.deflate(width / 2), textDirection: textDirection),
      paint,
    );
  }

  @override
  ShapeBorder scale(double t) => LitGlassBorder(
        borderRadius: borderRadius * t,
        rimTop: rimTop,
        rimBottom: rimBottom,
        width: width * t,
      );

  @override
  OutlinedBorder copyWith({BorderSide? side}) => this;

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) => a is LitGlassBorder
      ? LitGlassBorder(
          borderRadius: BorderRadius.lerp(a.borderRadius, borderRadius, t)!,
          rimTop: Color.lerp(a.rimTop, rimTop, t)!,
          rimBottom: Color.lerp(a.rimBottom, rimBottom, t)!,
          width: ui.lerpDouble(a.width, width, t)!,
        )
      : super.lerpFrom(a, t);

  @override
  bool operator ==(Object other) =>
      other is LitGlassBorder &&
      other.borderRadius == borderRadius &&
      other.rimTop == rimTop &&
      other.rimBottom == rimBottom &&
      other.width == width;

  @override
  int get hashCode => Object.hash(borderRadius, rimTop, rimBottom, width);
}
