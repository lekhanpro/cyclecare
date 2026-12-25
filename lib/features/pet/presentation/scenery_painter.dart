import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import '../domain/garden.dart';
import 'clay.dart';
import 'garden_art.dart';
import 'scene_palette.dart';

/// Where the six chosen things stand, as shares of the scene, and what each
/// place is called.
const List<({String name, double x, double y, double size})> gardenPlaces = [
  (name: 'Front left', x: .12, y: .90, size: .17),
  (name: 'Front right', x: .90, y: .735, size: .14),
  (name: 'Beside the pillow of moss', x: .29, y: .905, size: .13),
  (name: 'Under the left tree', x: .19, y: .60, size: .085),
  (name: 'Along the path', x: .70, y: .575, size: .075),
  (name: 'By the little house', x: .885, y: .555, size: .07),
];

/// Everything in the garden that holds still: sky, hills, path and the plants
/// of this bed. It is painted once and kept as a picture (see `BakedScenery`),
/// so it may be as detailed as it likes.
class SceneryPainter extends CustomPainter {
  const SceneryPainter({
    required this.palette,
    required this.art,
    this.tint,
    this.plants = const [],
    this.placed = const {},
    this.horizon = .52,
    this.rounded = true,
  });

  final ScenePalette palette;
  final GardenArt art;

  /// Light of the estimated phase, laid over the scene very thinly.
  final Color? tint;

  /// Already grown, today's not among them: that one is alive.
  final List<GardenPlant> plants;
  final Map<int, String> placed;

  /// Where the land begins, from the top.
  final double horizon;

  /// Ends in a soft hill instead of a straight edge.
  final bool rounded;

  /// Places a plant may stand: rows of a meadow, front to back, kept clear of
  /// the middle where the companion sits.
  static final List<Offset> _spots = [
    for (final (y, xs) in const [
      (.80, [.08, .93]),
      (.72, [.04, .17, .82, .97]),
      (.655, [.10, .22, .77, .90]),
      (.605, [.04, .155, .265, .735, .84, .955]),
      (.565, [.02, .10, .20, .79, .90, .985]),
      (.54, [.06, .145, .25, .75, .855, .94]),
    ])
      for (final x in xs) Offset(x, y),
  ];

  /// The spot belongs to the day, so a plant stays where it came up.
  static Offset spotFor(GardenPlant plant) {
    final n = _spots.length;
    final i = (plant.day * 11 + (plant.day - 1) ~/ n) % n;
    final spot = _spots[i];
    return Offset(
      (spot.dx + plant.nudge * .018).clamp(.015, .985),
      spot.dy + plant.nudge * .006,
    );
  }

  /// Things farther up the meadow are smaller.
  static double heightAt(double y) =>
      ui.lerpDouble(.085, .24, ((y - .53) / .34).clamp(0, 1))!;

  Path _hill(Size s, double base, double lift, double phase, double waves) {
    final path = Path()..moveTo(0, s.height);
    for (var i = 0; i <= 40; i++) {
      final x = i / 40;
      final y =
          base -
          lift *
              (.5 +
                  .5 * math.sin(x * math.pi * waves + phase) * .7 +
                  .15 * math.sin(x * math.pi * waves * 2.3 + phase * 2));
      path.lineTo(x * s.width, y * s.height);
    }
    return path
      ..lineTo(s.width, s.height)
      ..close();
  }

  void _land(Canvas canvas, Size s, Path hill, Color color, double top) {
    canvas
      ..drawPath(
        hill,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(0, top * s.height),
            Offset(0, (top + .4) * s.height),
            [color.lighter(.24), color],
          ),
      )
      // The light catches the top of the hill.
      ..drawPath(
        hill,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = color.lighter(.5).withValues(alpha: .55),
      );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, p = palette;
    canvas.save();
    if (rounded) {
      // Ends like a hill, so the page below looks like more of the same land.
      canvas.clipPath(
        Path()
          ..lineTo(w, 0)
          ..lineTo(w, h * .965)
          ..quadraticBezierTo(w * .72, h * 1.012, w * .46, h * .985)
          ..quadraticBezierTo(w * .2, h * .955, 0, h * .99)
          ..close(),
      );
    }
    _sky(canvas, size);

