import 'package:cyclecare/features/tracking/application/log_preferences_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:flutter/widgets.dart';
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
  testShot(
    'six cycles',
    (t) => log(t, 'six', prefs: cyclesSeed(regular), height: 1700),
  );
  testShot(
    'dark, on day 3, tapped',
    (t) => log(
      t,
      'dark',
      prefs: cyclesSeed(regular, cycleDay: 3),
      dark: true,
      height: 1300,
      act: () async {
        await tap(t, 'log-option-flow-Very heavy');
        await tap(t, 'log-option-mood-Tired');
      },
    ),
  );
  testShot(
    'families and offer',
    (t) => log(
      t,
      'families',
      prefs: cyclesSeed(regular, cycleDay: 14),
      height: 1500,
      act: () async {
        await tap(t, 'log-option-flow-Light');
        await t.pump(const Duration(seconds: 1));
        await tap(t, 'log-more-mood');
        await tap(t, 'log-family-Tense');
        await tap(t, 'log-group-symptoms');
      },
    ),
  );
  testShot(
    'narrow 200%',
    (t) => log(
      t,
      '320',
      prefs: cyclesSeed(regular, cycleDay: 3),
      width: 320,
      height: 2600,
      textScale: 2,
      act: () => tap(t, 'log-option-flow-Light'),
    ),
  );
  testShot(
    'conditions, trying to conceive, everything open',
    (t) => log(
      t,
      'conditions',
      prefs: cyclesSeed(
        regular,
        goal: TrackingGoal.tryingToConceive,
        also: {
          'cyclecare.health_conditions.v1': ['endometriosis', 'pmdd'],
          LogPreferenceKeys.favourites: [
            'symptomsBody|Back pain',
            'energy|Low',
          ],
        },
      ),
      height: 5200,
      act: () async {
        for (final id in [
          'pain',
          'body',
          'rest',
          'movement',
          'fertility',
          'intimacy',
          'medication',
          'personal',
        ]) {
          final box = t.getRect(find.byKey(ValueKey('log-group-$id')));
          if (box.height < 90)
            await t.tapAt(box.topLeft + const Offset(80, 24));
          await settleShot(t, frames: 5);
        }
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
}
