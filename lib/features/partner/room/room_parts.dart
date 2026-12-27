import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../partner_kit.dart';
import 'room_art.dart';
import 'room_light.dart';
import 'room_page.dart';
import 'room_picture.dart';
import 'room_view.dart';

// What hangs on the wall and lies on the page of a room.

/// Words on the sky: small ones over large ones, as large as fit above the hills.
class WindowWords extends StatelessWidget {
  const WindowWords({super.key, this.over, required this.words, this.onTap});

  /// Small, before the words: whose they are.
  final String? over;
  final String words;

  /// Asks for other words. Null for what somebody wrote.
  final VoidCallback? onTap;

  static const List<double> _sizes = [38, 35, 32, 29, 26, 24];

  /// Width of the words, and how far down they may go, as shares of the pane.
  static const double _wide = .84, _from = .105, _to = .475;

  /// The largest size at which [words] stand whole in a pane of [glass] across, or
  /// null when none does. Measured, not counted.
  static double? fit(BuildContext context, String words, double glass) {
    final scaler = MediaQuery.textScalerOf(context);
    final room = glass * (_to - _from) - scaler.scale(16) * 1.25 - 5;
    for (final size in _sizes) {
      final painter = TextPainter(
        text: TextSpan(text: words, style: roomSay(size, Colors.black)),
        textAlign: TextAlign.center,
        textDirection: Directionality.of(context),
        textScaler: scaler,
        maxLines: 4,
      )..layout(maxWidth: glass * _wide);
      final fits = !painter.didExceedMaxLines && painter.height <= room;
      // No word may be broken in the middle.
      final whole = painter.minIntrinsicWidth <= glass * _wide;
      painter.dispose();
      if (fits && whole) return size;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final glass = box.maxWidth;
      final ink = RoomPalette.of(RoomScope.of(context)).skyInk;
      final size = fit(context, words, glass) ?? _sizes.last;
      final text = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (over case final over?)
            Text(
              over,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.body(
                fontSize: 16,
                height: 1.25,
                fontWeight: FontWeight.w600,
              ).copyWith(color: ink),
            ),
          const SizedBox(height: 5),
          AnimatedSwitcher(
            duration: Motion.of(context)(AppDurations.normal),
            switchInCurve: AppCurves.out,
            child: Text(
              words,
              key: ValueKey(words),
              textAlign: TextAlign.center,
              style: roomSay(size, ink),
            ),
          ),
        ],
      );
      return Align(
        alignment: Alignment.topCenter,
        child: Padding(
          // Without a line over them they stand where the glass is wide.
          padding: EdgeInsets.only(
            top: glass * (over == null ? _from + .07 : _from),
          ),
          child: SizedBox(
            width: glass * _wide,
            height: glass * (_to - _from + .03),
            // Chosen to fit. This is for a name longer than any window.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.topCenter,
              child: SizedBox(
                width: glass * _wide,
                child: onTap == null
                    ? MergeSemantics(child: text)
                    : Semantics(
                        button: true,
                        hint: 'Another one',
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: onTap,
                          child: MergeSemantics(child: text),
                        ),
                      ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// The cycle as a small dial, only from the dates that are shared.
class CycleDial extends StatelessWidget {
  const CycleDial({
    super.key,
    required this.day,
    required this.at,
    required this.spans,
    this.size = 124,
  });

  final int day;

  /// Where today is, and the stretches of the turn: from, to, estimated.
  final double at;
  final List<(double, double, bool)> spans;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _DialPainter(
      at: at,
      spans: spans,
      dark: context.isDark,
      face: context.isDark ? const Color(0xFF57404B) : const Color(0xFFFFFCF8),
      track: context.isDark ? const Color(0xFF6B525D) : const Color(0xFFE9DCD3),
    ),
    child: SizedBox.square(
      dimension: size,
      child: MediaQuery.withNoTextScaling(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Day',
              style: AppTextStyles.body(
                fontSize: 14,
                height: 1.2,
              ).copyWith(color: context.mutedColor),
            ),
            Text(
              '$day',
              style: AppTextStyles.heading(
                fontSize: 35,
                height: 1.05,
              ).copyWith(color: context.inkColor),
            ),
            const SizedBox(height: 5),
          ],
        ),
      ),
    ),
  );
}

class _DialPainter extends CustomPainter {
  const _DialPainter({
    required this.at,
    required this.spans,
    required this.dark,
    required this.face,
    required this.track,
  });
  final double at;
  final List<(double, double, bool)> spans;
  final bool dark;
  final Color face, track;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 13.0;
    final middle = size.center(Offset.zero);
    final r = size.width / 2 - stroke / 2 - 3;
    final rose = dark ? const Color(0xFFEE8BA0) : const Color(0xFFD65C78);
    canvas
      ..drawCircle(
        middle + const Offset(0, 3),
        r + stroke / 2,
        Paint()
          ..color = const Color(0xFF3A1E14).withValues(alpha: .16)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      )
      ..drawCircle(middle, r + stroke / 2 + 2.5, Paint()..color = face)
      ..drawCircle(
        middle,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..color = track,
      );
    final box = Rect.fromCircle(center: middle, radius: r);
    const top = -math.pi / 2, turn = math.pi * 2;
    final cap = stroke / 2 / r;
    for (final (from, to, estimated) in spans) {
      final a = top + from * turn + cap;
      final sweep = math.max((to - from) * turn - cap * 2, .001);
      if (!estimated) {
        canvas.drawArc(
          box,
          a,
          sweep,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = stroke
            ..color = rose,
        );
        continue;
      }
      // An estimate is pale, between dotted edges.
      canvas.drawArc(
        box,
        a,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = stroke
          ..color = Color.alphaBlend(rose.withValues(alpha: .28), track),
      );
      final dot = Paint()..color = rose;
      for (final edge in [r - stroke / 2 + 1, r + stroke / 2 - 1]) {
        final step = 4.6 / edge;
        for (var t = a; t <= a + sweep; t += step) {
          canvas.drawCircle(
            middle + Offset(math.cos(t), math.sin(t)) * edge,
            .95,
            dot,
          );
        }
      }
    }
    final bead =
        middle +
        Offset(math.cos(top + at * turn), math.sin(top + at * turn)) * r;
    canvas
      ..drawCircle(
        bead + const Offset(0, 1.5),
        10,
        Paint()
          ..color = const Color(0xFF3A1E14).withValues(alpha: .28)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      )
      ..drawCircle(bead, 10, Paint()..color = Colors.white)
      ..drawCircle(bead, 5, Paint()..color = const Color(0xFF793F58));
  }

