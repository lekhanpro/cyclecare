part of 'paper_art.dart';

/// A mug with its handle to one side ([s] is -1 or 1) and its base on [y].
void _mug(_Paper p, double x, double y, double s, Color body, Color mark) {
  final k = p.ink;
  p.line(
    Path()..addOval(
      Rect.fromCenter(
        center: Offset(x + s * 19, y - 18),
        width: 17,
        height: 19,
      ),
    ),
    body,
    5,
  );
  p.cut(
    Path()
      ..moveTo(x - 18, y - 36)
      ..lineTo(x + 18, y - 36)
      ..lineTo(x + 17, y - 7)
      ..quadraticBezierTo(x + 16, y, x + 9, y)
      ..lineTo(x - 9, y)
      ..quadraticBezierTo(x - 16, y, x - 17, y - 7)
      ..close(),
    body,
  );
  p
    ..oval(x, y - 36, 36, 8, body, lift: 0)
    ..oval(x, y - 35.6, 30, 5.4, k.warmDeep, lift: 0)
    ..slab(x - 17.6, y - 21, x + 17.6, y - 16, 0, mark, lift: 0);
}

/// Two mugs whose steam meets.
void _twoMugs(_Paper p) {
  final k = p.ink;
  p
    ..disc(0, -56, 40, k.far, lift: 0)
    ..hill(-12, 1, 0, k.near)
    ..oval(0, -9, 104, 13, k.main, lift: 1);
  _mug(p, -24, -10, -1, k.paper, k.main);
  _mug(p, 24, -10, 1, k.warm, k.paper);
  for (final s in const [-1.0, 1.0]) {
    p.line(
      Path()
        ..moveTo(s * 22, -53)
        ..cubicTo(s * 34, -66, s * 26, -86, s * 12, -86)
        ..cubicTo(s * 5, -86, s * 1, -81, 0, -76),
      k.paper,
      3,
    );
  }
  if (p.wide) {
    p
      ..sprig(-p.half + 26, -10, 44, -8, k.leaf, size: 13)
      ..sprig(-p.half + 42, -8, 26, 6, k.main, pairs: 2, size: 11)
      ..oval(p.half - 30, -8, 36, 7, k.paper)
      ..disc(p.half - 37, -15, 8, k.main)
      ..disc(p.half - 25, -17, 9, k.main)
      ..disc(p.half - 28, -20, 1.4, k.deep, lift: 0)
      ..disc(p.half - 22, -16, 1.4, k.deep, lift: 0)
      ..disc(p.half - 39, -16, 1.3, k.deep, lift: 0);
  }
}

/// Three cards from a deck, fanned out.
void _cardFan(_Paper p) {
  final k = p.ink;
  p
    ..disc(0, -48, 40, k.far, lift: 0)
    ..hill(-9, 1, .6, k.near);
  void card(double turn, Color face, void Function() mark) {
    p.canvas
      ..save()
      ..translate(0, 14)
      ..rotate(turn);
    p
      ..slab(-21, -92, 21, -32, 6, face)
      ..slab(
        -17.5,
        -88.500,
        17.5,
        -35.5,
        4,
        k.far.withValues(alpha: .35),
        lift: 0,
      );
    mark();
    p.canvas.restore();
  }

  card(-.50, k.main, () => p.star(0, -62, 11, k.paper));
  card(
    .50,
    k.warm,
    () => p.leaf(-7, -53, -.9, 24, k.paper, plump: .36, lift: 0),
  );
  card(0, k.paper, () => p.heart(0, -62, 11, k.main, lift: 0));
}

/// One card open, one still face down.
void _hiddenCard(_Paper p) {
  final k = p.ink;
  p
    ..disc(6, -52, 38, k.far, lift: 0)
    ..hill(-11, 1, 0, k.near);
  p.canvas
    ..save()
    ..translate(-22, -10)
    ..rotate(-.10);
  p
    ..slab(-20, -58, 20, 0, 6, k.paper)
    ..disc(0, -32, 8, k.warm, lift: 0);
  for (var i = 0; i < 8; i++) {
    final a = i * _pi / 4;
    p.line(
      Path()
        ..moveTo(math.cos(a) * 11, -32 + math.sin(a) * 11)
        ..lineTo(math.cos(a) * 14.5, -32 + math.sin(a) * 14.5),
      k.warm,
      2.4,
    );
  }
  p.slab(-10, -12, 10, -8.6, 1.7, k.near, lift: 0);
  p.canvas
    ..restore()
    ..save()
    ..translate(24, -9)
    ..rotate(.12);
  p.slab(-20, -58, 20, 0, 6, k.main);
  p.canvas
    ..save()
    ..clipRRect(
      RRect.fromLTRBR(-16.5, -54.5, 16.5, -3.5, const Radius.circular(4)),
    );
  for (var row = 0; row < 7; row++) {
    for (var col = 0; col < 4; col++) {
      p.disc(
        -15 + col * 10.0 + (row.isOdd ? 5 : 0),
        -51 + row * 8.0,
        2.3,
        k.paper.withValues(alpha: .7),
        lift: 0,
      );
    }
  }
  p.canvas
    ..restore()
    ..restore();
}

