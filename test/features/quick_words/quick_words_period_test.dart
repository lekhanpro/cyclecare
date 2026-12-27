import 'package:cyclecare/core/router/app_router.dart';
import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/app/cyclecare_app.dart';
import 'package:cyclecare/features/quick_words/quick_words.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/application/log_autosave_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/period_editing.dart';
import 'package:cyclecare/features/tracking/presentation/log_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import '../../shots/shot_harness.dart';

// "Say it in your own words", opened from the log of a day: it records for that
// day, and bleeding soon after the last start is asked about, never dropped.

void main() {
  late ProviderContainer container;
  final today = ShotSeed.today;
  // Ten days after the last start, so it may or may not be a new period.
  final opened = addCalendarDays(today, -3);

  Finder key(String value) => find.byKey(ValueKey(value));
  CycleTrackerState stored() =>
      container.read(cycleTrackerControllerProvider).requireValue;
  Map<DateTime, PeriodOffer> waiting() =>
      container.read(logAutosaveProvider).offers;

  Future<void> frames(WidgetTester tester, [int count = 30]) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  /// Opens the log for [opened], then the page from the card in it.
  Future<void> openFromLog(WidgetTester tester) async {
    await tester.runAsync(loadShotFonts);
    await pumpShotApp(tester, route: '/home', prefs: ShotSeed.empty());
    container = ProviderScope.containerOf(
      tester.element(find.byType(CycleCareApp)),
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 8));
    });
    final tracker = container.read(cycleTrackerControllerProvider.notifier);
    await tracker.upsertPeriod(
      startDate: addCalendarDays(today, -13),
      endDate: addCalendarDays(today, -9),
    );
    await tracker.selectDate(opened);
    container.read(appRouterProvider).push<void>(AppRoutes.log);
    await frames(tester);
    final card = find.text('Say it in your own words');
    await tester.scrollUntilVisible(
      card,
      200,
      scrollable: find
          .descendant(
            of: find.byType(LogScreen),
            matching: find.byWidgetPredicate(
              (w) => w is Scrollable && w.axis == Axis.vertical,
            ),
          )
          .first,
    );
    await tester.ensureVisible(card);
    await frames(tester, 6);
    await tester.tap(card);
    await frames(tester);
    expect(find.byType(QuickWordsScreen), findsOneWidget);
  }

  Future<void> say(WidgetTester tester, String words) async {
    await tester.enterText(key('quick-words-field'), words);
    await frames(tester, 6);
  }

  Future<void> save(WidgetTester tester) async {
    await tester.ensureVisible(key('quick-words-save'));
    await frames(tester, 6);
    await tester.tap(key('quick-words-save'));
    await frames(tester);
  }

  testWidgets('records for the day it was opened from, and asks', (
    tester,
  ) async {
    await openFromLog(tester);
    await say(tester, 'light flow');
    expect(
      find.text('For ${DateFormat('EEEE d MMMM').format(opened)}'),
      findsOneWidget,
    );
    await save(tester);
    expect(stored().logFor(opened)?.flow, FlowIntensity.light);
    expect(stored().logFor(today), isNull);
    expect(stored().periods, hasLength(1), reason: 'no period without asking');

    expect(find.text('Is this a period?'), findsOneWidget);
    await tester.tap(find.text('Yes, a period'));
    await frames(tester);
    expect(
      stored().periods.map((p) => calendarDay(p.startDate)),
      containsAll([opened]),
    );
    expect(stored().periods, hasLength(2));
    expect(waiting(), isEmpty);
  });

  testWidgets('a day in the words wins, and the question is for that day', (
    tester,
  ) async {
    await openFromLog(tester);
    final yesterday = addCalendarDays(today, -1);
    await say(tester, 'yesterday: light flow');
    expect(find.textContaining('For yesterday, '), findsOneWidget);
    await save(tester);
    expect(stored().logFor(opened), isNull);
    expect(stored().logFor(yesterday)?.flow, FlowIntensity.light);
    expect(find.text('Is this a period?'), findsOneWidget);
    await tester.tap(find.text('No, just bleeding'));
    await frames(tester);
    expect(stored().periods, hasLength(1));
    expect(waiting(), isEmpty);
  });

  testWidgets('put away, the question waits in the log for that day', (
    tester,
  ) async {
    await openFromLog(tester);
    await say(tester, 'light flow');
    await save(tester);
    await tester.binding.handlePopRoute();
    await frames(tester);
    expect(find.text('Is this a period?'), findsNothing);
    expect(waiting().keys, [opened]);

    await tester.binding.handlePopRoute();
    await frames(tester);
    expect(find.byType(QuickWordsScreen), findsNothing);
    expect(
      find.text('Did a period start this day?', skipOffstage: false),
      findsOneWidget,
    );
  });

  testWidgets('taking the entry back takes the question back', (tester) async {
    await openFromLog(tester);
    final saver = container.read(quickWordsSaverProvider);
    final saved = await saver.save(
      parseQuickWords('light flow', today: today, from: opened),
    );
    await frames(tester, 4);
    expect(saved.offer?.kind, PeriodOfferKind.start);
    expect(waiting().keys, [opened]);
    await saver.undo(saved);
    await frames(tester, 4);
    expect(waiting(), isEmpty);
    expect(stored().logFor(opened), isNull);
  });
}
