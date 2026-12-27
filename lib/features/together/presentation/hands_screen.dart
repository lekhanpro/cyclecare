import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../partner/room/room_light.dart';
import '../../partner/room/room_page.dart';
import '../../self_care/domain/breathing_pattern.dart';
import '../../self_care/presentation/breath_session.dart';
import '../../self_care/presentation/comfort_cards.dart' show SourceLinks;
import '../data/together_sources.dart';
import 'evening_lake.dart';
import 'together_kit.dart';

/// A lantern on the lake that two people light together, a thumb of each, and
/// breathe with for a minute. Lift a thumb and it waits.
///
/// Runs on the same [BreathSession] as the breathing in Care: six slow breaths.
class HandsScreen extends StatefulWidget {
  const HandsScreen({super.key});

  static const Duration length = Duration(minutes: 1);

  @override
  State<HandsScreen> createState() => _HandsScreenState();
}

class _HandsScreenState extends State<HandsScreen>
    with SingleTickerProviderStateMixin {
  late final _session = BreathSession(this, onFinished: _finished)
    ..length = HandsScreen.length;

  /// The pointer on each side.
  final Map<int, int> _held = {};

  /// Runs by itself, for whoever cannot or would rather not hold on.
  bool _free = false;
  bool _done = false;

  @override
  void dispose() {
    _session.dispose();
    super.dispose();
  }

  void _finished() => setState(() {
    _done = true;
    _free = false;
    _held.clear();
  });

  void _down(int side, PointerDownEvent event) {
    setState(() => _held[side] = event.pointer);
    if (_held.length == 2) _go();
  }

  void _up(int side, PointerEvent event) {
    if (_held[side] != event.pointer) return;
    setState(() => _held.remove(side));
    if (!_free) _session.pause();
  }

  void _go() {
    if (_session.running) return;
    _session.paused ? _session.resume() : _session.start();
  }

  void _toggleFree() {
    setState(() => _free = !_free);
    _free ? _go() : _session.pause();
  }

  @override
  Widget build(BuildContext context) => RoomSurface(
    light: (_) => RoomLight.night,
    builder: (context, light) => Scaffold(
      backgroundColor: Colors.transparent,
      body: ListenableBuilder(
        listenable: _session,
        builder: (context, _) => LayoutBuilder(
          builder: (context, box) => _scene(context, light, box.biggest),
        ),
      ),
    ),
  );

  Widget _scene(BuildContext context, RoomLight light, Size size) {
    final pad = MediaQuery.paddingOf(context);
    final wide = size.width > size.height;
    final level = wide ? .60 : .535;
    final line = size.height * level;
    // As large as the sky over the water lets it be, under the words.
    final lantern = math.min(168.0, size.height * (wide ? .26 : .205));
    final left = _done || _free || _held.containsKey(0);
    final right = _done || _free || _held.containsKey(1);
    final pads = math.min(100.0, size.height * .15);
    final time = Motion.of(context)(const Duration(milliseconds: 1200));
    // Beside the lantern in landscape, where there is no room under it.
    final padsAt = wide ? size.height * .58 : size.height * .775;
    final still = Motion.of(context).reduced;
    final small =
        size.height < 700 || MediaQuery.textScalerOf(context).scale(10) > 13;
    final wordsAt = pad.top + (small ? 10 : 34);
    return Stack(
      fit: StackFit.expand,
      children: [
        EveningLake(light: light, sun: 0, level: level, showLantern: false),
        ExcludeSemantics(
          child: TweenAnimationBuilder(
            tween: Tween<double>(end: left ? 1 : 0),
            duration: time,
            builder: (context, l, _) => TweenAnimationBuilder(
              tween: Tween<double>(end: right ? 1 : 0),
              duration: time,
              builder: (context, r, _) => RepaintBoundary(
                child: CustomPaint(
                  painter: LanternStars(
                    left: l,
                    right: r,
                    horizon: line,
                    words: Rect.fromLTRB(
                      size.width * .06,
                      wordsAt,
                      size.width * .94,
                      wordsAt + (small ? 104 : 92),
                    ),
                  ),
                  foregroundPainter: _done
                      ? null
                      : _Threads(
                          left: l,
                          right: r,
                          from: Offset(size.width * .243, padsAt - pads / 2),
                          to: Offset(size.width * .757, padsAt - pads / 2),
                          foot: Offset(size.width / 2, line + 14),
                        ),
                ),
              ),
            ),
          ),
        ),
        // It swells with the breath.
        Positioned(
          left: 0,
          right: 0,
          top: line,
          child: ExcludeSemantics(
            child: Center(
              child: ValueListenableBuilder(
                valueListenable: _session.elapsed,
                child: FloatingLantern(
                  light: light,
                  width: lantern,
                  left: left,
                  right: right,
                ),
                builder: (context, at, child) {
                  final breath = still || !(_session.running || _session.paused)
                      ? .4
                      : _fill(_session.pattern.positionAt(at));
                  return Transform.scale(
                    scale: .96 + .08 * breath,
                    alignment: Alignment.topCenter,
                    child: child,
                  );
                },
              ),
            ),
          ),
        ),
        if (!_done)
          for (final (side, x) in const [(0, .243), (1, .757)])
            Positioned(
              left: size.width * x - pads * .72,
              top: padsAt - pads * .72,
              width: pads * 1.44,
              height: pads * 1.44,
              child: _thumb(side, pads, side == 0 ? left : right),
            ),
        Positioned(
          left: 20,
          right: 20,
          top: wordsAt,
          child: _Said(session: _session, done: _done, small: small),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: pad.bottom + 14,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _done ? _after(context, size) : _controls(),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _controls() => EvenButtons(
    left: LakeButton(
      key: const ValueKey('together-hands-free'),
      label: _free && _session.running ? 'Pause' : 'Hands-free',
      onTap: _toggleFree,
    ),
    right: LakeButton(
      key: const ValueKey('together-finish'),
      label: 'Finish',
      onTap: () => leaveTogether(context),
    ),
  );

  Widget _after(BuildContext context, Size size) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      ConstrainedBox(
        constraints: BoxConstraints(maxHeight: size.height * .26),
        child: LakeCard(
          dark: true,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                SmallPrint(breathOrigin),
                SourceLinks(sources: [breathingReview]),
              ],
            ),
          ),
        ),
      ),
      const SizedBox(height: 12),
      EvenButtons(
        left: LakeButton(
          key: const ValueKey('together-again'),
          label: 'Once more',
          onTap: () => setState(() => _done = false),
        ),
        right: LakeButton(
          key: const ValueKey('together-done'),
          label: 'Done',
          onTap: () => leaveTogether(context),
        ),
      ),
    ],
  );

  Widget _thumb(int side, double size, bool on) => ExcludeSemantics(
    child: Listener(
      key: ValueKey('together-circle-$side'),
      behavior: HitTestBehavior.opaque,
      onPointerDown: (event) => _down(side, event),
      onPointerUp: (event) => _up(side, event),
      onPointerCancel: (event) => _up(side, event),
      child: Center(
        child: AnimatedScale(
          scale: on ? .95 : 1,
          duration: Motion.of(context)(const Duration(milliseconds: 160)),
          child: CustomPaint(
            size: Size.square(size),
            painter: _PadPainter(moon: side == 1, on: on),
          ),
        ),
      ),
    ),
  );

  static double _fill(BreathPosition at) {
    final eased = Curves.easeInOutSine.transform(at.stepProgress);
    return switch (at.step.phase) {
      BreathPhase.inhale => eased,
      BreathPhase.holdIn => 1,
      BreathPhase.exhale => 1 - eased,
      BreathPhase.holdOut => 0,
    };
  }
}