/// A house with one window lit, and a string of lights.
void _lightsOut(_Paper p) {
  final k = p.ink;
  p
    ..disc(34, -80, 10, k.paper, lift: 0)
    ..star(-8, -92, 3, k.warm)
    ..star(-52, -58, 3, k.main)
    ..hill(-26, 6, .4, k.near);
  // The house.
  p
    ..slab(16, -72, 23, -54, 1.5, k.deep)
    ..slab(-26, -46, 28, -10, 2, k.paper)
    ..cut(
      Path()
        ..moveTo(-34, -44)
        ..lineTo(1, -70)
        ..lineTo(36, -44)
        ..close(),
      k.main,
    )
    ..slab(-19, -36, -3, -20, 2, k.warm, lift: 0)
    ..line(
      Path()
        ..moveTo(-11, -36)
        ..lineTo(-11, -20)
        ..moveTo(-19, -28)
        ..lineTo(-3, -28),
      k.paper,
      1.8,
    )
    ..slab(8, -34, 20, -9, 5, k.deep, lift: 0)
    ..disc(17, -21, 1.2, k.warm, lift: 0)
    ..hill(-9, 3, 2.4, k.main);
  final wire = Path()..moveTo(-p.half - 2, -74);
  wire.quadraticBezierTo(-p.half * .55, -48, -30, -53);
  p.line(wire, k.deep, 1.2);
  Offset at(double t) {
    final a = Offset(-p.half - 2, -74),
        b = Offset(-p.half * .55, -48),
        c = const Offset(-30, -53);
    return a * ((1 - t) * (1 - t)) + b * (2 * t * (1 - t)) + c * (t * t);
  }

  final lights = p.wide ? 6 : 3;
  for (var i = 0; i < lights; i++) {
    final o = at((i + .6) / lights);
    p.disc(o.dx, o.dy + 4, 3.2, i.isEven ? k.warm : k.paper, lift: .6);
  }
  if (p.wide) {
    for (final (x, r) in [(p.half - 26, 13.0), (p.half - 48, 9.0)]) {
      p
        ..line(
          Path()
            ..moveTo(x, -10)
            ..lineTo(x, -26),
          k.deep,
          2.2,
        )
        ..disc(x, -30, r, k.leaf);
    }
  }
}

/// Two rounds that overlap, with rings going out from them.
void _twoCircles(_Paper p) {
  final k = p.ink;
  Paint ring(double a) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2
    ..color = k.near.withValues(alpha: a);
  for (final (r, a) in const [(38.0, .8), (50.0, .5), (62.0, .25)]) {
    p.canvas
      ..drawCircle(const Offset(-15, -46), r, ring(a))
      ..drawCircle(const Offset(15, -46), r, ring(a));
  }
  p
    ..disc(-15, -46, 27, k.main)
    ..disc(15, -46, 27, k.warm);
  p.canvas.drawPath(
    Path.combine(
      PathOperation.intersect,
      Path()
        ..addOval(Rect.fromCircle(center: const Offset(-15, -46), radius: 27)),
      Path()
        ..addOval(Rect.fromCircle(center: const Offset(15, -46), radius: 27)),
    ),
    Paint()..color = k.paper,
  );
  p.heart(0, -46, 7, k.main, lift: 0);
}

/// Two armchairs turned to each other under a lamp.
void _twoChairs(_Paper p) {
  final k = p.ink;
  p
    ..disc(0, -62, 34, k.far, lift: 0)
    ..hill(-13, 0, 0, k.near)
    ..oval(0, -9, 112, 13, k.far, lift: 0)
    ..line(
      Path()
        ..moveTo(0, -10)
        ..lineTo(0, -70),
      k.deep,
      2.6,
    )
    ..oval(0, -9, 20, 5, k.deep, lift: 0)
    ..cut(
      Path()
        ..moveTo(-8, -90)
        ..lineTo(8, -90)
        ..lineTo(17, -69)
        ..lineTo(-17, -69)
        ..close(),
      k.warm,
    );
  for (final (s, body, pad) in [
    (-1.0, k.main, k.paper),
    (1.0, k.warm, k.main),
  ]) {
    Path mirror(Path path) =>
        path.transform((Matrix4.identity()..scaleByDouble(s, 1, 1, 1)).storage);
    // Back, seat, then the arm nearest.
    p
      ..cut(
        mirror(
          Path()
            ..moveTo(52, -10)
            ..lineTo(58, -48)
            ..quadraticBezierTo(59, -59, 50, -59)
            ..quadraticBezierTo(42, -59, 41, -50)
            ..lineTo(38, -28)
            ..lineTo(18, -28)
            ..quadraticBezierTo(14, -28, 14, -23)
            ..lineTo(14, -10)
            ..close(),
        ),
        body,
      )
      ..cut(
        mirror(
          Path()
            ..moveTo(40, -44)
            ..lineTo(34, -29)
            ..lineTo(24, -31)
            ..lineTo(30, -46)
            ..close(),
        ),
        pad,
        lift: 1,
      )
      ..cut(
        mirror(
          Path()..addRRect(
            RRect.fromLTRBR(17, -27, 53, -12, const Radius.circular(6)),
          ),
        ),
        Color.lerp(body, k.deep, .22)!,
        lift: 0,
      )
      ..line(
        mirror(
          Path()
            ..moveTo(19, -10)
            ..lineTo(18, -4)
            ..moveTo(49, -10)
            ..lineTo(51, -4),
        ),
        k.deep,
        2.6,
      );
  }
}