  @override
  bool shouldRepaint(_DialPainter old) =>
      old.at != at || old.spans != spans || old.dark != dark;
}

/// A sheet of paper in a thin wooden frame, hung a little askew.
class PaperFrame extends StatelessWidget {
  const PaperFrame({super.key, required this.child, this.tilt = 0, this.color});
  final Widget child;

  /// In degrees.
  final double tilt;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = RoomPalette.of(RoomScope.of(context));
    return Transform.rotate(
      angle: tilt * math.pi / 180,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.lerp(p.frame, Colors.white, .22)!,
              p.frame,
              p.frameDark,
            ],
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF3A1E14).withValues(alpha: .24),
              blurRadius: 12,
              offset: const Offset(3, 8),
            ),
          ],
        ),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(18, 14, 14, 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            color:
                color ??
                (context.isDark
                    ? const Color(0xFF3B2A33)
                    : const Color(0xFFFFFBF4)),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// The one cooler, painted part of a long page: a place to rest the eye.
class PaintedPanel extends StatelessWidget {
  const PaintedPanel({super.key, required this.child});
  final Widget child;

  static Color inkOf(BuildContext context) =>
      context.isDark ? const Color(0xFFF1F7F8) : const Color(0xFF24353B);
  static Color smallOf(BuildContext context) =>
      context.isDark ? const Color(0xFFB9D0D6) : const Color(0xFF3D5960);

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(28, 34, 28, 34),
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: context.isDark
            ? const [Color(0xFF32434C), Color(0xFF2A3840)]
            : const [Color(0xFFD9E6E8), Color(0xFFC6D9DC)],
      ),
    ),
    child: child,
  );
}

/// The lake where Time for two happens, seen from the shore: sky over water, the
/// same picture turned over. [level] is where the water begins, as a share from the
/// top.
class RoomLake extends StatelessWidget {
  const RoomLake({
    super.key,
    required this.light,
    this.level = .5,
    this.water,
    this.sun = 42,
  });

  /// How high the sun or the moon stands over the water.
  final double sun;
  final RoomLight light;
  final double level;