    final top = horizon;
    _land(canvas, size, _hill(size, top - .005, .11, .6, 1.7), p.far, top - .1);
    _trees(canvas, size, top - .035);
    _land(
      canvas,
      size,
      _hill(size, top + .05, .085, 3.4, 1.3),
      p.mid,
      top - .04,
    );
    _house(canvas, Offset(w * .895, h * (top + .005)), h * .085);
    _land(canvas, size, _hill(size, top + .075, .05, 5.2, 1.1), p.ground, top);
    _path(canvas, size, top);
    _tufts(canvas, size, top);

    if (tint case final tint?) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = ui.Gradient.linear(Offset.zero, Offset(0, h), [
            tint.withValues(alpha: .14),
            tint.withValues(alpha: .10),
          ]),
      );
    }

    // Back to front: what stands lower on the page stands nearer.
    final things = <(double, VoidCallback)>[
      for (final plant in plants)
        if (spotFor(plant) case final spot)
          (
            spot.dy,
            () => art.plant(
              canvas,
              plant.kind,
              foot: Offset(spot.dx * w, spot.dy * h),
              height: heightAt(spot.dy) * h * plant.scale,
              lean: plant.lean * math.pi / 180,
            ),
          ),
      for (final MapEntry(key: slot, value: id) in placed.entries)
        if (gardenPlaces[slot] case final place)
          (
            place.y,
            () {
              final box = Rect.fromCenter(
                center: Offset(place.x * w, (place.y - place.size / 2) * h),
                width: place.size * h,
                height: place.size * h,
              );
              _shadow(canvas, box.bottomCenter, box.width * .42);
              art.thing(canvas, id, box);
            },
          ),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    for (final (_, draw) in things) {
      draw();
    }
    if (p.isDark) {
      // Night falls on the plants as well.
      canvas.drawRect(
        Rect.fromLTRB(0, h * (top - .02), w, h),
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(0, h * (top - .02)),
            Offset(0, h),
            [p.skyTop.withValues(alpha: .30), p.skyTop.withValues(alpha: .16)],
          ),
      );
    }
    canvas.restore();
  }

  void _shadow(Canvas canvas, Offset at, double r) => canvas
    ..save()
    ..translate(at.dx, at.dy)
    ..scale(1, .24)
    ..drawCircle(
      Offset.zero,
      r,
      Paint()
        ..shader = ui.Gradient.radial(Offset.zero, r, const [
          Color(0x55352c3c),
          Color(0x00352c3c),
        ]),
    )
    ..restore();

  void _sky(Canvas canvas, Size s) {
    final p = palette, w = s.width, h = s.height;
    canvas.drawRect(
      Offset.zero & s,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, h * (horizon + .06)),
          [p.skyTop, p.skyMid, p.skyLow],
          const [0, .58, 1],
        ),
    );
    final random = math.Random(7);
    if (p.stars > 0) {
      for (var i = 0; i < 46; i++) {
        final at = Offset(
          random.nextDouble() * w,
          math.pow(random.nextDouble(), 1.4) * h * horizon * .9,
        );
        canvas.drawCircle(
          at,
          .7 + random.nextDouble() * 1.1,
          Paint()
            ..color = const Color(
              0xfffff6dc,
            ).withValues(alpha: p.stars * (.35 + .6 * random.nextDouble())),
        );
      }
    }
    final sun = Offset(w * .2, h * .27), r = h * .052;
    canvas.drawCircle(
      sun,
      r * 4.6,
      Paint()
        ..shader = ui.Gradient.radial(sun, r * 4.6, [
          p.sun.withValues(alpha: p.isDark ? .26 : .55),
          p.sun.withValues(alpha: 0),
        ]),
    );
    clayBall(canvas, sun, r, p.sun);
    if (p.stars == 1) {
      // A crescent, cut with the sky it stands in.
      canvas.drawCircle(
        sun + Offset(r * .55, -r * .3),
        r * .92,
        Paint()..color = Color.lerp(p.skyTop, p.skyMid, .62)!,
      );
    }
    for (final (x, y, z) in const [
      (.80, .17, 1.0),
      (.42, .10, .62),
      (.985, .33, .7),
      (.05, .40, .6),
    ]) {
      _cloud(canvas, Offset(x * w, y * h), h * .055 * z);
    }
  }

  void _cloud(Canvas canvas, Offset c, double r) {
    final path = Path();
    for (final (x, y, z) in const [
      (-1.7, .25, .62),
      (-.75, -.12, .95),
      (.35, -.35, 1.12),
      (1.35, .02, .85),
      (2.1, .32, .52),
    ]) {
      path.addOval(
        Rect.fromCircle(center: c + Offset(x * r, y * r), radius: r * z),
      );
    }
    path.addRRect(
      RRect.fromLTRBR(
        c.dx - r * 2.3,
        c.dy,
        c.dx + r * 2.6,
        c.dy + r * .86,
        Radius.circular(r * .5),
      ),
    );
    final b = path.getBounds(), alpha = palette.isDark ? .5 : .92;
    canvas.drawPath(
      path,
      Paint()
        ..shader = ui.Gradient.linear(b.topCenter, b.bottomCenter, [
          palette.cloud.lighter(.35).withValues(alpha: alpha),
          Color.lerp(
            palette.cloud,
            palette.skyMid,
            .45,
          )!.withValues(alpha: alpha),
        ]),
    );
  }

  void _trees(Canvas canvas, Size s, double y) {
    final green = Color.lerp(palette.far, palette.ground, .55)!;
    for (final (x, dy, r) in const [
      (.02, .004, .034),
      (.075, -.012, .046),
      (.135, .006, .032),
      (.60, -.008, .026),
      (.645, .002, .034),
      (.70, -.004, .024),
    ]) {
      final c = Offset(x * s.width, (y + dy - r) * s.height);
      canvas.drawLine(
        c,
        c + Offset(0, r * 1.7 * s.height),
        Paint()
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round
          ..color = green.darker(.35),
      );
      clayBall(canvas, c, r * s.height, green);
    }
  }

  void _house(Canvas canvas, Offset foot, double u) {
    final p = palette;
    final wall = Color.lerp(
      const Color(0xfffbeedb),
      p.mid,
      p.isDark ? .62 : .1,
    )!;
    final roof = Color.lerp(
      const Color(0xffd08a78),
      p.far,
      p.isDark ? .55 : .12,
    )!;
    clay(
      canvas,
      Path()..addRRect(
        RRect.fromLTRBR(
          foot.dx - u * .42,
          foot.dy - u * .62,
          foot.dx + u * .42,
          foot.dy + u * .2,
          Radius.circular(u * .09),
        ),
      ),
      wall,
    );
    clay(
      canvas,
      Path()
        ..moveTo(foot.dx - u * .60, foot.dy - u * .52)
        ..quadraticBezierTo(
          foot.dx - u * .06,
          foot.dy - u * 1.3,
          foot.dx + u * .02,
          foot.dy - u * 1.18,
        )
        ..quadraticBezierTo(
          foot.dx + u * .12,
          foot.dy - u * 1.22,
          foot.dx + u * .60,
          foot.dy - u * .52,
        )
        ..quadraticBezierTo(
          foot.dx,
          foot.dy - u * .40,
          foot.dx - u * .60,
          foot.dy - u * .52,
        ),
      roof,
    );
    final window = Offset(foot.dx - u * .02, foot.dy - u * .28);
    if (p.lamps > 0) {
      canvas.drawCircle(
        window,
        u * .9,
        Paint()
          ..shader = ui.Gradient.radial(window, u * .9, [
            const Color(0xffffd98f).withValues(alpha: .5 * p.lamps),
            const Color(0x00ffd98f),
          ]),
      );
    }
    canvas.drawCircle(
      window,
      u * .13,
      Paint()
        ..color = Color.lerp(
          const Color(0xffa9bcc4),
          const Color(0xffffe2a0),
          p.lamps,
        )!,
    );
  }

  void _path(Canvas canvas, Size s, double top) {
    // From the little house, round behind the companion and out at the front.
    final centre = <(double, double, double)>[
      (.872, top + .045, .008),
      (.80, top + .06, .012),
      (.66, top + .085, .02),
      (.60, top + .13, .034),
      (.66, top + .20, .056),
      (.62, top + .30, .092),
      (.46, top + .40, .13),
      (.36, top + .52, .18),
    ];
    final left = <Offset>[], right = <Offset>[];
    for (final (x, y, half) in centre) {
      left.add(Offset((x - half) * s.width, y * s.height));
      right.add(Offset((x + half) * s.width, y * s.height));
    }
    Path through(List<Offset> a, List<Offset> b) {
      final path = Path()..moveTo(a.first.dx, a.first.dy);
      void along(List<Offset> q) {
        for (var i = 1; i < q.length - 1; i++) {
          final m = (q[i] + q[i + 1]) / 2;
          path.quadraticBezierTo(q[i].dx, q[i].dy, m.dx, m.dy);
        }
        path.lineTo(q.last.dx, q.last.dy);
      }

      along(a);
      path.lineTo(b.last.dx, b.last.dy);
      along(b.reversed.toList());
      return path..close();
    }

    final path = through(left, right);
    canvas
      ..drawPath(
        path,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(0, top * s.height),
            Offset(0, s.height),
            [palette.path.lighter(.2), palette.path],
          ),
      )
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = palette.ground.darker(.18).withValues(alpha: .35),
      );
    final random = math.Random(4);
    for (var i = 0; i < 16; i++) {
      final (x, y, half) = centre[3 + random.nextInt(5)];
      final at = Offset(
        (x + (random.nextDouble() - .5) * half * 1.3) * s.width,
        (y + (random.nextDouble() - .5) * .05) * s.height,
      );
      final r = half * s.width * (.05 + random.nextDouble() * .06);
      clay(
        canvas,
        Path()..addOval(Rect.fromCenter(center: at, width: r * 2.2, height: r)),
        palette.path.darker(.16),
      );
    }
  }

  void _tufts(Canvas canvas, Size s, double top) {
    final random = math.Random(11), blade = palette.ground.darker(.2);
    for (var i = 0; i < 46; i++) {
      final y = top + .07 + math.pow(random.nextDouble(), .8) * (.42);
      final x = random.nextDouble();
      final near = ((y - top) / .48).clamp(.2, 1.0);
      final at = Offset(x * s.width, y * s.height);
      final size = s.height * .017 * near;
      if (i % 4 == 0) {
        // Small flowers nobody planted. They mean nothing.
        canvas.drawCircle(
          at,
          size * .34,
          Paint()
            ..color = Color.lerp(
              i % 8 == 0 ? const Color(0xfffdf3e3) : const Color(0xfff3d3a6),
              palette.ground,
              palette.isDark ? .5 : .08,
            )!,
        );
        continue;
      }
      for (final bend in const [-.7, 0.0, .7]) {
        canvas.drawPath(
          Path()
            ..moveTo(at.dx, at.dy)
            ..quadraticBezierTo(
              at.dx + bend * size * .3,
              at.dy - size * .7,
              at.dx + bend * size,
              at.dy - size * (1.25 - bend.abs() * .3),
            ),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = 1.7 * near
            ..color = blade.withValues(alpha: .55),
        );
      }
    }
  }

  @override
  bool shouldRepaint(SceneryPainter old) =>
      old.palette != palette ||
      old.art != art ||
      old.tint != tint ||
      old.horizon != horizon ||
      old.rounded != rounded ||
      !mapEquals(old.placed, placed) ||
      old.plants.length != plants.length ||
      !_samePlants(old.plants, plants);

  static bool _samePlants(List<GardenPlant> a, List<GardenPlant> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i].date != b[i].date || a[i].kind != b[i].kind) return false;
    }
    return true;
  }
}
