import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../../core/services/haptics.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../domain/breathing_pattern.dart';

/// A stretch of paced breathing, run from one clock.
///
/// The circle, the words and the count are all read from [elapsed], so they
/// can never disagree. Listeners hear when it starts and stops; [beat] changes
/// once a second for the words, and only the circle follows [elapsed] itself.
class BreathSession extends ChangeNotifier {
  BreathSession(TickerProvider vsync, {this.onFinished}) {
    _ticker = vsync.createTicker(_tick);
  }

  /// The whole stretch was breathed, not ended early.
  final VoidCallback? onFinished;

  late final Ticker _ticker;
  Duration _last = Duration.zero;

  /// Less than nothing while there is still time to get into place.
  final elapsed = ValueNotifier<Duration>(Duration.zero);

  /// What to do now, and the seconds left of it. No phase before the start.
  final beat = ValueNotifier<(BreathPhase?, int)>((null, 0));

  BreathingPattern get pattern => _pattern;
  BreathingPattern _pattern = BreathingPattern.calm;
  set pattern(BreathingPattern next) {
    if (_ticker.isActive || next == _pattern) return;
    _pattern = next;
    notifyListeners();
  }

  /// About how long to breathe. Rounded to whole breaths.
  Duration get length => _pattern.totalFor(_pattern.cyclesFor(_wanted));
  Duration _wanted = const Duration(minutes: 3);
  set length(Duration next) {
    if (_ticker.isActive || next == _wanted) return;
    _wanted = next;
    notifyListeners();
  }

  bool get running => _ticker.isActive;

  /// Stopped part of the way, to carry on from.
  bool get paused => !running && elapsed.value != Duration.zero;

  Duration get remaining => length - elapsed.value;

  void start({Duration lead = Duration.zero}) {
    elapsed.value = -lead;
    _resume();
  }

  void resume() => _resume();

  void _resume() {
    _last = Duration.zero;
    _say();
    _ticker.start();
    notifyListeners();
  }

  void pause() {
    if (!running) return;
    _ticker.stop();
    notifyListeners();
  }

  void stop() {
    _ticker.stop();
    elapsed.value = Duration.zero;
    beat.value = (null, 0);
    notifyListeners();
  }

  void _tick(Duration now) {
    // A long gap is the phone put away. Carry on from the same breath.
    final step = now - _last;
    _last = now;
    final next =
        elapsed.value +
        (step > const Duration(seconds: 2)
            ? const Duration(milliseconds: 16)
            : step);
    if (next >= length) {
      stop();
      onFinished?.call();
      return;
    }
    elapsed.value = next;
    _say();
  }

  void _say() {
    final at = elapsed.value;
    if (at.isNegative) {
      beat.value = (null, (-at.inMilliseconds / 1000).ceil());
      return;
    }
    final position = _pattern.positionAt(at);
    final next = (position.step.phase, position.countdown);
    if (next.$1 != beat.value.$1) Haptics.selection();
    beat.value = next;
  }

  @override
  void dispose() {
    _ticker.dispose();
    elapsed.dispose();
    beat.dispose();
    super.dispose();
  }
}

/// A soft circle that grows on the breath in and settles on the breath out.
/// With reduced motion it keeps still and the words carry the rhythm.
class BreathOrb extends StatelessWidget {
  const BreathOrb({super.key, required this.session, this.size = 220});

  final BreathSession session;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size.square(size),
        painter: _OrbPainter(
          session: session,
          accent: context.accent,
          still: Motion.of(context).reduced,
        ),
      ),
    ),
  );
}

class _OrbPainter extends CustomPainter {
  _OrbPainter({
    required this.session,
    required this.accent,
    required this.still,
  }) : super(repaint: session.elapsed);

  final BreathSession session;
  final AccentRoles accent;
  final bool still;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final full = size.shortestSide / 2 - 2;
    final at = session.elapsed.value;
    final idle = at == Duration.zero && !session.running || at.isNegative;
    final position = idle ? null : session.pattern.positionAt(at);

    canvas.drawCircle(
      centre,
      full,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = accent.border,
    );
    final r = full * (still || position == null ? .78 : _fill(position));
    final ball = Rect.fromCircle(center: centre, radius: r);
    canvas
      ..drawCircle(
        centre,
        r,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-.3, -.4),
            radius: .95,
            colors: [
              Color.lerp(accent.surface, Colors.white, .55)!,
              accent.surface,
              Color.lerp(accent.surface, accent.fill, .35)!,
            ],
            stops: const [0, .55, 1],
          ).createShader(ball),
      )
      // The lit edge that makes it a bead.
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
              Colors.white.withValues(alpha: .9),
              Colors.white.withValues(alpha: 0),
            ],
          ).createShader(ball),
      );
    if (position != null) {
      canvas.drawArc(
        Rect.fromCircle(center: centre, radius: full),
        -1.5708,
        6.2832 * position.stepProgress.clamp(0, 1),
        false,
        Paint()
          ..color = accent.fill
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  static double _fill(BreathPosition at) {
    final eased = Curves.easeInOutSine.transform(at.stepProgress);
    return switch (at.step.phase) {
      BreathPhase.inhale => .62 + .38 * eased,
      BreathPhase.holdIn => 1,
      BreathPhase.exhale => 1 - .38 * eased,
      BreathPhase.holdOut => .62,
    };
  }

  @override
  bool shouldRepaint(_OrbPainter old) =>
      old.session != session || old.accent != accent || old.still != still;
}

/// "1:30".
String clockText(Duration d) {
  final s = d.inSeconds < 0 ? 0 : d.inSeconds;
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}
