import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tones.dart';

part 'paper_home.dart';
part 'paper_scenes.dart';
part 'paper_figures.dart';
part 'paper_together.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Cut paper
//
// Small pictures drawn in code: a few soft shapes laid over each other, each
// with a thin flat shadow, in the colours of one [AppTone]. They belong to
// cards and page headers, so a picture says "tea" or "rest" and never states a
// fact.
//
//   PictureCard(title: 'Rest', tone: AppTone.blue,
//       picture: PaperArt(ArtScene.blanket, tone: AppTone.blue))
//
// A picture stands on the bottom edge of its box. Its ground runs to both sides
// whatever the shape, so the same scene fits a card and a wide header.
// ─────────────────────────────────────────────────────────────────────────────

enum ArtScene {
  moonHills(_moonHills),
  teaCup(_teaCup),
  hotWaterBottle(_hotWaterBottle),
  leaves(_leaves),
  blanket(_blanket),
  waterGlass(_waterGlass),
  book(_book),
  flower(_flower),
  bath(_bath),
  sunWindow(_sunWindow),

  /// A way through the hills: going out, and movement.
  path(_path),
  bowl(_bowl),

  /// Shelter, for protection and staying well.
  umbrella(_umbrella),

  /// A page being filled in: records and questions.
  notebook(_notebook),

  // Around the house, for two people who live in it.
  twoCups(_twoCups),
  sofa(_sofa),
  laundry(_laundry),

  // A person, at ease. Faceless, and dressed in the tone.
  kneesToChest(_kneesToChest),
  childsPose(_childsPose),
  catStretch(_catStretch),
  sideRest(_sideRest),

  // The three steps of looking after a chest or breasts.
  chestLook(_chestLook),
  chestFeel(_chestFeel),
  chestNipples(_chestNipples),

  // Time for two people in one room.
  twoMugs(_twoMugs),
  cardFan(_cardFan),
  hiddenCard(_hiddenCard),
  lightsOut(_lightsOut),
  twoCircles(_twoCircles),
  twoChairs(_twoChairs),
  warmTowels(_warmTowels),
  keepsakes(_keepsakes),
  dayMarked(_dayMarked);

  const ArtScene(this._paint);
  final void Function(_Paper paper) _paint;
}

class PaperArt extends StatelessWidget {
  const PaperArt(this.scene, {super.key, this.tone = AppTone.neutral});

  final ArtScene scene;
  final AppTone tone;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size.infinite,
      painter: PaperArtPainter(
        scene: scene,
        tone: tone,
        brightness: Theme.of(context).brightness,
      ),
    ),
  );
}

class PaperArtPainter extends CustomPainter {
  const PaperArtPainter({
    required this.scene,
    required this.tone,
    required this.brightness,
  });

  final ArtScene scene;
  final AppTone tone;
  final Brightness brightness;

  /// The box a scene is drawn in. It stands on 0, with 0 in the middle.
  static const double _width = 132, _height = 104;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final scale = math.min(size.width / _width, size.height / _height);
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..translate(size.width / 2, size.height)
      ..scale(scale);
    scene._paint(
      _Paper(
        canvas,
        _Ink.of(tone, brightness),
        half: size.width / scale / 2,
        top: -size.height / scale,
      ),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(PaperArtPainter old) =>
      old.scene != scene || old.tone != tone || old.brightness != brightness;
}

/// The papers one scene is cut from, back to front.
class _Ink {
  const _Ink._({
    required this.far,
    required this.near,
    required this.main,
    required this.deep,
    required this.paper,
    required this.warm,
    required this.warmDeep,
    required this.leaf,
    required this.shade,
  });

  static final Map<(AppTone, Brightness), _Ink> _made = {};
  static _Ink of(AppTone tone, Brightness b) =>
      _made[(tone, b)] ??= _Ink._mix(tone, b == Brightness.dark);

