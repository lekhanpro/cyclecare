// Review 3.1, finding 14: the question "Did your period start today?" must
// survive the log closing before it was seen.

import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/app/cyclecare_app.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/application/log_autosave_controller.dart';
import 'package:cyclecare/features/tracking/presentation/log_screen.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/log_edit.dart';
import 'package:cyclecare/features/tracking/domain/logging_catalog.dart';
import 'package:cyclecare/features/tracking/domain/period_editing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shots/shot_harness.dart';

void main() {
  late ProviderContainer container;
  final today = ShotSeed.today;

  Finder key(String value) => find.byKey(ValueKey(value));
  CycleTrackerState stored() =>
      container.read(cycleTrackerControllerProvider).requireValue;

  Future<void> frames(WidgetTester tester, [int count = 14]) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  Future<void> open(WidgetTester tester) async {
    await tester.runAsync(loadShotFonts);
    await pumpShotApp(tester, route: '/home', prefs: ShotSeed.empty());
    container = ProviderScope.containerOf(
      tester.element(find.byType(CycleCareApp)),
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 8));
    });
    await container
        .read(cycleTrackerControllerProvider.notifier)
        .upsertPeriod(
          startDate: addCalendarDays(today, -13),
          endDate: addCalendarDays(today, -9),
        );
    await frames(tester);
  }

  /// Opens the log, taps Light flow and closes it at once, well inside the
  /// autosave delay, so the question is worked out after the log has gone.
  Future<void> flowThenClose(WidgetTester tester) async {
    await tester.tap(key('main-nav-log'));
    await frames(tester);
    await tester.tap(key('log-option-flow-Light'));
    await tester.pump(const Duration(milliseconds: 30));
    await tester.tap(key('log-done'));
    await frames(tester, 30);
    expect(find.byType(LogScreen), findsNothing);
    expect(stored().logFor(today)?.flow?.name, 'light');
    expect(stored().periods, hasLength(1), reason: 'no period without asking');
  }

  testWidgets('closing at once asks over the page underneath', (tester) async {
    await open(tester);
    await flowThenClose(tester);
    expect(find.text('Is this a period?'), findsOneWidget);
    await tester.tap(find.text('Yes, a period'));
    await frames(tester, 30);
    expect(stored().periods, hasLength(2));
    expect(
      calendarDay(
        stored().periods
            .map((p) => p.startDate)
            .reduce((a, b) => a.isAfter(b) ? a : b),
      ),
      today,
    );
    expect(container.read(logAutosaveProvider).offers, isEmpty);
  });

  testWidgets('a question put aside is still in the log when it opens again', (
    tester,
  ) async {
    await open(tester);
    await flowThenClose(tester);
    expect(find.text('Is this a period?'), findsOneWidget);
    // Put away without an answer.
    await tester.binding.handlePopRoute();
    await frames(tester, 30);
    expect(find.text('Is this a period?'), findsNothing);

    await tester.tap(key('main-nav-log'));
    await frames(tester, 30);
    expect(find.text('Did your period start today?'), findsOneWidget);
    await tester.tap(find.text('Yes, it started'));
    await frames(tester, 30);
    expect(stored().periods, hasLength(2));
    expect(container.read(logAutosaveProvider).offers, isEmpty);
  });

  testWidgets('"No" in the log is an answer and is not asked again', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(key('main-nav-log'));
    await frames(tester);
    await tester.tap(key('log-option-flow-Light'));
    await tester.pump(kLogAutosaveDelay);
    await frames(tester);
    expect(find.text('Did your period start today?'), findsOneWidget);
    await tester.tap(find.text('No'));
    await frames(tester);
    expect(container.read(logAutosaveProvider).offers, isEmpty);
    await tester.tap(key('log-done'));
    await frames(tester, 30);
    expect(find.text('Is this a period?'), findsNothing);
    expect(stored().periods, hasLength(1));
  });

  testWidgets('changing the flow drops an unanswered question', (tester) async {
    await open(tester);
    await tester.tap(key('main-nav-log'));
    await frames(tester);
    await tester.tap(key('log-option-flow-Light'));
    await tester.pump(kLogAutosaveDelay);
    await frames(tester);
    expect(container.read(logAutosaveProvider).offers.keys, [today]);
    // Tapping Light again clears the flow: nothing left to ask about.
    await tester.tap(key('log-option-flow-Light'));
    await tester.pump();
    expect(container.read(logAutosaveProvider).offers, isEmpty);
    await frames(tester, 20);
  });

  testWidgets('the question is kept with no log on screen at all', (
    tester,
  ) async {
    await open(tester);
    final autosave = container.read(logAutosaveProvider.notifier);
    final flow = LoggingCatalog.field('flow')!;
    autosave.edit(today, [LogEdit.set(flow, FlowIntensity.light)]);
    final written = autosave.flush();
    await frames(tester);
    expect(await written, isTrue);
    expect(
      container.read(logAutosaveProvider).offers[today]?.kind,
      PeriodOfferKind.start,
    );
    autosave.settleOffer(today);
    expect(container.read(logAutosaveProvider).offers, isEmpty);
  });
}
