import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../partner/room/room_art.dart';
import '../../partner/room/room_light.dart';
import '../../partner/room/room_parts.dart';
import '../../partner/room/room_picture.dart';
import '../../partner/room/room_things.dart';

/// The lake for two: a lantern on still water, the sky over it and the same sky
/// under it, so that two people who sit opposite each see their own.
class EveningLake extends StatelessWidget {
  const EveningLake({
    super.key,
    required this.light,
    required this.sun,
    this.level = .5,
    this.lantern = 72,
    this.showLantern = true,
  });

  final RoomLight light;

  /// How high the sun or the moon stands. It is the only measure of an evening.
  final double sun;

  /// Where the water begins, as a share of the height.
  final double level;

  /// How wide the lantern is.
  final double lantern;
  final bool showLantern;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: LayoutBuilder(
      builder: (context, box) => Stack(
        fit: StackFit.expand,
        children: [
          AnimatedSwitcher(
            duration: Motion.of(context)(const Duration(milliseconds: 1600)),
            layoutBuilder: (now, before) =>
                Stack(fit: StackFit.expand, children: [...before, ?now]),
            child: TweenAnimationBuilder(
              key: ValueKey(light),
              tween: Tween<double>(end: sun),
              duration: Motion.of(context)(const Duration(milliseconds: 1600)),
              curve: Curves.easeInOut,
              builder: (context, sun, _) =>
                  RoomLake(light: light, level: level, sun: sun),
            ),
          ),
          if (showLantern)
            Positioned(
              left: 0,
              right: 0,
              top: box.maxHeight * level,
              child: Center(
                child: FloatingLantern(light: light, width: lantern),
              ),
            ),
        ],
      ),
    ),
  );
}

/// The lantern on the water line, which is the top of its box, with what the water
/// gives back of it. [left] and [right] light their half.
class FloatingLantern extends StatelessWidget {
  const FloatingLantern({
    super.key,
    required this.light,
    required this.width,
    this.left,
    this.right,
  });
  final RoomLight light;
  final double width;

  /// Null lights both by the hour.
  final bool? left, right;

  static const RoomItem _item = RoomItem.lantern;

  /// How much of it is under water.
  static const double _sunk = .10;

