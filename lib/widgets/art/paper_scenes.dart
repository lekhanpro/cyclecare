part of 'paper_art.dart';

const double _pi = math.pi;

void _moonHills(_Paper p) {
  final k = p.ink;
  p
    ..disc(20, -66, 25, k.far, lift: 0)
    ..disc(20, -66, 17, k.paper)
    ..disc(15, -70, 3, k.far, lift: 0)
    ..disc(25, -62, 2, k.far, lift: 0)
    ..disc(24, -73, 1.4, k.far, lift: 0)
    ..star(-30, -76, 5, k.main)
    ..star(-50, -56, 3.4, k.warm)
    ..star(50, -80, 3.6, k.warm)
    ..cloud(-2, -57, .72, k.paper)
    ..hill(-42, 6, 2.2, k.near)
    ..hill(-27, 6, .1, k.main);
  // Three round trees on the near slope.
  for (final (x, y, r) in const [
    (-44.0, -36.0, 7.0),
    (-33.0, -33.0, 5.0),
    (47.0, -33.0, 6.0),
  ]) {
    p
      ..line(
        Path()
          ..moveTo(x, y)
          ..lineTo(x, y + r + 7),
        k.deep,
        1.8,
      )
      ..disc(x, y - 2, r, k.leaf);
  }
  p.hill(-12, 5, 3.4, k.deep);
}

void _teaCup(_Paper p) {
  final k = p.ink;
  p
    ..disc(4, -48, 40, k.far, lift: 0)
    ..hill(-14, 1, 0, k.near)
    ..oval(0, -11, 88, 13, k.main)
    ..oval(0, -13, 58, 7, k.near, lift: 0)
    ..steam(-9, -62, 24, k.paper)
    ..steam(7, -64, 28, k.paper);
  // The handle goes behind the cup.
  p.line(Path()..addOval(const Rect.fromLTWH(21, -47, 23, 21)), k.main, 6.5);
  p.cut(
    Path()
      ..moveTo(-32, -55)
      ..lineTo(32, -55)
      ..cubicTo(32, -30, 24, -12, 6, -12)
      ..lineTo(-6, -12)
      ..cubicTo(-24, -12, -32, -30, -32, -55),
    k.paper,
  );
  p
    ..oval(0, -55, 64, 13, k.paper, lift: 0)
    ..oval(0, -54.6, 56, 9, k.warm, lift: 0)
    ..heart(-3, -34, 8, k.main);
  // The tag of the tea bag.
  p
    ..line(
      Path()
        ..moveTo(18, -51)
        ..quadraticBezierTo(21, -42, 17, -34),
      k.deep,
      1,
    )
    ..slab(12, -35, 22, -23, 2, k.warm, lift: 1);
  // A biscuit beside it.
  p
    ..disc(-48, -13, 10, k.warm)
    ..disc(-51, -16, 1.5, k.warmDeep, lift: 0)
    ..disc(-45, -12, 1.5, k.warmDeep, lift: 0)
    ..disc(-50, -9, 1.3, k.warmDeep, lift: 0);
}

void _hotWaterBottle(_Paper p) {
  final k = p.ink;
  p
    ..disc(0, -46, 42, k.far, lift: 0)
    ..steam(-42, -40, 24, k.paper)
    ..steam(42, -44, 26, k.paper)
    ..hill(-14, 2, 1, k.near);
  p.canvas
    ..save()
    ..translate(0, -8)
    ..rotate(-.14);
  p
    ..slab(-8, -88, 8, -76, 3.5, k.deep)
    ..slab(-11, -79, 11, -64, 4, k.main);
  p.cut(
    Path()
      ..moveTo(-12, -68)
      ..cubicTo(-16, -60, -30, -62, -30, -46)
      ..lineTo(-30, -14)
      ..cubicTo(-30, -2, -24, 0, -16, 0)
      ..lineTo(16, 0)
      ..cubicTo(24, 0, 30, -2, 30, -14)
      ..lineTo(30, -46)
      ..cubicTo(30, -62, 16, -60, 12, -68)
      ..close(),
    k.main,
  );
  // The knitted cover: a cuff and ribs.
  p.slab(-14, -70, 14, -61, 4.5, k.paper);
  for (var x = -20.0; x <= 20; x += 10) {
    p.line(
      Path()
        ..moveTo(x, x.abs() > 15 ? -48 : -53)
        ..lineTo(x, -8),
      k.near,
      1.6,
    );
  }
  p.heart(0, -28, 11, k.paper);
  p.canvas.restore();
}

