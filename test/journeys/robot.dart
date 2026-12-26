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
import 'package:cyclecare/features/pet/pet_models.dart';
import 'package:cyclecare/features/pet/pet_provider.dart';
import 'package:cyclecare/features/pet/presentation/pet_actor.dart';
import 'package:cyclecare/features/pregnancy/pregnancy_screen.dart';
import 'package:cyclecare/features/tracking/presentation/log_screen.dart';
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
  '/breast-check',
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

  /// The page in view, whether it was gone to or opened over another.
  String get location => topPathOf(_container.read(appRouterProvider));

  bool get pregnancyOn =>
      _container.read(pregnancyProvider).valueOrNull?.isActive ?? false;

  DateTime get today => ShotSeed.today;

  CompanionVisibility? get companionVisibility =>
      _container.read(petProvider).valueOrNull?.visibility;

  // ── Finders ────────────────────────────────────────────────────────────────

  Finder get getStartedButton => find.text('Track my cycle');
  Finder get skipButton => find.text('Skip');
  Finder get continueButton => find.text('Continue');
  Finder get startCycleCareButton => find.text('Open CycleCare');
  Finder goalOption(String label) => find.text(label);
  Finder companionOption(String label) => find.text(label);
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
  Finder logOption(String field, String label) =>
      find.byKey(ValueKey('log-option-$field-$label'));
  Finder text(String value) => find.text(value);
  Finder textContaining(String part) => find.textContaining(part);
  Finder get editLogButton => find.text('Edit log');
  Finder get addLogButton => find.text('Add log');
  Finder get homeHeadline => find.byKey(const ValueKey('home-date'));
  Finder get allCycleToolsLink => find.text('All cycle tools');
  Finder get pregnancyRowInSettings => find.text('Pregnancy');
  Finder get setDueDateButton => find.text('Set your dates');
  Finder get chooseDateField => find.byKey(const ValueKey('pregnancy-date'));
  Finder get datePickerOk => find.text('OK');
  Finder get startTrackingButton => find.text('Save dates');
  Finder get lateAlert => find.text('later than expected');
  Finder get homeTab => find.text('Today');
  Finder get calendarTab => find.text('Calendar');
  Finder get logButton => find.byKey(const ValueKey('main-nav-log'));
  Finder get closeLogButton => find.byKey(const ValueKey('log-close'));
  Finder get anyScrollable => find.byType(Scrollable);
  Finder get careTab => find.text('Care');
  Finder get noCompanionOption => find.text('No companion, thanks');
  Finder get companionOnHome => find.byKey(const ValueKey('home-companion'));
  Finder get companionCharacter => find.byType(PetActor);
  Finder get editPeriodDaysButton =>
      find.byKey(const ValueKey('calendar-edit-periods'));
  Finder get savePaintingButton => find.text('Save');
  Finder get undoButton => find.text('Undo');
  Finder get endPeriodLink => find.byKey(const ValueKey('log-period-end'));
  Finder quickChip(String label) => find.byKey(ValueKey('quick-$label'));
  Finder get gardenButton => find.byKey(const ValueKey('care-garden'));
  Finder gardenPlant(DateTime day) =>
      find.byKey(ValueKey('plant-${day.month}-${day.day}'));
  Finder get openGardenDayButton =>
      find.byKey(const ValueKey('garden-open-day'));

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

  /// The main list of the page in view: the outermost vertical scrollable, of
  /// the log when that is open over another page.
  Finder get mainScrollable {
    final lists = find.byWidgetPredicate(
      (w) => w is Scrollable && w.axis == Axis.vertical,
    );
    final log = find.descendant(of: find.byType(LogScreen), matching: lists);
    return (log.evaluate().isEmpty ? lists : log).first;
  }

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

  /// Walks first-run: landing, then one question a page, ending on Home.
  Future<void> completeFirstRun({
    String goal = 'Follow my cycle',
    String companion = 'Luna',
  }) async {
    await tap(getStartedButton); // landing: "Track my cycle"
    await tap(goalOption(goal));
    await tap(continueButton); // goal → periods
    // Everything up to the companion is optional.
    for (var i = 0; i < 20 && companionOption(companion).evaluate().isEmpty; i++) {
      await tap(skipButton);
    }
    await tap(companionOption(companion));
    await tap(continueButton); // companion → result
    await tap(startCycleCareButton); // "Open CycleCare" lands on Home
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

  /// Calendar, Edit period days, one finger from [from] to [to], Save.
  Future<void> paintPeriodDays(DateTime from, DateTime to) async {
    await goTo('/calendar');
    await tap(editPeriodDaysButton);
    final start = calendarDay(from);
    await _centre(start);
    final finger = await tester.startGesture(tester.getCenter(start.first));
    await tester.pump(const Duration(milliseconds: 50));
    await finger.moveTo(tester.getCenter(calendarDay(to).first));
    await tester.pump(const Duration(milliseconds: 50));
    await finger.up();
    await settle();
    await tap(savePaintingButton);
  }

  /// Opens the Log for today, records light bleeding and says this was the
  /// period's last day.
  Future<void> endPeriodToday() async {
    await goTo('/log');
    await scrollTo(logOption('flow', 'Light'));
    await tap(logOption('flow', 'Light'));
    await waitForAutosave();
    await scrollTo(endPeriodLink);
    await tap(endPeriodLink);
  }

  /// Taps a chip under "How is today?" on Home.
  Future<void> quickLog(String label) async {
    await goTo('/home');
    await scrollTo(quickChip(label));
    await tap(quickChip(label));
  }

  /// Care tab, Your garden, then [day]'s plant.
  Future<void> visitGarden(DateTime day) async {
    await tap(careTab);
    await scrollTo(gardenButton);
    await tap(gardenButton);
    await tap(gardenPlant(day));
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

  Finder logSection(String group) => find.byKey(ValueKey('log-group-$group'));

  /// Picks [label]. Every option is on the page, so it only has to be scrolled
  /// to: first by its category on the rail, then by hand.
  Future<void> chooseLogOption(String group, String field, String label) async {
    final option = logOption(field, label);
    await scrollTo(option);
    await tap(option);
  }

  Future<void> openLog() => tap(logButton);
  Future<void> closeLog() async {
    await tester.tap(closeLogButton);
    await settle();
  }

  /// There is no save button: the Log saves a moment after the last tap.
  Future<void> waitForAutosave() async {
    await settle(frames: 12);
    expect(find.text('Saved'), findsOneWidget);
  }

  /// The date key of a whole-day value, for assertions.
  DateTime day(DateTime d) => dateOnly(d);
}
