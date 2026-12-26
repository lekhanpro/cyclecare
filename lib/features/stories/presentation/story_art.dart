import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../domain/story.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Paper pictures
//
// Drawn in code as layered paper: flat shapes in one tone with a warm second
// colour, each with a thin lit edge and a soft step of shadow beneath it. No
// blur, no clip and no layer, so a rail of them costs next to nothing.
//
// Every picture is drawn on a sheet 100 wide and 74 high, standing on the
// bottom edge. A taller or wider space shows more of the ground, never a
// stretched picture.
// ─────────────────────────────────────────────────────────────────────────────

class StoryPicture extends StatelessWidget {
  const StoryPicture({super.key, required this.art, required this.tone});

  final StoryArt art;
  final AppTone tone;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: StoryArtPainter(art, tone, Theme.of(context).brightness),
      ),
    ),
  );
}

class StoryArtPainter extends CustomPainter {
  const StoryArtPainter(this.art, this.tone, this.brightness);

  final StoryArt art;
  final AppTone tone;
  final Brightness brightness;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final scale = math.min(size.width / 100, size.height / 74);
    final wide = size.width / scale;
    canvas
      ..save()
      ..translate((size.width - 100 * scale) / 2, size.height - 74 * scale)
      ..scale(scale);
    _scenes[art]!(_Paper(canvas, tone, brightness, (wide - 100) / 2));
    canvas.restore();
  }

  @override
  bool shouldRepaint(StoryArtPainter old) =>
      old.art != art || old.tone != tone || old.brightness != brightness;
}

/// Scissors, paper and glue.
class _Paper {
  _Paper(this.canvas, AppTone tone, Brightness brightness, this.over)
    : dark = brightness == Brightness.dark,
      main = tone.resolve(brightness).solid {
    // Further back is nearer the page: lighter by day, darker by night.
    const night = Color(0xFF2E2433);
    pale = dark ? _mix(main, night, 0.50) : _mix(main, sheet, 0.66);
    soft = dark ? _mix(main, night, 0.24) : _mix(main, sheet, 0.38);
    deep = _mix(main, const Color(0xFF3A2A38), dark ? 0.42 : 0.30);
  }

  final Canvas canvas;
  final bool dark;

  /// Extra width on each side of the sheet that the ground has to fill.
  final double over;
  final Color main;
  late final Color pale;
  late final Color soft;
  late final Color deep;

  Color get sheet => dark ? const Color(0xFFE9DDE2) : const Color(0xFFFFFBF7);
  Color get butter => dark ? const Color(0xFFDDB66A) : const Color(0xFFF3CB7E);
  Color get blush => dark ? const Color(0xFFCF8C94) : const Color(0xFFF0AFB2);
  Color get leaf => dark ? const Color(0xFF7E9F7C) : const Color(0xFF9DBB94);
  Color get wood => dark ? const Color(0xFF9A7663) : const Color(0xFFBF9478);
  Color get ink => const Color(0xFF4B3A45);

  static Color _mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;