void _leaves(_Paper p) {
  final k = p.ink;
  p
    ..disc(-6, -50, 38, k.far, lift: 0)
    ..sprig(-26, 0, 66, -20, k.near, pairs: 4, size: 16)
    ..sprig(28, 0, 60, 22, k.near, pairs: 4, size: 16)
    ..sprig(-10, 0, 84, -5, k.leaf, pairs: 5, size: 17)
    ..sprig(14, 0, 64, 11, k.main, pairs: 4, size: 15);
  for (final (x, y, r) in const [
    (-42.0, -24.0, 3.6),
    (-36.0, -30.0, 2.8),
    (44.0, -26.0, 3.6),
    (4.0, -80.0, 2.6),
  ]) {
    p.disc(x, y, r, k.warm, lift: 1);
  }
  if (p.wide) {
    p
      ..sprig(-p.half + 18, 0, 46, -8, k.leaf, size: 14)
      ..sprig(p.half - 18, 0, 50, 8, k.leaf, size: 14);
  }
  p.hill(-12, 3, .8, k.main);
}

void _blanket(_Paper p) {
  final k = p.ink;
  p
    ..disc(30, -72, 18, k.far, lift: 0)
    ..disc(30, -72, 12, k.paper)
    ..star(-34, -82, 4, k.main)
    ..star(4, -88, 3, k.warm)
    ..hill(-10, 1, 0, k.near);
  void fold(double l, double t, double r, double b, Color c, Color stripe) {
    p.slab(l, t, r, b, (b - t) / 2, c);
    // The folded edge, seen from the side.
    p.line(
      Path()
        ..moveTo(l + 12, (t + b) / 2)
        ..lineTo(r - 5, (t + b) / 2),
      stripe,
      1.6,
    );
  }

  fold(-50, -24, 50, -6, k.main, k.deep);
  fold(-46, -41, 47, -23, k.paper, k.near);
  // Two bands across the pale one.
  for (final x in const [14.0, 22.0]) {
    p.slab(x, -41, x + 4, -23, 0, k.warm, lift: 0);
  }
  // A pillow on top.
  p.cut(
    Path()
      ..moveTo(-34, -42)
      ..quadraticBezierTo(-42, -52, -35, -65)
      ..quadraticBezierTo(0, -58, 35, -65)
      ..quadraticBezierTo(42, -52, 34, -42)
      ..quadraticBezierTo(0, -37, -34, -42),
    k.warm,
  );
  p.heart(0, -52, 5.5, k.paper, lift: 0);
  // The fringe of the lower blanket.
  for (var y = -21.0; y <= -9; y += 4) {
    p.line(
      Path()
        ..moveTo(49, y)
        ..lineTo(56, y + 1),
      k.main,
      1.8,
    );
  }
}

