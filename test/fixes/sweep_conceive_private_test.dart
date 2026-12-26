// Found while sweeping after review 3.1: the conceive dashboard, which also
// sits on Home, said "You logged a positive test" and drew the LH, mucus and
// sex lanes with private sections hidden.

import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/modes/mode_screens.dart';
import 'package:cyclecare/features/modes/presentation/conceive_chart.dart';
import 'package:cyclecare/features/tracking/application/log_preferences_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/pregnancy/fakes.dart';

void main() {
  final today = calendarDay(DateTime.now());

  List<CycleEvent> cycles() {
    var start = addCalendarDays(today, -32);
    final out = [period(start)];
    for (var i = 0; i < 4; i++) {
      start = addCalendarDays(start, -28);
      out.add(period(start));
    }
    return out;
  }

  for (final hidden in [false, true]) {
    testWidgets('positive test and signs, private hidden: $hidden', (
      tester,
    ) async {
      final world = TestWorld(today.add(const Duration(hours: 10)));
      seed(
        goal: TrackingGoal.tryingToConceive,
        periods: cycles(),
        logs: [
          DailyLog(date: addCalendarDays(today, -1), pregnancyTest: 'Positive'),
        ],
        extra: {LogPreferenceKeys.hidePrivate: hidden},
      );
      final container = world.container();
      await pumpScreen(tester, container, const ModeDashboardScreen());
      expect(
        find.text('You logged a positive test'),
        hidden ? findsNothing : findsOneWidget,
      );
    });
  }

  testWidgets('no chart of signs while private is hidden', (tester) async {
    final world = TestWorld(today.add(const Duration(hours: 10)));
    final start = addCalendarDays(today, -10);
    seed(
      goal: TrackingGoal.tryingToConceive,
      periods: [period(start), ...cycles().skip(1)],
      logs: [
        for (var d = 1; d < 9; d++)
          DailyLog(
            date: addCalendarDays(start, d),
            ovulationTest: d == 8 ? 'Positive' : 'Negative',
            intimacy: 'Partnered',
          ),
      ],
      extra: {LogPreferenceKeys.hidePrivate: true},
    );
    final container = world.container();
    await pumpScreen(tester, container, const ModeDashboardScreen());
    expect(find.byType(ConceiveChartCard), findsNothing);
  });
}
