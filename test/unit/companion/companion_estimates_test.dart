import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

// Sweep after review 3.1: the companion named a phase when no date could be
// estimated, and coloured the current cycle's stones while late.
void main() {
  test('timing unknown: no phase, no estimated label', () {
    final day = companionDay(periods: periods(cycleDay: 61));
    expect(day.prediction?.isTimingUnknown, isTrue);
    expect(day.phase, isNull);
    expect(day.label ?? '', isNot(contains('estimated')));
  });

  test('late or unknown: the current cycle has no stone colours', () {
    for (final cycleDay in [36, 61]) {
      final day = companionDay(periods: periods(cycleDay: cycleDay));
      for (var back = 0; back < cycleDay; back++) {
        expect(day.phaseOn(ago(back)), isNull, reason: 'day $cycleDay, $back');
      }
    }
  });

  test('an ordinary day still has them', () {
    final day = companionDay(periods: periods(cycleDay: 20));
    expect(day.phaseOn(ago(0)), isNotNull);
  });
}
