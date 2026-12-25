// Page object for the journey tests. Every finder and every UI action lives
// here, so a redesign changes this one file and the journeys keep reading as
// plain sentences. Journeys must not call `find.` themselves.
//
// It pumps the real app through test/shots/shot_harness.dart (router, shell,
// lock gate, real providers, bundled fonts) and drives it by tapping, never by
// calling controllers. Controllers are only *read*, to prove what was stored.

import 'package:cyclecare/core/router/app_router.dart';
import 'package:cyclecare/core/utils/date_helpers.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/app/cyclecare_app.dart';
import 'package:cyclecare/features/pregnancy/pregnancy_screen.dart';
import 'package:cyclecare/widgets/cycle_calendar.dart';
import 'package:cyclecare/widgets/glass_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import '../shots/shot_harness.dart';

/// Every route the shell can open without arguments.
const List<String> allRoutes = [
  '/home',
  '/calendar',
  '/log',
  '/insights',
  '/pet',
  '/settings',
  '/birth-control',
  '/pregnancy',
  '/partner',
  '/health',
  '/education',
  '/health-report',
  '/reminders',
  '/journal',
  '/self-care',
  '/cycle-review',
  '/export-csv',
  '/contractions',
  '/mode',
  '/ai-connection',
];

/// Declares a journey. The semantics handle and the app are always torn down
/// before the test ends, even when an expectation fails.
void journey(String description, Future<void> Function(WidgetTester tester) body) {
  testWidgets(description, (tester) async {
    try {
      await body(tester);
    } finally {
      await Robot._live[tester]?._dispose();
    }
  });
}

class Robot {
  Robot._(this.tester);

  final WidgetTester tester;
  SemanticsHandle? _semantics;

  static final DateFormat _semanticDate = DateFormat.yMMMMEEEEd();

  /// Starts the real app at [route] with [prefs] as stored data.
  static Future<Robot> launch(
    WidgetTester tester, {
    String route = '/',
    Map<String, Object>? prefs,
    bool dark = false,
    double width = 390,
    double height = 844,
    double textScale = 1,
    bool reducedMotion = true,
  }) async {
    await tester.runAsync(loadShotFonts);
    final robot = Robot._(tester);
    robot._semantics = tester.ensureSemantics();
    _live[tester] = robot;
    await pumpShotApp(
      tester,
      route: route,
      prefs: prefs ?? ShotSeed.firstRun(),
      dark: dark,
      width: width,
      height: height,
      textScale: textScale,
      reducedMotion: reducedMotion,
    );
    return robot;
  }

  static final Map<WidgetTester, Robot> _live = {};

