import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../pet/presentation/clay.dart';
import '../domain/week_object.dart';

/// A [WeekObject] in the same soft clay and paper as the garden, with a line
/// along the side that is compared. Decorative: the words beside it say it all.
class WeekObjectArt extends StatelessWidget {
  const WeekObjectArt({
    super.key,
    required this.object,
    required this.ink,
    this.measure = true,
  });

  final WeekObject object;

  /// Colour of the measuring line.
  final Color ink;
  final bool measure;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: AspectRatio(
        aspectRatio: 200 / 170,
        child: CustomPaint(painter: _ObjectPainter(object, ink, measure)),
      ),
    ),
  );
}

class _ObjectPainter extends CustomPainter {
  const _ObjectPainter(this.object, this.ink, this.measure);

  final WeekObject object;
  final Color ink;
  final bool measure;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / 200, size.height / 170);
    if (!measure) canvas.translate(object.upright ? -8 : 0, 6);
    final span = _draw(canvas, object);
    if (measure) _measure(canvas, span.$1, span.$2);
    canvas.restore();
  }

  void _measure(Canvas canvas, double from, double to) {
    final paint = Paint()
      ..color = ink
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    if (object.upright) {
      const x = 24.0;
      canvas
        ..drawLine(Offset(x, from), Offset(x, to), paint)
        ..drawLine(Offset(x - 5, from), Offset(x + 5, from), paint)
        ..drawLine(Offset(x - 5, to), Offset(x + 5, to), paint);
    } else {
      const y = 160.0;
      canvas
        ..drawLine(Offset(from, y), Offset(to, y), paint)
        ..drawLine(Offset(from, y - 5), Offset(from, y + 5), paint)
        ..drawLine(Offset(to, y - 5), Offset(to, y + 5), paint);
    }
  }

  @override
  bool shouldRepaint(_ObjectPainter old) =>
      old.object != object || old.ink != ink || old.measure != measure;
}

const _cream = Color(0xfff6ead9);
const _white = Color(0xfffaf4ec);
const _wood = Color(0xffd3a878);
const _bark = Color(0xffb98658);
const _plum = Color(0xff9b6b83);
const _rose = Color(0xffd98c97);
const _teal = Color(0xff7fb0a8);
const _blue = Color(0xff8fadd0);
const _honey = Color(0xffe3b965);
const _leaf = Color(0xff86a878);
const _steel = Color(0xffb9bcc6);
const _slate = Color(0xff6f7486);

Path _box(double l, double t, double w, double h, double r) => Path()
  ..addRRect(
    RRect.fromRectAndRadius(Rect.fromLTWH(l, t, w, h), Radius.circular(r)),
  );

Path _oval(double cx, double cy, double w, double h) =>
    Path()
      ..addOval(Rect.fromCenter(center: Offset(cx, cy), width: w, height: h));

/// Where it rests. A gradient, so no blur is needed.
void _ground(Canvas canvas, double y, double width, [double x = 100]) {
  final rect = Rect.fromCircle(center: Offset.zero, radius: width / 2);
  canvas
    ..save()
    ..translate(x, y)
    ..scale(1, .1 + 3 / width)
    ..drawCircle(
      Offset.zero,
      width / 2,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x593b2f3f), Color(0x2e3b2f3f), Color(0x003b2f3f)],
          stops: [0, .6, 1],
        ).createShader(rect),
    )
    ..restore();
}

void _line(Canvas canvas, List<Offset> points, Color color, double width) =>
    clayStem(canvas, points, width, color);

