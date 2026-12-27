// Review 3.1, findings 13 and 22: an "Edit period dates" session must never
// throw away a period recorded elsewhere while it was open, and system back
// must not throw away the unsaved session without asking.

import 'package:cyclecare/core/providers/today_provider.dart';
import 'package:cyclecare/core/theme/app_colors.dart';
import 'package:cyclecare/core/theme/app_theme.dart';
import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/data/cycle_repository.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/period_editing.dart';
import 'package:cyclecare/features/tracking/presentation/calendar_screen.dart';
import 'package:cyclecare/widgets/cycle_calendar.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/calendar_finders.dart';

final _today = DateTime(2026, 6, 20);
DateTime june(int day) => DateTime(2026, 6, day);

void main() {
  late CycleRepository repository;
  late ProviderContainer container;

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 1300);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(const {});
    repository = CycleRepository(await SharedPreferences.getInstance());
    await repository.savePeriods([
      CycleEvent(id: 'p0', startDate: june(1), endDate: june(5)),
    ]);
    container = ProviderContainer(
      overrides: [
        clockProvider.overrideWithValue(() => _today),
        cycleRepositoryProvider.overrideWith((ref) async => repository),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light(AppPalette.pinkRose.seed),
          home: const Scaffold(body: Text('below')),
        ),
      ),
    );
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(
      MaterialPageRoute<void>(builder: (_) => const CalendarScreen()),
    );
    await tester.pumpAndSettle();
  }

  Set<DateTime> recorded() => {
    for (final p in repository.loadPeriods())
      ...calendarDayRange(p.startDate, p.lastRecordedDay),
  };

  Future<void> edit(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('calendar-edit-periods')));
    await tester.pumpAndSettle();
  }

  Future<void> recordElsewhere(WidgetTester tester, DateTime day) async {
    // What the log does when flow is tapped while the calendar is editing.
    final change = await container
        .read(cycleTrackerControllerProvider.notifier)
        .startPeriod(day, decision: PeriodDecision.newPeriod);
    expect(change.changed, isTrue);
    await tester.pumpAndSettle();
  }

  DayStatus shown(WidgetTester tester, DateTime day) {
    final calendar = tester.widget<CycleCalendar>(
      find.ancestor(
        of: calendarDayCell(day),
        matching: find.byType(CycleCalendar),
      ),
    );
    return calendar.statusFor(day);
  }

  group('finding 13: the edit session works on what is stored now', () {
    testWidgets('a period recorded during the session survives Save', (
      tester,
    ) async {
      await pump(tester);
      await edit(tester);
      await recordElsewhere(tester, june(20));
      expect(recorded(), contains(june(20)));

      // The person extends the old period by a day and saves.
      await tapCalendarDay(tester, june(6));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(recorded(), containsAll([june(6), june(20)]));
      expect(recorded(), containsAll([june(1), june(5)]));
    });

    testWidgets('the grid shows a period recorded during the session', (
      tester,
    ) async {
      await pump(tester);
      await edit(tester);
      expect(shown(tester, june(20)), DayStatus.normal);
      await recordElsewhere(tester, june(20));
      expect(shown(tester, june(20)), DayStatus.period);
    });

    testWidgets('a day removed in the session stays removed, others kept', (
      tester,
    ) async {
      await pump(tester);
      await edit(tester);
      await tapCalendarDay(tester, june(5));
      await tester.pumpAndSettle();
      await recordElsewhere(tester, june(19));
      // Painting continues after the outside change.
      await tapCalendarDay(tester, june(4));
      await tester.pumpAndSettle();
      expect(shown(tester, june(5)), DayStatus.normal);
      expect(shown(tester, june(4)), DayStatus.normal);
      expect(shown(tester, june(19)), DayStatus.period);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(recorded(), isNot(contains(june(5))));
      expect(recorded(), isNot(contains(june(4))));
      expect(recorded(), containsAll([june(1), june(3), june(19)]));
    });

    test('PeriodBook.paintDays applies only what was painted', () {
      final book = PeriodBook(
        [
          CycleEvent(id: 'a', startDate: june(1), endDate: june(5)),
          CycleEvent(id: 'b', startDate: june(18), endDate: june(20)),
        ],
        today: _today,
        newId: () => 'new',
      );
      final edit = book.paintDays(
        added: {june(6)},
        removed: {june(1)},
        from: june(1),
        to: june(20),
      );
      final days = {
        for (final p in edit.periods)
          ...calendarDayRange(p.startDate, p.lastRecordedDay),
      };
      expect(days, {
        june(2),
        june(3),
        june(4),
        june(5),
        june(6),
        june(18),
        june(19),
        june(20),
      });
    });
  });

  group('finding 22: back while editing', () {
    testWidgets('with changes, back asks and Keep editing keeps them', (
      tester,
    ) async {
      await pump(tester);
      await edit(tester);
      await tapCalendarDay(tester, june(12));
      await tester.pumpAndSettle();

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Discard your changes?'), findsOneWidget);
      await tester.tap(find.text('Keep editing'));
      await tester.pumpAndSettle();

      expect(find.text('Edit period dates'), findsOneWidget);
      expect(shown(tester, june(12)), DayStatus.period);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(recorded(), contains(june(12)));
    });

    testWidgets('with changes, back then Discard leaves records as they were', (
      tester,
    ) async {
      await pump(tester);
      await edit(tester);
      await tapCalendarDay(tester, june(12));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(find.text('Cancel'), findsNothing);
      expect(recorded(), isNot(contains(june(12))));
      // Still on the calendar, not closed.
      expect(find.byType(CalendarScreen), findsOneWidget);
    });

    testWidgets('without changes, back just stops editing', (tester) async {
      await pump(tester);
      await edit(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Discard your changes?'), findsNothing);
      expect(find.text('Cancel'), findsNothing);
      expect(find.byType(CalendarScreen), findsOneWidget);
    });

    testWidgets('the grid asks Android to keep edge swipes while editing', (
      tester,
    ) async {
      final calls = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('com.lekhanpro.cyclecare/gestures'),
        (call) async {
          calls.add(call);
          return true;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('com.lekhanpro.cyclecare/gestures'),
          null,
        ),
      );
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      await pump(tester);
      expect(calls, isEmpty);
      await edit(tester);
      await tester.pump();
      final set = calls.lastWhere((c) => c.method == 'setExclusion');
      final rects = (set.arguments as List).cast<List>();
      expect(rects, isNotEmpty);
      // Covers the grid's left and right edges.
      final grid = tester.getRect(find.byType(CycleCalendar).first);
      final r = rects.first.cast<num>();
      expect(r[0], lessThanOrEqualTo(grid.left));
      expect(r[2], greaterThanOrEqualTo(grid.right));

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(calls.last.method, 'setExclusion');
      expect(calls.last.arguments, isEmpty);
      debugDefaultTargetPlatformOverride = null;
    });
  });
}
