import 'package:cyclecare/core/providers/today_provider.dart';
import 'package:cyclecare/core/theme/app_colors.dart';
import 'package:cyclecare/core/theme/app_theme.dart';
import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/data/cycle_repository.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/presentation/calendar_day_sheet.dart';
import 'package:cyclecare/features/tracking/presentation/calendar_months.dart';
import 'package:cyclecare/features/tracking/presentation/calendar_screen.dart';
import 'package:cyclecare/features/tracking/presentation/calendar_year_view.dart';
import 'package:cyclecare/widgets/cycle_calendar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/calendar_finders.dart';

/// A Saturday in the middle of a month, so there are days on every side of it.
final _today = DateTime(2026, 6, 20);

void main() {
  late CycleRepository repository;
  late ProviderContainer container;

  Future<void> pump(
    WidgetTester tester, {
    List<CycleEvent>? periods,
    List<DailyLog> logs = const [],
    Map<String, Object> prefs = const {},
    Size size = const Size(400, 1300),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    SharedPreferences.setMockInitialValues(prefs);
    repository = CycleRepository(await SharedPreferences.getInstance());
    await repository.savePeriods(
      periods ??
          [
            for (var i = 0; i < 6; i++)
              CycleEvent(
                id: 'p$i',
                startDate: addCalendarDays(DateTime(2026, 6, 1), -28 * i),
                endDate: addCalendarDays(DateTime(2026, 6, 5), -28 * i),
              ),
          ],
    );
    await repository.saveLogs(logs);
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
          home: const CalendarScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  DateTime june(int day) => DateTime(2026, 6, day);
  Set<DateTime> recorded() => {
    for (final p in repository.loadPeriods())
      ...calendarDayRange(p.startDate, p.lastRecordedDay),
  };
  Future<void> edit(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('calendar-edit-periods')));
    await tester.pumpAndSettle();
  }

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
  }

  testWidgets('painting: drag adds a run, save stores it, undo takes it back', (
    tester,
  ) async {
    await pump(tester, periods: const []);
    await edit(tester);
    final from = tester.getCenter(calendarDayCell(june(9)));
    final to = tester.getCenter(calendarDayCell(june(12)));
    final finger = await tester.startGesture(from);
    // In one jump: a fast finger must not leave gaps.
    await finger.moveTo(to);
    await finger.up();
    await tester.pumpAndSettle();
    expect(repository.loadPeriods(), isEmpty, reason: 'nothing before Save');

    await save(tester);
    final period = repository.loadPeriods().single;
    expect(calendarDay(period.startDate), june(9));
    expect(period.lastRecordedDay, june(12));

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(repository.loadPeriods(), isEmpty);
  });

  testWidgets('painting: a drag from a period day takes days away', (
    tester,
  ) async {
    await pump(tester);
    await edit(tester);
    final finger = await tester.startGesture(
      tester.getCenter(calendarDayCell(june(4))),
    );
    await finger.moveTo(tester.getCenter(calendarDayCell(june(5))));
    await finger.up();
    await tester.pumpAndSettle();
    await save(tester);
    expect(recorded(), isNot(contains(june(4))));
    expect(recorded(), containsAll([june(1), june(2), june(3)]));
    // Months that were never on screen are untouched.
    expect(repository.loadPeriods(), hasLength(6));
  });

  testWidgets('painting: days ahead cannot be recorded', (tester) async {
    await pump(tester, periods: const []);
    await edit(tester);
    await tapCalendarDay(tester, june(25));
    await tester.pumpAndSettle();
    final finger = await tester.startGesture(
      tester.getCenter(calendarDayCell(june(19))),
    );
    await finger.moveTo(tester.getCenter(calendarDayCell(june(24))));
    await finger.up();
    await tester.pumpAndSettle();
    await save(tester);
    expect(recorded(), {june(19), june(20)});
  });

  testWidgets('painting: years ago works, and cancel changes nothing', (
    tester,
  ) async {
    await pump(tester);
    container.read(calendarEditRequestProvider.notifier).state = DateTime(
      2009,
      3,
      14,
    );
    await tester.pumpAndSettle();
    expect(find.text('Edit period dates'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    await tapCalendarDay(tester, DateTime(2009, 3, 14));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(repository.loadPeriods(), hasLength(6));

    await edit(tester);
    await tapCalendarDay(tester, DateTime(2009, 3, 14));
    await tester.pumpAndSettle();
    await save(tester);
    expect(recorded(), contains(DateTime(2009, 3, 14)));
    expect(repository.loadPeriods(), hasLength(7));
  });

  testWidgets('the day under the grid lists everything logged', (tester) async {
    await pump(
      tester,
      logs: [
        DailyLog(
          date: june(15),
          ovulationTest: 'Negative',
          discharge: 'Creamy',
          sleepHours: 7,
        ),
      ],
    );
    await tapCalendarDay(tester, june(15));
    await tester.pumpAndSettle();
    expect(find.text('Monday, Jun 15'), findsOneWidget);
    expect(find.textContaining('Cycle day 15'), findsOneWidget);
    expect(find.textContaining('Negative'), findsOneWidget);
    expect(find.textContaining('Creamy'), findsOneWidget);
    expect(find.textContaining('7 h'), findsOneWidget);
    expect(find.bySemanticsLabel('Edit log'), findsOneWidget);

    // Another day takes its place, and the grid stays where it was.
    final grid = tester.getRect(find.byType(CalendarMonths));
    await tapCalendarDay(tester, june(16));
    await tester.pumpAndSettle();
    expect(find.text('Tuesday, Jun 16'), findsOneWidget);
    expect(find.text('Monday, Jun 15'), findsNothing);
    expect(find.text('Nothing logged'), findsOneWidget);
    expect(find.bySemanticsLabel('Add log'), findsOneWidget);
    expect(tester.getRect(find.byType(CalendarMonths)), grid);
  });

  testWidgets('private entries say only that they are there', (tester) async {
    await pump(
      tester,
      prefs: const {'cc.log.hide_private.v1': true},
      logs: [
        DailyLog(
          date: june(20),
          mood: 'Calm',
          ovulationTest: 'Positive',
          intimacy: 'Protected',
          painContexts: const ['During or after sex'],
          notes: 'only for me',
        ),
        DailyLog(date: june(19), notes: 'also mine'),
      ],
    );
    void nothingPrivate() {
      expect(find.text('Calm'), findsOneWidget);
      for (final secret in ['Positive', 'Protected', 'sex', 'for me', 'mine']) {
        expect(
          find.textContaining(secret, findRichText: true),
          findsNothing,
          reason: secret,
        );
        expect(
          find.bySemanticsLabel(RegExp(secret)),
          findsNothing,
          reason: secret,
        );
      }
    }

    expect(find.text('Private entry'), findsOneWidget);
    nothingPrivate();
    await tester.tap(find.text('List'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('calendar-filter-notes')));
    await tester.pumpAndSettle();
    expect(
      find.bySemanticsLabel(RegExp(r'^Friday, June 19, 2026\. Private entry$')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('calendar-filter-all')));
    await tester.pumpAndSettle();
    expect(
      find.bySemanticsLabel(
        RegExp(r'^Saturday, June 20, 2026\. Calm\. Private entry$'),
      ),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel(RegExp('for me|mine|sex')), findsNothing);
  });

  testWidgets('the period switch on a day saves with undo', (tester) async {
    await pump(tester);
    await tapCalendarDay(tester, june(6));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('day-period-switch')));
    await tester.pumpAndSettle();
    expect(recorded(), contains(june(6)));
    expect(repository.loadPeriods(), hasLength(6), reason: 'joined, not new');
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(recorded(), isNot(contains(june(6))));
  });

  testWidgets('a day ahead offers nothing to record', (tester) async {
    await pump(tester);
    await tapCalendarDay(tester, june(29));
    await tester.pumpAndSettle();
    expect(find.textContaining('Chance of period bleeding'), findsOneWidget);
    expect(find.byKey(const ValueKey('day-period-switch')), findsNothing);
    expect(find.byKey(const ValueKey('day-log')), findsNothing);
  });

  testWidgets('likely days spread past the central estimate', (tester) async {
    await pump(tester);
    final marked = container.read(markedStatusProvider);
    final plain = {
      for (var d = 21; d <= 30; d++)
        if (marked(june(d)) == DayStatus.predictedPeriod) d,
    };
    expect(plain, contains(29));
    expect(plain, contains(28), reason: 'an early start is possible');
    final chance = container.read(periodLikelihoodProvider);
    expect(chance(june(30))!, greaterThan(chance(june(28))!));
  });

  testWidgets('six days stand out as fertile, the rest only as possible', (
    tester,
  ) async {
    await pump(tester);
    final marked = container.read(markedStatusProvider);
    final prediction = container
        .read(cycleTrackerControllerProvider)
        .requireValue
        .prediction!;
    List<DateTime> days(Set<DayStatus> wanted, DateTime from, DateTime to) => [
      for (final day in calendarDayRange(from, to))
        if (wanted.contains(marked(day))) day,
    ];
    const likely = {DayStatus.fertile, DayStatus.ovulation};
    final start = prediction.fertileWindowStart;
    final end = prediction.fertileWindowEnd;
    expect(days(likely, start, end), hasLength(6));
    expect(days({DayStatus.fertilePossible}, start, end), isNotEmpty);
    // The same rule a cycle further on.
    final next = prediction.upcomingCycles.first;
    expect(
      days(likely, next.fertileWindowStart, next.fertileWindowEnd),
      hasLength(6),
    );
    expect(find.text('Fertile, most likely'), findsOneWidget);
    expect(find.text('Fertile, possible'), findsOneWidget);
    expect(
      find.text('You can be fertile on days with no mark, too.'),
      findsOneWidget,
    );
    final possible = days({DayStatus.fertilePossible}, start, end).last;
    await tapCalendarDay(tester, possible);
    await tester.pumpAndSettle();
    expect(find.text('Could be fertile, estimated'), findsOneWidget);
  });

  testWidgets('predictions off leaves only what was recorded', (tester) async {
    await pump(tester, prefs: const {'cc.predict_periods': false});
    final marked = container.read(markedStatusProvider);
    for (final day in calendarDayRange(june(6), DateTime(2026, 9))) {
      expect(marked(day), DayStatus.normal);
    }
    expect(marked(june(3)), DayStatus.period);
    expect(find.textContaining('Fertile'), findsNothing);
    expect(find.text('You turned period predictions off.'), findsOneWidget);
  });

  testWidgets('a late period stops the fertile days from sliding along', (
    tester,
  ) async {
    await pump(
      tester,
      periods: [
        for (var i = 0; i < 6; i++)
          CycleEvent(
            id: 'p$i',
            startDate: addCalendarDays(DateTime(2026, 5, 18), -28 * i),
            endDate: addCalendarDays(DateTime(2026, 5, 22), -28 * i),
          ),
      ],
    );
    final prediction = container
        .read(cycleTrackerControllerProvider)
        .requireValue
        .prediction!;
    expect(prediction.isLate, isTrue);
    final marked = container.read(markedStatusProvider);
    for (final day in calendarDayRange(DateTime(2026, 5, 23), june(22))) {
      expect(marked(day), isNot(DayStatus.fertile), reason: '$day');
      expect(marked(day), isNot(DayStatus.ovulation), reason: '$day');
    }
  });

  testWidgets('months run on, and the year and list are in sight', (
    tester,
  ) async {
    await pump(tester);
    expect(calendarDayCell(_today), findsOneWidget);
    // Only the months near the screen exist.
    expect(find.byType(CycleCalendar).evaluate().length, lessThan(6));
    expect(find.byTooltip('Year view'), findsNothing);

    await tester.fling(find.byType(CalendarMonths), const Offset(0, -500), 900);
    await tester.pumpAndSettle();
    expect(calendarDayCell(DateTime(2026, 8, 4)), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('calendar-today')));
    await tester.pumpAndSettle();
    expect(calendarDayCell(_today), findsOneWidget);
    expect(find.byKey(const ValueKey('calendar-today')), findsNothing);

    await tester.tap(find.text('Year'));
    await tester.pumpAndSettle();
    expect(find.byType(CalendarYearView), findsOneWidget);
    expect(find.text('2026'), findsOneWidget);
    await tester.tap(find.text('Jan'));
    await tester.pumpAndSettle();
    expect(find.byType(CalendarYearView), findsNothing);
    expect(calendarDayCell(DateTime(2026, 1, 10)), findsOneWidget);
  });

  testWidgets('opens on this month: its name, every week, nothing over them', (
    tester,
  ) async {
    await pump(tester, size: const Size(390, 760));
    void whole(String name, DateTime month) {
      final grid = tester.getRect(find.byType(CalendarMonths));
      expect(tester.getRect(find.text(name)).top, greaterThan(grid.top));
      for (final day in [month, DateTime(month.year, month.month + 1, 0)]) {
        final cell = tester.getRect(calendarDayCell(day));
        expect(cell.top, greaterThanOrEqualTo(grid.top), reason: '$day');
        expect(cell.bottom, lessThanOrEqualTo(grid.bottom), reason: '$day');
      }
      final edit = find.byKey(const ValueKey('calendar-edit-periods'));
      expect(tester.getRect(edit).top, greaterThanOrEqualTo(grid.bottom));
      expect(
        tester.getRect(find.byType(DayPanel)).top,
        greaterThan(tester.getRect(edit).bottom),
      );
    }

    whole('June', june(1));
    // Wherever it is thrown, it comes to rest on a whole month.
    await tester.drag(find.byType(CalendarMonths), const Offset(0, 260));
    await tester.pumpAndSettle();
    whole('May', DateTime(2026, 5));
    // Back from editing, too.
    await edit(tester);
    expect(calendarDayCell(DateTime(2026, 7, 1)), findsNothing);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    whole('May', DateTime(2026, 5));
  });

  testWidgets('while editing, up and down still scrolls the months', (
    tester,
  ) async {
    await pump(tester, periods: const []);
    await edit(tester);
    await tester.timedDrag(
      find.byType(CalendarMonths),
      const Offset(0, 240),
      const Duration(milliseconds: 500),
    );
    await tester.pumpAndSettle();
    expect(calendarDayCell(DateTime(2026, 4, 8)), findsOneWidget);
    await save(tester);
    expect(find.text('Save'), findsOneWidget, reason: 'nothing was drawn');
    await tapCalendarDay(tester, DateTime(2026, 4, 8));
    await tester.pumpAndSettle();
    await save(tester);
    expect(recorded(), {DateTime(2026, 4, 8)});
  });

  testWidgets('a drag across a week end keeps every day in between', (
    tester,
  ) async {
    await pump(tester, periods: const []);
    await edit(tester);
    final finger = await tester.startGesture(
      tester.getCenter(calendarDayCell(june(13))),
    );
    for (final day in [12, 15, 16, 17]) {
      await finger.moveTo(tester.getCenter(calendarDayCell(june(day))));
      await tester.pump();
    }
    await finger.up();
    await tester.pumpAndSettle();
    await save(tester);
    expect(recorded(), {for (var d = 13; d <= 17; d++) june(d)});
  });

  testWidgets('the list: newest first, filtered, one tap to the day', (
    tester,
  ) async {
    await pump(
      tester,
      logs: [
        DailyLog(date: june(18), symptoms: const ['Headache']),
        DailyLog(date: june(2), flow: FlowIntensity.heavy, mood: 'Calm'),
        DailyLog(date: DateTime(2026, 4, 10), notes: 'Slept badly'),
      ],
    );
    await tester.tap(find.text('List'));
    await tester.pumpAndSettle();
    double top(String label) =>
        tester.getTopLeft(find.bySemanticsLabel(RegExp('^$label'))).dy;
    expect(top('Thursday, June 18'), lessThan(top('Friday, June 5')));
    expect(top('Friday, June 5'), lessThan(top('Tuesday, June 2')));
    expect(
      find.bySemanticsLabel(
        'Tuesday, June 2, 2026. Period day 2, heavy flow. Calm',
      ),
      findsOneWidget,
    );

    Future<void> only(String filter) async {
      await tester.tap(find.byKey(ValueKey('calendar-filter-$filter')));
      await tester.pumpAndSettle();
    }

    await only('symptoms');
    expect(find.bySemanticsLabel(RegExp('^Thursday, June 18')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Tuesday, June 2')), findsNothing);
    await only('mood');
    // Only what was asked for: the bleeding that day is left out.
    expect(
      find.bySemanticsLabel('Tuesday, June 2, 2026. Calm'),
      findsOneWidget,
    );
    await only('notes');
    expect(
      find.bySemanticsLabel('Friday, April 10, 2026. “Slept badly”'),
      findsOneWidget,
    );
    await tester.tap(find.bySemanticsLabel(RegExp('^Friday, April 10')));
    await tester.pumpAndSettle();
    expect(find.text('Friday, Apr 10'), findsOneWidget);
    // In the list, and on the day over it.
    expect(find.text('“Slept badly”'), findsNWidgets(2));
  });

  testWidgets('ten years of days open at once and stay lazy', (tester) async {
    await pump(
      tester,
      size: const Size(390, 844),
      periods: [
        for (var i = 0; i < 130; i++)
          CycleEvent(
            id: 'p$i',
            startDate: addCalendarDays(DateTime(2026, 6, 1), -28 * i),
            endDate: addCalendarDays(DateTime(2026, 6, 5), -28 * i),
          ),
      ],
      logs: [
        for (var ago = 0; ago < 3650; ago++)
          DailyLog(
            date: addCalendarDays(_today, -ago),
            mood: 'Calm',
            sleepHours: 7,
          ),
      ],
    );
    final clock = Stopwatch()..start();
    await tester.tap(find.text('List'));
    await tester.pumpAndSettle();
    expect(clock.elapsedMilliseconds, lessThan(4000));
    final rows = find.bySemanticsLabel(RegExp(r'^\w+day, '));
    expect(rows.evaluate().length, inInclusiveRange(5, 20));
    expect(find.text('June 2026'), findsOneWidget);

    // The month over the list follows what is under it, back to the start.
    final list = tester.widget<CustomScrollView>(
      find.byKey(const ValueKey('calendar-list')),
    );
    for (var i = 0; i < 40; i++) {
      list.controller!.jumpTo(list.controller!.position.maxScrollExtent);
      await tester.pumpAndSettle();
    }
    expect(find.text('June 2016').hitTestable(), findsOneWidget);
    expect(rows.evaluate().length, lessThan(20));
    expect(tester.takeException(), isNull);
  });

  testWidgets('fits a small phone at 200% text in every view', (tester) async {
    await pump(tester, size: const Size(320, 900), textScale: 2);
    expect(tester.takeException(), isNull);
    await tapCalendarDay(tester, june(3));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(
      find.byKey(const ValueKey('calendar-edit-periods')),
    );
    await edit(tester);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    for (final view in ['Year', 'List']) {
      await tester.tap(find.text(view));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });
}