void _waterGlass(_Paper p) {
  final k = p.ink;
  p
    ..disc(0, -48, 40, k.far, lift: 0)
    ..hill(-14, 1.5, .5, k.near)
    ..oval(0, -9, 60, 9, k.main, lift: 0);
  Path glass(double t, double inset) {
    final topHalf = 24 - inset, base = 17 - inset;
    return Path()
      ..moveTo(-topHalf, t)
      ..lineTo(topHalf, t)
      ..lineTo(base, -12 - inset)
      ..quadraticBezierTo(base - 1, -8 - inset, base - 6, -8 - inset)
      ..lineTo(-base + 6, -8 - inset)
      ..quadraticBezierTo(-base + 1, -8 - inset, -base, -12 - inset)
      ..close();
  }

  p.cut(glass(-78, 0), k.paper);
  p.cut(glass(-58, 3.4), k.main, lift: 0);
  p.oval(0, -58, 41, 8, k.near, lift: 0);
  for (final (x, y, r) in const [
    (-8.0, -34.0, 2.6),
    (5.0, -26.0, 2.0),
    (9.0, -42.0, 2.8),
    (-3.0, -47.0, 1.8),
  ]) {
    p.disc(x, y, r, k.near, lift: 0);
  }
  // A slice of lemon on the rim.
  p
    ..disc(22, -78, 13, k.warm)
    ..disc(22, -78, 10, k.paper, lift: 0);
  for (var i = 0; i < 6; i++) {
    final a = i * _pi / 3 + .3;
    p.leaf(22, -78, a, 9, k.warm, plump: .34, lift: 0);
  }
  p
    ..leaf(-14, -60, -2.1, 24, k.leaf)
    ..leaf(-10, -60, -1.3, 19, k.leaf);
}

void _book(_Paper p) {
  final k = p.ink;
  p
    ..disc(0, -54, 36, k.far, lift: 0)
    // What grows out of the pages.
    ..sprig(-2, -26, 50, -9, k.leaf, pairs: 3, size: 13)
    ..sprig(9, -26, 36, 15, k.near, pairs: 2, size: 12)
    ..star(-36, -72, 4.4, k.warm)
    ..star(38, -76, 3.4, k.main)
    ..hill(-9, 1.5, 0, k.near);
  Path page(double s, double drop) => Path()
    ..moveTo(0, -31 + drop)
    ..cubicTo(s * 16, -42 + drop, s * 40, -40 + drop, s * 54, -34 + drop)
    ..lineTo(s * 54, -9 + drop)
    ..cubicTo(s * 38, -15 + drop, s * 16, -16 + drop, 0, -5 + drop)
    ..close();
  for (final s in const [-1.0, 1.0]) {
    p
      ..cut(page(s, 4), k.main)
      ..cut(page(s, 0), k.paper, lift: 1);
    for (var i = 0; i < 3; i++) {
      final y = -28.0 + i * 5.6;
      p.line(
        Path()
          ..moveTo(s * 9, y)
          ..quadraticBezierTo(s * 26, y - 6.5, s * (i == 2 ? 34 : 45), y - 3.6),
        k.near,
        1.7,
      );
    }
  }
  // The ribbon.
  p.cut(
    Path()
      ..moveTo(-2, -31)
      ..lineTo(3, -31)
      ..lineTo(5, -1)
      ..lineTo(2, -4)
      ..lineTo(-1, 0)
      ..close(),
    k.warm,
  );
}

