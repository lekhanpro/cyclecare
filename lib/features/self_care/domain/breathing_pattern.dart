// ─────────────────────────────────────────────────────────────────────────────
// Breathing patterns
//
// Paced-breathing patterns as plain step sequences, so a screen can drive an
// animation (or, with reduced motion, a text countdown) from one elapsed
// time. Pure Dart. Copy is for relaxation only and makes no health claim.
// ─────────────────────────────────────────────────────────────────────────────

enum BreathPhase {
  inhale('Breathe in'),
  holdIn('Hold'),
  exhale('Breathe out'),
  holdOut('Hold');

  const BreathPhase(this.label);

  /// Short instruction shown and announced during the step.
  final String label;
}

class BreathStep {
  const BreathStep(this.phase, this.seconds);

  final BreathPhase phase;

  /// Whole seconds; always positive.
  final int seconds;

  Duration get duration => Duration(seconds: seconds);

  /// e.g. "Breathe in for 4".
  String get instruction => '${phase.label} for $seconds';
}

enum BreathingPattern {
  box(
    'Box breathing',
    '4-4-4-4',
    'Breathe in, hold, breathe out and hold, four counts each.',
    [
      BreathStep(BreathPhase.inhale, 4),
      BreathStep(BreathPhase.holdIn, 4),
      BreathStep(BreathPhase.exhale, 4),
      BreathStep(BreathPhase.holdOut, 4),
    ],
  ),
  fourSevenEight(
    '4-7-8 breathing',
    '4-7-8',
    'Breathe in for 4, hold for 7, then breathe out slowly for 8.',
    [
      BreathStep(BreathPhase.inhale, 4),
      BreathStep(BreathPhase.holdIn, 7),
      BreathStep(BreathPhase.exhale, 8),
    ],
  ),
  calm(
    'Calm breathing',
    '4-6',
    'Breathe in for 4 and out for 6, with no holds.',
    [BreathStep(BreathPhase.inhale, 4), BreathStep(BreathPhase.exhale, 6)],
  );

  const BreathingPattern(this.title, this.rhythm, this.description, this.steps);

  final String title;

  /// Compact rhythm label, e.g. "4-7-8".
  final String rhythm;
  final String description;

  /// One breath cycle, in order.
  final List<BreathStep> steps;

  /// Length of one full cycle.
  Duration get cycleDuration => Duration(seconds: cycleSeconds);

  int get cycleSeconds => steps.fold(0, (sum, step) => sum + step.seconds);

  /// Total length of [cycles] cycles.
  Duration totalFor(int cycles) =>
      Duration(seconds: cycleSeconds * (cycles < 0 ? 0 : cycles));

  /// Whole cycles that fit in [session] (at least 1 for a positive session).
  int cyclesFor(Duration session) {
    if (session <= Duration.zero) return 0;
    final cycles = session.inSeconds ~/ cycleSeconds;
    return cycles < 1 ? 1 : cycles;
  }

  /// Where a session is after [elapsed], for driving a timer UI.
  BreathPosition positionAt(Duration elapsed) {
    final total = cycleDuration.inMicroseconds;
    final micros = elapsed.isNegative ? 0 : elapsed.inMicroseconds;
    final completed = micros ~/ total;
    var within = micros % total;
    for (var i = 0; i < steps.length; i++) {
      final length = steps[i].duration.inMicroseconds;
      if (within < length) {
        return BreathPosition(
          pattern: this,
          completedCycles: completed,
          stepIndex: i,
          stepProgress: within / length,
          remainingInStep: Duration(microseconds: length - within),
        );
      }
      within -= length;
    }
    // Unreachable: `within` is always shorter than a cycle.
    return BreathPosition(
      pattern: this,
      completedCycles: completed + 1,
      stepIndex: 0,
      stepProgress: 0,
      remainingInStep: steps.first.duration,
    );
  }
}

/// A moment inside a breathing session.
class BreathPosition {
  const BreathPosition({
    required this.pattern,
    required this.completedCycles,
    required this.stepIndex,
    required this.stepProgress,
    required this.remainingInStep,
  });

  final BreathingPattern pattern;
  final int completedCycles;
  final int stepIndex;

  /// 0..1 through the current step.
  final double stepProgress;
  final Duration remainingInStep;

  BreathStep get step => pattern.steps[stepIndex];

  /// Whole seconds left in the step, counting down to 1, for a text timer.
  int get countdown {
    final seconds = (remainingInStep.inMicroseconds / 1000000).ceil();
    return seconds < 1 ? 1 : seconds;
  }
}

/// Shown with every pattern.
const String breathingSafetyNote =
    'Breathe gently and at your own pace. If you feel dizzy or light-headed, '
    'stop and breathe normally.';
