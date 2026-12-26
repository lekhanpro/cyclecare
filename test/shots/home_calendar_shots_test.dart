// Home and Calendar in every state worth looking at. Layout evidence only: it
// shows what is drawn, not that a button saves anything.
//
//   flutter test --dart-define=SHOTS=true test/shots/home_calendar_shots_test.dart
import 'dart:convert';
import 'dart:math' as math;

import 'package:cyclecare/core/router/app_router.dart';
import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/health/application/medicine_controller.dart';
import 'package:cyclecare/features/health/domain/medicine.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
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
        height: 3100,
      );
      await captureShot(tester, 'hc-full-$theme');
      expect(tester.takeException(), isNull);
    });

    testShot('home with a full day $theme', (tester) async {
      final today = ShotSeed.today;
      await pumpShotApp(
        tester,
        route: AppRoutes.home,
        dark: dark,
        height: 1900,
        prefs: homeSeed(
          cycleDay: 3,
          recordedDays: 3,
          logs: [
            DailyLog(
              date: today,
              flow: FlowIntensity.medium,
              moods: const ['Happy', 'Tired'],
              symptoms: const ['Cramps', 'Back pain'],
              painLevel: 4,
              painLocations: const ['Lower back'],
              sleepHours: 7.5,
              waterMl: 750,
              energy: 'Low',
              exerciseTypes: const ['Yoga'],
              notes: 'A slow day, but a good one.',
            ),
          ],
          extra: {
            'cc.hydration_goal_ml': 2000,
            MedicinesNotifier.storageKey: jsonEncode({
              'version': 1,
              'medicines': [
                const Medicine(
                  id: 'iron',
                  name: 'Iron',
                  dose: '14 mg',
                ).toJson(),
              ],
            }),
          },
        ),
      );
      await captureShot(tester, 'hc-busy-$theme');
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
        scroll.position.jumpTo(math.min(430, scroll.position.maxScrollExtent));
        await settleShot(tester);
        await captureShot(tester, 'hc-scrolled-$name-$theme');
        await tester.pumpWidget(const SizedBox.shrink());
      }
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
}

const _inDark = {'luteal', 'period-3', 'late-3', 'empty', 'pregnant'};
