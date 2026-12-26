import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/tracking/application/cycle_review_providers.dart';
import 'package:cyclecare/features/tracking/domain/cycle_deviations.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shots/shot_harness.dart';
import '../support/home_seeds.dart';
import '../support/seeded_container.dart';

// Found in the sweep after review 3.1: the pattern checks counted pill bleeds
// as cycles after the pill was stopped, as the forecast does not.
void main() {
  final today = ShotSeed.today;
  // Today is day 10. Newest first: one natural cycle, five 28-day pill packs,
  // then a natural one.
  const lengths = [31, 28, 28, 28, 28, 28, 30];

  testWidgets('without a hormone span the packs look regular', (tester) async {
    final container = await seededContainer(
      tester,
      homeSeed(cycleDay: 10, lengths: lengths),
    );
    final report = container.read(cycleDeviationReportProvider)!;
    expect(
      report.of(CycleDeviationKind.irregularCycles).status,
      DeviationStatus.notDetected,
    );
  });

  testWidgets('pill bleeds are not evidence about natural cycles', (
    tester,
  ) async {
    final container = await seededContainer(
      tester,
      homeSeed(
        cycleDay: 10,
        lengths: lengths,
        extra: {
          'cc.life.hormones_from': addCalendarDays(
            today,
            -9 - 31 - 28 * 5 - 2,
          ).toIso8601String(),
          'cc.life.hormones_until': addCalendarDays(
            today,
            -9 - 31 - 2,
          ).toIso8601String(),
        },
      ),
    );
    final report = container.read(cycleDeviationReportProvider)!;
    expect(
      report.of(CycleDeviationKind.irregularCycles).status,
      DeviationStatus.insufficientData,
    );
  });
}
