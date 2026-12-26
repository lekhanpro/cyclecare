// Found while sweeping after review 3.1: the Journal showed day notes and the
// person's own tags by name, and could search tests and intimacy, with
// private sections hidden.

import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/journal/presentation/journal_screen.dart';
import 'package:cyclecare/features/tracking/application/log_preferences_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/pregnancy/fakes.dart';

void main() {
  final today = DateTime(2026, 12, 26);

  for (final hidden in [false, true]) {
    testWidgets('notes and own tags in the Journal, hidden: $hidden', (
      tester,
    ) async {
      final world = TestWorld(today.add(const Duration(hours: 10)));
      seed(
        logs: [
          DailyLog(
            date: addCalendarDays(today, -1),
            symptoms: const ['Cramps', 'Zq own tag'],
            moods: const ['Calm'],
            notes: 'zq secret note',
          ),
        ],
        extra: {LogPreferenceKeys.hidePrivate: hidden},
      );
      await pumpScreen(
        tester,
        world.container(),
        const JournalScreen(),
        size: const Size(390, 2000),
      );
      Finder text(String s) => find.textContaining(s, findRichText: true);
      expect(text('Cramps'), findsWidgets);
      expect(text('Zq own tag'), hidden ? findsNothing : findsWidgets);
      expect(text('zq secret note'), hidden ? findsNothing : findsWidgets);
      expect(
        find.text('Private details'),
        hidden ? findsNothing : findsOneWidget,
      );
    });
  }
}