  /// In place of [level]: how much water there is, in logical pixels.
  final double? water;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: LayoutBuilder(
      builder: (context, box) => ValueListenableBuilder(
        valueListenable: RoomArt.now,
        builder: (context, art, _) {
          final plan = art.rooms['lake'];
          final size = box.biggest;
          final level = water == null
              ? this.level
              : (size.height - water!) / size.height;
          if (plan == null) {
            return CustomPaint(size: size, painter: _LakePainter(light, level));
          }
          final at = size.height * level;
          // The picture covers the sky there is and the water, on any screen.
          final k = math.max(
            size.width / plan.frame.size.width,
            math.max(at, size.height - at) / plan.frame.size.height,
          );
          final high = plan.frame.size.height * k;
          final side = (size.width - plan.frame.size.width * k) / 2;
          Widget half() => SizedBox(
            width: size.width,
            height: high,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                for (final (i, layer) in plan.layers.indexed) ...[
                  // Behind the shore, in front of the sky.
                  if (i == 1)
                    Positioned.fill(
                      child: CustomPaint(painter: _LakeSun(light, sun)),
                    ),
                  Positioned(
                    left: side + layer.rect.left * k,
                    top: layer.rect.top * k,
                    child: RoomPicture(
                      file: layer.files.of(light),
                      size: layer.rect.size * k,
                      sharpness: layer.name == 'sky' ? 1 : 3,
                    ),
                  ),
                ],
              ],
            ),
          );
          return ClipRect(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // Until the pictures are there.
                Positioned.fill(
                  child: CustomPaint(painter: _LakeAir(light, level)),
                ),
                Positioned(left: 0, top: at - high, child: half()),
                Positioned(
                  left: 0,
                  top: at,
                  child: Transform.flip(flipY: true, child: half()),
                ),
                // Water is a little darker than what it shows.
                Positioned(
                  left: 0,
                  right: 0,
                  top: at,
                  bottom: 0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          const Color(0xFF1C1838).withValues(alpha: .10),
                          const Color(0xFF1C1838).withValues(alpha: .34),
                        ],
                      ),
                    ),
                    child: CustomPaint(painter: _Glints(light)),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
}

/// Only the colours of the sky, up and down from the water line.
class _LakeAir extends CustomPainter {
  const _LakeAir(this.light, this.level);
  final RoomLight light;
  final double level;

  @override
  void paint(Canvas canvas, Size size) {
    final sky = RoomPalette.of(light).sky;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [sky[0], sky[2], sky[0]],
          stops: [0, level.clamp(0.0, 1.0), 1],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(_LakeAir old) => old.light != light || old.level != level;
}

/// The sun going down behind the hills, or the moon.
class _LakeSun extends CustomPainter {
  const _LakeSun(this.light, this.lift);
  final RoomLight light;
  final double lift;

  @override
  void paint(Canvas canvas, Size size) {
    final at = Offset(size.width * .5, size.height - lift);
    final night = light == RoomLight.night;
    final (air, disc, rim) = switch (light) {
      RoomLight.night => (
        const Color(0xFFCFC8FF),
        const Color(0xFFFFF7DC),
        const Color(0xFFE9DDB6),
      ),
      RoomLight.dusk => (
        const Color(0xFFFFB27C),
        const Color(0xFFFFE3AE),
        const Color(0xFFFFB878),
      ),
      _ => (
        const Color(0xFFFFE9A6),
        const Color(0xFFFFFCE6),
        const Color(0xFFFFE59A),
      ),
    };
    final reach = night ? 96.0 : 150.0, r = night ? 19.0 : 25.0;
    canvas
      ..drawCircle(
        at,
        reach,
        Paint()
          ..shader = RadialGradient(
            colors: [
              air.withValues(alpha: night ? .34 : .62),
              air.withValues(alpha: night ? .10 : .22),
              air.withValues(alpha: 0),
            ],
            stops: const [0, .42, 1],
          ).createShader(Rect.fromCircle(center: at, radius: reach)),
      )
      ..drawCircle(
        at,
        r,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-.2, -.3),
            colors: [disc, disc, rim],
            stops: const [0, .55, 1],
          ).createShader(Rect.fromCircle(center: at, radius: r)),
      );
  }

  @override
  bool shouldRepaint(_LakeSun old) => old.light != light || old.lift != lift;
}

/// Where the light breaks on the water: short strokes, wider as they come nearer.
class _Glints extends CustomPainter {
  const _Glints(this.light);
  final RoomLight light;

