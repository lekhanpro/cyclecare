import 'package:flutter/material.dart';

import '../core/theme/app_accents.dart';
import '../core/theme/app_icons.dart';
import '../core/theme/app_springs.dart';
import 'motion.dart';

/// An icon filled from the bottom to show an amount: a drop a third full for
/// light flow, brim full for heavy.
///
/// The drop is drawn, so it fills like one. Any other icon has its lower part
/// inked in over a faint copy. It says nothing to a screen reader; the label
/// beside it does.
class LevelIcon extends StatelessWidget {
  const LevelIcon({
    super.key,
    required this.icon,
    required this.level,
    this.size = 26,
    this.color,
  });

  final IconData icon;

  /// 0 empty to 1 full.
  final double level;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tone = color ?? context.accent.text;
    return ExcludeSemantics(
      child: SpringBuilder(
        value: level.clamp(0.0, 1.0),
        spring: AppSprings.value,
        builder: (context, t, glyph) {
          final fill = t.clamp(0.0, 1.0);
          if (icon == AppIcons.flow) {
            return CustomPaint(
              size: Size.square(size),
              painter: _DropPainter(level: fill, color: tone),
            );
          }
          return SizedBox.square(
            dimension: size,
            child: Stack(
              alignment: Alignment.bottomCenter,
              children: [
                Icon(icon, size: size, color: tone.withValues(alpha: 0.32)),
                // Clipped to a rectangle, so it costs no offscreen layer.
                ClipRect(
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    heightFactor: fill,
                    child: glyph,
                  ),
                ),
              ],
            ),
          );
        },
        child: Icon(icon, size: size, color: tone),
      ),
    );
  }
}

class _DropPainter extends CustomPainter {
  const _DropPainter({required this.level, required this.color});

  final double level;
  final Color color;

  /// The icon set's own droplet, on its 24 unit grid.
  static final Path _drop = Path()
    ..moveTo(12, 3)
    ..cubicTo(12.5, 5.5, 14, 7.9, 16, 9.5)
    ..cubicTo(18, 11.1, 19, 13, 19, 15)
    ..arcToPoint(const Offset(5, 15), radius: const Radius.circular(7))
    ..cubicTo(5, 13, 6, 11.1, 8, 9.5)
    ..cubicTo(10, 7.9, 11.5, 5.5, 12, 3)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / 24);
    if (level > 0) {
      canvas
        ..save()
        // Starts above the drop's own outline, so a little still shows.
        ..clipRect(Rect.fromLTRB(0, 20 - 16 * level, 24, 24))
        ..drawPath(_drop, Paint()..color = color.withValues(alpha: 0.80))
        ..restore();
    }
    canvas
      ..drawPath(
        _drop,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..strokeJoin = StrokeJoin.round
          ..color = color,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_DropPainter old) =>
      old.level != level || old.color != color;
}
