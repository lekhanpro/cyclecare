import 'package:cyclecare/features/tracking/application/log_preferences_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/presentation/log_day_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'log_insights_seeds.dart';
import 'shot_harness.dart';

void main() {
  Future<void> log(
    WidgetTester tester,
    String name, {
    required Map<String, Object> prefs,
    bool dark = false,
    double width = 390,
    double height = 844,
    double textScale = 1,
    bool reducedMotion = true,
    Future<void> Function()? act,
  }) async {
    await pumpShotApp(
      tester,
      route: '/log',
      prefs: prefs,
      dark: dark,
      width: width,
      height: height,
      textScale: textScale,
      reducedMotion: reducedMotion,
    );
    await act?.call();
    await settleShot(tester);
    await captureShot(tester, 'log-$name');
    expect(tester.takeException(), isNull);
  }

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(ValueKey(key)));
    await settleShot(tester, frames: 8);
  }

  testShot('empty', (t) => log(t, 'empty', prefs: ShotSeed.empty()));
  testShot('six cycles', (t) => log(t, 'six', prefs: cyclesSeed(regular)));
  testShot(
    'six cycles, dark',
    (t) => log(t, 'six-dark', prefs: cyclesSeed(regular), dark: true),
  );
  for (final dark in [false, true]) {
    testShot(
      'the whole page, on day 3, tapped, dark: $dark',
      (t) => log(
        t,
        dark ? 'all-dark' : 'all',
        prefs: cyclesSeed(regular, cycleDay: 3),
        dark: dark,
        height: 7600,
        act: () async {
          await tap(t, 'log-option-flow-Very heavy');
          await tap(t, 'log-option-mood-Tired');
          await tap(t, 'log-option-symptomsBody-Headache');
          for (var i = 0; i < 4; i++) {
            await tap(t, 'log-option-symptomsBody-Cramps');
          }
          await tap(t, 'log-option-symptomsDigestion-Bloating');
          await tap(t, 'log-option-symptomsDigestion-Bloating');
          await tap(t, 'log-option-painLevel-0');
        },
      ),
    );
  }
  testShot(
    'down the page, with Done',
    (t) => log(
      t,
      'symptoms',
      prefs: cyclesSeed(regular, cycleDay: 3),
      act: () async {
        await tap(t, 'log-rail-symptoms');
        await tap(t, 'log-option-symptomsBody-Headache');
        await tap(t, 'log-option-symptomsBody-Cramps');
        await tap(t, 'log-option-symptomsBody-Cramps');
        await tap(t, 'log-option-symptomsBody-Cramps');
      },
    ),
  );
  testShot(
    'the first symptom ever, and a first visit tip',
    (t) => log(
      t,
      'hint',
      prefs: {
        ...cyclesSeed(regular),
        'cc.tips.v1': '{"on":true,"seen":[]}',
      },
      reducedMotion: false,
      act: () async {
        await captureShot(t, 'log-tip');
        await t.tap(find.bySemanticsLabel('Close tip'));
        await settleShot(t);
        await tap(t, 'log-rail-symptoms');
        await tap(t, 'log-option-symptomsBody-Back pain');
      },
    ),
  );
  testShot(
    'on its side',
    (t) => log(t, 'wide', prefs: cyclesSeed(regular), width: 844, height: 390),
  );
  testShot(
    'a question about the period',
    (t) => log(
      t,
      'offer',
      prefs: cyclesSeed(regular, cycleDay: 14),
      dark: true,
      act: () async {
        await tap(t, 'log-option-flow-Light');
        await t.pump(const Duration(seconds: 1));
      },
    ),
  );
  testShot(
    'halfway to the day before',
    (t) => log(
      t,
      'swipe',
      prefs: cyclesSeed(regular),
      act: () async {
        final finger = await t.startGesture(
          t.getCenter(find.byType(LogDayPage)),
        );
        for (var i = 0; i < 9; i++) {
          await finger.moveBy(const Offset(20, 0));
          await t.pump(const Duration(milliseconds: 16));
        }
      },
    ),
  );
  testShot(
    'being pulled down',
    (t) => log(
      t,
      'pull',
      prefs: cyclesSeed(regular),
      reducedMotion: false,
      act: () async {
        final finger = await t.startGesture(
          t.getCenter(find.byKey(const ValueKey('log-date'))),
        );
        for (var i = 0; i < 10; i++) {
          await finger.moveBy(const Offset(0, 24));
          await t.pump(const Duration(milliseconds: 16));
        }
      },
    ),
  );
  for (final dark in [false, true]) {
    testShot(
      'narrow 200%, dark: $dark',
      (t) => log(
        t,
        dark ? '320-dark' : '320',
        prefs: cyclesSeed(regular, cycleDay: 3),
        width: 320,
        height: dark ? 700 : 3600,
        textScale: 2,
        dark: dark,
        act: dark ? null : () => tap(t, 'log-option-flow-Light'),
      ),
    );
  }
  testShot(
    'conditions, trying to conceive',
    (t) => log(
      t,
      'conditions',
      prefs: cyclesSeed(
        regular,
        goal: TrackingGoal.tryingToConceive,
        also: {
          'cyclecare.health_conditions.v1': ['endometriosis', 'pmdd'],
          LogPreferenceKeys.favourites: ['symptomsBody|Back pain', 'energy|Low'],
        },
      ),
      height: 1700,
    ),
  );
  testShot(
    'a number',
    (t) => log(
      t,
      'number',
      prefs: cyclesSeed(regular),
      act: () async {
        final numbers = find.byKey(const ValueKey('log-rail-numbers'));
        await t.ensureVisible(numbers);
        await t.pump();
        await t.tap(numbers);
        await settleShot(t);
        await tap(t, 'log-cell-sleepHours');
        await t.tap(find.bySemanticsLabel('More, Sleep'));
        await settleShot(t);
      },
    ),
  );
  testShot(
    'search',
    (t) => log(
      t,
      'search',
      prefs: cyclesSeed(regular),
      act: () async {
        await tap(t, 'log-search');
        await t.enterText(
          find.byKey(const ValueKey('log-search-field')),
          'tired',
        );
      },
    ),
  );
  testShot(
    'customise',
    (t) => log(
      t,
      'customise',
      prefs: cyclesSeed(regular),
      act: () => tap(t, 'log-customise'),
    ),
  );
}
