part of 'paper_art.dart';

const Color _skin = Color(0xFFCB9473);
const Color _skinShade = Color(0xFFB27C5E);
const Color _hair = Color(0xFF654C59);

extension on _Paper {
  void mat() {
    hill(-9, 0, 0, ink.near);
    slab(-62, -11, 62, -5, 3, ink.far);
  }

  /// A limb: a thick line with round ends.
  void limb(List<Offset> through, double width, Color color) {
    final path = Path()..moveTo(through.first.dx, through.first.dy);
    if (through.length == 3) {
      path.quadraticBezierTo(
        through[1].dx,
        through[1].dy,
        through[2].dx,
        through[2].dy,
      );
    } else {
      for (final o in through.skip(1)) {
        path.lineTo(o.dx, o.dy);
      }
    }
    line(path.shift(const Offset(.6, 1.2)), ink.shade, width);
    line(path, color, width);
  }

  /// A bent leg or arm, with a soft joint.
  void bent(Offset a, Offset joint, Offset b, double width, Color color) {
    final path = Path()
      ..moveTo(a.dx, a.dy)
      ..lineTo(joint.dx, joint.dy)
      ..lineTo(b.dx, b.dy);
    line(path, color, width);
  }

  /// A head with a bun, facing nobody.
  void head(double x, double y, double bunAngle, {double r = 9}) {
    disc(
      x + math.cos(bunAngle) * r * 1.15,
      y + math.sin(bunAngle) * r * 1.15,
      r * .52,
      _hair,
      lift: 0,
    );
    disc(x, y, r, _skin, lift: 1);
    // Hair over the side the bun is on.
    canvas
      ..save()
      ..translate(x, y)
      ..rotate(bunAngle)
      ..drawPath(
        Path()
          ..moveTo(math.cos(1.75) * (r + .5), math.sin(1.75) * (r + .5))
          ..arcTo(
            Rect.fromCircle(center: Offset.zero, radius: r + .5),
            1.75,
            -3.5,
            false,
          )
          ..quadraticBezierTo(
            r * .75,
            0,
            math.cos(1.75) * (r + .5),
            math.sin(1.75) * (r + .5),
          ),
        Paint()..color = _hair,
      )
      ..restore();
  }
}

/// On the back, knees drawn in and held.
void _kneesToChest(_Paper p) {
  final k = p.ink;
  p
    ..disc(6, -50, 36, k.far, lift: 0)
    ..mat()
    ..slab(-62, -22, -36, -11, 5.5, k.paper)
    ..head(-47, -28, -2.5)
    // The far leg, a little ahead of the near one.
    ..bent(
      const Offset(20, -24),
      const Offset(4, -55),
      const Offset(35, -46),
      11,
      k.warmDeep,
    )
    ..limb(
      const [Offset(35, -46), Offset(39, -46), Offset(42, -52)],
      6.5,
      _skinShade,
    )
    // Lying body, hips to the right.
    ..limb(
      const [Offset(-29, -21), Offset(-6, -20), Offset(17, -22)],
      20,
      k.main,
    )
    ..bent(
      const Offset(18, -23),
      const Offset(-3, -50),
      const Offset(28, -40),
      13,
      k.warm,
    )
    ..limb(const [Offset(28, -40), Offset(33, -39), Offset(36, -45)], 7, _skin)
    // The arm round the knees.
    ..bent(
      const Offset(-28, -26),
      const Offset(-22, -42),
      const Offset(-1, -44),
      6.5,
      _skin,
    );
}

/// Kneeling and folded forward, arms long, head down on a cushion.
void _childsPose(_Paper p) {
  final k = p.ink;
  p
    ..disc(6, -48, 34, k.far, lift: 0)
    ..mat()
    ..slab(-46, -19, -14, -11, 4, k.paper)
    // Shins flat along the mat, feet behind.
    ..limb(const [Offset(47, -14), Offset(52, -14), Offset(56, -15)], 7, _skin)
    ..limb(
      const [Offset(14, -15), Offset(30, -15), Offset(46, -14)],
      10,
      k.warmDeep,
    )
    ..cut(
      Path()
        ..moveTo(-19, -27)
        ..cubicTo(-10, -42, 20, -56, 38, -42)
        ..cubicTo(50, -33, 50, -16, 38, -14)
        ..lineTo(6, -14)
        ..cubicTo(-8, -14, -20, -17, -19, -27),
      k.main,
    )
    // The thigh tucked under.
    ..bent(
      const Offset(38, -26),
      const Offset(26, -21),
      const Offset(12, -18),
      13,
      k.warm,
    )
    ..head(-28, -26, -1.1, r: 9)
    ..limb(
      const [Offset(-12, -29), Offset(-22, -11), Offset(-56, -13)],
      6.5,
      _skin,
    );
}

