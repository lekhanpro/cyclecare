import 'package:flutter/material.dart';

import '../../../core/theme/app_tones.dart';
import 'room_light.dart';
import 'room_page.dart';
import 'room_things.dart';
import 'room_view.dart';

/// The front door of the house: where a code comes in and a connection ends. It
/// stands on the skirting, with the lake in its round window.
class RoomDoor extends StatelessWidget {
  const RoomDoor({super.key, this.height = 232, this.rail = false});
  final double height;

  /// A coat rail with a key beside it, on the page about the connection.
  final bool rail;

  @override
  Widget build(BuildContext context) {
    final light = RoomScope.of(context);
    final width = height * .66;
    final window = width * .29;
    final door = SizedBox(
      width: width,
      height: height,
      child: Stack(
        children: [
          Positioned.fill(child: CustomPaint(painter: _DoorPainter(light))),
          Positioned(
            left: width / 2 - window,
            top: height * .30 - window,
            child: RoomOutlook(light: light, radius: window),
          ),
          Positioned.fill(
            child: CustomPaint(painter: _PortholePainter(light, window)),
          ),
        ],
      ),
    );
    return ExcludeSemantics(
      child: SizedBox(
        height: height + 26,
        child: Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              bottom: 12,
              height: 14,
              child: CustomPaint(painter: _SkirtingPainter(light)),
            ),
            if (!rail)
              Align(
                alignment: Alignment.topCenter,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: RoomThingView(
                        item: RoomItem.plant,
                        light: light,
                        scale: height / 290,
                      ),
                    ),
                    const SizedBox(width: 6),
                    door,
                    SizedBox(
                      width:
                          6 +
                          roomThingSize(RoomItem.plant).width * height / 290,
                    ),
                  ],
                ),
              )
            else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(width: 26),
                  door,
                  const SizedBox(width: 26),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(top: height * .12, right: 26),
                      child: SizedBox(
                        height: height * .66,
                        child: CustomPaint(painter: _RailPainter(light)),
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _DoorPainter extends CustomPainter {
  const _DoorPainter(this.light);
  final RoomLight light;

  @override
  void paint(Canvas canvas, Size size) {
    final p = RoomPalette.of(light);
    final w = size.width, h = size.height;
    final shade = light.dark ? .42 : 0.0;
    Color dim(Color c) => Color.lerp(c, const Color(0xFF2A1A24), shade)!;
    final frame = Offset.zero & size;
    canvas
      ..drawRRect(
        RRect.fromRectAndCorners(
          frame.shift(const Offset(4, 0)),
          topLeft: const Radius.circular(8),
          topRight: const Radius.circular(8),
        ),
        Paint()
          ..color = const Color(0x44301810)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      )
      ..drawRRect(
        RRect.fromRectAndCorners(
          frame,
          topLeft: const Radius.circular(8),
          topRight: const Radius.circular(8),
        ),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.lerp(p.frame, Colors.white, .25)!,
              p.frame,
              p.frameDark,
            ],
          ).createShader(frame),
      );
    final leaf = Rect.fromLTRB(w * .075, h * .05, w * .925, h);
    canvas.drawRect(
      leaf,
      Paint()
        ..shader = LinearGradient(
          colors: [
            dim(const Color(0xFF6FA7A0)),
            dim(const Color(0xFF4F8B85)),
            dim(const Color(0xFF3F7872)),
          ],
        ).createShader(leaf),
    );
    final groove = Paint()
      ..strokeWidth = 1.6
      ..color = const Color(0xFF1E4744).withValues(alpha: .45);
    final shine = Paint()
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: light.dark ? .06 : .20);
    for (var i = 1; i < 5; i++) {
      final x = leaf.left + leaf.width * i / 5;
      canvas
        ..drawLine(Offset(x, leaf.top), Offset(x, h), groove)
        ..drawLine(Offset(x + 1.6, leaf.top), Offset(x + 1.6, h), shine);
    }
    // The shade of the frame on the leaf.
    canvas.drawRect(
      Rect.fromLTRB(leaf.left, leaf.top, leaf.right, leaf.top + 7),
      Paint()
        ..shader =
            const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x40102020), Color(0x00102020)],
            ).createShader(
              Rect.fromLTRB(leaf.left, leaf.top, leaf.right, leaf.top + 7),
            ),
    );
    final knob = Offset(w * .83, h * .60);
    canvas
      ..drawCircle(
        knob + const Offset(1.5, 4),
        w * .042,
        Paint()
          ..color = const Color(0x66102020)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      )
      ..drawCircle(
        knob,
        w * .042,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-.4, -.5),
            colors: [
              dim(const Color(0xFFFFEDB8)),
              dim(const Color(0xFFDDAA4E)),
              dim(const Color(0xFF9A6B28)),
            ],
          ).createShader(Rect.fromCircle(center: knob, radius: w * .042)),
      );
  }

  @override
  bool shouldRepaint(_DoorPainter old) => old.light != light;
}