/// What to do now. The small line never changes and never speaks to one of them.
class _Said extends StatelessWidget {
  const _Said({required this.session, required this.done, required this.small});
  final BreathSession session;
  final bool done, small;

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFFFFF8EE);
    return ValueListenableBuilder(
      valueListenable: session.beat,
      builder: (context, beat, _) {
        final words = done
            ? 'That was a minute.'
            : session.running
            ? beat.$1?.label ?? BreathPhase.inhale.label
            : 'Light it together';
        return Column(
          children: [
            Semantics(
              liveRegion: true,
              child: BlurSwap(
                child: Text(
                  words,
                  key: ValueKey(words),
                  textAlign: TextAlign.center,
                  textScaler: MediaQuery.textScalerOf(
                    context,
                  ).clamp(maxScaleFactor: small ? 1.1 : 1.3),
                  style: roomSay(small ? 27 : 38, ink, height: 1.12),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              done
                  ? 'Stay as you are for a bit, if you like.'
                  : 'One thumb each. Lift any time, it waits.',
              textAlign: TextAlign.center,
              textScaler: MediaQuery.textScalerOf(
                context,
              ).clamp(maxScaleFactor: small ? 1.35 : 1.7),
              style: AppTextStyles.body(
                fontSize: 15.5,
                height: 1.35,
              ).copyWith(color: ink.withValues(alpha: .92)),
            ),
          ],
        );
      },
    );
  }
}