void _flower(_Paper p) {
  final k = p.ink;
  p
    ..disc(2, -56, 38, k.far, lift: 0)
    // A bud that has not opened yet.
    ..line(
      Path()
        ..moveTo(34, 0)
        ..quadraticBezierTo(33, -24, 42, -42),
      k.leaf,
      2.4,
    )
    ..leaf(41, -38, -1.25, 21, k.main, plump: .42)
    ..leaf(42, -36, -1.5, 13, k.leaf, plump: .36)
    ..line(
      Path()
        ..moveTo(-2, 0)
        ..quadraticBezierTo(-6, -22, 0, -46),
      k.leaf,
      3,
    )
    ..leaf(-4, -12, -2.55, 32, k.leaf, plump: .28)
    ..leaf(-3, -8, -.6, 30, k.leaf, plump: .28);
  // Petals, back to front.
  for (final (a, l, c) in [
    (-2.75, 32.0, k.near),
    (-.39, 32.0, k.near),
    (-2.2, 38.0, k.main),
    (-.94, 38.0, k.main),
    (-_pi / 2, 42.0, k.near),
  ]) {
    p.leaf(0, -44, a, l, c, plump: .44, lift: 1.4);
  }
  p
    ..leaf(-1, -42, -1.98, 30, k.main, plump: .44, lift: 1.2)
    ..leaf(1, -42, -1.16, 30, k.main, plump: .44, lift: 1.2);
  for (final (x, y) in const [(-6.0, -66.0), (0.0, -71.0), (6.0, -66.0)]) {
    p
      ..line(
        Path()
          ..moveTo(0, -48)
          ..lineTo(x, y),
        k.warm,
        1.4,
      )
      ..disc(x, y, 2.5, k.warm, lift: 0);
  }
  p
    ..leaf(0, -40, -_pi / 2, 21, k.near, plump: .46, lift: 1.2)
    ..hill(-7, 2, 1.2, k.leaf);
}

void _bath(_Paper p) {
  final k = p.ink;
  p
    ..disc(-8, -52, 36, k.far, lift: 0)
    ..steam(-22, -66, 22, k.paper)
    ..steam(-4, -70, 24, k.paper)
    ..hill(-9, 0, 0, k.near);
  // The tap.
  p
    ..line(
      Path()
        ..moveTo(46, -40)
        ..lineTo(46, -66)
        ..quadraticBezierTo(46, -74, 38, -74)
        ..quadraticBezierTo(31, -74, 31, -67),
      k.main,
      5,
    )
    ..disc(46, -71, 4, k.warm);
  // Foam behind the rim, then the tub over it.
  for (final (x, y, r) in const [
    (-38.0, -49.0, 9.0),
    (-25.0, -55.0, 12.0),
    (-8.0, -51.0, 10.0),
    (6.0, -56.0, 9.0),
    (18.0, -49.0, 8.0),
  ]) {
    p.disc(x, y, r, k.paper, lift: 1);
  }
  for (final x in const [-32.0, 32.0]) {
    p.disc(x, -7, 6, k.warm);
  }
  p
    ..cut(
      Path()
        ..moveTo(-50, -44)
        ..lineTo(50, -44)
        ..cubicTo(49, -18, 38, -8, 24, -8)
        ..lineTo(-24, -8)
        ..cubicTo(-38, -8, -49, -18, -50, -44),
      k.main,
    )
    ..slab(-56, -48, 56, -41, 3.5, k.paper);
  // Bubbles that got away.
  for (final (x, y, r) in const [
    (-48.0, -64.0, 4.0),
    (-40.0, -76.0, 2.8),
    (14.0, -74.0, 3.4),
  ]) {
    p.canvas.drawCircle(
      Offset(x, y),
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = k.main,
    );
  }
  p.leaf(-20, -20, -.6, 16, k.near, lift: 0);
  p.leaf(-20, -20, -2.2, 13, k.near, lift: 0);
}