/// On hands and knees, back rounded.
void _catStretch(_Paper p) {
  final k = p.ink;
  p
    ..disc(2, -52, 34, k.far, lift: 0)
    ..mat()
    ..limb(
      const [Offset(-22, -46), Offset(-20, -28), Offset(-21, -14)],
      7,
      _skinShade,
    )
    ..bent(
      const Offset(30, -42),
      const Offset(33, -17),
      const Offset(52, -14),
      11,
      k.deep,
    )
    ..cut(
      Path()
        ..moveTo(-32, -45)
        ..cubicTo(-22, -74, 26, -76, 38, -47)
        ..cubicTo(41, -38, 33, -32, 26, -36)
        ..cubicTo(12, -52, -8, -52, -20, -38)
        ..cubicTo(-28, -34, -34, -38, -32, -45),
      k.main,
    )
    ..bent(
      const Offset(29, -43),
      const Offset(28, -17),
      const Offset(46, -14),
      12,
      k.warm,
    )
    ..head(-38, -39, -1.6)
    ..limb(
      const [Offset(-26, -46), Offset(-27, -30), Offset(-28, -14)],
      7.5,
      _skin,
    );
}

/// On one side, knees up, a pillow between them.
void _sideRest(_Paper p) {
  final k = p.ink;
  p
    ..disc(28, -68, 17, k.far, lift: 0)
    ..disc(28, -68, 11, k.paper)
    ..star(-2, -74, 4.4, k.main)
    ..star(-30, -62, 3.2, k.warm)
    ..mat()
    ..slab(-64, -23, -32, -11, 6, k.paper)
    ..head(-45, -30, -2.4)
    ..limb(
      const [Offset(-26, -22), Offset(-4, -23), Offset(14, -23)],
      22,
      k.main,
    )
    ..bent(
      const Offset(16, -18),
      const Offset(36, -17),
      const Offset(50, -15),
      9,
      k.warmDeep,
    );
  // The pillow that takes the weight of the upper leg.
  p
    ..slab(20, -29, 46, -16, 6, k.paper)
    ..limb(const [Offset(52, -17), Offset(56, -15), Offset(60, -15)], 7, _skin)
    ..bent(
      const Offset(16, -26),
      const Offset(40, -34),
      const Offset(51, -19),
      12,
      k.warm,
    );
  // A blanket over the hips.
  p.cut(
    Path()
      ..moveTo(-8, -34)
      ..cubicTo(4, -40, 18, -39, 26, -35)
      ..cubicTo(20, -24, 20, -18, 21, -11)
      ..lineTo(-10, -11)
      ..cubicTo(-12, -20, -12, -28, -8, -34),
    k.near,
  );
  p.limb(
    const [Offset(-26, -27), Offset(-14, -14), Offset(-36, -16)],
    6.5,
    _skin,
  );
}

/// Shoulders, chest and waist from the front, without a face.
void _torso(_Paper p, {required bool armsUp}) {
  if (armsUp) {
    for (final s in const [-1.0, 1.0]) {
      p.line(
        Path()
          ..moveTo(s * 22, -54)
          ..quadraticBezierTo(s * 40, -70, s * 28, -92),
        _skinShade,
        9.5,
      );
    }
  }
  p.cut(
    Path()
      ..moveTo(-6, -72)
      ..lineTo(6, -72)
      ..cubicTo(7, -62, 14, -62, 24, -58)
      ..cubicTo(33, -54, 31, -44, 29, -38)
      ..cubicTo(26, -24, 23, -12, 27, 4)
      ..lineTo(-27, 4)
      ..cubicTo(-23, -12, -26, -24, -29, -38)
      ..cubicTo(-31, -44, -33, -54, -24, -58)
      ..cubicTo(-14, -62, -7, -62, -6, -72),
    _skin,
  );
}

