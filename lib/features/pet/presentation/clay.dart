import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

/// Soft clay shading for shapes drawn in code: lit from the upper left, a
/// little darker where it turns away. Matches the rendered artwork it stands
/// beside, or in for.
extension ClayColor on Color {
  Color lighter(double t) => Color.lerp(this, const Color(0xfffff8ec), t)!;
  Color darker(double t) => Color.lerp(this, const Color(0xff3b2f3f), t)!;
}

void clay(Canvas canvas, Path path, Color color) {
  final b = path.getBounds();
  canvas.drawPath(
    path,
    Paint()
      ..isAntiAlias = true
      ..shader = ui.Gradient.radial(
        Offset(b.left + b.width * .34, b.top + b.height * .26),
        b.longestSide * .92 + .01,
        [color.lighter(.26), color, color.darker(.2)],
        const [0, .46, 1],
      ),
  );
}

void clayBall(Canvas canvas, Offset c, double r, Color color) =>
    clay(canvas, Path()..addOval(Rect.fromCircle(center: c, radius: r)), color);

/// A leaf from [from] to [to], [width] across at its widest.
void clayLeaf(Canvas canvas, Offset from, Offset to, double width, Color c) {
  final d = to - from;
  if (d.distance == 0) return;
  final n = Offset(-d.dy, d.dx) / d.distance * width;
  final mid = from + d * .45;
  clay(
    canvas,
    Path()
      ..moveTo(from.dx, from.dy)
      ..quadraticBezierTo(mid.dx + n.dx, mid.dy + n.dy, to.dx, to.dy)
      ..quadraticBezierTo(mid.dx - n.dx, mid.dy - n.dy, from.dx, from.dy),
    c,
  );
}

void clayStem(Canvas canvas, List<Offset> through, double width, Color c) {
  final path = Path()..moveTo(through.first.dx, through.first.dy);
  if (through.length == 3) {
    path.quadraticBezierTo(
      through[1].dx,
      through[1].dy,
      through[2].dx,
      through[2].dy,
    );
  } else {
    for (final p in through.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
  }
  canvas.drawPath(
    path,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..color = c,
  );
}