  @override
  void paint(Canvas canvas, Size size) {
    final colour = switch (light) {
      RoomLight.night => const Color(0xFFDCD6FF),
      RoomLight.dusk => const Color(0xFFFFD0A0),
      _ => const Color(0xFFFFF6CE),
    };
    final paint = Paint()..strokeCap = StrokeCap.round;
    final random = math.Random(7);
    for (var y = 5.0; y < math.min(size.height, 190); y += 5 + y * .05) {
      final near = y / 190;
      for (var i = 0; i < 2; i++) {
        final wide = 8 + random.nextDouble() * 34 * (.5 + near);
        final x =
            size.width / 2 +
            (random.nextDouble() - .5) * (46 + 90 * near) * (i == 0 ? .5 : 1);
        canvas.drawLine(
          Offset(x - wide / 2, y),
          Offset(x + wide / 2, y),
          paint
            ..strokeWidth = 1 + near * 1.4
            ..color = colour.withValues(
              alpha: (1 - near) * (.18 + random.nextDouble() * .40),
            ),
        );
      }
    }
    // The line where the water begins.
    canvas.drawLine(
      Offset.zero,
      Offset(size.width, 0),
      Paint()
        ..strokeWidth = 1
        ..color = colour.withValues(alpha: .34),
    );
  }

  @override
  bool shouldRepaint(_Glints old) => old.light != light;
}

class _LakePainter extends CustomPainter {
  const _LakePainter(this.light, this.level);
  final RoomLight light;
  final double level;

  @override
  void paint(Canvas canvas, Size size) {
    final p = RoomPalette.of(light);
    final at = size.height * level;
    canvas
      ..save()
      ..clipRect(Offset.zero & size);
    void half() {
      final sky = Rect.fromLTWH(0, 0, size.width, at);
      canvas.drawRect(
        sky,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: p.sky,
            stops: const [0, .55, 1],
          ).createShader(sky),
      );
      final sun = Offset(size.width * .5, at - 26);
      canvas
        ..drawCircle(
          sun,
          110,
          Paint()
            ..shader = RadialGradient(
              colors: [
                p.sun.withValues(alpha: .62),
                p.sun.withValues(alpha: 0),
              ],
            ).createShader(Rect.fromCircle(center: sun, radius: 110)),
        )
        ..drawCircle(sun, 24, Paint()..color = p.sun);
      final w = size.width;
      void hill(Color color, double lift, double phase) {
        final path = Path()..moveTo(-4, at);
        for (var i = 0; i <= 40; i++) {
          final x = -4 + (w + 8) * i / 40;
          final t = x / w;
          final side = (t - .5).abs() * 2;
          path.lineTo(
            x,
            at -
                lift *
                    (.28 + .72 * side) *
                    (.72 + .28 * math.sin(t * 9 + phase)),
          );
        }
        canvas.drawPath(
          path
            ..lineTo(w + 4, at)
            ..close(),
          Paint()..color = color,
        );
      }

      hill(p.far, 78, .4);
      hill(p.mid, 42, 2.2);
      for (final (x, h) in const [(.10, 34.0), (.145, 44.0), (.19, 30.0)]) {
        final foot = Offset(w * x, at - 10);
        canvas.drawPath(
          Path()
            ..moveTo(foot.dx - h * .28, foot.dy)
            ..lineTo(foot.dx, foot.dy - h)
            ..lineTo(foot.dx + h * .28, foot.dy)
            ..close(),
          Paint()..color = p.tree,
        );
      }
      final house = Offset(w * .80, at - 16);
      canvas
        ..drawRect(
          Rect.fromLTWH(house.dx, house.dy - 10, 24, 14),
          Paint()..color = p.house,
        )
        ..drawPath(
          Path()
            ..moveTo(house.dx - 4, house.dy - 9)
            ..lineTo(house.dx + 12, house.dy - 21)
            ..lineTo(house.dx + 28, house.dy - 9)
            ..close(),
          Paint()..color = p.roof,
        )
        ..drawRect(
          Rect.fromLTWH(house.dx + 13, house.dy - 6, 6, 6),
          Paint()..color = p.pane,
        );
    }

