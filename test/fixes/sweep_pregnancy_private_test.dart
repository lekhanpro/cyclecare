// Found while sweeping after review 3.1: "How you are doing" in pregnancy
// named the person's own tags with private sections hidden.

import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/pregnancy/pregnancy_screen.dart';
import 'package:cyclecare/features/tracking/application/log_preferences_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/pregnancy/fakes.dart';

void main() {
  final today = DateTime(2026, 12, 26);

  for (final hidden in [false, true]) {
    testWidgets('own tags in "How you are doing", hidden: $hidden', (
      tester,
    ) async {
      final world = TestWorld(today.add(const Duration(hours: 10)));
      seed(
        logs: [
          for (var d = 1; d < 4; d++)
            DailyLog(
              date: addCalendarDays(today, -d),
              symptoms: const ['Nausea', 'Zq own tag'],
            ),
        ],
        extra: {
          'cc.preg.active': true,
          'cc.preg.dueDate': addCalendarDays(
            today,
            280 - 20 * 7,
          ).toIso8601String(),
          LogPreferenceKeys.hidePrivate: hidden,
        },
      );
      await pumpScreen(
        tester,
        world.container(),
        const PregnancyScreen(),
        size: const Size(390, 6000),
      );
      expect(find.text('How you are doing'), findsOneWidget);
      expect(
        find.textContaining('Zq own tag', findRichText: true),
        hidden ? findsNothing : findsOneWidget,
      );
    });
  }
}
