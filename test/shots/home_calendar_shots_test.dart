// Home and Calendar in every state worth looking at. Layout evidence only: it
// shows what is drawn, not that a button saves anything.
//
//   flutter test --dart-define=SHOTS=true test/shots/home_calendar_shots_test.dart
import 'dart:math' as math;

import 'package:cyclecare/core/router/app_router.dart';
import 'package:cyclecare/core/theme/app_icons.dart';
import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/widgets/week_strip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/home_seeds.dart';
import 'shot_harness.dart';

void main() {
  for (final dark in [false, true]) {
    final theme = dark ? 'dark' : 'light';
    for (final (name, prefs) in homeStates()) {
      testShot('home $name $theme', (tester) async {
        // Dark repeats the layout, so the main states are enough.
        if (dark && !_inDark.contains(name)) return;
        await pumpShotApp(
          tester,
          route: AppRoutes.home,
          dark: dark,
          prefs: prefs,
        );
        await captureShot(tester, 'hc-$name-$theme');
        expect(tester.takeException(), isNull);
      });
    }

    testShot('home whole page $theme', (tester) async {
      await pumpShotApp(
        tester,
        route: AppRoutes.home,
        dark: dark,
        height: 3700,
      );
      await captureShot(tester, 'hc-full-$theme');
      expect(tester.takeException(), isNull);
    });

    testShot('home on other days $theme', (tester) async {
      for (final (name, away) in const [
        ('past', -40),
        ('ahead', 3),
        ('next-cycle', 12),
      ]) {
        await pumpShotApp(tester, route: AppRoutes.home, dark: dark);
        tester
            .widget<WeekStrip>(find.byType(WeekStrip))
            .onSelected(addCalendarDays(ShotSeed.today, away));
        await settleShot(tester);
        await captureShot(tester, 'hc-day-$name-$theme');
        await tester.pumpWidget(const SizedBox.shrink());
      }
      expect(tester.takeException(), isNull);
    });

    testShot('home saves a period $theme', (tester) async {
      await pumpShotApp(
        tester,
        route: AppRoutes.home,
        dark: dark,
        prefs: homeSeed(cycleDay: 30),
        reducedMotion: false,
      );
      await tester.tap(find.byKey(const ValueKey('home-period-started')));
      await tester.pump(const Duration(milliseconds: 20));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 180));
        await captureShot(tester, 'hc-saved-$i-$theme');
      }
      expect(tester.takeException(), isNull);
    });

    testShot('scrolled $theme', (tester) async {
      for (final (route, name) in [
        (AppRoutes.home, 'home'),
        (AppRoutes.pet, 'pet'),
        (AppRoutes.log, 'log'),
        (AppRoutes.insights, 'insights'),
      ]) {
        await pumpShotApp(tester, route: route, dark: dark);
        final scroll = tester
            .stateList<ScrollableState>(find.byType(Scrollable))
            .firstWhere(
              (s) =>
                  s.position.axis == Axis.vertical &&
                  s.position.maxScrollExtent > 200,
            );
        scroll.position.jumpTo(
          math.min(430, scroll.position.maxScrollExtent),
        );
        await settleShot(tester);
        await captureShot(tester, 'hc-scrolled-$name-$theme');
        await tester.pumpWidget(const SizedBox.shrink());
      }
      expect(tester.takeException(), isNull);
    });

    testShot('calendar $theme', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpShotApp(tester, route: AppRoutes.calendar, dark: dark);
      await captureShot(tester, 'hc-cal-$theme');
      await tester.tap(find.byTooltip('Year view'));
      await settleShot(tester);
      await captureShot(tester, 'hc-cal-year-$theme');
      await tester.tap(find.byTooltip('Month view'));
      await settleShot(tester);
      final cells = find.bySemanticsLabel(RegExp('today'));
      await tester.tapAt(tester.getCenter(cells.last));
      await settleShot(tester);
      await captureShot(tester, 'hc-cal-day-$theme');
      await tester.tapAt(const Offset(200, 30));
      await settleShot(tester);
      await tester.tap(find.text('Edit period days'));
      await settleShot(tester);
      await captureShot(tester, 'hc-cal-edit-$theme');
      semantics.dispose();
      expect(tester.takeException(), isNull);
    });
  }

  for (final (route, name) in [
    (AppRoutes.home, 'home'),
    (AppRoutes.calendar, 'cal'),
  ]) {
    testShot('$name 320 at 200%', (tester) async {
      await pumpShotApp(
        tester,
        route: route,
        width: 320,
        height: name == 'home' ? 7600 : 1300,
        textScale: 2,
      );
      await captureShot(tester, 'hc-$name-320-large');
      expect(tester.takeException(), isNull);
    });
  }

  testShot('calendar next month', (tester) async {
    await pumpShotApp(
      tester,
      route: AppRoutes.calendar,
      prefs: homeStates().firstWhere((s) => s.$1 == 'irregular').$2,
    );
    await tester.tap(find.byIcon(AppIcons.forward).first);
    await settleShot(tester);
    await captureShot(tester, 'hc-cal-irregular-next');
  });
}

const _inDark = {'luteal', 'period-3', 'late-3', 'empty', 'pregnant'};