void _sunWindow(_Paper p) {
  final k = p.ink;
  p.hill(-12, 0, 0, k.near);
  Path arch(double w, double t, double b) => Path()
    ..moveTo(-w, b)
    ..lineTo(-w, t + w)
    ..arcToPoint(Offset(w, t + w), radius: Radius.circular(w))
    ..lineTo(w, b)
    ..close();
  p.cut(arch(37, -98, -12), k.paper);
  p.canvas
    ..save()
    ..clipPath(arch(32, -93, -15));
  p
    ..slab(-34, -96, 34, -10, 0, k.far, lift: 0)
    ..disc(6, -57, 22, k.near, lift: 0)
    ..disc(6, -57, 14, k.warm, lift: 0)
    ..cloud(-17, -67, .55, k.paper);
  p.cut(
    Path()
      ..moveTo(-40, -28)
      ..quadraticBezierTo(-12, -48, 40, -24)
      ..lineTo(40, 0)
      ..lineTo(-40, 0),
    k.main,
    lift: 0,
  );
  p.canvas.restore();
  p
    ..slab(-1.4, -96, 1.4, -14, 0, k.paper, lift: 0)
    ..slab(-33, -50, 33, -47.2, 0, k.paper, lift: 0);
  // Curtains, held to the sides.
  for (final s in const [-1.0, 1.0]) {
    p.cut(
      Path()
        ..moveTo(s * 42, -100)
        ..cubicTo(s * 30, -78, s * 30, -62, s * 40, -46)
        ..cubicTo(s * 34, -34, s * 36, -22, s * 36, -12)
        ..lineTo(s * 54, -12)
        ..lineTo(s * 54, -100)
        ..close(),
      k.main,
    );
    p.slab(
      math.min(s * 38, s * 54),
      -49,
      math.max(s * 38, s * 54),
      -44,
      2,
      k.warm,
      lift: 1,
    );
  }
  p.slab(-60, -13, 60, -6, 3, k.paper);
  // A pot on the sill.
  p
    ..sprig(-16, -24, 22, -3, k.leaf, pairs: 2, size: 9)
    ..cut(
      Path()
        ..moveTo(-24, -27)
        ..lineTo(-8, -27)
        ..lineTo(-10.5, -13)
        ..lineTo(-21.5, -13)
        ..close(),
      k.warm,
    );
}

void _path(_Paper p) {
  final k = p.ink;
  p
    ..disc(-26, -72, 21, k.far, lift: 0)
    ..disc(-26, -72, 13, k.warm)
    ..cloud(30, -78, .8, k.paper)
    ..hill(-46, 6, 2.4, k.near)
    ..hill(-31, 5, .3, k.main);
  p.cut(
    Path()
      ..moveTo(9, -34)
      ..cubicTo(30, -28, -14, -20, -26, 4)
      ..lineTo(22, 4)
      ..cubicTo(10, -16, 34, -26, 14, -34)
      ..close(),
    k.paper,
    lift: 0,
  );
  for (final (x, y, r) in const [
    (-42.0, -38.0, 11.0),
    (42.0, -36.0, 13.0),
    (30.0, -24.0, 8.0),
  ]) {
    p
      ..line(
        Path()
          ..moveTo(x, y)
          ..lineTo(x, y + r + 10),
        k.deep,
        2.4,
      )
      ..disc(x, y - 2, r, k.leaf)
      ..disc(x - r * .3, y - 2 - r * .3, r * .3, k.near, lift: 0);
  }
  // Two shoes' worth of small stones along the way.
  p
    ..oval(-36, -4, 12, 5, k.near, lift: 1)
    ..oval(38, -5, 14, 6, k.near, lift: 1);
}

void _bowl(_Paper p) {
  final k = p.ink;
  p
    ..disc(0, -50, 38, k.far, lift: 0)
    ..hill(-12, 1, 0, k.near)
    ..oval(0, -8, 66, 8, k.main, lift: 0)
    ..leaf(-18, -46, -2.1, 27, k.leaf, plump: .4)
    ..leaf(-8, -46, -1.75, 31, k.leaf, plump: .4)
    ..disc(12, -52, 13, k.warm)
    ..disc(29, -48, 9, k.main)
    ..disc(-26, -46, 9, k.warm);
  // Half an egg, or an avocado: a pale round with a warm heart.
  p
    ..oval(-3, -48, 24, 18, k.paper)
    ..disc(-3, -48, 5, k.warm, lift: 0)
    ..cut(
      Path()
        ..moveTo(-46, -44)
        ..lineTo(46, -44)
        ..cubicTo(45, -20, 28, -8, 14, -8)
        ..lineTo(-14, -8)
        ..cubicTo(-28, -8, -45, -20, -46, -44),
      k.paper,
    );
  p.line(
    Path()
      ..moveTo(-40, -30)
      ..quadraticBezierTo(0, -18, 40, -30),
    k.main,
    3.2,
  );
  for (var x = -24.0; x <= 24; x += 12) {
    p.disc(x, -19 - x * x / 190, 1.8, k.warm, lift: 0);
  }
}