  factory _Ink._mix(AppTone tone, bool dark) {
    final card = dark ? AppColors.darkPaper : AppColors.paper;
    Color on(Color seed, double a) =>
        Color.alphaBlend(seed.withValues(alpha: a), card);
    final seed = tone.seed;
    // One warm or cool companion, so a scene is never a single colour.
    final second = switch (tone) {
      AppTone.rose => AppTone.honey,
      AppTone.peach => AppTone.rose,
      AppTone.violet => AppTone.peach,
      AppTone.clay => AppTone.honey,
      AppTone.teal => AppTone.peach,
      AppTone.blue => AppTone.honey,
      AppTone.magenta => AppTone.peach,
      AppTone.sage => AppTone.peach,
      AppTone.honey => AppTone.clay,
      AppTone.neutral => AppTone.peach,
    }.seed;
    const night = Color(0xFF2A2130);
    return _Ink._(
      far: on(seed, dark ? .34 : .30),
      near: on(seed, dark ? .52 : .50),
      main: on(seed, dark ? .80 : .82),
      deep: Color.lerp(seed, night, dark ? .64 : .34)!,
      paper: dark ? const Color(0xFFEADFDB) : const Color(0xFFFFFAF3),
      warm: on(second, dark ? .82 : .72),
      warmDeep: Color.lerp(second, night, .22)!,
      leaf: on(
        tone == AppTone.sage ? const Color(0xFF4F7F5C) : AppTone.sage.seed,
        dark ? .84 : .86,
      ),
      shade: night.withValues(alpha: dark ? .30 : .13),
    );
  }

  final Color far, near, main, deep, paper, warm, warmDeep, leaf, shade;
}

/// The table the shapes are laid on, with the few cuts every scene uses.
class _Paper {
  _Paper(this.canvas, this.ink, {required this.half, required this.top});

  final Canvas canvas;
  final _Ink ink;

  /// Half of the width in sight, and the top edge, in the scene's units.
  final double half;
  final double top;

  bool get wide => half > 82;

  /// One piece of paper, with its shadow on what is behind it.
  void cut(Path path, Color color, {double lift = 1.6}) {
    if (lift > 0) {
      canvas.drawPath(
        path.shift(Offset(lift * .5, lift)),
        Paint()..color = ink.shade,
      );
    }
    canvas.drawPath(path, Paint()..color = color);
  }

  void disc(double x, double y, double r, Color color, {double lift = 1.6}) =>
      cut(
        Path()..addOval(Rect.fromCircle(center: Offset(x, y), radius: r)),
        color,
        lift: lift,
      );

  void oval(
    double x,
    double y,
    double w,
    double h,
    Color color, {
    double lift = 1.6,
  }) => cut(
    Path()..addOval(Rect.fromCenter(center: Offset(x, y), width: w, height: h)),
    color,
    lift: lift,
  );

  void slab(
    double l,
    double t,
    double r,
    double b,
    double radius,
    Color color, {
    double lift = 1.6,
  }) => cut(
    Path()..addRRect(RRect.fromLTRBR(l, t, r, b, Radius.circular(radius))),
    color,
    lift: lift,
  );

  /// A line of thread or pencil.
  void line(Path path, Color color, double width) => canvas.drawPath(
    path,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color,
  );

  /// Ground across the whole width: [y] at the middle, higher by [rise] at one
  /// side of its wave.
  void hill(double y, double rise, double phase, Color color) {
    final l = -half - 4, r = half + 4;
    final path = Path()..moveTo(l, 4);
    for (var i = 0; i <= 24; i++) {
      final x = l + (r - l) * i / 24;
      path.lineTo(x, y - rise * math.sin(x / 38 + phase));
    }
    cut(
      path
        ..lineTo(r, 4)
        ..close(),
      color,
      lift: -1.4,
    );
    // The shadow falls on what is behind, which is above the edge.
  }

