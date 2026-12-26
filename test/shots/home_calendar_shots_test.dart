// Home in every state worth looking at. Layout evidence only: it
// shows what is drawn, not that a button saves anything.
//
//   flutter test --dart-define=SHOTS=true test/shots/home_calendar_shots_test.dart
import 'dart:math' as math;

import 'package:cyclecare/core/router/app_router.dart';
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
        height: 2500,
      );
      await tester.tap(find.text('Phases and dates'));
      await settleShot(tester);
      await captureShot(tester, 'hc-full-$theme');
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
  }

  testShot('home 320 at 200%', (tester) async {
    await pumpShotApp(
      tester,
      route: AppRoutes.home,
      width: 320,
      height: 3000,
      textScale: 2,
    );
    await captureShot(tester, 'hc-home-320-large');
    expect(tester.takeException(), isNull);
  });
}

const _inDark = {'luteal', 'period-3', 'late-3', 'empty', 'pregnant'};