void _umbrella(_Paper p) {
  final k = p.ink;
  p
    ..cloud(-32, -84, .8, k.paper)
    ..cloud(36, -90, .6, k.paper)
    ..hill(-13, 3, .5, k.near);
  for (final (x, y) in const [
    (-54.0, -62.0),
    (-46.0, -40.0),
    (52.0, -66.0),
    (56.0, -42.0),
    (-58.0, -28.0),
  ]) {
    p.leaf(x, y - 5, _pi / 2, 9, k.near, plump: .42, lift: 0);
  }
  p.line(
    Path()
      ..moveTo(0, -84)
      ..lineTo(0, -16)
      ..quadraticBezierTo(0, -8, 7, -8)
      ..quadraticBezierTo(13, -8, 13, -15),
    k.warm,
    3.2,
  );
  Path panel(double a, double b) => Path()
    ..moveTo(0, -82)
    ..cubicTo(a * .62, -82, a, -62, a, -44)
    ..quadraticBezierTo((a + b) / 2, -52, b, -44)
    ..cubicTo(b, -62, b * .62, -82, 0, -82);
  p
    ..cut(panel(-44, 44), k.main)
    ..cut(panel(-44, -16), k.main, lift: 0)
    ..cut(panel(-16, 16), k.paper, lift: 0)
    ..cut(panel(16, 44), k.main, lift: 0)
    ..disc(0, -84, 3, k.warm);
  // Something growing in the dry.
  p
    ..sprig(-22, -10, 20, -3, k.leaf, pairs: 2, size: 9)
    ..hill(-7, 2, 2, k.leaf);
}

void _notebook(_Paper p) {
  final k = p.ink;
  p
    ..disc(4, -50, 40, k.far, lift: 0)
    ..hill(-11, 1, 0, k.near);
  p.canvas
    ..save()
    ..translate(-4, -8)
    ..rotate(-.07);
  p
    ..slab(-30, -76, 30, 0, 7, k.main)
    ..slab(-24, -72, 27, -4, 4, k.paper, lift: 0);
  for (var y = -66.0; y <= -10; y += 11) {
    p.line(
      Path()
        ..moveTo(-33, y)
        ..lineTo(-22, y),
      k.deep,
      2.2,
    );
  }
  // Four lines, three of them ticked.
  for (var i = 0; i < 4; i++) {
    final y = -61.0 + i * 15;
    p.disc(-10, y, 4.6, i == 3 ? k.far : k.warm, lift: 0);
    if (i < 3) {
      p.line(
        Path()
          ..moveTo(-12, y)
          ..lineTo(-10.4, y + 1.7)
          ..lineTo(-7.8, y - 1.7),
        k.paper,
        1.3,
      );
    }
    p.line(
      Path()
        ..moveTo(0, y)
        ..lineTo(i.isEven ? 20 : 14, y),
      k.near,
      2.6,
    );
  }
  p.canvas.restore();
  // The pencil, leaning on it.
  p.canvas
    ..save()
    ..translate(42, -8)
    ..rotate(.28);
  p
    ..slab(-4, -58, 4, -10, 1.5, k.warm)
    ..slab(-4, -62, 4, -55, 2, k.main, lift: 0)
    ..cut(
      Path()
        ..moveTo(-4, -10.5)
        ..lineTo(4, -10.5)
        ..lineTo(0, 0)
        ..close(),
      k.paper,
    )
    ..cut(
      Path()
        ..moveTo(-1.4, -3.6)
        ..lineTo(1.4, -3.6)
        ..lineTo(0, 0)
        ..close(),
      k.deep,
      lift: 0,
    );
  p.canvas.restore();
}