/// Where a thumb goes: a star on one side, a moon on the other.
class _PadPainter extends CustomPainter {
  const _PadPainter({required this.moon, required this.on});
  final bool moon, on;

  @override
  void paint(Canvas canvas, Size size) {
    final at = size.center(Offset.zero), r = size.width / 2;
    final base = moon ? const Color(0xFFD98C3F) : const Color(0xFFC9587A);
    canvas
      ..drawCircle(
        at,
        r * 1.40,
        Paint()..color = base.withValues(alpha: on ? .30 : .14),
      )
      ..drawCircle(
        at,
        r * 1.19,
        Paint()..color = base.withValues(alpha: on ? .42 : .20),
      )
      ..drawCircle(
        at + Offset(0, on ? 2 : 6),
        r,
        Paint()
          ..color = const Color(0x66100820)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      )
      ..drawCircle(
        at,
        r,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-.35, -.5),
            radius: 1.1,
            colors: [
              Color.lerp(base, Colors.white, on ? .52 : .30)!,
              Color.lerp(base, Colors.white, on ? .16 : 0)!,
              Color.lerp(base, const Color(0xFF3A1030), .34)!,
            ],
            stops: const [0, .5, 1],
          ).createShader(Rect.fromCircle(center: at, radius: r)),
      )
      ..drawCircle(
        at,
        r - 1,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = Colors.white.withValues(alpha: .55),
      );
    final sign = Path();
    if (moon) {
      final whole = Path()
        ..addOval(Rect.fromCircle(center: at, radius: r * .46));
      final bite = Path()
        ..addOval(
          Rect.fromCircle(
            center: at + Offset(r * .22, -r * .16),
            radius: r * .40,
          ),
        );
      sign.addPath(
        Path.combine(PathOperation.difference, whole, bite),
        Offset.zero,
      );
    } else {
      for (var i = 0; i < 10; i++) {
        final a = -math.pi / 2 + i * math.pi / 5;
        final p =
            at + Offset(math.cos(a), math.sin(a)) * r * (i.isEven ? .52 : .26);
        i == 0 ? sign.moveTo(p.dx, p.dy) : sign.lineTo(p.dx, p.dy);
      }
      sign.close();
    }
    canvas.drawPath(
      sign,
      Paint()
        ..color = const Color(0xFFFFF3DC)
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_PadPainter old) => old.moon != moon || old.on != on;
}

/// From each thumb to the lantern, a line of small lights.
class _Threads extends CustomPainter {
  const _Threads({
    required this.left,
    required this.right,
    required this.from,
    required this.to,
    required this.foot,
  });
  final double left, right;

  /// The tops of the left and the right pad.
  final Offset from, to;
  final Offset foot;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (on, at) in [(left, from), (right, to)]) {
      if (on <= 0) continue;
      final path = Path()
        ..moveTo(at.dx, at.dy - 8)
        ..quadraticBezierTo(
          at.dx,
          (at.dy + foot.dy) / 2,
          foot.dx + (at.dx - foot.dx) * .12,
          foot.dy,
        );
      for (final metric in path.computeMetrics()) {
        for (var d = 0.0; d < metric.length * on; d += 11) {
          canvas.drawCircle(
            metric.getTangentForOffset(d)!.position,
            2,
            Paint()..color = const Color(0xFFFFEDC2).withValues(alpha: .9),
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_Threads old) =>
      old.left != left ||
      old.right != right ||
      old.from != from ||
      old.foot != foot;
}
