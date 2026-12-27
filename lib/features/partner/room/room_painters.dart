import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'room_art.dart';
import 'room_light.dart';

// The room painted by code, for whatever the manifest does not have yet: the same
// window, sill and curtains in the same places as the rendered room, in soft light
// and simple shapes. Painted once and kept as an image (`BakedScenery`).

/// What is outside: a lake between hills, with a house.
class RoomViewPainter extends CustomPainter {
  const RoomViewPainter(this.light);
  final RoomLight light;

  /// Drawn on a square 330 wide, with the middle of the pane in its middle.
  static const double side = 330;

  @override
  void paint(Canvas canvas, Size size) {
    final p = RoomPalette.of(light);
    canvas
      ..save()
      ..scale(size.width / side, size.height / side);
    final box = Offset.zero & const Size(side, side);
    canvas.drawRect(
      box,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: const Alignment(0, .25),
          colors: p.sky,
          stops: const [0, .55, 1],
        ).createShader(box),
    );
    if (light == RoomLight.night) {
      final star = Paint()..color = const Color(0xFFFFFFFF);
      for (final (x, y, r) in const [
        (60.0, 96.0, 1.0), (84.0, 60.0, 1.3), (118.0, 40.0, .9), //
        (172.0, 34.0, 1.2), (214.0, 46.0, .9), (246.0, 70.0, 1.3),
        (272.0, 104.0, 1.0), (258.0, 138.0, .8), (72.0, 134.0, .8),
      ]) {
        canvas.drawCircle(Offset(x, y), r, star);
      }
    }
    // Sun or moon, low and to a side: never behind a word.
    final sun = light == RoomLight.day
        ? const Offset(228, 172)
        : const Offset(104, 176);
    if (light != RoomLight.day) {
      canvas.drawCircle(
        sun,
        62,
        Paint()
          ..shader = RadialGradient(
            colors: [
              p.sun.withValues(alpha: light == RoomLight.night ? .30 : .75),
              p.sun.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: sun, radius: 62)),
      );
      canvas.drawCircle(
        sun,
        light == RoomLight.night ? 17 : 22,
        Paint()..color = p.sun,
      );
    }
    _cloud(canvas, const Offset(82, 150), 1, p);
    _cloud(canvas, const Offset(252, 136), .82, p);
    void hill(Color color, List<double> ys, {double dip = 0}) {
      final path = Path()..moveTo(-10, side + 10);
      final step = (side + 20) / (ys.length - 1);
      path.lineTo(-10, ys.first);
      for (var i = 0; i < ys.length - 1; i++) {
        final x = -10 + step * i, next = x + step;
        path.cubicTo(
          x + step * .5,
          ys[i],
          next - step * .5,
          ys[i + 1],
          next,
          ys[i + 1],
        );
      }
      path
        ..lineTo(side + 10, side + 10)
        ..close();
      final bounds = path.getBounds();
      canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.lerp(color, p.sky.last, .22)!,
              color,
              Color.lerp(color, const Color(0xFF20283A), .10)!,
            ],
            stops: const [0, .35, 1],
          ).createShader(bounds),
      );
    }

    hill(p.far, const [186, 192, 150, 178, 164, 160, 178]);
    hill(p.mid, const [172, 180, 206, 196, 204, 190, 184]);
    // The lake, with light lying on it.
    final lake = Rect.fromLTRB(-10, 218, side + 10, side + 10);
    canvas.drawRect(
      lake,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(p.water, p.sky.last, .35)!,
            p.water,
            Color.lerp(p.water, p.sky.first, .35)!,
          ],
        ).createShader(lake),
    );
    final glint = Paint()
      ..color = p.sun.withValues(alpha: light == RoomLight.day ? .35 : .55)
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.6;
    for (final (x, y, w) in const [
      (92.0, 226.0, 24.0), (106.0, 234.0, 34.0), (88.0, 243.0, 20.0), //
      (112.0, 252.0, 26.0),
    ]) {
      canvas.drawLine(Offset(x - w / 2, y), Offset(x + w / 2, y), glint);
    }
    // The near shore with its house, to the right.
    canvas.drawPath(
      Path()
        ..moveTo(side + 10, 178)
        ..cubicTo(268, 168, 246, 196, 206, 220)
        ..cubicTo(196, 228, 236, 236, side + 10, 236)
        ..close(),
      Paint()..color = p.near,
    );
    _house(canvas, const Offset(244, 188), p);
    for (final (x, y, h) in const [
      (24.0, 262.0, 70.0), (46.0, 272.0, 56.0), (8.0, 280.0, 84.0), //
      (66.0, 284.0, 40.0),
    ]) {
      _fir(canvas, Offset(x, y), h, p.tree);
    }
    _round(canvas, const Offset(228, 192), 11, p.tree);
    _round(canvas, const Offset(296, 188), 14, p.tree);
    // The bank on this side.
    canvas
      ..drawPath(
        Path()
          ..moveTo(-10, 278)
          ..quadraticBezierTo(90, 262, 180, 292)
          ..quadraticBezierTo(250, 312, side + 10, 292)
          ..lineTo(side + 10, side + 10)
          ..lineTo(-10, side + 10)
          ..close(),
        Paint()..color = Color.lerp(p.near, p.tree, .25)!,
      )
      ..restore();
  }

  void _cloud(Canvas canvas, Offset at, double s, RoomPalette p) {
    final paint = Paint()
      ..color = p.cloud.withValues(alpha: light == RoomLight.night ? .55 : .9);
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: at, width: 46 * s, height: 11 * s),
          Radius.circular(6 * s),
        ),
        paint,
      )
      ..drawCircle(at + Offset(-7 * s, -5 * s), 8.5 * s, paint)
      ..drawCircle(at + Offset(7 * s, -3.5 * s), 6.5 * s, paint);
  }

  void _house(Canvas canvas, Offset at, RoomPalette p) {
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(at.dx, at.dy - 16, 38, 22),
          const Radius.circular(2),
        ),
        Paint()..color = p.house,
      )
      ..drawPath(
        Path()
          ..moveTo(at.dx - 5, at.dy - 14)
          ..lineTo(at.dx + 5, at.dy - 32)
          ..lineTo(at.dx + 33, at.dy - 32)
          ..lineTo(at.dx + 43, at.dy - 14)
          ..close(),
        Paint()..color = p.roof,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(at.dx + 22, at.dy - 9, 9, 8),
          const Radius.circular(1.5),
        ),
        Paint()..color = p.pane,
      )
      ..drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(at.dx + 8, at.dy - 8, 8, 14),
          topLeft: const Radius.circular(4),
          topRight: const Radius.circular(4),
        ),
        Paint()..color = p.roof.withValues(alpha: .75),
      );
  }

  void _round(Canvas canvas, Offset at, double r, Color color) => canvas
    ..drawRect(
      Rect.fromLTWH(at.dx - 1.2, at.dy, 2.4, r + 5),
      Paint()..color = Color.lerp(color, const Color(0xFF3B2A22), .5)!,
    )
    ..drawCircle(
      at,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-.4, -.5),
          colors: [Color.lerp(color, Colors.white, .22)!, color],
        ).createShader(Rect.fromCircle(center: at, radius: r)),
    );

  void _fir(Canvas canvas, Offset foot, double h, Color color) {
    for (var i = 0; i < 4; i++) {
      final t = i / 4;
      final y = foot.dy - h * (.08 + t * .70);
      final w = h * .27 * (1 - t * .70);
      canvas.drawPath(
        Path()
          ..moveTo(foot.dx - w, y)
          ..quadraticBezierTo(foot.dx, y + h * .06, foot.dx + w, y)
          ..lineTo(foot.dx, y - h * .34)
          ..close(),
        Paint()..color = Color.lerp(color, Colors.white, .03 + t * .10)!,
      );
    }
  }

  @override
  bool shouldRepaint(RoomViewPainter old) => old.light != light;
}