/// Rolled towels, a warm stone or two and a leaf.
void _warmTowels(_Paper p) {
  final k = p.ink;
  p
    ..disc(4, -50, 38, k.far, lift: 0)
    ..steam(-20, -58, 24, k.paper)
    ..steam(2, -66, 26, k.paper)
    ..steam(24, -58, 24, k.paper)
    ..hill(-9, 1, 0, k.near);
  void roll(double x, double y, Color c, Color line) {
    p
      ..slab(x - 15, y - 13, x + 15, y + 13, 13, c)
      ..disc(x, y, 13, c, lift: 0);
    p.line(
      Path()
        ..moveTo(x + 8, y + 1)
        ..arcToPoint(Offset(x - 7, y), radius: const Radius.circular(7.5))
        ..arcToPoint(Offset(x + 4, y - 1), radius: const Radius.circular(5.5))
        ..arcToPoint(Offset(x - 2, y), radius: const Radius.circular(3)),
      line,
      1.8,
    );
  }

  roll(-17, -21, k.main, k.paper);
  roll(17, -21, k.paper, k.near);
  roll(0, -44, k.warm, k.paper);
  p
    ..leaf(34, -9, -.7, 22, k.leaf)
    ..leaf(34, -9, -1.5, 18, k.leaf)
    ..oval(-47, -10, 20, 10, k.deep)
    ..oval(-46, -18, 13, 7, k.near);
}

/// A box with its lid off and paper in it.
void _keepsakes(_Paper p) {
  final k = p.ink;
  p
    ..disc(0, -54, 38, k.far, lift: 0)
    ..hill(-9, 1, 0, k.near);
  p.canvas
    ..save()
    ..translate(-13, -34)
    ..rotate(-.18);
  p
    ..slab(-14, -34, 14, 8, 3, k.paper)
    ..heart(0, -20, 7, k.main, lift: 0);
  p.canvas
    ..restore()
    ..save()
    ..translate(15, -34)
    ..rotate(.16);
  p.slab(-13, -28, 13, 8, 3, k.warm);
  for (final (y, w) in const [(-20.0, 8.0), (-13.5, 8.0), (-7.0, 3.0)]) {
    p.line(
      Path()
        ..moveTo(-8, y)
        ..lineTo(w, y),
      k.paper,
      2.2,
    );
  }
  p.canvas.restore();
  p
    ..slab(-40, -36, 40, -6, 5, k.main)
    ..slab(-44, -40, 44, -31, 4, k.deep)
    ..slab(-7, -40, 7, -22, 3, k.warm, lift: 1)
    // The lid, leaning on it.
    ..cut(
      Path()
        ..moveTo(46, -5)
        ..lineTo(58, -40)
        ..lineTo(64, -38)
        ..lineTo(53, -4)
        ..close(),
      k.deep,
    )
    ..sprig(-54, -7, 26, -3, k.leaf, pairs: 2, size: 9);
}

/// A page of a calendar with one day marked, under bunting.
void _dayMarked(_Paper p) {
  final k = p.ink;
  p
    ..disc(0, -46, 38, k.far, lift: 0)
    ..hill(-9, 1, 0, k.near);
  p.canvas
    ..save()
    ..translate(0, -8)
    ..rotate(-.05);
  p
    ..slab(-31, -56, 31, 0, 6, k.paper)
    ..cut(
      Path()..addRRect(
        RRect.fromLTRBAndCorners(
          -31,
          -56,
          31,
          -42,
          topLeft: const Radius.circular(6),
          topRight: const Radius.circular(6),
        ),
      ),
      k.main,
      lift: 0,
    );
  for (var row = 0; row < 3; row++) {
    for (var col = 0; col < 5; col++) {
      if (row == 1 && col == 3) continue;
      p.disc(-22 + col * 11.0, -33 + row * 11.5, 2.8, k.near, lift: 0);
    }
  }
  p.heart(11, -21.5, 7.5, k.warm);
  p.canvas.restore();
  // Bunting from edge to edge.
  final string = Path()
    ..moveTo(-p.half - 2, -96)
    ..quadraticBezierTo(0, -70, p.half + 2, -96);
  p.line(string, k.deep, 1.3);
  final flags = p.wide ? 11 : 6;
  for (var i = 0; i < flags; i++) {
    final t = (i + .5) / flags;
    final x = -p.half - 2 + (p.half * 2 + 4) * t;
    final y = -96 + 52 * t * (1 - t);
    p.cut(
      Path()
        ..moveTo(x - 6, y)
        ..lineTo(x + 6, y)
        ..lineTo(x, y + 12)
        ..close(),
      [k.main, k.warm, k.paper][i % 3],
      lift: 1,
    );
  }
}