  void shape(Path path, Color color, {double lift = 1}) {
    if (lift > 0) {
      canvas.drawPath(
        path.shift(Offset(0.5 * lift, 1.3 * lift)),
        Paint()..color = const Color(0xFF3A2433).withValues(alpha: 0.13),
      );
    }
    canvas
      ..drawPath(path, Paint()..color = color)
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.45
          ..color = Colors.white.withValues(alpha: dark ? 0.16 : 0.38),
      );
  }

  void dot(double x, double y, double r, Color color, {double lift = 1}) =>
      shape(
        Path()..addOval(Rect.fromCircle(center: Offset(x, y), radius: r)),
        color,
        lift: lift,
      );

  void oval(
    double x,
    double y,
    double rx,
    double ry,
    Color color, {
    double turn = 0,
    double lift = 1,
  }) => shape(
    _turned(
      Path()..addOval(
        Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2),
      ),
      x,
      y,
      turn,
    ),
    color,
    lift: lift,
  );

  /// A rounded sheet around its centre.
  void card(
    double x,
    double y,
    double w,
    double h,
    double r,
    Color color, {
    double turn = 0,
    double lift = 1,
  }) => shape(
    _turned(
      Path()..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: w, height: h),
          Radius.circular(r),
        ),
      ),
      x,
      y,
      turn,
    ),
    color,
    lift: lift,
  );

  Path _turned(Path path, double x, double y, double turn) => path.transform(
    (Matrix4.translationValues(x, y, 0)..rotateZ(turn)).storage,
  );

  /// Ground across the whole width: its height at the left, middle and right.
  void ground(double left, double middle, double right, Color color) => shape(
    Path()
      ..moveTo(-over - 2, left)
      ..quadraticBezierTo(
        50,
        middle * 2 - (left + right) / 2,
        102 + over,
        right,
      )
      ..lineTo(102 + over, 80)
      ..lineTo(-over - 2, 80)
      ..close(),
    color,
  );

  void line(List<Offset> through, Color color, double width) {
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
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );
  }

  /// A leaf or petal from ([x], [y]), pointing [turn] clockwise from up.
  void petal(
    double x,
    double y,
    double turn,
    double length,
    double width,
    Color color, {
    double lift = 0.7,
  }) => shape(
    _turned(
      Path()
        ..moveTo(0, 0)
        ..cubicTo(
          -width,
          -length * 0.35,
          -width * 0.6,
          -length * 0.9,
          0,
          -length,
        )
        ..cubicTo(width * 0.6, -length * 0.9, width, -length * 0.35, 0, 0)
        ..close(),
      x,
      y,
      turn,
    ),
    color,
    lift: lift,
  );

  void drop(
    double x,
    double y,
    double size,
    Color color, {
    double turn = 0,
  }) => shape(
    _turned(
      Path()
        ..moveTo(0, -size * 1.35)
        ..cubicTo(size * 0.3, -size * 0.7, size, -size * 0.2, size, size * 0.3)
        ..arcToPoint(Offset(-size, size * 0.3), radius: Radius.circular(size))
        ..cubicTo(-size, -size * 0.2, -size * 0.3, -size * 0.7, 0, -size * 1.35)
        ..close(),
      x,
      y,
      turn,
    ),
    color,
  );

  void heart(
    double x,
    double y,
    double size,
    Color color, {
    double turn = 0,
    double lift = 1,
  }) => shape(
    _turned(
      Path()
        ..moveTo(0, size)
        ..cubicTo(
          -size * 1.6,
          -size * 0.1,
          -size * 0.8,
          -size * 1.15,
          0,
          -size * 0.35,
        )
        ..cubicTo(size * 0.8, -size * 1.15, size * 1.6, -size * 0.1, 0, size)
        ..close(),
      x,
      y,
      turn,
    ),
    color,
    lift: lift,
  );

  /// A four-pointed twinkle.
  void twinkle(double x, double y, double size, Color color) => canvas.drawPath(
    Path()
      ..moveTo(x, y - size)
      ..quadraticBezierTo(x, y, x + size, y)
      ..quadraticBezierTo(x, y, x, y + size)
      ..quadraticBezierTo(x, y, x - size, y)
      ..quadraticBezierTo(x, y, x, y - size)
      ..close(),
    Paint()..color = color,
  );

  void flower(double x, double y, double size, Color color, Color heart) {
    for (var i = 0; i < 5; i++) {
      petal(x, y, i * math.pi * 2 / 5, size, size * 0.52, color, lift: 0.4);
    }
    dot(x, y, size * 0.27, heart, lift: 0.4);
  }

  /// Steam, or anything light that rises.
  void wisp(double x, double y, double height, Color color) {
    final path = Path()
      ..moveTo(x, y)
      ..cubicTo(
        x - 5,
        y - height * 0.3,
        x + 5,
        y - height * 0.6,
        x,
        y - height,
      );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  /// A sleeping or smiling face.
  void face(double x, double y, double size, {bool asleep = true}) {
    final color = ink.withValues(alpha: 0.75);
    for (final side in const [-1.0, 1.0]) {
      if (asleep) {
        line(
          [
            Offset(x + side * size - size * 0.42, y),
            Offset(x + side * size, y + size * 0.5),
            Offset(x + side * size + size * 0.42, y),
          ],
          color,
          size * 0.24,
        );
      } else {
        dotFlat(x + side * size, y, size * 0.2, color);
      }
      dotFlat(
        x + side * size * 1.6,
        y + size * 0.8,
        size * 0.34,
        blush.withValues(alpha: 0.7),
      );
    }
    line(
      [
        Offset(x - size * 0.4, y + size * 0.8),
        Offset(x, y + size * 1.3),
        Offset(x + size * 0.4, y + size * 0.8),
      ],
      color,
      size * 0.24,
    );
  }

  void dotFlat(double x, double y, double r, Color color) =>
      canvas.drawCircle(Offset(x, y), r, Paint()..color = color);
}

typedef _Scene = void Function(_Paper p);

