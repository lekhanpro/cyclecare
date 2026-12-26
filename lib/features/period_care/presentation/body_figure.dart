import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../domain/body_art.dart';
import '../domain/body_places.dart';
import '../domain/body_svg.dart';

/// The woman of the symbols, from the front or the back, with the places that
/// hurt. A picture: words belong beside it.
class BodyFigure extends StatelessWidget {
  const BodyFigure({
    super.key,
    required this.side,
    required this.height,
    this.levels = const {},
    this.chosen = const {},
  });

  final BodySide side;
  final double height;

  /// 1 to 3 rings, by place.
  final Map<String, int> levels;

  /// Places with a line around them: what a control beside the body is about.
  final Set<String> chosen;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size(height * bodyWidth / bodyHeight, height),
      painter: BodyPainter(
        side: side,
        levels: levels,
        chosen: chosen,
        line: context.inkColor,
        dark: context.isDark,
      ),
    ),
  );
}

/// Front and back beside each other, with the words for it.
class BodyPair extends StatelessWidget {
  const BodyPair({super.key, required this.levels, this.height = 260});

  final Map<String, int> levels;
  final double height;

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: levels.isEmpty
        ? 'A body, front and back, with nothing marked'
        : 'A body, front and back. Marked: '
              '${[for (final place in bodyPlaces)
                if (levels[place.id] case final level?) '${place.label.toLowerCase()}, $level of 3'].join('; ')}',
    child: LayoutBuilder(
      builder: (context, constraints) {
        final tall = constraints.maxWidth.isFinite
            ? height.clamp(
                0.0,
                constraints.maxWidth / 2 * bodyHeight / bodyWidth,
              )
            : height;
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final side in BodySide.values)
              BodyFigure(side: side, height: tall, levels: levels),
          ],
        );
      },
    ),
  );
}

class BodyPainter extends CustomPainter {
  const BodyPainter({
    required this.side,
    required this.levels,
    required this.chosen,
    required this.line,
    required this.dark,
    this.semantics,
  });

  final BodySide side;
  final Map<String, int> levels;
  final Set<String> chosen;
  final Color line;
  final bool dark;

  /// Turns every place into a control for a screen reader.
  final List<CustomPainterSemantics> Function(Size size)? semantics;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / bodyWidth, size.height / bodyHeight)
      ..drawPicture(_BodyDrawing.of(side, dark: dark));
    final paint = Paint();
    for (final place in bodyPlaces) {
      if (place.side != side) continue;
      Rect oval(double reach) => Rect.fromCenter(
        center: Offset(place.x, place.y),
        width: place.rx * 2 * reach,
        height: place.ry * 2 * reach,
      );
      for (final (reach, alpha) in hurtRings.take(levels[place.id] ?? 0)) {
        canvas.drawOval(
          oval(reach),
          paint..color = const Color(hurtColour).withValues(alpha: alpha),
        );
      }
      if (chosen.contains(place.id)) {
        canvas.drawOval(
          oval(1.12).inflate(2),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..color = line,
        );
      }
    }
    canvas.restore();
  }

  @override
  SemanticsBuilderCallback? get semanticsBuilder => semantics;

  @override
  // ignore: avoid_renaming_method_parameters
  bool shouldRepaint(BodyPainter old) =>
      old.side != side ||
      old.levels != levels ||
      old.chosen != chosen ||
      old.line != line ||
      old.dark != dark;

  @override
  // ignore: avoid_renaming_method_parameters
  bool shouldRebuildSemantics(BodyPainter old) => semantics != null;
}

/// Each side recorded once, the first time it is shown.
abstract final class _BodyDrawing {
  static final Map<(BodySide, bool), ui.Picture> _pictures = {};

  /// Her hair is a shade lighter on a dark page, or it would be gone.
  static const _night = {'hair': 0xFF6B4152, 'hair2': 0xFF8E6072};
  static final RegExp _step = RegExp('([MLCZ])([^MLCZ]*)');

  static ui.Picture of(BodySide side, {required bool dark}) =>
      _pictures[(side, dark)] ??= _record(side, dark);

  static ui.Picture _record(BodySide side, bool dark) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    for (final (paint, d) in side == BodySide.front ? bodyFront : bodyBack) {
      final parts = paint.split(' ');
      final stroke = parts.length == 2;
      final name = stroke ? parts[0].substring(2) : parts[0];
      canvas.drawPath(
        _path(d),
        Paint()
          ..color = Color((dark ? _night[name] : null) ?? bodyColours[name]!)
          ..style = stroke ? PaintingStyle.stroke : PaintingStyle.fill
          ..strokeWidth = stroke ? double.parse(parts[1]) : 0
          ..strokeCap = StrokeCap.round,
      );
    }
    return recorder.endRecording();
  }

  static Path _path(String d) {
    final path = Path();
    for (final step in _step.allMatches(d)) {
      final text = step[2]!.trim();
      final n = text.isEmpty
          ? const <double>[]
          : [for (final part in text.split(' ')) double.parse(part)];
      switch (step[1]) {
        case 'M':
          path.moveTo(n[0], n[1]);
        case 'L':
          path.lineTo(n[0], n[1]);
        case 'C':
          path.cubicTo(n[0], n[1], n[2], n[3], n[4], n[5]);
        default:
          path.close();
      }
    }
    return path;
  }
}
