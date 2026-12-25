import 'package:flutter/rendering.dart';

/// The one shape a glass surface's fill, rim and shadow all share.
///
/// Corners are continuous (a rounded superellipse) wherever that can be told
/// apart. A capsule or a circle is already continuous and a very small radius
/// gains nothing, so those stay plain rounded rectangles.
class GlassOutline {
  GlassOutline(this.rect, this.radius, this.shape) {
    if (shape == BoxShape.circle) return;
    final limit = rect.shortestSide / 2;
    final largest = largestRadius(radius);
    final capsule = largest >= limit - 0.5;
    if (largest >= 10 && !capsule) {
      squircle = radius.toRSuperellipse(rect);
    }
    rrect = radius.toRRect(rect);
  }

  final Rect rect;
  final BorderRadius radius;
  final BoxShape shape;
  RRect? rrect;
  RSuperellipse? squircle;

  static double largestRadius(BorderRadius radius) => [
    radius.topLeft.x,
    radius.topRight.x,
    radius.bottomLeft.x,
    radius.bottomRight.x,
  ].reduce((a, b) => a > b ? a : b);

  void draw(Canvas canvas, Paint paint) {
    if (shape == BoxShape.circle) {
      canvas.drawOval(_circleRect, paint);
    } else if (squircle != null) {
      canvas.drawRSuperellipse(squircle!, paint);
    } else {
      canvas.drawRRect(rrect!, paint);
    }
  }

  Rect get _circleRect =>
      Rect.fromCircle(center: rect.center, radius: rect.shortestSide / 2);

  void addTo(Path path) {
    if (shape == BoxShape.circle) {
      path.addOval(_circleRect);
    } else if (squircle != null) {
      path.addRSuperellipse(squircle!);
    } else {
      path.addRRect(rrect!);
    }
  }

  GlassOutline deflate(double delta) => GlassOutline(
    rect.deflate(delta),
    BorderRadius.only(
      topLeft: _shrink(radius.topLeft, delta),
      topRight: _shrink(radius.topRight, delta),
      bottomLeft: _shrink(radius.bottomLeft, delta),
      bottomRight: _shrink(radius.bottomRight, delta),
    ),
    shape,
  );

  static Radius _shrink(Radius r, double delta) => Radius.elliptical(
    (r.x - delta).clamp(0.0, double.infinity),
    (r.y - delta).clamp(0.0, double.infinity),
  );
}