    half();
    canvas
      ..save()
      ..translate(0, at * 2)
      ..scale(1, -1);
    half();
    canvas
      ..restore()
      ..drawRect(
        Rect.fromLTRB(0, at, size.width, size.height),
        Paint()
          ..color = Color.lerp(
            p.water,
            const Color(0xFF1C1838),
            .35,
          )!.withValues(alpha: .34),
      );
    final glint = Paint()
      ..color = p.sun.withValues(alpha: .5)
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 9; i++) {
      final y = at + 8 + i * 11.0;
      final half = 16 + 22 * math.sin(i * 2.4).abs();
      final x = size.width / 2 + 13 * math.sin(i * 1.7);
      canvas.drawLine(Offset(x - half, y), Offset(x + half, y), glint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LakePainter old) =>
      old.light != light || old.level != level;
}

/// Asks for other words: a small glass button under a question.
class AnotherButton extends StatelessWidget {
  const AnotherButton({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GlassButton(
    key: const ValueKey('room-another'),
    label: 'Another one',
    icon: AppIcons.refresh,
    kind: GlassButtonKind.glass,
    onPressed: onTap,
  );
}

/// A board on the wall with things standing on it, for a rail or a few in a row.
class RoomShelf extends StatelessWidget {
  const RoomShelf({super.key, this.width = double.infinity});
  final double width;

  @override
  Widget build(BuildContext context) {
    final p = RoomPalette.of(RoomScope.of(context));
    return Container(
      width: width,
      height: 15,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(p.wood, Colors.white, .26)!, p.wood, p.woodDark],
          stops: const [0, .35, 1],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF3A1E14).withValues(alpha: .24),
            blurRadius: 12,
            offset: const Offset(0, 8),
          ),
        ],
      ),
    );
  }
}

/// Words of the app on the wall.
class RoomText extends StatelessWidget {
  const RoomText(
    this.text, {
    super.key,
    this.size = 16,
    this.strong = false,
    this.align,
  }) : muted = false;
  const RoomText.muted(this.text, {super.key, this.size = 15, this.align})
    : strong = false,
      muted = true;
  final String text;
  final double size;
  final bool strong, muted;
  final TextAlign? align;

  @override
  Widget build(BuildContext context) {
    final p = RoomPalette.of(RoomScope.of(context));
    return Text(
      text,
      textAlign: align,
      style: AppTextStyles.body(
        fontSize: size,
        height: 1.4,
        fontWeight: strong ? FontWeight.w600 : FontWeight.w400,
      ).copyWith(color: muted ? p.muted : p.ink),
    );
  }
}

/// A heading on the wall, with an arrow when it leads somewhere.
class RoomHeading extends StatelessWidget {
  const RoomHeading(this.text, {super.key, this.onTap, this.size = 22});
  final String text;
  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = RoomPalette.of(RoomScope.of(context));
    final title = Semantics(
      header: true,
      child: Text(
        text,
        style: AppTextStyles.heading(
          fontSize: size,
          height: 1.18,
        ).copyWith(color: p.ink),
      ),
    );
    final open = onTap;
    if (open == null) return title;
    return SpringPressable(
      onTap: open,
      growth: 4,
      semanticLabel: text,
      excludeChildSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(child: title),
            const SizedBox(width: 8),
            Icon(AppIcons.forward, size: 17, color: p.muted),
          ],
        ),
      ),
    );
  }
}

/// A fold of words that is more than a window can hold: what somebody wrote, whole,
/// on a sheet of paper.
class RoomLetter extends StatelessWidget {
  const RoomLetter({super.key, required this.from, required this.words});
  final String from;
  final String words;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: PaperFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PartnerText.muted(from),
          const SizedBox(height: 4),
          Text(words, style: roomSay(23, context.inkColor, height: 1.32)),
        ],
      ),
    ),
  );
}

/// A small room to look at, for pages that are read in rows.
class RoomVignette extends StatelessWidget {
  const RoomVignette({super.key, required this.light, this.room = 'today'});
  final RoomLight light;
  final String room;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final width = math.min(box.maxWidth, 360.0);
      final frame = RoomView.frameOf(room);
      final k = width / RoomFrame.width;
      return Center(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: SizedBox(
            width: width,
            height: (frame.edge - 60) * k,
            child: OverflowBox(
              alignment: Alignment.topCenter,
              maxHeight: double.infinity,
              child: Transform.translate(
                offset: Offset(0, -60 * k),
                child: RoomView(light: light, width: width, room: room),
              ),
            ),
          ),
        ),
      );
    },
  );
}