  Future<void> _dispose() async {
    _semantics?.dispose();
    _live.remove(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 5));
  }

  // ── Reading ────────────────────────────────────────────────────────────────

  ProviderContainer get _container =>
      ProviderScope.containerOf(tester.element(find.byType(CycleCareApp)));

  CycleTrackerState get stored =>
      _container.read(cycleTrackerControllerProvider).requireValue;

  String get location => _container
      .read(appRouterProvider)
      .routerDelegate
      .currentConfiguration
      .uri
      .path;

  bool get pregnancyOn =>
      _container.read(pregnancyProvider).valueOrNull?.isActive ?? false;

  DateTime get today => ShotSeed.today;

  // ── Finders ────────────────────────────────────────────────────────────────

  Finder get getStartedButton => find.text('Get started');
  Finder get continueButton => find.text('Continue');
  Finder get startCycleCareButton => find.text('Start CycleCare');
  Finder goalOption(String label) => find.text(label);
  Finder companionOption(String label) => find.text(label);
  Finder get skipTourButton => find.text('Maybe later · open my dashboard');
  /// With no history Home asks for the day.
  Finder get chooseFirstPeriodButton =>
      find.byKey(const ValueKey('home-first-period'));
  Finder get todayChoice => find.descendant(
        of: find.byType(SheetScaffold),
        matching: find.text('Today'),
      );
  Finder get periodStartedButton =>
      find.byKey(const ValueKey('home-period-started'));
  Finder get periodDayOne => find.text('Day 1');
  Finder get saveCheckInButton => find.text('Save my check-in');
  Finder logOption(String field, String label) =>
      find.byKey(ValueKey('log-option-$field-$label'));
  Finder text(String value) => find.text(value);
  Finder textContaining(String part) => find.textContaining(part);
  Finder get editLogButton => find.text('Edit log');
  Finder get addLogButton => find.text('Add log');
  Finder get homeHeadline => find.byKey(const ValueKey('home-date'));
  Finder get allCycleToolsLink => find.text('All cycle tools');
  Finder get pregnancyRowInSettings => find.text('Pregnancy');
  Finder get setDueDateButton => find.text('Set your due date');
  Finder get chooseDateField => find.text('Choose a date');
  Finder get datePickerOk => find.text('OK');
  Finder get startTrackingButton => find.text('Start tracking');
  Finder get lateAlert => find.text('later than expected');
  Finder get homeTab => find.text('Today');
  Finder get calendarTab => find.text('Calendar');
  Finder get logTab => find.text('Log');
  Finder get anyScrollable => find.byType(Scrollable);

  /// A calendar cell, found by the label a screen reader hears.
  Finder calendarDay(DateTime day) => find.descendant(
        of: find.byType(CycleCalendar),
        matching: find.bySemanticsLabel(
          RegExp('^${RegExp.escape(_semanticDate.format(day))}'),
        ),
      );

  // ── Actions ────────────────────────────────────────────────────────────────

  /// Lets animations and async storage work finish without waiting for looping
  /// animations (which `pumpAndSettle` would wait on forever).
  Future<void> settle({int frames = 8}) async {
    for (var i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<void> tap(Finder target) async {
    expect(target, findsWidgets, reason: 'nothing to tap for $target');
    await _centre(target);
    await tester.tap(target.first);
    await settle();
  }

  Future<void> tapText(String label) => tap(find.text(label));

  /// The page's main list: the outermost vertical scrollable.
  Finder get mainScrollable => find
      .byWidgetPredicate((w) => w is Scrollable && w.axis == Axis.vertical)
      .first;

  /// Scrolls the main list down (then back up) until [target] is built, then
  /// brings it fully into view.
  Future<void> scrollTo(Finder target) async {
    for (final dy in const [-240.0, 240.0]) {
      for (var i = 0; i < 60 && target.evaluate().isEmpty; i++) {
        await tester.drag(mainScrollable, Offset(0, dy));
        await tester.pump();
      }
    }
    expect(target, findsWidgets, reason: 'could not scroll to $target');
    await _centre(target);
  }

  /// Centres [target] in its scroll view. The default `ensureVisible` parks it
  /// at the very top, under the translucent app bar, where taps are swallowed.
  Future<void> _centre(Finder target) async {
    final element = target.first.evaluate().first;
    await Scrollable.ensureVisible(element, alignment: 0.5, duration: Duration.zero);
    await tester.pump();
  }

  Future<void> goTo(String route) async {
    _container.read(appRouterProvider).go(route);
    await settle();
  }

  /// Walks first-run: landing, the five onboarding pages, the mode screen and
  /// the tour (paused), ending on Home.
  Future<void> completeFirstRun({
    String goal = 'Track periods',
    String companion = 'Bunny',
  }) async {
    await tap(getStartedButton);
    await tap(continueButton); // welcome → goal
    await tap(goalOption(goal));
    await tap(continueButton); // goal → cycle
    await tap(continueButton); // cycle → companion
    await tap(companionOption(companion));
    await tap(continueButton); // companion → review
    await tap(startCycleCareButton);
    await tap(continueButton); // mode introduction
    await tap(skipTourButton);
    await tap(allCycleToolsLink);
  }

  /// Turns pregnancy mode on from its screen, with a due date ~6 months out
  /// (the date picker's default).
  Future<void> startPregnancy() async {
    await goTo('/pregnancy');
    await tap(setDueDateButton);
    await tap(chooseDateField);
    await tap(datePickerOk);
    await tap(startTrackingButton);
  }

  Future<void> openCalendarDay(DateTime day) async {
    await goTo('/calendar');
    await tap(calendarDay(day));
  }

  /// Opens the Log tab for [day] by way of the calendar, as a person would.
  Future<void> openLogFor(DateTime day) async {
    await openCalendarDay(day);
    final existing = stored.logFor(day) != null;
    await tap(existing ? editLogButton : addLogButton);
  }

  Finder logJump(String group) => find.byKey(ValueKey('log-jump-$group'));

  /// Opens a collapsed Log group through its jump chip, then picks [label].
  Future<void> chooseLogOption(String group, String field, String label) async {
    await tap(logJump(group));
    final option = logOption(field, label);
    await scrollTo(option);
    await tester.tap(option);
    await settle();
  }

  Future<void> saveCheckIn() async {
    await scrollTo(saveCheckInButton);
    await tester.tap(saveCheckInButton);
    await settle();
  }

  /// The date key of a whole-day value, for assertions.
  DateTime day(DateTime d) => dateOnly(d);
}
