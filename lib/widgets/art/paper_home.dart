part of 'paper_art.dart';

// Home, for two: things around a sofa and a kitchen table.

/// Two mugs that share their steam.
void _twoCups(_Paper p) {
  final k = p.ink;
  p
    ..disc(0, -52, 38, k.far, lift: 0)
    ..star(-46, -76, 4, k.main)
    ..star(47, -82, 3.4, k.warm)
    ..hill(-15, 1.2, .4, k.near)
    ..oval(0, -9, 118, 14, k.main, lift: 0);
  void mug(double x, double s, Color cup, Color mark) {
    p.line(
      Path()..addOval(Rect.fromCenter(center: Offset(x + s * 21, -30), width: 20, height: 20)),
      cup,
      6,
    );
    p.cut(
      Path()
        ..moveTo(x - 20, -50)
        ..lineTo(x + 20, -50)
        ..lineTo(x + 18.5, -16)
        ..quadraticBezierTo(x + 17, -9, x + 9, -9)
        ..lineTo(x - 9, -9)
        ..quadraticBezierTo(x - 17, -9, x - 18.5, -16)
        ..close(),
      cup,
    );
    p
      ..oval(x, -50, 40, 9, cup, lift: 0)
      ..oval(x, -49.6, 34, 6, k.warmDeep, lift: 0)
      ..heart(x, -29, 7, mark, lift: 0);
  }

  mug(-25, -1, k.warm, k.paper);
  mug(25, 1, k.paper, k.main);
  // The steam of one leans to the other.
  for (final s in const [-1.0, 1.0]) {
    p.line(
      Path()
        ..moveTo(s * 25, -58)
        ..cubicTo(s * 33, -68, s * 12, -72, s * 6, -84),
      k.paper,
      2.8,
    );
  }
  p.heart(0, -92, 5.5, k.main, lift: 0);
}

/// A sofa with room for two, a lamp on.
void _sofa(_Paper p) {
  final k = p.ink;
  p
    ..disc(44, -70, 26, k.far, lift: 0)
    ..disc(-20, -52, 34, k.far, lift: 0)
    ..hill(-9, 1, .2, k.near);
  // The lamp behind it.
  p
    ..slab(46, -66, 48.4, -8, 1, k.deep, lift: 0)
    ..oval(47.2, -7, 20, 5, k.deep, lift: 0)
    ..cut(
      Path()
        ..moveTo(39, -86)
        ..lineTo(55.5, -86)
        ..lineTo(61, -65)
        ..lineTo(33.5, -65)
        ..close(),
      k.warm,
    );
  p
    ..slab(-42, -6, -37, 0, 1.5, k.deep, lift: 0)
    ..slab(24, -6, 29, 0, 1.5, k.deep, lift: 0)
    ..slab(-46, -58, 33, -14, 13, k.main)
    ..slab(-7.4, -54, -5.8, -28, .8, k.deep, lift: 0)
    ..slab(-44, -31, 31, -8, 5, k.main)
    ..slab(-7.4, -30, -5.8, -18, .8, k.deep, lift: 0)
    ..slab(-55, -43, -38, -5, 8, k.main)
    ..slab(25, -43, 42, -5, 8, k.main);
  // One cushion each.
  p.canvas
    ..save()
    ..translate(-25, -38)
    ..rotate(-.16);
  p.slab(-11, -11, 11, 10, 5, k.paper);
  p.heart(0, -1, 4.6, k.main, lift: 0);
  p.canvas
    ..restore()
    ..save()
    ..translate(12, -38)
    ..rotate(.18);
  p.slab(-11, -11, 11, 10, 5, k.warm);
  p.canvas.restore();
  // A blanket over the arm.
  p.cut(
    Path()
      ..moveTo(23, -44)
      ..quadraticBezierTo(33, -49, 43, -43)
      ..lineTo(44, -17)
      ..quadraticBezierTo(34, -13, 24, -18)
      ..close(),
    k.paper,
  );
  for (final y in const [-37.0, -30.0, -23.0]) {
    p.line(
      Path()
        ..moveTo(25.5, y)
        ..quadraticBezierTo(34, y + 3, 42, y + .6),
      k.near,
      1.7,
    );
  }
}

/// Clean washing in a basket, and a shirt on the line.
void _laundry(_Paper p) {
  final k = p.ink;
  p
    ..disc(-6, -54, 36, k.far, lift: 0)
    ..line(
      Path()
        ..moveTo(-p.half, -88)
        ..quadraticBezierTo(0, -78, p.half, -90),
      k.deep,
      1.4,
    )
    // A shirt.
    ..cut(
      Path()
        ..moveTo(18, -83.5)
        ..quadraticBezierTo(28, -77, 38, -84.5)
        ..lineTo(52, -74)
        ..lineTo(46, -65)
        ..lineTo(40, -69)
        ..lineTo(40, -46)
        ..lineTo(17, -46)
        ..lineTo(17, -68)
        ..lineTo(11, -64)
        ..lineTo(5, -73)
        ..close(),
      k.paper,
    )
    // A sock, and its pair behind it.
    ..cut(
      Path()
        ..moveTo(-42, -86)
        ..lineTo(-33, -85)
        ..lineTo(-33.5, -70)
        ..quadraticBezierTo(-34, -62, -43, -61)
        ..quadraticBezierTo(-51, -61, -49, -67)
        ..lineTo(-42, -71)
        ..close(),
      k.warm,
    );
  for (final x in const [18.0, 38.0, -37.5]) {
    p.slab(x - 1.4, -89, x + 1.4, -80, 1, k.main, lift: 0);
  }
  p.hill(-11, 1.2, 0, k.near);
  // What is folded, then the basket in front of it.
  for (final (x, y, r, c) in [
    (-24.0, -38.0, 13.0, k.paper),
    (-4.0, -43.0, 14.0, k.warm),
    (15.0, -38.0, 12.0, k.leaf),
  ]) {
    p.disc(x, y, r, c);
  }
  p.cut(
    Path()
      ..moveTo(-40, -36)
      ..lineTo(32, -36)
      ..lineTo(26, -8)
      ..quadraticBezierTo(25, -4, 20, -4)
      ..lineTo(-28, -4)
      ..quadraticBezierTo(-33, -4, -34, -8)
      ..close(),
    k.main,
  );
  p.slab(-43, -39, 35, -32, 3.5, k.main);
  for (var x = -28.0; x <= 21; x += 10) {
    p.line(
      Path()
        ..moveTo(x, -25)
        ..lineTo(x * .9 - .4, -11),
      k.near,
      2.6,
    );
  }
}