/// Draws [object] in a 200 by 170 box and returns where the compared side
/// starts and ends: across for most, downward for one that stands.
(double, double) _draw(Canvas canvas, WeekObject object) {
  switch (object) {
    case WeekObject.pinHead:
      _line(canvas, const [Offset(116, 58), Offset(184, 6)], _steel, 9);
      _line(canvas, const [Offset(118, 54), Offset(182, 5)], _white, 2);
      clayBall(canvas, const Offset(92, 84), 52, _rose);
      return (40, 144);

    case WeekObject.lentil:
      _ground(canvas, 128, 150);
      clay(canvas, _oval(100, 88, 124, 78), const Color(0xffc98a56));
      clay(canvas, _oval(96, 82, 92, 48), const Color(0xffd79c69));
      return (38, 162);

    case WeekObject.button:
      _ground(canvas, 142, 116);
      clayBall(canvas, const Offset(100, 84), 57, _plum);
      canvas.drawCircle(
        const Offset(100, 84),
        43,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..color = _plum.darker(.2),
      );
      for (final (x, y) in const [(88, 72), (112, 72), (88, 96), (112, 96)]) {
        canvas.drawCircle(
          Offset(x.toDouble(), y.toDouble()),
          6.5,
          Paint()..color = _plum.darker(.62),
        );
      }
      return (43, 157);

    case WeekObject.hazelnut:
      _ground(canvas, 142, 110);
      clay(
        canvas,
        Path()
          ..moveTo(48, 72)
          ..cubicTo(46, 118, 76, 140, 100, 146)
          ..cubicTo(124, 140, 154, 118, 152, 72)
          ..close(),
        _bark,
      );
      clay(
        canvas,
        Path()
          ..moveTo(46, 74)
          ..cubicTo(48, 34, 76, 22, 100, 20)
          ..cubicTo(124, 22, 152, 34, 154, 74)
          ..quadraticBezierTo(140, 86, 126, 76)
          ..quadraticBezierTo(112, 88, 100, 77)
          ..quadraticBezierTo(88, 88, 74, 76)
          ..quadraticBezierTo(60, 86, 46, 74),
        const Color(0xffa9b27c),
      );
      return (46, 154);

    case WeekObject.cherry:
      _ground(canvas, 146, 106);
      _line(
        canvas,
        const [Offset(100, 54), Offset(104, 22), Offset(136, 8)],
        const Color(0xff8b9a5e),
        5,
      );
      clayLeaf(canvas, const Offset(134, 9), const Offset(178, 34), 13, _leaf);
      clay(
        canvas,
        Path()
          ..moveTo(100, 56)
          ..cubicTo(120, 38, 152, 54, 152, 92)
          ..cubicTo(152, 126, 126, 146, 100, 146)
          ..cubicTo(74, 146, 48, 126, 48, 92)
          ..cubicTo(48, 54, 80, 38, 100, 56),
        const Color(0xffc4566a),
      );
      canvas.drawOval(
        const Rect.fromLTWH(66, 68, 18, 24),
        Paint()..color = const Color(0x66fff4ee),
      );
      return (48, 152);

    case WeekObject.strawberry:
      _ground(canvas, 152, 70, 112);
      clay(
        canvas,
        Path()
          ..moveTo(112, 152)
          ..cubicTo(80, 142, 54, 92, 66, 60)
          ..cubicTo(76, 36, 100, 42, 112, 46)
          ..cubicTo(124, 42, 148, 36, 158, 60)
          ..cubicTo(170, 92, 144, 142, 112, 152),
        const Color(0xffd9636c),
      );
      for (final (x, y) in const [
        (84, 68), (108, 66), (134, 68), (94, 88), (122, 88), (146, 86), //
        (84, 106), (110, 108), (136, 106), (100, 126), (124, 126),
      ]) {
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(x.toDouble(), y.toDouble()),
            width: 4.5,
            height: 6.5,
          ),
          Paint()..color = const Color(0xffffe2b0),
        );
      }
      for (final to in const [
        Offset(70, 40), Offset(88, 60), Offset(112, 66), //
        Offset(136, 60), Offset(154, 40),
      ]) {
        clayLeaf(canvas, const Offset(112, 36), to, 11, _leaf);
      }
      _line(canvas, const [Offset(112, 38), Offset(116, 20)], _leaf, 5);
      return (34, 152);

    case WeekObject.walnut:
      _ground(canvas, 138, 140);
      clay(canvas, _oval(100, 88, 134, 100), const Color(0xffc79c6b));
      final groove = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.4
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xffa07448);
      canvas.drawPath(
        Path()
          ..moveTo(33, 88)
          ..cubicTo(70, 78, 130, 98, 167, 86),
        groove..strokeWidth = 5,
      );
      groove.strokeWidth = 3;
      for (final (x, y, w, h) in const [
        (58, 60, 24, 12), (92, 50, 30, 14), (128, 58, 26, 13), //
        (56, 112, 24, -11), (92, 122, 30, -13), (130, 114, 26, -12),
        (76, 74, 18, 8), (114, 74, 18, 8), (76, 104, 18, -8),
        (116, 104, 18, -8),
      ]) {
        canvas.drawPath(
          Path()
            ..moveTo(x - w / 2, y.toDouble())
            ..quadraticBezierTo(x.toDouble(), y - h * 1.2, x + w / 2, y + 2),
          groove,
        );
      }
      return (33, 167);

    case WeekObject.doorKey:
      _ground(canvas, 122, 160);
      clay(canvas, _box(76, 78, 102, 14, 4), _honey);
      clay(canvas, _box(128, 88, 11, 18, 3), _honey);
      clay(canvas, _box(146, 88, 11, 24, 3), _honey);
      clay(canvas, _box(164, 88, 11, 15, 3), _honey);
      clay(
        canvas,
        Path.combine(
          PathOperation.difference,
          Path()..addOval(
            Rect.fromCircle(center: const Offset(54, 85), radius: 34),
          ),
          Path()..addOval(
            Rect.fromCircle(center: const Offset(44, 85), radius: 11),
          ),
        ),
        _honey,
      );
      return (20, 178);

    case WeekObject.peach:
      _ground(canvas, 146, 120);
      _line(canvas, const [Offset(100, 40), Offset(104, 20)], _bark, 6);
      clayLeaf(canvas, const Offset(104, 28), const Offset(156, 14), 14, _leaf);
      clay(
        canvas,
        Path()
          ..moveTo(100, 40)
          ..cubicTo(132, 18, 162, 52, 160, 90)
          ..cubicTo(158, 126, 126, 146, 100, 146)
          ..cubicTo(74, 146, 42, 126, 40, 90)
          ..cubicTo(38, 52, 68, 18, 100, 40),
        const Color(0xfff0a57e),
      );
      canvas.drawPath(
        Path()
          ..moveTo(100, 40)
          ..cubicTo(78, 66, 78, 104, 94, 136),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xffd98261),
      );
      return (40, 160);

    case WeekObject.bankCard:
      _ground(canvas, 138, 170);
      clay(canvas, _box(20, 32, 160, 101, 11), _teal);
      clay(canvas, _box(36, 62, 28, 21, 5), _honey);
      final ink = Paint()..color = _white.withValues(alpha: .85);
      canvas
        ..drawPath(_box(36, 98, 86, 6, 3), ink)
        ..drawPath(_box(36, 112, 50, 5, 2.5), ink)
        ..drawPath(_box(132, 46, 32, 6, 3), ink);
      return (20, 180);

    case WeekObject.mug:
      _ground(canvas, 146, 116, 108);
      canvas.drawArc(
        const Rect.fromLTWH(130, 62, 46, 52),
        -math.pi / 2,
        math.pi,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 12
          ..color = _rose.darker(.06),
      );
      clay(
        canvas,
        Path()
          ..moveTo(60, 38)
          ..lineTo(152, 38)
          ..lineTo(150, 130)
          ..quadraticBezierTo(148, 146, 130, 146)
          ..lineTo(82, 146)
          ..quadraticBezierTo(64, 146, 62, 130)
          ..close(),
        _rose,
      );
      clay(canvas, _oval(106, 38, 92, 18), _cream);
      canvas.drawPath(
        _oval(106, 40, 76, 11),
        Paint()..color = const Color(0xff9c6b4c),
      );
      return (30, 146);

    case WeekObject.pear:
      _ground(canvas, 150, 96, 112);
      _line(
        canvas,
        const [Offset(112, 38), Offset(112, 24), Offset(120, 12)],
        _bark,
        5.5,
      );
      clayLeaf(canvas, const Offset(114, 26), const Offset(156, 20), 11, _leaf);
      clay(
        canvas,
        Path()
          ..moveTo(112, 32)
          ..cubicTo(136, 32, 134, 60, 142, 78)
          ..cubicTo(152, 98, 166, 102, 164, 122)
          ..cubicTo(162, 146, 132, 152, 112, 152)
          ..cubicTo(92, 152, 62, 146, 60, 122)
          ..cubicTo(58, 102, 72, 98, 82, 78)
          ..cubicTo(90, 60, 88, 32, 112, 32),
        const Color(0xffbccb7d),
      );
      return (12, 152);

    case WeekObject.disc:
      _ground(canvas, 148, 118);
      const centre = Offset(100, 82);
      canvas
        ..drawCircle(centre, 66, Paint()..color = const Color(0xffcfd3df))
        ..drawCircle(
          centre,
          66,
          Paint()
            ..shader = SweepGradient(
              colors: [
                for (final c in const [_white, _rose, _honey, _teal, _blue])
                  c.withValues(alpha: .55),
                _white.withValues(alpha: .55),
              ],
            ).createShader(Rect.fromCircle(center: centre, radius: 66)),
        );
      clayBall(canvas, centre, 22, _white);
      canvas.drawCircle(centre, 9, Paint()..color = _slate.darker(.3));
      return (34, 166);

    case WeekObject.pen:
      _ground(canvas, 108, 170);
      clay(canvas, _box(30, 74, 98, 22, 10), _blue);
      clay(canvas, _box(118, 73, 40, 24, 6), _blue.darker(.18));
      clay(
        canvas,
        Path()
          ..moveTo(156, 75)
          ..lineTo(180, 85)
          ..lineTo(156, 95)
          ..close(),
        _steel,
      );
      clay(canvas, _box(20, 80, 14, 10, 4), _steel);
      clay(canvas, _box(34, 67, 50, 6, 3), _steel);
      return (20, 180);

    case WeekObject.postcard:
      _ground(canvas, 140, 170);
      clay(canvas, _box(20, 28, 160, 108, 5), _white);
      clay(canvas, _box(142, 38, 28, 32, 3), _teal);
      clayBall(canvas, const Offset(156, 54), 8, _honey);
      final ink = Paint()..color = _slate.withValues(alpha: .45);
      canvas.drawRect(const Rect.fromLTWH(99, 42, 1.6, 80), ink);
      for (final y in const [48.0, 64.0, 80.0, 96.0]) {
        canvas.drawPath(_box(32, y, y == 96 ? 34 : 54, 3.4, 2), ink);
      }
      for (final y in const [88.0, 102.0, 116.0]) {
        canvas.drawPath(_box(112, y, y == 116 ? 34 : 56, 3.4, 2), ink);
      }
      return (20, 180);

    case WeekObject.plate:
      _ground(canvas, 150, 130);
      clayBall(canvas, const Offset(100, 80), 70, _white);
      canvas.drawCircle(
        const Offset(100, 80),
        61,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..color = _blue,
      );
      clayBall(canvas, const Offset(100, 80), 46, _cream);
      return (30, 170);

    case WeekObject.magazine:
      _ground(canvas, 152, 110, 112);
      clay(canvas, _box(64, 12, 104, 138, 4), _white.darker(.08));
      clay(canvas, _box(60, 10, 104, 140, 4), _plum);
      final ink = Paint()..color = _white;
      canvas
        ..drawPath(_box(70, 20, 84, 15, 3), ink)
        ..drawPath(_box(70, 122, 52, 5, 2.5), ink)
        ..drawPath(_box(70, 133, 36, 5, 2.5), ink);
      clayBall(canvas, const Offset(112, 78), 27, _honey);
      clayLeaf(canvas, const Offset(98, 104), const Offset(80, 62), 10, _leaf);
      clayLeaf(
        canvas,
        const Offset(124, 104),
        const Offset(146, 60),
        10,
        _leaf,
      );
      return (10, 150);

    case WeekObject.paper:
      _ground(canvas, 154, 104, 112);
      clay(
        canvas,
        Path()
          ..moveTo(62, 10)
          ..lineTo(142, 10)
          ..lineTo(162, 30)
          ..lineTo(162, 151)
          ..lineTo(62, 151)
          ..close(),
        _white,
      );
      clay(
        canvas,
        Path()
          ..moveTo(142, 10)
          ..lineTo(162, 30)
          ..lineTo(142, 30)
          ..close(),
        _cream.darker(.12),
      );
      final ink = Paint()..color = _slate.withValues(alpha: .4);
      for (var i = 0; i < 8; i++) {
        canvas.drawPath(_box(76, 44.0 + i * 12, i == 7 ? 40 : 72, 3.2, 2), ink);
      }
      return (10, 151);

    case WeekObject.ruler:
      _ground(canvas, 116, 170);
      clay(canvas, _box(18, 62, 164, 44, 5), _honey);
      final ink = Paint()
        ..color = const Color(0xff7a5a2c)
        ..strokeWidth = 1.6;
      for (var i = 0; i <= 30; i++) {
        final x = 22 + i * 5.2;
        canvas.drawLine(
          Offset(x, 63),
          Offset(
            x,
            i % 10 == 0
                ? 86
                : i % 5 == 0
                ? 79
                : 73,
          ),
          ink,
        );
      }
      canvas.drawCircle(
        const Offset(170, 97),
        4,
        Paint()..color = _honey.darker(.45),
      );
      return (18, 182);

    case WeekObject.shoebox:
      _ground(canvas, 140, 172);
      clay(canvas, _box(26, 64, 148, 74, 5), _wood);
      clay(canvas, _box(20, 42, 160, 32, 5), _wood.lighter(.24));
      clay(canvas, _box(118, 90, 42, 30, 3), _white);
      final ink = Paint()..color = _slate.withValues(alpha: .5);
      canvas
        ..drawPath(_box(125, 97, 28, 4, 2), ink)
        ..drawPath(_box(125, 107, 18, 4, 2), ink);
      return (20, 180);

    case WeekObject.laptop:
      _ground(canvas, 140, 176);
      clay(canvas, _box(34, 30, 132, 92, 7), _slate);
      clay(canvas, _box(41, 37, 118, 77, 3), const Color(0xffcfe0e2));
      canvas.drawPath(
        Path()
          ..moveTo(41, 100)
          ..quadraticBezierTo(76, 66, 104, 92)
          ..quadraticBezierTo(130, 72, 159, 96)
          ..lineTo(159, 114)
          ..lineTo(41, 114)
          ..close(),
        Paint()..color = _teal,
      );
      canvas.drawCircle(
        const Offset(134, 58),
        9,
        Paint()..color = _honey.lighter(.2),
      );
      clay(
        canvas,
        Path()
          ..moveTo(34, 120)
          ..lineTo(166, 120)
          ..lineTo(180, 133)
          ..quadraticBezierTo(180, 138, 174, 138)
          ..lineTo(26, 138)
          ..quadraticBezierTo(20, 138, 20, 133)
          ..close(),
        _steel,
      );
      return (20, 180);

    case WeekObject.bowlingPin:
      _ground(canvas, 152, 66, 112);
      final pin = Path()
        ..moveTo(112, 6)
        ..cubicTo(128, 6, 132, 22, 126, 40)
        ..cubicTo(122, 56, 142, 72, 142, 104)
        ..cubicTo(142, 128, 134, 142, 128, 152)
        ..lineTo(96, 152)
        ..cubicTo(90, 142, 82, 128, 82, 104)
        ..cubicTo(82, 72, 102, 56, 98, 40)
        ..cubicTo(92, 22, 96, 6, 112, 6);
      clay(canvas, pin, _white);
      canvas
        ..save()
        ..clipPath(pin)
        ..drawRect(
          const Rect.fromLTWH(76, 40, 72, 6),
          Paint()..color = const Color(0xffc9616d),
        )
        ..drawRect(
          const Rect.fromLTWH(76, 52, 72, 6),
          Paint()..color = const Color(0xffc9616d),
        )
        ..restore();
      return (6, 152);

    case WeekObject.rollingPin:
      _ground(canvas, 118, 170);
      clay(canvas, _box(18, 76, 34, 18, 9), _bark);
      clay(canvas, _box(148, 76, 34, 18, 9), _bark);
      clay(canvas, _box(44, 60, 112, 50, 13), _wood);
      return (18, 182);

    case WeekObject.hanger:
      canvas.drawPath(
        Path()
          ..moveTo(100, 66)
          ..lineTo(100, 52)
          ..cubicTo(100, 42, 114, 42, 114, 30)
          ..arcToPoint(
            const Offset(90, 28),
            radius: const Radius.circular(12),
            clockwise: false,
          ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round
          ..color = _steel.darker(.12),
      );
      clay(
        canvas,
        Path()
          ..moveTo(100, 60)
          ..quadraticBezierTo(108, 60, 116, 66)
          ..lineTo(176, 110)
          ..quadraticBezierTo(186, 122, 172, 124)
          ..lineTo(28, 124)
          ..quadraticBezierTo(14, 122, 24, 110)
          ..lineTo(84, 66)
          ..quadraticBezierTo(92, 60, 100, 60)
          ..close()
          ..moveTo(100, 76)
          ..lineTo(50, 111)
          ..lineTo(150, 111)
          ..close()
          ..fillType = PathFillType.evenOdd,
        _wood,
      );
      return (19, 181);

    case WeekObject.backpack:
      _ground(canvas, 154, 110, 112);
      canvas.drawArc(
        const Rect.fromLTWH(94, 8, 36, 30),
        math.pi,
        math.pi,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7
          ..color = _plum.darker(.2),
      );
      clay(canvas, _box(52, 88, 18, 48, 8), _teal.darker(.16));
      clay(canvas, _box(154, 88, 18, 48, 8), _teal.darker(.16));
      clay(
        canvas,
        Path()..addRRect(
          RRect.fromLTRBAndCorners(
            62,
            16,
            162,
            153, //
            topLeft: const Radius.circular(44),
            topRight: const Radius.circular(44),
            bottomLeft: const Radius.circular(14),
            bottomRight: const Radius.circular(14),
          ),
        ),
        _teal,
      );
      clay(canvas, _box(74, 92, 76, 50, 11), _teal.lighter(.2));
      canvas.drawPath(
        _box(82, 104, 60, 3.6, 2),
        Paint()..color = _slate.withValues(alpha: .7),
      );
      canvas.drawPath(
        _box(80, 62, 64, 3.6, 2),
        Paint()..color = _slate.withValues(alpha: .7),
      );
      clay(canvas, _box(134, 104, 6, 16, 3), _honey);
      return (8, 153);

    case WeekObject.basket:
      _ground(canvas, 146, 150);
      canvas.drawArc(
        const Rect.fromLTWH(48, 14, 104, 100),
        math.pi,
        math.pi,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 8
          ..color = _bark,
      );
      final body = Path()
        ..moveTo(26, 74)
        ..lineTo(174, 74)
        ..lineTo(158, 136)
        ..quadraticBezierTo(156, 144, 146, 144)
        ..lineTo(54, 144)
        ..quadraticBezierTo(44, 144, 42, 136)
        ..close();
      clay(canvas, body, _wood);
      canvas
        ..save()
        ..clipPath(body);
      final weave = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..color = _bark.withValues(alpha: .75);
      for (var row = 0; row < 4; row++) {
        final y = 88.0 + row * 16;
        canvas.drawLine(Offset(20, y), Offset(180, y), weave);
        for (var i = 0; i < 11; i++) {
          final x = 18.0 + i * 16 + (row.isEven ? 0 : 8);
          canvas.drawLine(Offset(x, y), Offset(x, y + 16), weave);
        }
      }
      canvas.restore();
      clay(canvas, _box(20, 64, 160, 17, 8), _wood.lighter(.2));
      return (20, 180);

    case WeekObject.cushion:
      _ground(canvas, 146, 160);
      clay(
        canvas,
        Path()
          ..moveTo(24, 24)
          ..quadraticBezierTo(100, 38, 176, 24)
          ..quadraticBezierTo(166, 84, 178, 144)
          ..quadraticBezierTo(100, 130, 22, 144)
          ..quadraticBezierTo(34, 84, 24, 24),
        _rose,
      );
      final seam = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round
        ..color = _rose.darker(.24);
      canvas
        ..drawPath(
          Path()
            ..moveTo(40, 38)
            ..quadraticBezierTo(70, 60, 92, 76),
          seam,
        )
        ..drawPath(
          Path()
            ..moveTo(160, 38)
            ..quadraticBezierTo(130, 60, 108, 76),
          seam,
        )
        ..drawPath(
          Path()
            ..moveTo(40, 130)
            ..quadraticBezierTo(70, 108, 92, 92),
          seam,
        )
        ..drawPath(
          Path()
            ..moveTo(160, 130)
            ..quadraticBezierTo(130, 108, 108, 92),
          seam,
        );
      clayBall(canvas, const Offset(100, 84), 8, _cream);
      return (22, 178);
  }
}
