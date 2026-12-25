import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../core/theme/phase_colors.dart';
import '../../../core/utils/calendar_day.dart';
import '../../tracking/domain/cycle_models.dart' show CyclePhase;
import '../domain/companion_day.dart';
import '../domain/garden.dart';
import 'clay.dart';
import 'garden_art.dart';
import 'scene_palette.dart';

/// Where each day of a bed is: a path that winds down the page, turning at
/// each side, with the days along it in order.
class BedLayout {
  BedLayout(this.width, this.days) : columns = (width / 74).floor().clamp(3, 9);

  final double width;
  final int days;
  final int columns;

  static const double rowHeight = 92;
  static const double topRoom = 78;

  /// Kept clear at the sides, so a wide fern is not cut off.
  static const double edge = 14;

  int get rows => math.max(1, (days / columns).ceil());
  double get height => topRoom + rows * rowHeight;

  Offset at(int day) {
    final row = (day - 1) ~/ columns, i = (day - 1) % columns;
    final column = row.isEven ? i : columns - 1 - i;
    final step = (width - edge * 2) / columns;
    // A slow wave, so a row is never a ruler line.
    final wave = math.sin((day - 1) * .9) * 7;
    return Offset(
      edge + step * (column + .5),
      topRoom + row * rowHeight + 44 + wave,
    );
  }

  /// Where a plant stands: a little to one side of the path.
  Offset plantAt(GardenPlant plant) =>
      at(plant.day) + Offset(plant.nudge * 8, plant.nudge * 5 - 7);
}

/// One bed, painted once: grass, the path, and a plant for each recorded day.
/// A day without a record is grass like the rest, with nothing to mark it.
class BedPainter extends CustomPainter {
  const BedPainter({
    required this.bed,
    required this.day,
    required this.palette,
    required this.phases,
    required this.art,
    required this.layout,
  });

  final GardenBed bed;
  final CompanionDay day;
  final ScenePalette palette;
  final PhaseColors phases;
  final GardenArt art;
  final BedLayout layout;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas
      ..save()
      ..clipRRect(RRect.fromRectAndRadius(rect, const Radius.circular(30)))
      ..drawRect(
        rect,
        Paint()
          ..shader = ui.Gradient.linear(rect.topCenter, rect.bottomCenter, [
            palette.ground.lighter(.26),
            palette.ground,
          ]),
      );
    _grass(canvas, size);
    _path(canvas, size);
    final plants = [...bed.plants]
      ..sort((a, b) => layout.plantAt(a).dy.compareTo(layout.plantAt(b).dy));
    for (final plant in plants) {
      art.plant(
        canvas,
        plant.kind,
        foot: layout.plantAt(plant),
        height: 66 * plant.scale,
        lean: plant.lean * math.pi / 180,
      );
    }
    if (palette.isDark) {
      canvas.drawRect(
        rect,
        Paint()..color = palette.skyTop.withValues(alpha: .2),
      );
    }
    canvas.restore();
  }

  void _grass(Canvas canvas, Size size) {
    final random = math.Random(bed.start.month * 31 + bed.start.day);
    final blade = palette.ground.darker(.2).withValues(alpha: .4);
    final count = (size.height / 13).round();
    for (var i = 0; i < count; i++) {
      final at = Offset(
        random.nextDouble() * size.width,
        20 + random.nextDouble() * (size.height - 26),
      );
      if (i % 5 == 0) {
        canvas.drawCircle(
          at,
          1.9,
          Paint()
            ..color = const Color(
              0xfffdf3e3,
            ).withValues(alpha: palette.isDark ? .45 : .9),
        );
        continue;
      }
      for (final bend in const [-3.0, 0.0, 3.0]) {
        canvas.drawPath(
          Path()
            ..moveTo(at.dx, at.dy)
            ..quadraticBezierTo(
              at.dx + bend * .3,
              at.dy - 4,
              at.dx + bend,
              at.dy - 8,
            ),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..strokeCap = StrokeCap.round
            ..color = blade,
        );
      }
    }
  }

  void _path(Canvas canvas, Size size) {
    final points = [for (var d = 1; d <= bed.length; d++) layout.at(d)];
    Paint stroke(Color c, double w) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = c;
    Path through(List<Offset> p) {
      final path = Path()..moveTo(p.first.dx, p.first.dy);
      for (var i = 1; i < p.length; i++) {
        final a = p[i - 1], b = p[i];
        final m = (a + b) / 2;
        if ((a.dx - b.dx).abs() < 2) {
          // Round the end of a row.
          final out = a.dx > size.width / 2 ? 26.0 : -26.0;
          path.cubicTo(a.dx + out, a.dy + 8, b.dx + out, b.dy - 8, b.dx, b.dy);
        } else {
          path
            ..quadraticBezierTo(a.dx, a.dy, m.dx, m.dy)
            ..lineTo(b.dx, b.dy);
        }
      }
      return path;
    }

    // In from the gate at the top.
    final first = points.first;
    final gate = Path()
      ..moveTo(first.dx + 16, 0)
      ..quadraticBezierTo(first.dx + 22, first.dy * .6, first.dx, first.dy);
    final whole = through(points);
    for (final (color, width) in [
      (palette.ground.darker(.16).withValues(alpha: .5), 27.0),
      (palette.path, 23.0),
    ]) {
      canvas
        ..drawPath(gate, stroke(color, width))
        ..drawPath(whole, stroke(color, width));
    }
    // The estimated phase colours the path a little. It is written out too,
    // on each plant's own card.
    if (!bed.isCycle) return;
    CyclePhase? phaseAt(int d) =>
        day.phaseOn(addCalendarDays(bed.start, d - 1));
    var from = 1;
    while (from <= bed.length) {
      final phase = phaseAt(from);
      var to = from;
      while (to < bed.length && phaseAt(to + 1) == phase) {
        to++;
      }
      final line = points.sublist(from - 1, math.min(to + 1, bed.length));
      if (phase != null && line.length > 1) {
        // One line for each phase, reaching the day after it.
        canvas.drawPath(
          through(line),
          stroke(phases.phase(phase).fill.withValues(alpha: .30), 11)
            ..strokeCap = StrokeCap.butt,
        );
      }
      from = to + 1;
    }
  }

  @override
  bool shouldRepaint(BedPainter old) =>
      old.bed != bed ||
      old.palette != palette ||
      old.art != art ||
      old.layout.width != layout.width;
}
