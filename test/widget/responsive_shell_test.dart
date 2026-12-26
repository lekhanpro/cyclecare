import 'package:cyclecare/core/theme/app_theme.dart';
import 'package:cyclecare/features/pet/presentation/pet_actor.dart';
import 'package:cyclecare/features/pet/pet_screen.dart';
import 'package:cyclecare/features/tracking/presentation/calendar_screen.dart';
import 'package:cyclecare/features/tracking/presentation/home_cycle_dial.dart';
import 'package:cyclecare/features/tracking/presentation/home_screen.dart';
import 'package:cyclecare/features/tracking/presentation/insights_screen.dart';
import 'package:cyclecare/features/tracking/presentation/log_header.dart';
import 'package:cyclecare/widgets/app_feedback.dart';
import 'package:cyclecare/widgets/cycle_calendar.dart';
import 'package:cyclecare/widgets/primary_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shots/shot_harness.dart';

const pageTypes = <String, Type>{
  'home': HomeScreen,
  'calendar': CalendarScreen,
  'insights': InsightsScreen,
  'pet': PetScreen,
};

void main() {
  const configurations = <(double, double, double)>[
    (320, 740, 1),
    (320, 740, 2),
    (360, 800, 1),
    (360, 800, 2),
    (393, 852, 1.3),
    (412, 915, 2),
    (600, 960, 2),
    (844, 390, 2),
  ];
  for (final config in configurations) {
    for (final route in ['home', 'calendar', 'insights', 'pet']) {
      testWidgets('$route centers within safe width at $config', (
        tester,
      ) async {
        await tester.runAsync(loadShotFonts);
        await pumpShotApp(
          tester,
          route: '/$route',
          width: config.$1,
          height: config.$2,
          textScale: config.$3,
        );
        // An asymmetric cutout exposes accidental use of screen width instead
        // of layout constraints. Insets are physical pixels at the harness DPR2.
        tester.view.padding = const FakeViewPadding(
          left: 56,
          right: 16,
          top: 48,
          bottom: 48,
        );
        tester.view.viewPadding = const FakeViewPadding(
          left: 56,
          right: 16,
          top: 48,
          bottom: 48,
        );
        await settleShot(tester);
        final viewport = tester.getRect(
          find.byKey(const ValueKey('app-safe-viewport')),
        );
        expect(viewport.left, closeTo(28, 0.01));
        expect(viewport.right, closeTo(config.$1 - 8, 0.01));
        final dock = tester.getRect(
          find.byKey(const ValueKey('floating-navigation-surface')),
        );
        expect(dock.center.dx, closeTo(viewport.center.dx, 0.01));
        expect(dock.left, greaterThan(viewport.left));
        expect(dock.right, lessThan(viewport.right));
        final body = tester.getRect(
          find.byKey(const ValueKey('main-safe-content')),
        );
        // Pages run on under the bar, and are told how tall it is.
        expect(body.bottom, config.$2);
        final told = MediaQuery.paddingOf(
          tester.element(find.byType(pageTypes[route]!)),
        ).bottom;
        expect(config.$2 - told, lessThanOrEqualTo(dock.top));
        // Log is a round button beside the bar, named for screen readers.
        final log = tester.getRect(find.byKey(const ValueKey('main-nav-log')));
        expect(log.width, greaterThanOrEqualTo(48));
        expect(log.width, closeTo(log.height, 0.01));
        expect(log.right, lessThan(viewport.right));
        for (var i = 0; i < 4; i++) {
          final item = find.byKey(ValueKey('main-nav-$i'));
          final bounds = tester.getRect(item);
          expect(bounds.width, greaterThanOrEqualTo(48));
          expect(bounds.height, greaterThanOrEqualTo(48));
          final label = find.descendant(of: item, matching: find.byType(Text));
          final text = tester.renderObject<RenderParagraph>(label);
          expect(text.didExceedMaxLines, isFalse);
          expect(
            bounds.inflate(0.1).contains(tester.getRect(label).center),
            isTrue,
          );
        }
        if (route == 'home') {
          expect(
            tester.getRect(find.byType(CycleDial)).center.dx,
            closeTo(viewport.center.dx, 0.1),
          );
        } else if (route == 'calendar') {
          final grids = find.byType(CycleCalendar).evaluate();
          expect(
            grids.any(
              (e) =>
                  ((e.renderObject as RenderBox).localToGlobal(Offset.zero).dx +
                          (e.renderObject as RenderBox).size.width / 2 -
                          viewport.center.dx)
                      .abs() <
                  0.1,
            ),
            isTrue,
          );
        } else if (route == 'insights') {
          expect(
            tester
                .getRect(find.byKey(const ValueKey('insights-finding')))
                .center
                .dx,
            closeTo(viewport.center.dx, 0.1),
          );
        } else if (route == 'pet') {
          expect(
            tester.getRect(find.byType(PetActor)).center.dx,
            closeTo(viewport.center.dx, 0.1),
          );
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 2));
      });
    }
  }

  for (final (width, height, scale) in configurations) {
    testWidgets('the log fits and is centred at ($width, $height, $scale)', (
      tester,
    ) async {
      await tester.runAsync(loadShotFonts);
      await pumpShotApp(
        tester,
        route: '/log',
        width: width,
        height: height,
        textScale: scale,
      );
      tester.view.padding = const FakeViewPadding(
        left: 56,
        right: 16,
        top: 48,
        bottom: 48,
      );
      tester.view.viewPadding = tester.view.padding;
      await settleShot(tester);
      final viewport = tester.getRect(
        find.byKey(const ValueKey('app-safe-viewport')),
      );
      expect(
        tester.getRect(find.byType(LogHeader)).center.dx,
        closeTo(viewport.center.dx, 0.1),
      );
      for (final id in ['close', 'search', 'day-before', 'day-after']) {
        final box = tester.getRect(find.byKey(ValueKey('log-$id')));
        expect(box.left, greaterThanOrEqualTo(viewport.left));
        expect(box.right, lessThanOrEqualTo(viewport.right));
      }
      // Room is left for the page itself.
      expect(
        tester.getSize(find.byKey(const ValueKey('log-days'))).height,
        greaterThan(height * 0.4),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 2));
    });
  }

  for (final route in pageTypes.keys) {
    testWidgets('the end of $route scrolls clear of the tab bar', (
      tester,
    ) async {
      await tester.runAsync(loadShotFonts);
      await pumpShotApp(tester, route: '/$route', width: 360, height: 740);
      final page = find.byType(pageTypes[route]!);
      final vertical = find.descendant(
        of: page,
        matching: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        ),
      );
      final position = tester.state<ScrollableState>(vertical.first).position;
      // Lazy lists only learn their full length on the way down.
      for (var i = 0; i < 12; i++) {
        position.jumpTo(position.maxScrollExtent);
        await tester.pump(const Duration(milliseconds: 50));
      }
      final dock = tester.getRect(
        find.byKey(const ValueKey('floating-navigation-surface')),
      );
      final lastText = tester
          .widgetList<Text>(
            find.descendant(of: vertical.first, matching: find.byType(Text)),
          )
          .map((w) => tester.getRect(find.byWidget(w).first).bottom)
          .reduce((a, b) => a > b ? a : b);
      expect(lastText, lessThanOrEqualTo(dock.top));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 5));
    });
  }

  testWidgets('a sheet moves the tab bar out of the way and gives it back', (
    tester,
  ) async {
    await tester.runAsync(loadShotFonts);
    await pumpShotApp(
      tester,
      route: '/home',
      width: 390,
      height: 844,
      reducedMotion: false,
    );
    final dock = find.byKey(const ValueKey('floating-navigation-surface'));
    double top() {
      final box = tester.renderObject<RenderBox>(dock);
      return box.localToGlobal(Offset.zero).dy;
    }

    final rest = top();
    showAppSheet<void>(
      context: tester.element(find.byType(HomeScreen)),
      title: 'A sheet',
      child: const SizedBox(height: 200),
    );
    await settleShot(tester);
    expect(top(), greaterThanOrEqualTo(844));
    Navigator.of(tester.element(find.text('A sheet'))).pop();
    await settleShot(tester);
    expect(top(), closeTo(rest, 0.5));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('sliding along the tab bar opens the tab it ends on', (
    tester,
  ) async {
    await tester.runAsync(loadShotFonts);
    await pumpShotApp(tester, route: '/home', width: 390, height: 844);
    final from = tester.getCenter(find.byKey(const ValueKey('main-nav-0')));
    final to = tester.getCenter(find.byKey(const ValueKey('main-nav-2')));
    final gesture = await tester.startGesture(from);
    await gesture.moveBy(const Offset(24, 0));
    await tester.pump(const Duration(milliseconds: 30));
    await gesture.moveTo(to);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(InsightsScreen), findsNothing);
    await gesture.up();
    await settleShot(tester);
    expect(find.byType(InsightsScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('pushed pages share the same safe viewport', (tester) async {
    await tester.runAsync(loadShotFonts);
    await pumpShotApp(tester, route: '/settings', width: 393, height: 852);
    tester.view.padding = const FakeViewPadding(left: 64, top: 48, right: 20);
    tester.view.viewPadding = const FakeViewPadding(
      left: 64,
      top: 48,
      right: 20,
    );
    await settleShot(tester);
    final viewport = tester.getRect(
      find.byKey(const ValueKey('app-safe-viewport')),
    );
    expect(viewport.left, 32);
    expect(viewport.right, 383);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a note stays visible above the keyboard while it is typed', (
    tester,
  ) async {
    await tester.runAsync(loadShotFonts);
    await pumpShotApp(
      tester,
      route: '/log',
      width: 360,
      height: 800,
      textScale: 2,
    );
    await tester.tap(find.byKey(const ValueKey('log-search')));
    await settleShot(tester);
    await tester.enterText(
      find.byKey(const ValueKey('log-search-field')),
      'notes',
    );
    await settleShot(tester);
    await tester.tap(find.byKey(const ValueKey('log-hit-notes')));
    await settleShot(tester);
    final note = find.byKey(const ValueKey('log-text-notes'));
    await tester.showKeyboard(note);
    tester.view.viewInsets = const FakeViewPadding(bottom: 520);
    await settleShot(tester);
    expect(find.byKey(const ValueKey('log-done')).hitTestable(), findsNothing);
    expect(tester.getRect(note).top, greaterThan(0));
    expect(tester.getRect(note).bottom, lessThanOrEqualTo(800 - 260));
    // What was typed so far is saved without a button to reach for.
    await tester.enterText(note, 'Slept badly');
    await settleShot(tester);
    expect(find.text('Saved'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('primary actions grow instead of truncating enlarged labels', (
    tester,
  ) async {
    await tester.runAsync(loadShotFonts);
    tester.view.physicalSize = const Size(320, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(const Color(0xff793f58)),
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 600),
            textScaler: TextScaler.linear(2),
          ),
          child: Scaffold(
            body: Center(
              child: SizedBox(
                width: 220,
                child: PrimaryButton(
                  label: 'Save my complete check-in',
                  onPressed: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final label = find.text('Save my complete check-in');
    expect(
      tester.renderObject<RenderParagraph>(label).didExceedMaxLines,
      isFalse,
    );
    expect(tester.getSize(find.byType(PrimaryButton)).height, greaterThan(52));
    expect(tester.takeException(), isNull);
  });
}