/// The wall with its round window, the sill and the curtains. The pane is a hole.
class RoomWallPainter extends CustomPainter {
  const RoomWallPainter(this.light, this.frame, {this.sill = true});
  final RoomLight light;
  final RoomFrame frame;
  final bool sill;

  @override
  void paint(Canvas canvas, Size size) {
    final p = RoomPalette.of(light);
    final k = size.width / RoomFrame.width;
    canvas
      ..save()
      ..scale(k);
    final box = Offset.zero & frame.size;
    final hole = Rect.fromCircle(center: frame.centre, radius: frame.glass);
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(box.inflate(1))
        ..addOval(hole),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: p.wall,
        ).createShader(box),
    );
    final lamp = light.lit;
    // Light on the wall: from the left by day, from the lamp by night.
    final at = lamp ? const Offset(150, 400) : const Offset(300, 90);
    final reach = lamp ? 300.0 : 260.0;
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(box)
        ..addOval(hole),
      Paint()
        ..shader = RadialGradient(
          colors: [
            (lamp ? const Color(0xFFFFA45E) : Colors.white).withValues(
              alpha: light == RoomLight.night
                  ? .26
                  : lamp
                  ? .20
                  : .30,
            ),
            Colors.white.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: at, radius: reach)),
    );

    // The shadow of the frame on the wall, then the frame: two rings of wood with
    // a pale channel between them.
    canvas.drawCircle(
      frame.centre + const Offset(3, 7),
      frame.frame - 2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14
        ..color = const Color(0xFF4A2A1C).withValues(alpha: .16)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    void ring(double inner, double outer, Color a, Color b) {
      final mid = (inner + outer) / 2;
      final rect = Rect.fromCircle(center: frame.centre, radius: outer);
      canvas.drawCircle(
        frame.centre,
        mid,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = outer - inner
          ..shader = RadialGradient(
            colors: [b, a, Color.lerp(a, Colors.white, .28)!, a, b],
            stops: [
              inner / outer,
              inner / outer + (1 - inner / outer) * .22,
              inner / outer + (1 - inner / outer) * .48,
              inner / outer + (1 - inner / outer) * .74,
              1,
            ],
          ).createShader(rect),
      );
      // Lit from the upper left.
      canvas.drawCircle(
        frame.centre,
        mid,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = outer - inner
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withValues(alpha: lamp ? .08 : .26),
              Colors.white.withValues(alpha: 0),
              const Color(0xFF3A1E14).withValues(alpha: .20),
            ],
          ).createShader(rect),
      );
    }

    final r = frame.frame, g = frame.glass, w = r - g;
    ring(g, g + w * .34, p.frame, p.frameDark);
    ring(
      g + w * .34,
      g + w * .74,
      p.channel,
      Color.lerp(p.channel, p.frameDark, .35)!,
    );
    ring(g + w * .74, r, p.frame, p.frameDark);
    // A line of shade where the pane sits in the frame.
    canvas.drawCircle(
      frame.centre,
      g - 2.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..color = const Color(0xFF241420).withValues(alpha: .16)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    if (sill) _sill(canvas, p);
    _curtain(canvas, p, left: true);
    _curtain(canvas, p, left: false);
    canvas.restore();
  }

  void _sill(Canvas canvas, RoomPalette p) {
    final top = frame.back - 16, edge = frame.edge;
    const w = RoomFrame.width;
    // A deep shelf: its top runs back from the edge.
    final board = Rect.fromLTRB(0, top, w, edge - 11);
    canvas
      ..drawRect(
        board,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.lerp(p.wood, p.woodDark, .45)!,
              p.wood,
              Color.lerp(p.wood, Colors.white, .10)!,
            ],
          ).createShader(board),
      )
      ..drawRect(
        Rect.fromLTRB(0, edge - 11, w, edge),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(p.wood, Colors.white, .22)!, p.woodDark],
          ).createShader(Rect.fromLTRB(0, edge - 11, w, edge)),
      )
      ..drawRect(
        Rect.fromLTRB(0, edge, w, edge + 16),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              const Color(0xFF3A1E14).withValues(alpha: .26),
              const Color(0xFF3A1E14).withValues(alpha: 0),
            ],
          ).createShader(Rect.fromLTRB(0, edge, w, edge + 16)),
      );
    final grain = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .8
      ..color = p.woodDark.withValues(alpha: .28);
    for (final (y, a, b) in const [
      (.24, 20.0, 170.0), (.40, 210.0, 396.0), (.58, 60.0, 250.0), //
      (.76, 180.0, 402.0),
    ]) {
      final at = top + board.height * y;
      canvas.drawPath(
        Path()
          ..moveTo(a, at)
          ..quadraticBezierTo((a + b) / 2, at + 2.4, b, at),
        grain,
      );
    }
  }

  void _curtain(Canvas canvas, RoomPalette p, {required bool left}) {
    const w = RoomFrame.width;
    final foot = frame.back + 6, tie = foot * .77;
    double x(double v) => left ? v : w - v;
    final cloth = Path()
      ..moveTo(x(-6), -6)
      ..lineTo(x(64), -6)
      ..cubicTo(x(60), tie * .55, x(34), tie * .84, x(21), tie)
      ..cubicTo(x(22), tie + 34, x(30), foot - 24, x(28), foot)
      ..lineTo(x(-6), foot)
      ..close();
    canvas
      ..save()
      ..clipPath(cloth);
    canvas.drawRect(
      Rect.fromLTRB(x(-6), -6, x(70), foot).normalize(),
      Paint()..color = p.cloth,
    );
    // Folds that gather at the tie.
    for (var i = 0; i < 7; i++) {
      final a = 2.0 + i * 10.4;
      final b = 1.0 + i * 3.3;
      canvas.drawPath(
        Path()
          ..moveTo(x(a), -6)
          ..cubicTo(x(a - 1), tie * .55, x(b + 5), tie * .84, x(b), tie)
          ..cubicTo(x(b), tie + 34, x(b * 1.5), foot - 24, x(b * 1.4), foot),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.6
          ..color =
              (i.isEven
                      ? p.clothDark
                      : Color.lerp(
                          p.cloth,
                          Colors.white,
                          light.lit ? .10 : .30,
                        )!)
                  .withValues(alpha: .55)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.4),
      );
    }
    canvas.restore();
    canvas.drawLine(
      Offset(x(-6), tie + 1),
      Offset(x(23), tie - 1),
      Paint()
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round
        ..color = Color.lerp(p.cloth, Colors.white, light.lit ? .12 : .35)!,
    );
  }

  @override
  bool shouldRepaint(RoomWallPainter old) =>
      old.light != light || old.frame != frame || old.sill != sill;
}