  /// A leaf from [from] towards angle (0 is right, up is minus).
  void leaf(
    double x,
    double y,
    double angle,
    double length,
    Color color, {
    double plump = .30,
    double lift = 1,
  }) {
    final to = Offset(math.cos(angle), math.sin(angle)) * length;
    final side = Offset(-to.dy, to.dx) * plump;
    final from = Offset(x, y);
    final a = from + to * .38, b = from + to * .8;
    cut(
      Path()
        ..moveTo(from.dx, from.dy)
        ..cubicTo(
          a.dx + side.dx,
          a.dy + side.dy,
          b.dx + side.dx * .8,
          b.dy + side.dy * .8,
          from.dx + to.dx,
          from.dy + to.dy,
        )
        ..cubicTo(
          b.dx - side.dx * .8,
          b.dy - side.dy * .8,
          a.dx - side.dx,
          a.dy - side.dy,
          from.dx,
          from.dy,
        ),
      color,
      lift: lift,
    );
  }

  /// A stem with pairs of leaves, bending towards [bend].
  void sprig(
    double x,
    double y,
    double height,
    double bend,
    Color color, {
    int pairs = 3,
    double size = 13,
  }) {
    final tip = Offset(x + bend, y - height);
    final mid = Offset(x, y - height * .55);
    line(
      Path()
        ..moveTo(x, y)
        ..quadraticBezierTo(mid.dx, mid.dy, tip.dx, tip.dy),
      color,
      1.8,
    );
    Offset at(double t) =>
        Offset(x, y) * ((1 - t) * (1 - t)) +
        mid * (2 * t * (1 - t)) +
        tip * (t * t);
    for (var i = 0; i < pairs; i++) {
      final t = .34 + .52 * i / math.max(1, pairs - 1);
      final p = at(t);
      final grow = size * (1.1 - .28 * i / pairs);
      final lean = bend / height;
      leaf(p.dx, p.dy, -math.pi / 2 + .95 + lean, grow, color);
      leaf(p.dx, p.dy, -math.pi / 2 - .95 + lean, grow, color);
    }
    leaf(tip.dx, tip.dy + 2, -math.pi / 2 + bend / height, size, color);
  }

  void cloud(double x, double y, double s, Color color) => cut(
    Path()
      ..addRRect(
        RRect.fromLTRBR(
          x - 17 * s,
          y - 6 * s,
          x + 17 * s,
          y + 5 * s,
          Radius.circular(5.5 * s),
        ),
      )
      ..addOval(
        Rect.fromCircle(center: Offset(x - 5 * s, y - 6 * s), radius: 7 * s),
      )
      ..addOval(
        Rect.fromCircle(center: Offset(x + 6 * s, y - 4 * s), radius: 5.5 * s),
      ),
    color,
    lift: 1,
  );

  /// A four-pointed star.
  void star(double x, double y, double r, Color color) {
    final p = Path()..moveTo(x, y - r);
    for (final (dx, dy) in const [
      (1.0, 0.0),
      (0.0, 1.0),
      (-1.0, 0.0),
      (0.0, -1.0),
    ]) {
      p.quadraticBezierTo(x, y, x + dx * r, y + dy * r);
    }
    canvas.drawPath(p, Paint()..color = color);
  }

  void heart(double x, double y, double r, Color color, {double lift = 1}) =>
      cut(
        Path()
          ..moveTo(x, y + r * .95)
          ..cubicTo(
            x - r * 1.7,
            y - r * .1,
            x - r * .95,
            y - r * 1.35,
            x,
            y - r * .45,
          )
          ..cubicTo(
            x + r * .95,
            y - r * 1.35,
            x + r * 1.7,
            y - r * .1,
            x,
            y + r * .95,
          ),
        color,
        lift: lift,
      );

  /// Warm air rising in a slow curl.
  void steam(double x, double y, double h, Color color) => line(
    Path()
      ..moveTo(x, y)
      ..cubicTo(x - 7, y - h * .35, x + 7, y - h * .6, x, y - h),
    color,
    2.6,
  );
}
