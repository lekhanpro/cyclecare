// Found while sweeping after review 3.1: the Pain tab listed when pain came
// ("During or after sex") with private sections hidden, which the calendar
// already holds back.

import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/health/health_screen.dart';
import 'package:cyclecare/features/tracking/application/log_preferences_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/pregnancy/fakes.dart';

void main() {
  final today = DateTime(2026, 12, 26);

  for (final hidden in [false, true]) {
    testWidgets('pain context on the Pain tab, hidden: $hidden', (
      tester,
    ) async {
      final world = TestWorld(today.add(const Duration(hours: 10)));
      seed(
        logs: [
          DailyLog(
            date: addCalendarDays(today, -1),
            painLevel: 5,
            painContexts: const ['During or after sex'],
          ),
        ],
        extra: {LogPreferenceKeys.hidePrivate: hidden},
      );
      await pumpScreen(
        tester,
        world.container(),
        const HealthScreen(),
        size: const Size(390, 2400),
      );
      await tester.tap(find.text('Pain'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('During or after sex', findRichText: true),
        hidden ? findsNothing : findsWidgets,
      );
    });
  }
}
