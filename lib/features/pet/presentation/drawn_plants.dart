import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../domain/garden.dart';
import 'clay.dart';

/// The plants drawn in code, for when the rendered art cannot be read.
///
/// Each is drawn in a box 100 wide and 120 tall, standing on (50, 108).
const Size drawnPlantBox = Size(100, 120);
const Offset drawnPlantFoot = Offset(50, 108);

const _soil = Color(0xff9c7a63);
const _leaf = Color(0xff86a878);
const _deep = Color(0xff6b9070);
const _stem = Color(0xff7d9c70);

void paintDrawnPlant(Canvas canvas, PlantKind kind, int stage) {
  clay(
    canvas,
    Path()..addOval(
      Rect.fromCenter(center: const Offset(50, 108), width: 38, height: 11),
    ),
    _soil,
  );
  if (stage <= 1) {
    clayStem(canvas, const [Offset(50, 106), Offset(50, 88)], 3.4, _stem);
    clayLeaf(canvas, const Offset(50, 90), const Offset(33, 80), 8, _leaf);
    clayLeaf(canvas, const Offset(50, 90), const Offset(67, 78), 8, _leaf);
    return;
  }
  // Half grown is the whole plant, smaller: the shape is already its own.
  if (stage == 2) {
    canvas
      ..save()
      ..translate(50, 106)
      ..scale(.62)
      ..translate(-50, -106);
  }
  switch (kind) {
    case PlantKind.shrub:
      for (final (x, y, r) in const [
        (32.0, 82.0, 19.0),
        (68.0, 82.0, 19.0),
        (50.0, 66.0, 24.0),
        (50.0, 88.0, 18.0),
      ]) {
        clayBall(canvas, Offset(x, y), r, _deep);
      }
      for (final (x, y) in const [
        (27.0, 76.0),
        (40.0, 60.0),
        (56.0, 52.0),
        (64.0, 70.0),
        (76.0, 84.0),
        (48.0, 80.0),
        (34.0, 92.0),
        (60.0, 94.0),
      ]) {
        clayBall(canvas, Offset(x, y), 4.6, const Color(0xffcf6a63));
      }
    case PlantKind.fern:
      for (var i = 0; i < 7; i++) {
        final a = (-1.22 + i * .407);
        final tip = Offset(
          50 + math.sin(a) * 45,
          104 - math.cos(a) * 60 + a.abs() * 12,
        );
        final knee = Offset(50 + math.sin(a) * 18, 104 - math.cos(a) * 56);
        clayStem(canvas, [const Offset(50, 104), knee, tip], 2.6, _stem);
        for (var k = 2; k <= 8; k++) {
          final t = k / 8;
          final p = Offset.lerp(
            Offset.lerp(const Offset(50, 104), knee, t),
            Offset.lerp(knee, tip, t),
            t,
          )!;
          final len = 13 * math.sin(math.pi * (.16 + t * .74));
          final along = (tip - knee).direction;
          for (final side in const [-1, 1]) {
            clayLeaf(
              canvas,
              p,
              p + Offset.fromDirection(along + side * 1.05, len),
              3.6,
              i.isEven ? _leaf : _deep,
            );
          }
        }
      }
    case PlantKind.plume:
      for (final (x, bend) in const [
        (38.0, -26.0),
        (62.0, 26.0),
        (44.0, -12.0),
        (57.0, 14.0),
      ]) {
        clayLeaf(canvas, Offset(x, 106), Offset(x + bend, 64), 6, _leaf);
      }
      for (final (x, top) in const [(36.0, 32.0), (66.0, 38.0), (51.0, 14.0)]) {
        final to = Offset(x, top + 34);
        clayStem(canvas, [const Offset(50, 104), to], 2.8, _stem);
        clayLeaf(
          canvas,
          to + const Offset(0, 6),
          Offset(x + (x - 50) * .16, top),
          12,
          const Color(0xffe6cfa4),
        );
      }
    case PlantKind.daisy:
      for (final (x, y, r) in const [
        (32.0, 60.0, 13.0),
        (70.0, 66.0, 12.0),
        (52.0, 36.0, 17.0),
      ]) {
        clayStem(canvas, [const Offset(50, 104), Offset(x, y)], 3, _stem);
        for (var i = 0; i < 9; i++) {
          final a = i * 2 * math.pi / 9;
          clayBall(
            canvas,
            Offset(x + math.cos(a) * r * .68, y + math.sin(a) * r * .68),
            r * .42,
            const Color(0xfffbf1e2),
          );
        }
        clayBall(canvas, Offset(x, y), r * .4, const Color(0xffe7b04f));
      }
      clayLeaf(canvas, const Offset(50, 98), const Offset(28, 88), 7, _leaf);
      clayLeaf(canvas, const Offset(50, 96), const Offset(74, 88), 7, _leaf);
    case PlantKind.bell:
      clayLeaf(canvas, const Offset(48, 104), const Offset(26, 62), 9, _deep);
      clayLeaf(canvas, const Offset(52, 104), const Offset(76, 66), 9, _leaf);
      clayStem(
        canvas,
        const [Offset(50, 104), Offset(40, 20), Offset(72, 26)],
        3.2,
        _stem,
      );
      for (final (x, y, r) in const [
        (74.0, 38.0, 10.0),
        (60.0, 32.0, 8.5),
        (48.0, 40.0, 7.5),
      ]) {
        clay(
          canvas,
          Path()
            ..moveTo(x, y - r)
            ..cubicTo(
              x + r * 1.3,
              y - r * .7,
              x + r,
              y + r * .5,
              x,
              y + r * 1.4,
            )
            ..cubicTo(x - r, y + r * .5, x - r * 1.3, y - r * .7, x, y - r),
          const Color(0xffa9a6d6),
        );
      }
    case PlantKind.clover:
      for (final (x, y, r) in const [
        (30.0, 82.0, 9.0),
        (70.0, 80.0, 9.0),
        (40.0, 64.0, 10.0),
        (60.0, 92.0, 8.0),
      ]) {
        clayStem(canvas, [const Offset(50, 104), Offset(x, y)], 2.6, _stem);
        for (var i = 0; i < 3; i++) {
          final a = -math.pi / 2 + i * 2 * math.pi / 3;
          clayBall(
            canvas,
            Offset(x + math.cos(a) * r * .72, y + math.sin(a) * r * .72),
            r * .72,
            _leaf,
          );
        }
      }
      clayStem(canvas, const [Offset(50, 104), Offset(60, 52)], 2.6, _stem);
      clayBall(canvas, const Offset(60, 48), 11, const Color(0xffe6b3b4));
  }
  if (stage == 2) canvas.restore();
}

/// Something wrapped up: what a found thing looks like when its picture cannot
/// be read. Drawn in a unit square.
void paintDrawnParcel(Canvas canvas) {
  const cloth = Color(0xffb9c3d6);
  clay(
    canvas,
    Path()
      ..moveTo(.14, .62)
      ..cubicTo(.1, .98, .9, .98, .86, .62)
      ..cubicTo(.8, .44, .62, .42, .5, .36)
      ..cubicTo(.38, .42, .2, .44, .14, .62),
    cloth,
  );
  clayLeaf(canvas, const Offset(.5, .38), const Offset(.26, .12), .1, cloth);
  clayLeaf(canvas, const Offset(.5, .38), const Offset(.74, .12), .1, cloth);
  clayBall(canvas, const Offset(.5, .37), .07, const Color(0xffc98d84));
}
