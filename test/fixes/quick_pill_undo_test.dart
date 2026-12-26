// Review 3.1, finding 16: undoing a symptom removed from Today's quick pills
// brings back how strong it was, as the log's own undo does.

import 'package:cyclecare/core/theme/app_colors.dart';
import 'package:cyclecare/core/theme/app_theme.dart';
import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/presentation/home_logged.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/pregnancy/fakes.dart';

void main() {
  final today = calendarDay(DateTime.now());

  Future<ProviderContainer> pump(WidgetTester tester, DailyLog log) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    seed(
      periods: [period(addCalendarDays(today, -40))],
      logs: [log],
    );
    final container = TestWorld(today.add(const Duration(hours: 10)))
        .container();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light(AppPalette.pinkRose.seed),
          home: Scaffold(
            body: SingleChildScrollView(
              child: Consumer(
                builder: (context, ref, _) {
                  final data = ref
                      .watch(cycleTrackerControllerProvider)
                      .valueOrNull;
                  return data == null
                      ? const SizedBox()
                      : HomeLogged(data: data, day: today, showFlow: false);
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  DailyLog? stored(ProviderContainer c) =>
      c.read(cycleTrackerControllerProvider).requireValue.logFor(today);

  testWidgets('a symptom taken out and put back keeps its strength', (
    tester,
  ) async {
    final container = await pump(
      tester,
      DailyLog(
        date: today,
        symptoms: const ['Cramps', 'Headache'],
        symptomLevels: const {'Cramps': 3, 'Headache': 1},
      ),
    );
    await tester.tap(find.text('Cramps').first);
    await tester.pumpAndSettle();
    expect(stored(container)!.symptoms, ['Headache']);
    expect(find.text('Cramps removed'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    final back = stored(container)!;
    expect(back.symptoms, containsAll(['Cramps', 'Headache']));
    expect(back.symptomLevels, {'Cramps': 3, 'Headache': 1});
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('a symptom added and taken back leaves the rest alone', (
    tester,
  ) async {
    final container = await pump(
      tester,
      DailyLog(
        date: today,
        symptoms: const ['Headache'],
        symptomLevels: const {'Headache': 2},
      ),
    );
    await tester.tap(find.text('Cramps').first);
    await tester.pumpAndSettle();
    expect(stored(container)!.symptoms, containsAll(['Cramps', 'Headache']));
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(stored(container)!.symptoms, ['Headache']);
    expect(stored(container)!.symptomLevels, {'Headache': 2});
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('the only symptom of the day comes back with its strength', (
    tester,
  ) async {
    final container = await pump(
      tester,
      DailyLog(
        date: today,
        symptoms: const ['Cramps'],
        symptomLevels: const {'Cramps': 2},
      ),
    );
    await tester.tap(find.text('Cramps').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(stored(container)!.symptomLevels, {'Cramps': 2});
    await tester.pump(const Duration(seconds: 10));
  });
}
