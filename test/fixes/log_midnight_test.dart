// Review 3.1, finding 17: at midnight an open log stays on the day being
// filled in.

import 'package:cyclecare/core/providers/today_provider.dart';
import 'package:cyclecare/core/theme/app_colors.dart';
import 'package:cyclecare/core/theme/app_theme.dart';
import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/application/log_autosave_controller.dart';
import 'package:cyclecare/features/tracking/presentation/log_screen.dart';
import 'dart:async';

import 'package:cyclecare/features/tracking/data/cycle_repository.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shared_preferences/shared_preferences.dart';

import '../features/pregnancy/fakes.dart';

/// Storage whose writes wait while [gate] is set, as a phone's do while the
/// platform writes the file.
class _SlowRepository extends CycleRepository {
  _SlowRepository(super.preferences);

  Completer<void>? gate;

  @override
  Future<void> saveLogs(List<DailyLog> logs) async {
    await gate?.future;
    return super.saveLogs(logs);
  }
}

void main() {
  final day = calendarDay(DateTime(2026, 12, 26));
  final next = addCalendarDays(day, 1);

  testWidgets('midnight leaves the log on the day it was filling in', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    seed(periods: [period(addCalendarDays(day, -12))]);
    final world = TestWorld(day.add(const Duration(hours: 23, minutes: 59)));
    final container = world.container();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light(AppPalette.pinkRose.seed),
          home: const LogScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    CycleTrackerState state() =>
        container.read(cycleTrackerControllerProvider).requireValue;

    await tester.tap(find.byKey(const ValueKey('log-option-mood-Calm')));
    await tester.pump(kLogAutosaveDelay);
    await tester.pumpAndSettle();
    expect(state().logFor(day)?.moods, ['Calm']);

    // Midnight.
    world.now = next.add(const Duration(seconds: 1));
    container.read(todayProvider.notifier).refresh();
    await tester.pumpAndSettle();
    expect(state().today, next);

    await tester.tap(find.byKey(const ValueKey('log-option-mood-Happy')));
    await tester.pump(kLogAutosaveDelay);
    await tester.pumpAndSettle();
    expect(state().logFor(day)?.moods, containsAll(['Calm', 'Happy']));
    expect(state().logFor(next), isNull);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a day chosen elsewhere is still followed', (tester) async {
    tester.view.physicalSize = const Size(430, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    seed(periods: [period(addCalendarDays(day, -12))]);
    final world = TestWorld(day.add(const Duration(hours: 12)));
    final container = world.container();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light(AppPalette.pinkRose.seed),
          home: const LogScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final before = addCalendarDays(day, -3);
    await container
        .read(cycleTrackerControllerProvider.notifier)
        .selectDate(before);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('log-option-mood-Calm')));
    await tester.pump(kLogAutosaveDelay);
    await tester.pumpAndSettle();
    final state = container.read(cycleTrackerControllerProvider).requireValue;
    expect(state.logFor(before)?.moods, ['Calm']);
    expect(state.logFor(day), isNull);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('midnight during a slow write leaves the log on its day', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    seed(periods: [period(addCalendarDays(day, -12))]);
    final repository = _SlowRepository(await SharedPreferences.getInstance());
    final world = TestWorld(day.add(const Duration(hours: 23, minutes: 59)));
    final container = world.container([
      cycleRepositoryProvider.overrideWith((ref) async => repository),
    ]);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light(AppPalette.pinkRose.seed),
          home: const LogScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    CycleTrackerState state() =>
        container.read(cycleTrackerControllerProvider).requireValue;

    // A tap whose write is still under way at midnight.
    final gate = repository.gate = Completer<void>();
    await tester.tap(find.byKey(const ValueKey('log-option-mood-Calm')));
    await tester.pump(kLogAutosaveDelay);
    await tester.pump();

    world.now = next.add(const Duration(seconds: 1));
    container.read(todayProvider.notifier).refresh();
    // The screen redraws for the new day before the tracker has caught up.
    await tester.pump();
    await tester.pump();
    repository.gate = null;
    gate.complete();
    await tester.pumpAndSettle();
    expect(state().today, next);
    expect(state().logFor(day)?.moods, ['Calm']);

    await tester.tap(find.byKey(const ValueKey('log-option-mood-Happy')));
    await tester.pump(kLogAutosaveDelay);
    await tester.pumpAndSettle();
    expect(state().logFor(day)?.moods, containsAll(['Calm', 'Happy']));
    expect(state().logFor(next), isNull);
    await tester.pump(const Duration(seconds: 5));
  });
}