void _chestLines(_Paper p) {
  for (final s in const [-1.0, 1.0]) {
    p
      ..line(
        Path()
          ..moveTo(s * 3.5, -34)
          ..cubicTo(s * 6, -24, s * 22, -23, s * 25, -37),
        _skinShade,
        1.8,
      )
      ..disc(s * 14.5, -36, 2.5, _skinShade, lift: 0);
  }
}

/// In front of a mirror, arms up.
void _chestLook(_Paper p) {
  final k = p.ink;
  p
    ..hill(-10, 1, 0, k.near)
    ..slab(-46, -103, 46, 8, 40, k.paper)
    ..slab(-40, -97, 40, 8, 34, k.far, lift: 0);
  p.canvas
    ..save()
    ..clipRRect(RRect.fromLTRBR(-40, -97, 40, 8, const Radius.circular(34)));
  _torso(p, armsUp: true);
  _chestLines(p);
  p
    ..disc(0, -79, 10, _hair, lift: 0)
    ..oval(0, -76, 15, 18, _skin, lift: 0)
    ..cut(
      Path()
        ..moveTo(-9, -76)
        ..cubicTo(-9, -92, 9, -92, 9, -76)
        ..cubicTo(6, -84, -4, -84, -9, -76),
      _hair,
      lift: 0,
    );
  // The light across the glass.
  p.line(
    Path()
      ..moveTo(-34, -62)
      ..lineTo(-20, -84),
    k.paper.withValues(alpha: .55),
    4,
  );
  p.canvas.restore();
  p
    ..sprig(-56, 0, 40, -4, k.leaf, size: 11)
    ..sprig(57, 0, 32, 4, k.leaf, size: 10, pairs: 2);
}

/// One hand moving in small circles, up to the armpit.
void _chestFeel(_Paper p) {
  final k = p.ink;
  p
    ..disc(0, -50, 46, k.far, lift: 0)
    ..disc(0, -50, 38, k.near, lift: 0);
  p.canvas
    ..save()
    ..translate(0, 6)
    ..scale(1.18);
  _torso(p, armsUp: false);
  _chestLines(p);
  // The way the fingers go: round, and up to the armpit.
  for (var i = 0; i < 16; i++) {
    final a = i * _pi / 8;
    p.disc(
      14.5 + 12.5 * math.cos(a),
      -37 + 11.5 * math.sin(a),
      1.3,
      k.paper,
      lift: 0,
    );
  }
  for (final (x, y) in const [(25.6, -48.4), (27.8, -52.2)]) {
    p.disc(x, y, 1.3, k.paper, lift: 0);
  }
  // The other hand, coming across with the fingers flat.
  p.canvas
    ..save()
    ..translate(5, -29)
    ..rotate(-.62);
  p.cut(
    Path()
      ..addRRect(RRect.fromLTRBR(-7, -5.5, 6, 5.5, const Radius.circular(4.5)))
      ..addRRect(RRect.fromLTRBR(1, -5.5, 16, -2.1, const Radius.circular(1.7)))
      ..addRRect(
        RRect.fromLTRBR(1, -1.8, 17.5, 1.7, const Radius.circular(1.7)),
      )
      ..addRRect(RRect.fromLTRBR(1, 2, 15.5, 5.4, const Radius.circular(1.7))),
    _skinShade,
    lift: 1,
  );
  p.canvas.restore();
  p.limb(
    const [Offset(-40, 2), Offset(-20, -8), Offset(0, -26)],
    8.5,
    _skinShade,
  );
  p.canvas.restore();
  p.hill(-7, 1, 0, k.main);
}

/// Up close: each nipple, and the skin around it.
void _chestNipples(_Paper p) {
  final k = p.ink;
  p.disc(0, -52, 46, k.far, lift: 0);
  p.canvas
    ..save()
    ..translate(0, 34)
    ..scale(1.75);
  _torso(p, armsUp: false);
  _chestLines(p);
  p.canvas.restore();
  // A calm ring round each: look here.
  for (final x in const [-25.4, 25.4]) {
    p
      ..canvas.drawCircle(
        Offset(x, -29),
        12.5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..color = k.paper,
      )
      ..star(x + 13, -43, 4, k.paper);
  }
  p
    ..sprig(-58, 0, 36, -3, k.leaf, size: 11)
    ..sprig(58, 0, 36, 3, k.leaf, size: 11)
    ..hill(-6, 1, 0, k.main);
}