extension on Rect {
  Rect normalize() => Rect.fromLTRB(
    math.min(left, right),
    math.min(top, bottom),
    math.max(left, right),
    math.max(top, bottom),
  );
}

/// The light an old pane throws back: a bright line at the upper left and a soft
/// darkening at the rim. For a room without a rendered pane.
class RoomGlassPainter extends CustomPainter {
  const RoomGlassPainter(this.light);
  final RoomLight light;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    final r = size.shortestSide / 2;
    canvas
      ..drawCircle(
        box.center,
        r,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0x00241420),
              const Color(0x00241420),
              const Color(0xFF241420).withValues(alpha: .18),
            ],
            stops: const [0, .84, 1],
          ).createShader(box),
      )
      ..drawArc(
        box.deflate(r * .075),
        math.pi * 1.05,
        math.pi * .34,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = r * .032
          ..color = Colors.white.withValues(alpha: light.lit ? .22 : .55)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .012),
      );
  }

  @override
  bool shouldRepaint(RoomGlassPainter old) => old.light != light;
}

/// Two chairs at a round table, for a room for two without its pictures.
class RoomTablePainter extends CustomPainter {
  const RoomTablePainter(this.light);
  final RoomLight light;

  @override
  void paint(Canvas canvas, Size size) {
    final p = RoomPalette.of(light);
    final shade = light == RoomLight.night ? .44 : .16;
    Color dim(Color c, [double more = 0]) =>
        Color.lerp(c, const Color(0xFF2A1624), (shade + more).clamp(0, 1))!;
    canvas
      ..save()
      ..scale(size.width / RoomFrame.width);
    // The rug.
    final rug = Rect.fromCenter(
      center: const Offset(206, 446),
      width: 372,
      height: 74,
    );
    canvas
      ..drawOval(rug, Paint()..color = dim(const Color(0xFF8A4A5E)))
      ..drawOval(
        rug.deflate(9),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = dim(const Color(0xFFF0C9B8)).withValues(alpha: .6),
      );
    void chair(double x, Color seed, {required bool left}) {
      final c = dim(seed), dark = dim(seed, .22);
      final lightEdge = Color.lerp(c, Colors.white, .16)!;
      canvas
        ..save()
        ..translate(x, 0);
      if (!left) canvas.scale(-1, 1);
      Paint soft(Rect box) => Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [lightEdge, c, dark],
          stops: const [0, .4, 1],
        ).createShader(box);
      for (final foot in const [-44.0, 34.0]) {
        canvas.drawRRect(
          RRect.fromLTRBR(foot, 424, foot + 8, 446, const Radius.circular(3)),
          Paint()..color = p.woodDark,
        );
      }
      final back = RRect.fromLTRBAndCorners(
        -50,
        292,
        26,
        420,
        topLeft: const Radius.circular(30),
        topRight: const Radius.circular(26),
        bottomLeft: const Radius.circular(12),
        bottomRight: const Radius.circular(12),
      );
      canvas.drawRRect(back, soft(back.outerRect));
      final seat = RRect.fromLTRBR(
        -40,
        372,
        52,
        412,
        const Radius.circular(16),
      );
      canvas.drawRRect(seat, soft(seat.outerRect));
      final front = RRect.fromLTRBR(
        -50,
        398,
        52,
        432,
        const Radius.circular(12),
      );
      canvas.drawRRect(front, Paint()..color = dark);
      final arm = RRect.fromLTRBR(
        -58,
        356,
        -30,
        432,
        const Radius.circular(14),
      );
      canvas
        ..drawRRect(arm, soft(arm.outerRect))
        ..restore();
    }