final Map<StoryArt, _Scene> _scenes = {
  StoryArt.moon: (p) {
    p
      ..dot(62, 34, 27, p.pale)
      ..shape(
        Path.combine(
          PathOperation.difference,
          Path()..addOval(
            Rect.fromCircle(center: const Offset(60, 35), radius: 21),
          ),
          Path()..addOval(
            Rect.fromCircle(center: const Offset(71, 28), radius: 18),
          ),
        ),
        p.butter,
      )
      ..twinkle(76, 26, 4.5, p.sheet)
      ..twinkle(26, 26, 3.4, p.sheet)
      ..twinkle(84, 44, 2.4, p.sheet)
      ..ground(56, 48, 60, p.soft)
      ..ground(68, 62, 57, p.main);
    for (final (x, y, s) in const [(18.0, 62.0, 1.0), (27.0, 63.0, 0.75)]) {
      p
        ..petal(x, y + 4, 0, 17 * s, 7 * s, p.deep)
        ..line([Offset(x, y + 6), Offset(x, y - 6 * s)], p.soft, 0.9);
    }
  },
  StoryArt.petals: (p) {
    p
      ..dot(50, 40, 26, p.pale)
      ..ground(66, 58, 62, p.soft)
      ..line(const [Offset(50, 72), Offset(47, 58), Offset(50, 42)], p.leaf, 2)
      ..petal(48.5, 62, -1.15, 17, 6, p.leaf)
      ..petal(48.5, 58, 1.1, 15, 5.5, p.leaf);
    for (var i = 0; i < 6; i++) {
      p.petal(50, 34, i * math.pi / 3 + 0.2, 20, 9.5, p.soft, lift: 0.5);
    }
    for (var i = 0; i < 6; i++) {
      p.petal(50, 34, i * math.pi / 3 + 0.72, 14, 7.5, p.main, lift: 0.5);
    }
    p
      ..dot(50, 34, 5, p.butter)
      ..petal(19, 60, 2.1, 10, 4.6, p.main)
      ..petal(80, 55, -2.0, 9, 4.2, p.soft)
      ..petal(84, 30, 0.8, 7, 3.4, p.main);
  },
  StoryArt.sprout: (p) {
    p
      ..dot(70, 28, 13, p.butter)
      ..ground(58, 50, 60, p.pale)
      ..ground(66, 60, 64, p.soft)
      ..line(
        const [Offset(46, 66), Offset(44, 48), Offset(47, 32)],
        p.deep,
        2.4,
      )
      ..petal(46, 48, -1.0, 24, 10, p.main)
      ..petal(45.5, 42, 0.95, 26, 11, p.soft)
      ..petal(47, 34, -0.1, 17, 7, p.main)
      ..shape(
        Path()
          ..moveTo(28, 74)
          ..quadraticBezierTo(46, 54, 64, 74)
          ..close(),
        p.wood,
      )
      ..line(const [Offset(78, 70), Offset(78, 62)], p.deep, 1.2)
      ..petal(78, 64, -0.8, 7, 3, p.main)
      ..petal(78, 64, 0.8, 7, 3, p.main);
  },
  StoryArt.sun: (p) {
    for (var i = 0; i < 12; i++) {
      p.petal(
        50,
        38,
        i * math.pi / 6,
        i.isEven ? 32 : 27,
        5,
        i.isEven ? p.pale : p.soft,
        lift: 0.4,
      );
    }
    p
      ..dot(50, 38, 17, p.butter)
      ..face(50, 36, 4.2)
      ..ground(70, 58, 66, p.soft)
      ..ground(62, 70, 60, p.main)
      ..flower(20, 62, 7, p.sheet, p.butter)
      ..flower(82, 60, 6, p.sheet, p.butter);
  },
  StoryArt.bottle: (p) {
    p
      ..dot(52, 40, 27, p.pale)
      ..ground(68, 63, 66, p.soft)
      ..card(52, 17, 12, 9, 2.5, p.deep, turn: 0.12)
      ..card(51.2, 23, 17, 6, 3, p.main, turn: 0.12)
      ..card(49, 46, 36, 42, 13, p.main, turn: 0.12);
    for (var i = -1; i <= 1; i++) {
      p.line(
        [Offset(49 + i * 8.5 + 1.6, 32), Offset(49 + i * 8.5 - 1.8, 60)],
        p.soft,
        1.6,
      );
    }
    p
      ..heart(49, 45, 7.5, p.sheet, turn: 0.12)
      ..wisp(78, 40, 15, p.sheet.withValues(alpha: 0.9))
      ..wisp(85, 46, 12, p.sheet.withValues(alpha: 0.7))
      ..wisp(20, 38, 13, p.sheet.withValues(alpha: 0.8));
  },
  StoryArt.cloud: (p) {
    p
      ..dot(70, 26, 14, p.butter)
      ..shape(_cloud(56, 34, 1.15), p.soft)
      ..shape(_cloud(42, 48, 1.0), p.sheet)
      ..face(42, 47, 4.4);
    for (final (x, y) in const [(26.0, 66.0), (40.0, 70.0), (56.0, 66.0)]) {
      p.drop(x, y, 2.6, p.main);
    }
    p.twinkle(84, 50, 3, p.sheet);
  },
  StoryArt.tea: (p) {
    p
      ..dot(50, 34, 25, p.pale)
      ..ground(64, 60, 64, p.soft)
      ..wisp(42, 32, 15, p.sheet)
      ..wisp(52, 30, 18, p.sheet)
      ..oval(50, 67, 28, 4.4, p.sheet);
    p.canvas.drawCircle(
      const Offset(72, 48),
      7,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = p.main,
    );
    p
      ..shape(
        Path()
          ..moveTo(28, 38)
          ..lineTo(72, 38)
          ..cubicTo(71, 58, 63, 66, 50, 66)
          ..cubicTo(37, 66, 29, 58, 28, 38)
          ..close(),
        p.main,
      )
      ..oval(50, 38, 22, 4, p.deep, lift: 0)
      ..oval(50, 38.6, 18.5, 2.7, p.butter, lift: 0)
      ..heart(48, 51, 5.4, p.sheet)
      ..petal(16, 66, -0.5, 14, 5.4, p.leaf)
      ..petal(17, 66, 0.5, 11, 4.6, p.leaf);
  },
  StoryArt.bowl: (p) {
    p
      ..dot(50, 36, 26, p.pale)
      ..ground(66, 62, 66, p.soft)
      ..petal(35, 40, -0.55, 23, 8.5, p.leaf)
      ..petal(44, 38, -0.15, 25, 8, p.leaf)
      ..dot(58, 33, 9.5, p.blush)
      ..dot(70, 38, 7, p.butter)
      ..dot(48, 38, 7.5, p.butter)
      ..oval(36, 40, 5.5, 4, p.wood, turn: 0.4)
      ..shape(
        Path()
          ..moveTo(20, 41)
          ..lineTo(80, 41)
          ..cubicTo(79, 59, 66, 68, 50, 68)
          ..cubicTo(34, 68, 21, 59, 20, 41)
          ..close(),
        p.main,
      )
      ..line(
        const [Offset(26, 50), Offset(50, 60), Offset(74, 50)],
        p.soft,
        1.8,
      );
  },
  StoryArt.pillow: (p) {
    p
      ..shape(
        Path.combine(
          PathOperation.difference,
          Path()..addOval(
            Rect.fromCircle(center: const Offset(74, 22), radius: 12),
          ),
          Path()..addOval(
            Rect.fromCircle(center: const Offset(80, 17), radius: 10.5),
          ),
        ),
        p.butter,
      )
      ..twinkle(22, 18, 3.6, p.sheet)
      ..twinkle(48, 11, 2.4, p.sheet)
      ..shape(
        Path()
          ..moveTo(16, 44)
          ..quadraticBezierTo(14, 30, 27, 33)
          ..quadraticBezierTo(46, 29, 64, 33)
          ..quadraticBezierTo(78, 30, 75, 44)
          ..quadraticBezierTo(80, 62, 64, 58)
          ..quadraticBezierTo(46, 61, 27, 58)
          ..quadraticBezierTo(12, 62, 16, 44)
          ..close(),
        p.sheet,
      )
      ..face(45, 43, 5)
      ..ground(58, 55, 52, p.soft)
      ..ground(66, 60, 64, p.main);
    for (final (x, y) in const [
      (18.0, 69.0),
      (40.0, 67.0),
      (62.0, 67.0),
      (84.0, 70.0),
    ]) {
      p.dotFlat(x, y, 1.7, p.pale);
    }
  },
  StoryArt.drops: (p) {
    p
      ..dot(50, 38, 27, p.pale)
      ..drop(50, 40, 16, p.main)
      ..drop(26, 52, 9, p.soft)
      ..drop(76, 50, 10, p.deep)
      ..line(
        const [Offset(41, 44), Offset(43, 52), Offset(50, 53)],
        p.sheet.withValues(alpha: 0.7),
        2.2,
      )
      ..ground(70, 64, 70, p.soft)
      ..petal(16, 70, 0.3, 12, 4.6, p.leaf)
      ..petal(86, 70, -0.3, 12, 4.6, p.leaf);
  },
  StoryArt.hourglass: (p) {
    p
      ..dot(50, 38, 27, p.pale)
      ..ground(68, 63, 68, p.soft)
      ..shape(
        Path()
          ..moveTo(35, 16)
          ..lineTo(65, 16)
          ..cubicTo(65, 30, 53, 34, 53, 41)
          ..cubicTo(53, 48, 65, 52, 65, 66)
          ..lineTo(35, 66)
          ..cubicTo(35, 52, 47, 48, 47, 41)
          ..cubicTo(47, 34, 35, 30, 35, 16)
          ..close(),
        p.sheet,
      )
      ..shape(
        Path()
          ..moveTo(39.5, 26)
          ..quadraticBezierTo(50, 23, 60.5, 26)
          ..quadraticBezierTo(56, 33, 50, 39)
          ..quadraticBezierTo(44, 33, 39.5, 26)
          ..close(),
        p.main,
        lift: 0,
      )
      ..shape(
        Path()
          ..moveTo(37, 65)
          ..quadraticBezierTo(50, 45, 63, 65)
          ..close(),
        p.main,
        lift: 0,
      )
      ..line(const [Offset(50, 40), Offset(50, 54)], p.main, 1.2)
      ..card(50, 15, 38, 5.5, 2.7, p.wood)
      ..card(50, 67, 38, 5.5, 2.7, p.wood)
      ..twinkle(78, 24, 3.4, p.sheet)
      ..twinkle(22, 34, 2.8, p.sheet);
  },
  StoryArt.path: (p) {
    p
      ..dot(72, 26, 12, p.butter)
      ..ground(48, 42, 50, p.pale)
      ..ground(58, 48, 46, p.soft)
      ..ground(60, 58, 60, p.main)
      ..shape(
        Path()
          ..moveTo(30, 80)
          ..cubicTo(34, 66, 74, 68, 62, 58)
          ..cubicTo(54, 52, 50, 54, 55, 47.5)
          ..lineTo(58, 47.5)
          ..cubicTo(56, 53, 64, 52, 70, 57)
          ..cubicTo(84, 68, 52, 68, 54, 80)
          ..close(),
        p.sheet,
        lift: 0,
      );
    for (final (x, y, s) in const [
      (18.0, 60.0, 1.0),
      (86.0, 59.0, 0.8),
      (28.0, 52.0, 0.6),
    ]) {
      p
        ..line([Offset(x, y + 6 * s), Offset(x, y - 2)], p.wood, 1.6 * s)
        ..petal(x, y + 2 * s, 0, 19 * s, 9 * s, p.leaf);
    }
  },
  StoryArt.book: (p) {
    p
      ..dot(50, 34, 26, p.pale)
      ..ground(66, 62, 66, p.soft)
      ..petal(50, 44, -0.45, 24, 7, p.leaf)
      ..petal(50, 44, 0.45, 24, 7, p.leaf)
      ..flower(50, 24, 9, p.blush, p.butter);
    Path side(double way) => Path()
      ..moveTo(50, 46)
      ..quadraticBezierTo(50 + way * 14, 38, 50 + way * 32, 43)
      ..lineTo(50 + way * 32, 64)
      ..quadraticBezierTo(50 + way * 14, 59, 50, 67)
      ..close();
    p
      ..shape(side(-1).shift(const Offset(-1, 2.6)), p.main)
      ..shape(side(1).shift(const Offset(1, 2.6)), p.main)
      ..shape(side(-1), p.sheet, lift: 0.4)
      ..shape(side(1), p.sheet, lift: 0.4);
    for (var i = 0; i < 3; i++) {
      final y = 47.0 + i * 5;
      p
        ..line(
          [Offset(23, y), Offset(36, y - 2), Offset(45, y + 2.4)],
          p.pale,
          1.3,
        )
        ..line(
          [Offset(55, y + 2.4), Offset(64, y - 2), Offset(77, y)],
          p.pale,
          1.3,
        );
    }
  },
  StoryArt.thermometer: (p) {
    p
      ..dot(46, 38, 27, p.pale)
      ..dot(74, 24, 9, p.butter)
      ..ground(68, 64, 68, p.soft)
      ..card(44, 34, 13, 44, 6.5, p.sheet, turn: 0.35)
      ..dot(36.5, 57, 10, p.sheet)
      ..dot(36.5, 57, 6.4, p.main, lift: 0)
      ..line(const [Offset(37, 55), Offset(47, 27)], p.main, 4);
    for (var i = 0; i < 4; i++) {
      p.line(
        [
          Offset(54.5 - i * 2.5, 24.0 + i * 6.8),
          Offset(59 - i * 2.5, 25.6 + i * 6.8),
        ],
        p.deep,
        1.3,
      );
    }
    p
      ..petal(76, 70, -0.5, 18, 6, p.leaf)
      ..petal(77, 70, 0.4, 15, 5.4, p.leaf);
  },
  StoryArt.breeze: (p) {
    p
      ..dot(34, 32, 21, p.pale)
      ..ground(70, 64, 68, p.soft);
    // A paper fan, held open.
    for (var i = 0; i < 7; i++) {
      p.petal(
        36,
        62,
        -1.05 + i * 0.35,
        38,
        8.5,
        i.isEven ? p.main : p.soft,
        lift: 0.5,
      );
    }
    p.dot(36, 61, 4.2, p.butter);
    for (final (y, w) in const [(24.0, 24.0), (34.0, 30.0), (44.0, 22.0)]) {
      p.line(
        [Offset(66, y), Offset(66 + w * 0.5, y - 5), Offset(66 + w, y)],
        p.sheet,
        2.6,
      );
    }
  },
  StoryArt.candle: (p) {
    p
      ..dot(50, 32, 27, p.pale)
      ..dot(50, 28, 15, p.butter.withValues(alpha: 0.45), lift: 0)
      ..ground(66, 62, 66, p.soft)
      ..oval(50, 67, 25, 4.6, p.wood)
      ..card(50, 54, 22, 25, 4, p.sheet)
      ..oval(50, 42, 11, 2.8, p.pale, lift: 0)
      ..line(const [Offset(50, 42), Offset(50, 37)], p.ink, 1.1)
      ..drop(50, 31, 5, p.butter)
      ..drop(50, 32.4, 2.6, p.blush)
      ..petal(24, 66, -0.5, 19, 6.5, p.main)
      ..petal(25, 66, 0.35, 15, 5.5, p.leaf)
      ..petal(77, 66, 0.55, 17, 6, p.main)
      ..petal(76, 66, -0.3, 14, 5, p.leaf);
  },
  StoryArt.booties: (p) {
    p
      ..dot(50, 36, 27, p.pale)
      ..ground(66, 63, 66, p.soft);
    void bootie(double x, double y, double size, Color color) {
      p
        ..shape(
          Path()
            ..moveTo(x, y - 16 * size)
            ..lineTo(x + 13 * size, y - 16 * size)
            ..lineTo(x + 13 * size, y - 4 * size)
            ..cubicTo(
              x + 26 * size,
              y - 6 * size,
              x + 29 * size,
              y + 9 * size,
              x + 18 * size,
              y + 9 * size,
            )
            ..lineTo(x + 3 * size, y + 9 * size)
            ..quadraticBezierTo(x - 2 * size, y + 8 * size, x, y)
            ..close(),
          color,
        )
        ..card(
          x + 6.5 * size,
          y - 17 * size,
          17 * size,
          6 * size,
          3 * size,
          p.sheet,
        )
        ..heart(x + 14 * size, y + 1.5 * size, 3 * size, p.sheet, lift: 0);
    }

    bootie(48, 42, 1, p.soft);
    bootie(22, 53, 1.1, p.main);
    p
      ..twinkle(82, 22, 3.4, p.sheet)
      ..twinkle(20, 22, 2.6, p.sheet)
      ..flower(84, 62, 6, p.sheet, p.butter);
  },
  StoryArt.nest: (p) {
    p
      ..dot(68, 24, 11, p.butter)
      ..petal(24, 50, -0.6, 26, 9, p.leaf)
      ..petal(78, 50, 0.6, 24, 8.5, p.leaf)
      ..oval(38, 44, 8.5, 11, p.sheet, turn: -0.15)
      ..oval(62, 44, 8.5, 11, p.pale, turn: 0.15)
      ..oval(50, 41, 9, 11.5, p.sheet)
      ..shape(
        Path()
          ..moveTo(18, 48)
          ..quadraticBezierTo(50, 56, 82, 48)
          ..quadraticBezierTo(78, 72, 50, 72)
          ..quadraticBezierTo(22, 72, 18, 48)
          ..close(),
        p.wood,
      );
    for (final (y, bend) in const [(55.0, 6.0), (61.0, 5.0)]) {
      p.line(
        [Offset(25, y), Offset(50, y + bend * 2), Offset(75, y)],
        p.butter,
        1.6,
      );
    }
    p.ground(73, 71, 73, p.soft);
  },
  StoryArt.umbrella: (p) {
    for (final (x, y) in const [
      (18.0, 20.0),
      (84.0, 26.0),
      (30.0, 9.0),
      (70.0, 10.0),
    ]) {
      p.drop(x, y, 2.8, p.soft);
    }
    p
      ..ground(66, 60, 64, p.pale)
      ..ground(72, 66, 70, p.soft)
      ..line(const [Offset(50, 40), Offset(50, 62)], p.wood, 2.4)
      ..line(
        const [Offset(50, 62), Offset(50, 69), Offset(57, 65)],
        p.wood,
        2.4,
      )
      ..shape(
        Path()
          ..moveTo(18, 42)
          ..cubicTo(20, 6, 80, 6, 82, 42)
          ..quadraticBezierTo(76.7, 36, 71.3, 42)
          ..quadraticBezierTo(66, 36, 60.6, 42)
          ..quadraticBezierTo(50, 34, 39.4, 42)
          ..quadraticBezierTo(34, 36, 28.7, 42)
          ..quadraticBezierTo(23.3, 36, 18, 42)
          ..close(),
        p.main,
      )
      ..shape(
        Path()
          ..moveTo(39.4, 42)
          ..cubicTo(40, 24, 46, 16, 50, 15)
          ..cubicTo(54, 16, 60, 24, 60.6, 42)
          ..quadraticBezierTo(50, 34, 39.4, 42)
          ..close(),
        p.sheet,
        lift: 0,
      )
      ..dot(50, 14, 2, p.deep, lift: 0)
      ..flower(78, 64, 6, p.sheet, p.butter);
  },
  StoryArt.calendar: (p) {
    p
      ..dot(50, 38, 27, p.pale)
      ..ground(68, 64, 68, p.soft)
      ..card(50, 42, 46, 42, 6, p.sheet, turn: -0.05)
      ..card(49, 25.5, 46, 11, 5, p.main, turn: -0.05)
      ..card(38, 20, 3.4, 9, 1.7, p.deep)
      ..card(60, 19, 3.4, 9, 1.7, p.deep);
    for (var row = 0; row < 3; row++) {
      for (var col = 0; col < 5; col++) {
        final on = row == 1 && col > 0 && col < 4;
        p.dotFlat(
          33.5 + col * 8.2 + row * 0.4,
          38.5 + row * 8.2 - col * 0.4,
          on ? 3.1 : 2.1,
          on ? p.main : p.pale,
        );
      }
    }
  },
  StoryArt.heart: (p) {
    p
      ..dot(50, 38, 28, p.pale)
      ..petal(24, 66, -0.35, 26, 9, p.leaf)
      ..petal(76, 66, 0.35, 26, 9, p.leaf)
      ..heart(50, 38, 23, p.main)
      ..heart(50, 38, 14, p.soft, lift: 0.6)
      ..line(
        const [
          Offset(34, 40),
          Offset(44, 40),
          Offset(48, 32),
          Offset(53, 47),
          Offset(57, 40),
          Offset(66, 40),
        ],
        p.sheet,
        2.2,
      )
      ..ground(72, 66, 72, p.soft);
  },
  StoryArt.bell: (p) {
    p
      ..dot(50, 38, 27, p.pale)
      ..ground(70, 66, 70, p.soft)
      ..dot(50, 58, 5, p.deep)
      ..shape(
        Path()
          ..moveTo(50, 14)
          ..cubicTo(66, 15, 67, 30, 68, 42)
          ..quadraticBezierTo(69, 50, 75, 55)
          ..lineTo(25, 55)
          ..quadraticBezierTo(31, 50, 32, 42)
          ..cubicTo(33, 30, 34, 15, 50, 14)
          ..close(),
        p.main,
      )
      ..dot(50, 13, 3.2, p.deep)
      ..line(
        const [Offset(39, 40), Offset(39, 27), Offset(46, 21)],
        p.soft,
        2.4,
      );
    for (final (x, way) in const [(20.0, -1.0), (80.0, 1.0)]) {
      p.line(
        [Offset(x, 24), Offset(x + 6 * way, 33), Offset(x, 42)],
        p.sheet,
        2.4,
      );
    }
  },
  StoryArt.pack: (p) {
    p
      ..dot(52, 38, 27, p.pale)
      ..ground(68, 64, 68, p.soft)
      ..card(48, 40, 52, 34, 7, p.sheet, turn: -0.12);
    for (var row = 0; row < 3; row++) {
      for (var col = 0; col < 5; col++) {
        final x = 31.0 + col * 9 + row * 1.1;
        final y = 34.5 + row * 9 - col * 1.1;
        final taken = row == 0 || (row == 1 && col < 2);
        p.dotFlat(x + 0.4, y + 0.8, 3.2, p.ink.withValues(alpha: 0.12));
        p.dotFlat(x, y, 3.2, taken ? p.pale : p.main);
      }
    }
    p
      ..petal(82, 68, 0.3, 20, 7, p.leaf)
      ..petal(81, 68, -0.6, 16, 6, p.leaf);
  },
  StoryArt.cups: (p) {
    p
      ..heart(50, 21, 9, p.blush)
      ..wisp(32, 34, 10, p.sheet)
      ..wisp(68, 34, 10, p.sheet)
      ..ground(66, 63, 66, p.soft);
    void cup(double x, double way, Color color) {
      p.canvas.drawCircle(
        Offset(x + way * 15, 52),
        5.4,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.4
          ..color = color,
      );
      p
        ..card(x, 53, 28, 28, 7, color)
        ..oval(x, 40.5, 12, 2.6, p.wood, lift: 0)
        ..face(x, 52, 3.6, asleep: way > 0);
    }

    cup(32, -1, p.sheet);
    cup(68, 1, p.main);
  },
  StoryArt.journal: (p) {
    p
      ..dot(50, 36, 27, p.pale)
      ..ground(68, 64, 68, p.soft)
      ..card(45, 41, 38, 48, 5, p.deep, turn: -0.1)
      ..card(46, 40, 37, 47, 5, p.main, turn: -0.1)
      ..card(47, 32, 22, 13, 3, p.sheet, turn: -0.1)
      ..line(const [Offset(40, 31.5), Offset(54, 30)], p.pale, 1.4)
      ..line(const [Offset(40.4, 35), Offset(50, 34)], p.pale, 1.4)
      ..heart(46, 50, 4.6, p.butter)
      ..card(74, 44, 6, 38, 1.4, p.butter, turn: 0.42)
      ..shape(
        Path()
          ..moveTo(63.4, 60.2)
          ..lineTo(68.8, 62.6)
          ..lineTo(63.2, 68)
          ..close(),
        p.sheet,
        lift: 0.4,
      )
      ..card(82.2, 25.4, 6.4, 5, 1.6, p.blush, turn: 0.42);
  },
  StoryArt.ring: (p) {
    p.dot(50, 40, 28, p.pale);
    for (var i = 0; i < 16; i++) {
      final a = i / 16 * math.pi * 2 - math.pi / 2;
      final color = i < 3
          ? p.blush
          : i > 5 && i < 9
          ? p.leaf
          : p.soft;
      p.petal(
        50 + math.cos(a) * 17,
        40 + math.sin(a) * 17,
        a + math.pi / 2,
        11,
        4,
        color,
        lift: 0.4,
      );
    }
    p
      ..dot(50, 40, 12, p.sheet)
      ..heart(50, 40, 6, p.main)
      ..ground(74, 71, 74, p.soft);
  },
  StoryArt.report: (p) {
    p
      ..dot(50, 38, 27, p.pale)
      ..ground(68, 64, 68, p.soft)
      ..card(55, 40, 36, 46, 4, p.soft, turn: 0.12)
      ..card(47, 40, 36, 46, 4, p.sheet, turn: -0.05)
      ..line(const [Offset(36, 26), Offset(50, 25.4)], p.main, 2.6);
    for (final (i, h) in const [10.0, 16.0, 12.0, 19.0].indexed) {
      p.card(
        37.5 + i * 6.6,
        54 - h / 2,
        4.4,
        h,
        1.6,
        i == 3 ? p.main : p.pale,
        lift: 0,
      );
    }
    p
      ..line(const [Offset(34, 57.4), Offset(61, 56)], p.deep, 1.3)
      ..petal(80, 68, 0.3, 18, 6.4, p.leaf);
  },
  StoryArt.hills: (p) {
    p
      ..dot(34, 28, 13, p.butter)
      ..shape(_cloud(74, 22, 0.62), p.sheet)
      ..ground(44, 40, 52, p.pale)
      ..ground(60, 46, 50, p.soft)
      ..ground(58, 64, 60, p.main);
    for (final (x, y, s) in const [
      (76.0, 56.0, 1.0),
      (86.0, 58.0, 0.75),
      (16.0, 58.0, 0.7),
    ]) {
      p
        ..line([Offset(x, y + 7 * s), Offset(x, y - 2)], p.wood, 1.7 * s)
        ..petal(x, y + 2 * s, 0, 20 * s, 9.5 * s, p.leaf);
    }
    p
      ..flower(44, 68, 5, p.sheet, p.butter)
      ..flower(58, 70, 4, p.sheet, p.butter);
  },
};

Path _cloud(double x, double y, double s) => Path()
  ..moveTo(x - 26 * s, y + 9 * s)
  ..cubicTo(x - 36 * s, y + 8 * s, x - 34 * s, y - 8 * s, x - 22 * s, y - 6 * s)
  ..cubicTo(
    x - 20 * s,
    y - 20 * s,
    x + 2 * s,
    y - 22 * s,
    x + 6 * s,
    y - 11 * s,
  )
  ..cubicTo(
    x + 16 * s,
    y - 18 * s,
    x + 27 * s,
    y - 9 * s,
    x + 23 * s,
    y - 2 * s,
  )
  ..cubicTo(
    x + 34 * s,
    y - 1 * s,
    x + 32 * s,
    y + 10 * s,
    x + 23 * s,
    y + 9 * s,
  )
  ..close();
