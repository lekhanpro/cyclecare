// The calendar in its three views, while editing, and on a small screen with
// large text. Layout evidence only: behaviour is in the widget tests.
//
//   flutter test --dart-define=SHOTS=true test/shots/calendar_shots_test.dart
import 'package:cyclecare/core/router/app_router.dart';
import 'package:cyclecare/features/tracking/presentation/calendar_months.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/home_seeds.dart';
import 'log_insights_seeds.dart';
import 'shot_harness.dart';

const _edit = ValueKey('calendar-edit-periods');

void main() {
  for (final dark in [false, true]) {
    final theme = dark ? 'dark' : 'light';
    testShot('calendar $theme', (tester) async {
      final semantics = tester.ensureSemantics();
      Future<void> shot(String name) => captureShot(tester, 'cal-$name-$theme');
      Future<void> tap(Finder finder) async {
        await tester.tap(finder);
        await settleShot(tester);
      }

      await pumpShotApp(
        tester,
        route: AppRoutes.calendar,
        dark: dark,
        prefs: cyclesSeed(regular),
      );
      await shot('today');
      await tester.tapAt(
        tester.getCenter(find.bySemanticsLabel(RegExp('period recorded')).last),
      );
      await settleShot(tester);
      await shot('day');
      await tester.drag(find.byType(CalendarMonths), const Offset(0, 420));
      await settleShot(tester);
      await shot('earlier');
      await tap(find.byKey(const ValueKey('calendar-today')));
      await tap(find.byKey(_edit));
      await shot('edit');
      await tap(find.text('Cancel'));
      await tap(find.text('Year'));
      await shot('year');
      await tap(find.text('List'));
      await shot('list');
      await tester.drag(
        find.byKey(const ValueKey('calendar-list')),
        const Offset(0, -900),
      );
      await settleShot(tester);
      await shot('list-scrolled');
      semantics.dispose();
      expect(tester.takeException(), isNull);
    });
  }

  testShot('calendar 320 at 200%', (tester) async {
    Future<void> shot(String name) => captureShot(tester, 'cal-320-$name');
    Future<void> view(String name) async {
      await tester.tap(find.text(name));
      await settleShot(tester);
    }

    await pumpShotApp(
      tester,
      route: AppRoutes.calendar,
      width: 320,
      height: 1500,
      textScale: 2,
      prefs: cyclesSeed(regular),
    );
    await shot('month');
    await tester.tap(find.byKey(_edit));
    await settleShot(tester);
    await shot('edit');
    await view('Cancel');
    await view('List');
    await shot('list');
    await view('Year');
    await shot('year');
    expect(tester.takeException(), isNull);
  });

  testShot('calendar with nothing recorded', (tester) async {
    await pumpShotApp(
      tester,
      route: AppRoutes.calendar,
      prefs: ShotSeed.empty(),
    );
    await captureShot(tester, 'cal-empty');
    expect(tester.takeException(), isNull);
  });

  testShot('calendar ahead, irregular', (tester) async {
    await pumpShotApp(
      tester,
      route: AppRoutes.calendar,
      prefs: homeStates().firstWhere((s) => s.$1 == 'irregular').$2,
    );
    await tester.drag(find.byType(CalendarMonths), const Offset(0, -330));
    await settleShot(tester);
    await captureShot(tester, 'cal-irregular-ahead');
    expect(tester.takeException(), isNull);
  });
}