    chair(82, const Color(0xFFD5785E), left: true);
    chair(330, const Color(0xFFD0A04A), left: false);

    // The table.
    canvas.drawPath(
      Path()
        ..moveTo(196, 404)
        ..lineTo(216, 404)
        ..cubicTo(214, 430, 224, 440, 240, 452)
        ..lineTo(172, 452)
        ..cubicTo(188, 440, 198, 430, 196, 404),
      Paint()..color = p.woodDark,
    );
    final top = Rect.fromCenter(
      center: const Offset(206, 402),
      width: 196,
      height: 34,
    );
    canvas
      ..drawOval(
        top.shift(const Offset(0, 6)),
        Paint()..color = Color.lerp(p.woodDark, Colors.black, .15)!,
      )
      ..drawOval(
        top,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(0, -.6),
            radius: 1.2,
            colors: [
              Color.lerp(p.wood, const Color(0xFFFFD9A0), .45)!,
              p.wood,
              p.woodDark,
            ],
          ).createShader(top),
      );
    // The candle on its dish, under a flame at (206, 376).
    canvas
      ..drawOval(
        Rect.fromCenter(center: const Offset(206, 404), width: 44, height: 10),
        Paint()..color = dim(const Color(0xFFC9973F)),
      )
      ..drawRRect(
        RRect.fromLTRBR(199, 377, 213, 404, const Radius.circular(4)),
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFEFC9), Color(0xFFE9D2AE)],
          ).createShader(const Rect.fromLTRB(199, 377, 213, 404)),
      );
    // Three cards.
    for (final (x, a, c) in const [
      (248.0, -.20, Color(0xFFFFF6E8)),
      (258.0, .05, Color(0xFFF6DCD6)),
      (268.0, .28, Color(0xFFFFF6E8)),
    ]) {
      canvas
        ..save()
        ..translate(x, 402)
        ..rotate(a)
        ..scale(1, .42)
        ..drawRRect(
          RRect.fromLTRBR(-9, -13, 9, 13, const Radius.circular(3)),
          Paint()..color = dim(c, -.08),
        )
        ..restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(RoomTablePainter old) => old.light != light;
}
