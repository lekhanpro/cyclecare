import 'package:cyclecare/core/platform/launch_route_bridge.dart';
import 'package:cyclecare/core/router/app_router.dart';
import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/app/cyclecare_app.dart';
import 'package:cyclecare/features/settings/settings_screen.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/application/log_autosave_controller.dart';
import 'package:cyclecare/features/tracking/application/log_preferences_controller.dart';
import 'package:cyclecare/features/tracking/presentation/home_screen.dart';
import 'package:cyclecare/features/tracking/presentation/insights_screen.dart';
import 'package:cyclecare/features/tracking/presentation/log_day_page.dart';
import 'package:cyclecare/features/tracking/presentation/log_screen.dart';
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shots/shot_harness.dart';

// The log opens over the screen in view, and leaves it where it was.

void main() {
  late ProviderContainer container;
  final today = ShotSeed.today;

  Finder key(String value) => find.byKey(ValueKey(value));
  AppRouter router() => container.read(appRouterProvider) as AppRouter;
  CycleTrackerState stored() =>
      container.read(cycleTrackerControllerProvider).requireValue;

  Future<void> frames(WidgetTester tester, [int count = 14]) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  Future<void> open(
    WidgetTester tester, {
    String route = '/home',
    Map<String, Object>? prefs,
    bool reducedMotion = false,
    double height = 844,
  }) async {
    await tester.runAsync(loadShotFonts);
    await pumpShotApp(
      tester,
      route: route,
      prefs: prefs ?? ShotSeed.typical(),
      reducedMotion: reducedMotion,
      height: height,
    );
    // Records load in real time, which a busy computer stretches.
    final loaded = route.startsWith('/log')
        ? key('log-option-flow-None')
        : find.byType(Scrollable);
    for (var i = 0; i < 100 && loaded.evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 60));
    }
    container = ProviderScope.containerOf(
      tester.element(find.byType(CycleCareApp)),
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 5));
    });
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 8));
  }

  Finder pageOf(Type screen) => find.descendant(
    of: find.byType(screen),
    matching: find.byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
    ),
  );

  testWidgets('the button opens it over the page, which keeps its place', (
    tester,
  ) async {
    await open(tester);
    final home = tester.state<ScrollableState>(pageOf(HomeScreen).first);
    home.position.jumpTo(320);
    await frames(tester, 3);

    await tester.tap(key('main-nav-log'));
    await frames(tester);
    expect(router().topPath, '/log');
    // The page behind has stepped back, below the status bar.
    expect(find.byType(HomeScreen), findsOneWidget);
    final behind = tester.getRect(key('main-safe-content'));
    expect(behind.width, closeTo(390 * 0.94, 1));
    expect(behind.top, closeTo(statusBarInset, 1));
    // The screen itself starts a little below that.
    expect(tester.getTopLeft(find.byType(LogScreen)).dy, statusBarInset + 10);

    await tester.tap(key('log-close'));
    await frames(tester);
    expect(find.byType(LogScreen), findsNothing);
    expect(router().topPath, '/home');
    expect(home.position.pixels, 320);
    expect(tester.getRect(key('main-safe-content')).width, 390);
    await close(tester);
  });

  testWidgets('the button is a button, never the selected tab', (tester) async {
    final semantics = tester.ensureSemantics();
    await open(tester);
    expect(
      tester.getSemantics(key('main-nav-log')),
      isSemantics(label: 'Log', isButton: true, hasSelectedState: false),
    );
    for (final (i, label) in [
      'Today',
      'Calendar',
      'Insights',
      'Care',
    ].indexed) {
      expect(
        tester.getSemantics(key('main-nav-$i')),
        isSemantics(label: label, isSelected: i == 0),
      );
    }
    semantics.dispose();
    await close(tester);
  });

  testWidgets('back closes it, and what was tapped is written at once', (
    tester,
  ) async {
    await open(tester, prefs: ShotSeed.empty());
    await tester.tap(key('main-nav-log'));
    await frames(tester);
    await tester.tap(key('log-option-flow-Spotting'));
    await tester.pump();
    expect(stored().logFor(today), isNull);
    await tester.binding.handlePopRoute();
    // Well before the usual moment of saving.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(kLogAutosaveDelay.inMilliseconds, greaterThan(100));
    expect(stored().logFor(today)?.flow?.name, 'spotting');
    await frames(tester);
    expect(find.byType(LogScreen), findsNothing);
    await close(tester);
  });

  testWidgets('pulling the header down closes it, a short pull does not', (
    tester,
  ) async {
    await open(tester, route: '/log');
    await tester.drag(key('log-date'), const Offset(0, 60));
    await frames(tester);
    expect(find.byType(LogScreen), findsOneWidget);
    expect(tester.getTopLeft(find.byType(LogScreen)).dy, statusBarInset + 10);
    await tester.timedDrag(
      key('log-date'),
      const Offset(0, 420),
      const Duration(milliseconds: 500),
    );
    await frames(tester);
    expect(find.byType(LogScreen), findsNothing);
    expect(router().topPath, '/home');
    await close(tester);
  });

  testWidgets('the list pulls it only from its top', (tester) async {
    await open(tester, route: '/log');
    final list = pageOf(LogDayPage).first;
    await tester.drag(list, const Offset(0, -300));
    await frames(tester);
    // On the way back up it only scrolls.
    await tester.timedDrag(
      list,
      const Offset(0, 200),
      const Duration(milliseconds: 300),
    );
    await tester.pump();
    expect(tester.getTopLeft(find.byType(LogScreen)).dy, statusBarInset + 10);
    await frames(tester);
    tester.state<ScrollableState>(list).position.jumpTo(0);
    await tester.pump();
    await tester.timedDrag(
      list,
      const Offset(0, 420),
      const Duration(milliseconds: 500),
    );
    await frames(tester);
    expect(find.byType(LogScreen), findsNothing);
    await close(tester);
  });

  testWidgets('going to it from anywhere opens it once, over what is there', (
    tester,
  ) async {
    await open(tester, route: '/settings');
    router().go('/log');
    await frames(tester);
    router().go('/log');
    await frames(tester);
    expect(find.byType(LogScreen), findsOneWidget);
    await tester.tap(key('log-close'));
    await frames(tester);
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(router().topPath, '/settings');
    // And leaving for a tab takes it away.
    router().go('/log');
    await frames(tester);
    router().go('/insights');
    await frames(tester);
    expect(find.byType(LogScreen), findsNothing);
    expect(find.byType(InsightsScreen), findsOneWidget);
    await close(tester);
  });

  testWidgets('a widget or reminder opens today, with Home under it', (
    tester,
  ) async {
    await open(tester);
    await container
        .read(cycleTrackerControllerProvider.notifier)
        .selectDate(addCalendarDays(today, -5));
    await tester.pump();
    LaunchRouteBridge.instance.offerRoute('/log');
    await frames(tester);
    expect(router().topPath, '/log');
    expect(stored().selectedDate, today);
    expect(find.text('Today'), findsWidgets);
    await tester.binding.handlePopRoute();
    await frames(tester);
    expect(router().topPath, '/home');
    await close(tester);
  });

  testWidgets('it closes the same way with reduced motion', (tester) async {
    await open(tester, reducedMotion: true);
    await tester.tap(key('main-nav-log'));
    await frames(tester);
    // Nothing behind has moved.
    expect(tester.getRect(key('main-safe-content')).width, 390);
    await tester.tap(key('log-close'));
    await frames(tester);
    expect(find.byType(LogScreen), findsNothing);
    await close(tester);
  });

  testWidgets('swiping sideways changes the day under a still header', (
    tester,
  ) async {
    await open(tester, route: '/log');
    final header = tester.getRect(key('log-close'));
    final finger = await tester.startGesture(
      tester.getCenter(find.byType(LogDayPage)),
    );
    for (var i = 0; i < 12; i++) {
      await finger.moveBy(const Offset(22, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    // Both days are there, and past the middle the title says the new one.
    expect(find.byType(LogDayPage), findsNWidgets(2));
    expect(tester.getRect(key('log-close')), header);
    expect(find.text('Yesterday'), findsOneWidget);
    await finger.up();
    await frames(tester);
    expect(stored().selectedDate, addCalendarDays(today, -1));
    // There is nothing after today.
    await tester.tap(key('log-day-after'));
    await frames(tester);
    expect(stored().selectedDate, today);
    await tester.fling(
      find.byType(LogDayPage).first,
      const Offset(-300, 0),
      1200,
    );
    await frames(tester);
    expect(stored().selectedDate, today);
    // The arrows and the week change it too.
    await tester.tap(key('log-day-before'));
    await frames(tester);
    expect(find.text('Yesterday'), findsOneWidget);
    await close(tester);
  });

  testWidgets('a change on one day never lands on the next', (tester) async {
    await open(tester, route: '/log', prefs: ShotSeed.empty());
    await tester.tap(key('log-option-flow-Spotting'));
    await tester.pump();
    await tester.tap(key('log-day-before'));
    await frames(tester);
    expect(stored().logFor(today)?.flow?.name, 'spotting');
    expect(stored().logFor(addCalendarDays(today, -1)), isNull);
    await close(tester);
  });

  testWidgets('the rail goes to a card and follows the scroll', (tester) async {
    await open(tester, route: '/log', prefs: ShotSeed.empty());
    expect(key('log-group-pain'), findsNothing);
    await tester.tap(key('log-rail-pain'));
    await frames(tester, 40);
    final list = tester.getRect(key('log-days'));
    expect(
      tester.getTopLeft(key('log-group-pain')).dy,
      closeTo(list.top + 8, 2),
    );
    bool marked(String id) => tester
        .widget<SpringPressable>(
          find.descendant(
            of: key('log-rail-$id'),
            matching: find.byType(SpringPressable),
          ),
        )
        .selected!;
    expect(marked('pain'), isTrue);
    await tester.drag(pageOf(LogDayPage).first, const Offset(0, 5000));
    await frames(tester);
    await tester.drag(pageOf(LogDayPage).first, const Offset(0, 1));
    await frames(tester);
    expect(marked('pain'), isFalse);
    await close(tester);
  });

  testWidgets('a recorded category has a dot on the rail', (tester) async {
    await open(tester, route: '/log', prefs: ShotSeed.empty());
    expect(key('log-rail-dot-flow'), findsNothing);
    await tester.tap(key('log-option-flow-Spotting'));
    await tester.pump();
    expect(key('log-rail-dot-flow'), findsOneWidget);
    await close(tester);
  });

  testWidgets('Done comes with the first change and goes with its undo', (
    tester,
  ) async {
    await open(tester, route: '/log', prefs: ShotSeed.empty());
    expect(key('log-done').hitTestable(), findsNothing);
    await tester.tap(key('log-option-flow-Spotting'));
    await frames(tester);
    expect(key('log-done').hitTestable(), findsOneWidget);
    await tester.tap(key('log-undo'));
    await frames(tester);
    expect(key('log-done').hitTestable(), findsNothing);
    await tester.tap(key('log-option-flow-Spotting'));
    await frames(tester);
    await tester.tap(key('log-done'));
    await frames(tester);
    expect(find.byType(LogScreen), findsNothing);
    expect(stored().logFor(today)?.flow?.name, 'spotting');
    await close(tester);
  });

  testWidgets(
    'a symptom steps from recorded to light, medium, strong and off',
    (tester) async {
      final semantics = tester.ensureSemantics();
      await open(
        tester,
        route: '/log',
        prefs: ShotSeed.empty(),
        height: 7000,
        reducedMotion: true,
      );
      final cramps = key('log-option-symptomsBody-Cramps');
      final before = tester.getRect(key('log-option-symptomsBody-Headache'));
      Future<int?> tap() async {
        await tester.tap(cramps);
        await frames(tester);
        return stored().logFor(today)?.symptomLevels['Cramps'];
      }

      expect(await tap(), isNull);
      expect(stored().logFor(today)!.symptoms, ['Cramps']);
      expect(key('log-strength-hint'), findsOneWidget);
      expect(await tap(), 1);
      // Said once, ever.
      expect(key('log-strength-hint'), findsNothing);
      expect(container.read(logStrengthTaughtProvider), isTrue);
      expect(await tap(), 2);
      expect(await tap(), 3);
      expect(
        tester.getSemantics(cramps),
        isSemantics(label: 'Cramps', value: 'Strong', isSelected: true),
      );
      // Nothing moved under the finger.
      expect(tester.getRect(key('log-option-symptomsBody-Headache')), before);

      // A screen reader sets a step by name.
      final node = tester.getSemantics(cramps);
      tester.binding.performSemanticsAction(
        SemanticsActionEvent(
          type: SemanticsAction.customAction,
          nodeId: node.id,
          viewId: tester.view.viewId,
          arguments: CustomSemanticsAction.getIdentifier(
            const CustomSemanticsAction(label: 'Light'),
          ),
        ),
      );
      await frames(tester);
      expect(stored().logFor(today)!.symptomLevels, {'Cramps': 1});

      // Undo takes back one step at a time, and off brings the strength back.
      await tester.tap(key('log-undo'));
      await frames(tester);
      expect(stored().logFor(today)!.symptomLevels, {'Cramps': 3});
      expect(await tap(), isNull);
      expect(stored().logFor(today), isNull);
      await tester.tap(key('log-undo'));
      await frames(tester);
      expect(stored().logFor(today)!.symptomLevels, {'Cramps': 3});

      // Off and on again, faster than it saves, starts over without a strength.
      await tester.tap(cramps);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tap(cramps);
      await frames(tester);
      expect(stored().logFor(today)!.symptoms, ['Cramps']);
      expect(stored().logFor(today)!.symptomLevels, isEmpty);
      semantics.dispose();
      await close(tester);
    },
  );

  testWidgets('urgent advice comes into view beside what brought it up', (
    tester,
  ) async {
    await open(tester, route: '/log', prefs: ShotSeed.empty());
    await tester.ensureVisible(key('log-option-flow-Very heavy'));
    await frames(tester, 3);
    await tester.tap(key('log-option-flow-Very heavy'));
    await frames(tester, 30);
    final help = find.descendant(
      of: find.byType(LogScreen),
      matching: find.text('Get help'),
    );
    expect(
      find.text('Very heavy bleeding can need help').hitTestable(),
      findsOneWidget,
    );
    expect(help.hitTestable(), findsOneWidget);
    expect(
      tester.getRect(help).bottom,
      lessThan(tester.getRect(key('log-done')).top),
    );
    await close(tester);
  });
}
