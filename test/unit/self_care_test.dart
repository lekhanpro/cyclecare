import 'package:cyclecare/features/self_care/domain/breathing_pattern.dart';
import 'package:cyclecare/features/self_care/domain/comfort_tips.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('breathing patterns', () {
    test('step sequences match their names', () {
      expect(
        BreathingPattern.box.steps.map((s) => s.seconds),
        [4, 4, 4, 4],
      );
      expect(
        BreathingPattern.box.steps.map((s) => s.phase),
        [
          BreathPhase.inhale,
          BreathPhase.holdIn,
          BreathPhase.exhale,
          BreathPhase.holdOut,
        ],
      );
      expect(
        BreathingPattern.fourSevenEight.steps.map((s) => s.seconds),
        [4, 7, 8],
      );
      expect(BreathingPattern.calm.steps.map((s) => s.seconds), [4, 6]);
    });

    test('cycle and session totals', () {
      expect(BreathingPattern.box.cycleSeconds, 16);
      expect(BreathingPattern.fourSevenEight.cycleDuration,
          const Duration(seconds: 19));
      expect(BreathingPattern.calm.totalFor(6), const Duration(minutes: 1));
      expect(BreathingPattern.calm.totalFor(-1), Duration.zero);
      expect(BreathingPattern.box.cyclesFor(const Duration(minutes: 1)), 3);
      expect(BreathingPattern.box.cyclesFor(const Duration(seconds: 5)), 1);
      expect(BreathingPattern.box.cyclesFor(Duration.zero), 0);
    });

    test('every step is positive and every pattern is labelled', () {
      for (final pattern in BreathingPattern.values) {
        expect(pattern.title, isNotEmpty);
        expect(pattern.description, isNotEmpty);
        for (final step in pattern.steps) {
          expect(step.seconds, greaterThan(0));
          expect(step.instruction, startsWith(step.phase.label));
        }
      }
    });

    test('position follows elapsed time', () {
      const pattern = BreathingPattern.fourSevenEight;
      final start = pattern.positionAt(Duration.zero);
      expect(start.step.phase, BreathPhase.inhale);
      expect(start.countdown, 4);
      expect(start.completedCycles, 0);

      final hold = pattern.positionAt(const Duration(milliseconds: 5500));
      expect(hold.step.phase, BreathPhase.holdIn);
      expect(hold.countdown, 6);
      expect(hold.stepProgress, closeTo(1.5 / 7, 1e-9));

      final second = pattern.positionAt(const Duration(seconds: 19 + 12));
      expect(second.completedCycles, 1);
      expect(second.step.phase, BreathPhase.exhale);

      expect(pattern.positionAt(const Duration(seconds: -3)).stepIndex, 0);
    });

    test('safety note asks people to stop if dizzy', () {
      expect(breathingSafetyNote, contains('dizzy'));
    });
  });

  group('comfort tips', () {
    test('covers heat, movement, rest and hydration, each sourced', () {
      expect(
        comfortTips.map((t) => t.kind).toSet(),
        ComfortTipKind.values.toSet(),
      );
      expect(comfortTips.map((t) => t.id).toSet(), hasLength(comfortTips.length));
      for (final tip in comfortTips) {
        expect(tip.sources, isNotEmpty, reason: tip.id);
        for (final source in tip.sources) {
          expect(source.url, startsWith('https://www.nhs.uk/'));
        }
      }
    });

    test('no medicines, doses or treatment claims', () {
      final copy = [
        for (final tip in comfortTips) '${tip.title} ${tip.body}',
        ...ComfortCareGuidance.points,
        ComfortCareGuidance.disclaimer,
      ].join(' ').toLowerCase();
      for (final banned in [
        'ibuprofen',
        'paracetamol',
        'naproxen',
        ' mg',
        'cure',
        'treats',
        'guaranteed',
        'proven',
      ]) {
        expect(copy, isNot(contains(banned)), reason: banned);
      }
    });

    test('care guidance matches the app wording and does not diagnose', () {
      expect(
        ComfortCareGuidance.points.first,
        'If periods or pain disrupt everyday life, speak with a healthcare '
        'professional.',
      );
      expect(ComfortCareGuidance.points.join(' '), contains('urgent'));
      expect(ComfortCareGuidance.disclaimer, contains('do not diagnose'));
      expect(ComfortCareGuidance.sources, isNotEmpty);
    });

    test('daily tip rotates through every tip', () {
      final seen = {
        for (var day = 0; day < comfortTips.length; day++) comfortTipFor(day).id,
      };
      expect(seen, hasLength(comfortTips.length));
      expect(comfortTipFor(-1).id, isNotEmpty);
    });
  });
}