class _PortholePainter extends CustomPainter {
  const _PortholePainter(this.light, this.radius);
  final RoomLight light;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final p = RoomPalette.of(light);
    final at = Offset(size.width / 2, size.height * .30);
    final band = radius * .17;
    final outer = radius + band;
    canvas
      ..drawCircle(
        at,
        radius - 1,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..color = const Color(0x33101020)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
      )
      ..drawCircle(
        at,
        radius + band / 2,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = band
          ..shader = RadialGradient(
            colors: [
              p.frameDark,
              Color.lerp(p.frame, Colors.white, .30)!,
              p.frameDark,
            ],
            stops: [radius / outer, (radius + band * .4) / outer, 1],
          ).createShader(Rect.fromCircle(center: at, radius: outer)),
      );
  }

  @override
  bool shouldRepaint(_PortholePainter old) =>
      old.light != light || old.radius != radius;
}

class _SkirtingPainter extends CustomPainter {
  const _SkirtingPainter(this.light);
  final RoomLight light;

  @override
  void paint(Canvas canvas, Size size) {
    final p = RoomPalette.of(light);
    final box = Offset.zero & size;
    canvas.drawRect(
      box,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(p.wood, Colors.white, .28)!, p.wood, p.woodDark],
          stops: const [0, .3, 1],
        ).createShader(box),
    );
  }

  @override
  bool shouldRepaint(_SkirtingPainter old) => old.light != light;
}

/// A rail with a key, a tag and a scarf.
class _RailPainter extends CustomPainter {
  const _RailPainter(this.light);
  final RoomLight light;

  @override
  void paint(Canvas canvas, Size size) {
    final p = RoomPalette.of(light);
    final shade = light.dark ? .34 : 0.0;
    Color dim(Color c) => Color.lerp(c, const Color(0xFF2A1A24), shade)!;
    final w = size.width;
    final rail = RRect.fromLTRBR(0, 0, w, 13, const Radius.circular(7));
    canvas
      ..drawRRect(
        rail.shift(const Offset(2, 5)),
        Paint()
          ..color = const Color(0x40301810)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      )
      ..drawRRect(
        rail,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(p.wood, Colors.white, .3)!, p.woodDark],
          ).createShader(rail.outerRect),
      );
    final brass = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = dim(const Color(0xFFB9853C));
    final hooks = [w * .18, w * .50, w * .82];
    for (final x in hooks) {
      canvas.drawPath(
        Path()
          ..moveTo(x, 12)
          ..lineTo(x, 19)
          ..arcToPoint(
            Offset(x + 7, 19),
            radius: const Radius.circular(3.6),
            clockwise: false,
          ),
        brass,
      );
    }
    // The key.
    final gold = Paint()
      ..shader = LinearGradient(
        colors: [dim(const Color(0xFFF2CF7E)), dim(const Color(0xFFB07C2E))],
      ).createShader(Rect.fromLTWH(hooks[0] - 12, 24, 24, 80));
    canvas
      ..drawCircle(
        Offset(hooks[0] + 2, 34),
        9,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..shader = gold.shader,
      )
      ..drawRRect(
        RRect.fromLTRBR(
          hooks[0] - .5,
          43,
          hooks[0] + 4.5,
          92,
          const Radius.circular(2),
        ),
        gold,
      )
      ..drawRect(Rect.fromLTWH(hooks[0] + 3, 76, 9, 5), gold)
      ..drawRect(Rect.fromLTWH(hooks[0] + 3, 85, 7, 5), gold);
    // The tag.
    canvas
      ..save()
      ..translate(hooks[1] + 2, 25)
      ..rotate(.06)
      ..drawLine(
        Offset.zero,
        const Offset(0, 10),
        Paint()
          ..strokeWidth = 1.4
          ..color = dim(const Color(0xFF8A6A4E)),
      )
      ..drawRRect(
        RRect.fromLTRBR(-13, 9, 13, 48, const Radius.circular(5)),
        Paint()..color = dim(AppTone.peach.seed),
      )
      ..drawCircle(
        const Offset(0, 16),
        2.4,
        Paint()..color = dim(const Color(0xFFFFF4E4)),
      )
      ..restore();
    // The scarf.
    final x = hooks[2] + 2;
    final cloth = Rect.fromLTWH(x - 13, 24, 26, 92);
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(cloth, const Radius.circular(8)),
        Paint()
          ..shader = LinearGradient(
            colors: [
              dim(const Color(0xFF7CA3D8)),
              dim(const Color(0xFF5B84BF)),
              dim(const Color(0xFF7CA3D8)),
              dim(const Color(0xFF4B72A8)),
            ],
          ).createShader(cloth),
      )
      ..drawRect(
        Rect.fromLTWH(x - 13, 94, 26, 6),
        Paint()..color = dim(const Color(0xFFF4EBDD)),
      );
    final fringe = Paint()
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..color = dim(const Color(0xFF5B84BF));
    for (var i = 0; i < 5; i++) {
      canvas.drawLine(
        Offset(x - 10 + i * 5, 115),
        Offset(x - 10 + i * 5, 123),
        fringe,
      );
    }
  }

  @override
  bool shouldRepaint(_RailPainter old) => old.light != light;
}