  static double heightFor(double width) {
    final size = roomThingSize(_item);
    return width * size.height / size.width * (1 - _sunk);
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: RoomArt.now,
    builder: (context, art, _) {
      final thing = art.things[_item.id];
      final whole = roomThingSize(_item);
      final size = whole * (width / whole.width);
      final byHour = left == null && right == null;
      final both = byHour ? light.lit : left! && right!;
      final any = byHour ? light.lit : left! || right!;
      final time = Motion.of(context)(const Duration(milliseconds: 700));
      Widget shown() {
        if (thing == null) {
          return RoomThingView(
            item: _item,
            light: light,
            scale: width / whole.width,
          );
        }
        Widget half(String? file, bool on) => AnimatedOpacity(
          opacity: on ? 1 : 0,
          duration: time,
          child: RoomPicture(file: file, size: size),
        );
        return SizedBox.fromSize(
          size: size,
          child: Stack(
            children: [
              RoomPicture(file: thing.files.of(light), size: size),
              if (!byHour) ...[
                half(thing.files.named('${light.name}_left'), left! && !right!),
                half(
                  thing.files.named('${light.name}_right'),
                  right! && !left!,
                ),
              ],
              half(thing.files.of(light, lit: true), both),
            ],
          ),
        );
      }

      return SizedBox(
        width: size.width,
        height: size.height,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // The air round it.
            Positioned.fromRect(
              rect: Rect.fromCircle(
                center: Offset(size.width / 2, -size.height * .40),
                radius: size.width * 1.5,
              ),
              child: IgnorePointer(
                child: AnimatedOpacity(
                  opacity: both
                      ? 1
                      : any
                      ? .5
                      : 0,
                  duration: time,
                  child: const RoomGlow(),
                ),
              ),
            ),
            // In the water, under the line only.
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: size.height,
              child: ClipRect(
                child: ShaderMask(
                  blendMode: BlendMode.dstIn,
                  shaderCallback: (box) => const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x73000000), Color(0x00000000)],
                    stops: [0, .92],
                  ).createShader(box),
                  child: OverflowBox(
                    alignment: Alignment.topCenter,
                    maxHeight: double.infinity,
                    child: Transform.translate(
                      offset: Offset(0, -size.height * _sunk),
                      child: Transform.flip(flipY: true, child: shown()),
                    ),
                  ),
                ),
              ),
            ),
            // Over the line.
            Positioned(
              left: 0,
              top: -size.height * (1 - _sunk),
              width: size.width,
              height: size.height * (1 - _sunk),
              child: ClipRect(
                child: OverflowBox(
                  alignment: Alignment.topCenter,
                  maxHeight: double.infinity,
                  child: shown(),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// A button on the water. All of them weigh the same.
class LakeButton extends StatelessWidget {
  const LakeButton({super.key, required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  static const Color fill = Color(0xB83A1D4A);

  @override
  Widget build(BuildContext context) => SpringPressable(
    onTap: onTap,
    growth: -4,
    semanticLabel: label,
    excludeChildSemantics: true,
    borderRadius: BorderRadius.circular(26),
    child: Container(
      constraints: const BoxConstraints(minHeight: 52),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: Colors.white.withValues(alpha: .72)),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          label,
          maxLines: 1,
          textScaler: MediaQuery.textScalerOf(
            context,
          ).clamp(maxScaleFactor: 1.5),
          style: AppTextStyles.body(
            fontSize: 16.5,
            height: 1.2,
            fontWeight: FontWeight.w600,
          ).copyWith(color: Colors.white),
        ),
      ),
    ),
  );
}

/// A card on the water. Pale while there is light, dark after.
class LakeCard extends StatelessWidget {
  const LakeCard({super.key, required this.dark, required this.child});
  final bool dark;
  final Widget child;

  static Color ink(bool dark) =>
      dark ? const Color(0xFFFFF8EE) : const Color(0xFF332D31);

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(32),
      color: dark ? const Color(0xD92C1D48) : const Color(0xEBFFF4E8),
      border: Border.all(
        color: Colors.white.withValues(alpha: dark ? .55 : .9),
        width: 1.2,
      ),
      boxShadow: const [
        BoxShadow(
          color: Color(0x3020102A),
          blurRadius: 18,
          offset: Offset(0, 8),
        ),
      ],
    ),
    child: child,
  );
}

/// A sky full of stars that comes up half by half with the lantern.
class LanternStars extends CustomPainter {
  const LanternStars({
    required this.left,
    required this.right,
    required this.horizon,
    this.words = Rect.zero,
  });

  /// Where somebody reads. No star stands behind it.
  final Rect words;

  /// 0 to 1 each.
  final double left, right;
  final double horizon;

  static final List<(double, double, double, double)> _all = () {
    final random = math.Random(11);
    return [
      for (var i = 0; i < 46; i++)
        (
          // As many on one side as on the other.
          (i.isEven ? 0 : .5) + random.nextDouble() * .5,
          random.nextDouble(),
          2.2 + random.nextDouble() * 3.4,
          random.nextDouble() * 6,
        ),
    ];
  }();

  @override
  void paint(Canvas canvas, Size size) {
    for (final (x, y, r, turn) in _all) {
      final on = x < .5 ? left : right;
      if (on <= 0) continue;
      final at = Offset(x * size.width, y * (horizon - 90) + 8);
      if (words.contains(at)) continue;
      // Nearer ones first.
      final near = 1 - y;
      final share = (on * 1.6 - near * .6).clamp(0.0, 1.0);
      final path = Path();
      for (var i = 0; i < 10; i++) {
        final a = turn + i * math.pi / 5;
        final d = (i.isEven ? r : r * .48) * share;
        final p = at + Offset(math.cos(a), math.sin(a)) * d;
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(
        path..close(),
        Paint()
          ..color = const Color(
            0xFFFFE9B0,
          ).withValues(alpha: share * (.45 + .5 * y)),
      );
    }
  }

  @override
  bool shouldRepaint(LanternStars old) =>
      old.left != left ||
      old.right != right ||
      old.horizon != horizon ||
      old.words != words;
}
