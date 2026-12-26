import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../self_care/domain/breathing_pattern.dart';
import '../../self_care/presentation/breath_session.dart';
import '../../self_care/presentation/comfort_cards.dart' show SourceLinks;
import '../data/together_sources.dart';
import 'together_kit.dart';

/// The phone lies between two people, a thumb of each on a soft circle, and
/// both breathe with it for a minute. Lift a thumb and it waits.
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

  /// The pointer on each circle.
  final Map<int, int> _held = {};

  /// Runs by itself, for whoever cannot or would rather not hold on.
  bool _free = false;

  /// Whether thumbs carried it last, so the words can ask for one back.
  bool _byThumb = false;
  bool _done = false;

  bool get _begun => _session.running || _session.paused;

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

  void _down(int circle, PointerDownEvent event) {
    setState(() => _held[circle] = event.pointer);
    if (_held.length == 2) {
      _byThumb = true;
      _go();
    }
  }

  void _up(int circle, PointerEvent event) {
    if (_held[circle] != event.pointer) return;
    setState(() => _held.remove(circle));
    if (!_free) _session.pause();
  }

  void _go() {
    if (_session.running) return;
    _session.paused ? _session.resume() : _session.start();
  }

  void _toggleFree() {
    setState(() {
      _free = !_free;
      _byThumb = false;
    });
    _free ? _go() : _session.pause();
  }

  @override
  Widget build(BuildContext context) {
    if (_done) return _end();
    return ListenableBuilder(
      listenable: _session,
      builder: (context, _) => PlayScaffold(
        title: 'Hands and breath',
        actions: [
          GlassButton(
            key: const ValueKey('together-hands-free'),
            label: _free
                ? 'Pause'
                : _begun
                ? 'Carry on without'
                : 'Start without thumbs',
            kind: MediaQuery.accessibleNavigationOf(context)
                ? GlassButtonKind.primary
                : GlassButtonKind.quiet,
            expand: true,
            onPressed: _toggleFree,
          ),
        ],
        child: Column(
          children: [
            Expanded(child: _circle(0, AppTone.teal)),
            _Words(
              session: _session,
              waiting: _begun
                  ? _byThumb
                        ? 'Put it back when you like'
                        : 'Paused'
                  : _held.length == 1
                  ? 'And the other thumb'
                  : 'One thumb each on a circle',
            ),
            Expanded(child: _circle(1, AppTone.peach)),
          ],
        ),
      ),
    );
  }

  Widget _circle(int i, AppTone tone) => ExcludeSemantics(
    child: Listener(
      key: ValueKey('together-circle-$i'),
      behavior: HitTestBehavior.opaque,
      onPointerDown: (event) => _down(i, event),
      onPointerUp: (event) => _up(i, event),
      onPointerCancel: (event) => _up(i, event),
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _CirclePainter(
            session: _session,
            roles: tone.of(context),
            dark: context.isDark,
            held: _held.containsKey(i) || _free,
            still: Motion.of(context).reduced,
          ),
        ),
      ),
    ),
  );

  Widget _end() => PlayScaffold(
    title: 'Hands and breath',
    finishLabel: 'Close',
    actions: [
      EvenButtons(
        left: GlassButton(
          key: const ValueKey('together-again'),
          label: 'Once more',
          kind: GlassButtonKind.glass,
          expand: true,
          onPressed: () => setState(() => _done = false),
        ),
        right: GlassButton(
          key: const ValueKey('together-done'),
          label: 'Done',
          expand: true,
          onPressed: () => leaveTogether(context),
        ),
      ),
    ],
    child: const BigCard(
      text: 'That was a minute.',
      line: 'Stay as you are for a bit, if you like.',
      tone: AppTone.teal,
      scene: ArtScene.twoCircles,
      below: _Origin(),
    ),
  );
}

class _Origin extends StatelessWidget {
  const _Origin();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SmallPrint(breathOrigin),
      SourceLinks(sources: [breathingReview]),
    ],
  );
}

/// What to do now, once for each side of the phone.
class _Words extends StatelessWidget {
  const _Words({required this.session, required this.waiting});
  final BreathSession session;
  final String waiting;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: session.beat,
    builder: (context, beat, _) {
      final words = session.running
          ? beat.$1?.label ?? BreathPhase.inhale.label
          : waiting;
      final text = MediaQuery.withClampedTextScaling(
        // Said twice, so it stays small enough to leave the circles their room.
        maxScaleFactor: 1.3,
        child: Text(
          words,
          key: ValueKey(words),
          textAlign: TextAlign.center,
          style: AppTextStyles.title3.copyWith(color: context.inkColor),
        ),
      );
      return Column(
        children: [
          ExcludeSemantics(
            child: RotatedBox(quarterTurns: 2, child: BlurSwap(child: text)),
          ),
          const SizedBox(height: AppSpacing.sm),
          Semantics(liveRegion: true, child: BlurSwap(child: text)),
        ],
      );
    },
  );
}

class _CirclePainter extends CustomPainter {
  _CirclePainter({
    required this.session,
    required this.roles,
    required this.dark,
    required this.held,
    required this.still,
  }) : super(repaint: session.elapsed);

  final BreathSession session;
  final ToneRoles roles;
  final bool dark;
  final bool held;
  final bool still;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final full = math.min(size.shortestSide / 2 - 6, 150.0);
    if (full <= 0) return;
    final at = session.elapsed.value;
    final begun = session.running || session.paused;
    final breath = still || !begun ? .5 : _fill(session.pattern.positionAt(at));
    final r = full * (.58 + .34 * breath);

    // Rings that spread with the breath, and the edge it never passes.
    for (final (i, a) in const [(1, .55), (2, .28)]) {
      canvas.drawCircle(
        centre,
        math.min(full, r + (full - r) * i / 2 * (.4 + .6 * breath)),
        Paint()..color = roles.solid.withValues(alpha: a * (dark ? .22 : .20)),
      );
    }
    final ball = Rect.fromCircle(center: centre, radius: r);
    canvas
      ..drawCircle(
        centre,
        r,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-.3, -.45),
            radius: 1,
            colors: dark
                ? [
                    Color.lerp(roles.solid, Colors.white, .28)!,
                    roles.solid,
                    Color.lerp(roles.solid, Colors.black, .34)!,
                  ]
                : [
                    Color.lerp(roles.surface, Colors.white, .5)!,
                    Color.lerp(roles.surface, roles.solid, .35)!,
                    Color.lerp(roles.surface, roles.solid, .78)!,
                  ],
            stops: const [0, .5, 1],
          ).createShader(ball),
      )
      ..drawCircle(
        centre,
        r - 1,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.white.withValues(alpha: dark ? .55 : .9),
              Colors.white.withValues(alpha: 0),
            ],
          ).createShader(ball),
      );
    // Where a thumb goes, until it is there.
    canvas.drawCircle(
      centre,
      math.min(30, r * .4),
      held
          ? (Paint()..color = Colors.white.withValues(alpha: .5))
          : (Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2
              ..color = Colors.white.withValues(alpha: .9)),
    );
  }

  static double _fill(BreathPosition at) {
    final eased = Curves.easeInOutSine.transform(at.stepProgress);
    return switch (at.step.phase) {
      BreathPhase.inhale => eased,
      BreathPhase.holdIn => 1,
      BreathPhase.exhale => 1 - eased,
      BreathPhase.holdOut => 0,
    };
  }

  @override
  bool shouldRepaint(_CirclePainter old) =>
      old.held != held ||
      old.roles != roles ||
      old.still != still ||
      old.dark != dark;
}
