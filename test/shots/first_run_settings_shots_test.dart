// First run, reminders and settings, for visual review.
// Run with --dart-define=SHOTS=true; writes build/shots/first-*.png.
import 'package:cyclecare/core/services/notification_service.dart';
import 'package:cyclecare/features/reminders/application/reminders_controller.dart';
import 'package:cyclecare/features/settings/presentation/companion_settings_page.dart';
import 'package:cyclecare/features/settings/presentation/csv_export_screen.dart';
import 'package:cyclecare/features/settings/presentation/about_settings_page.dart';
import 'package:cyclecare/features/settings/presentation/appearance_settings_page.dart';
import 'package:cyclecare/features/settings/presentation/predictions_settings_page.dart';
import 'package:cyclecare/core/theme/cyclecare_theme.dart';
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/calendar_finders.dart';
import '../unit/reminder_scheduling_test.dart' show FakeNotificationGateway;
import 'shot_harness.dart';

List<Override> get _overrides => [
  notificationServiceProvider.overrideWithValue(
    NotificationService(gateway: FakeNotificationGateway()),
  ),
];

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).first);
  await tester.pump();
  await tester.tap(find.text(text).first);
  await settleShot(tester, frames: 6);
}

void main() {
  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    testShot('first run $mode', (tester) async {
      await pumpShotApp(
        tester,
        route: '/landing',
        dark: dark,
        prefs: ShotSeed.firstRun(),
        overrides: _overrides,
      );
      await captureShot(tester, 'first-0-landing-$mode');
      await _tap(tester, 'Track my cycle');
      await _tap(tester, 'Follow my cycle');
      await captureShot(tester, 'first-1-goal-$mode');
      await _tap(tester, 'Continue');
      await tester.tap(find.bySemanticsLabel(RegExp('^Previous month')));
      await settleShot(tester, frames: 4);
      // The month grid is painted: find the day by its spoken label.
      final now = DateTime.now();
      final day = calendarDayCell(DateTime(now.year, now.month - 1, 14));
      await tester.ensureVisible(day);
      await tester.tap(day);
      await settleShot(tester, frames: 6);
      await captureShot(tester, 'first-2-periods-$mode');
      await _tap(tester, 'Continue');
      await tester.tapAt(
        tester.getCenter(find.byKey(const ValueKey('wheel-cycle'))),
      );
      await settleShot(tester, frames: 6);
      await captureShot(tester, 'first-3-numbers-$mode');
      await _tap(tester, 'Continue');
      await captureShot(tester, 'first-4-method-$mode');
      await _tap(tester, 'Condoms');
      await _tap(tester, 'Continue');
      await _tap(tester, 'PMOS (also called PCOS)');
      await captureShot(tester, 'first-5-situation-$mode');
      await _tap(tester, 'I gave birth');
      await tester.ensureVisible(find.text('About when was that?'));
      await settleShot(tester, frames: 6);
      await captureShot(tester, 'first-5-situation-date-$mode');
      await _tap(tester, 'I gave birth');
      await _tap(tester, 'Continue');
      await _tap(tester, 'A daily check-in');
      await captureShot(tester, 'first-6-reminders-$mode');
      await _tap(tester, 'Continue');
      await _tap(tester, 'Miso');
      await captureShot(tester, 'first-7-companion-$mode');
      await _tap(tester, 'Continue');
      await captureShot(tester, 'first-8-result-$mode');
      expect(tester.takeException(), isNull);
    });

    testShot('settings and reminders $mode', (tester) async {
      await pumpShotApp(
        tester,
        route: '/settings',
        dark: dark,
        height: 1900,
        overrides: _overrides,
      );
      await captureShot(tester, 'first-settings-$mode');
      if (!dark) {
        await pumpShotApp(
          tester,
          route: '/settings',
          width: 320,
          height: 3800,
          textScale: 2,
          overrides: _overrides,
        );
        await captureShot(tester, 'first-settings-large');
      }
      await pumpShotApp(
        tester,
        route: '/reminders',
        dark: dark,
        height: 2200,
        overrides: _overrides,
      );
      await captureShot(tester, 'first-reminders-$mode');
      expect(tester.takeException(), isNull);
    });
  }

  testShot('first run on a small phone with large text', (tester) async {
    await pumpShotApp(
      tester,
      route: '/landing',
      width: 320,
      height: 1200,
      textScale: 2,
      prefs: ShotSeed.firstRun(),
      overrides: _overrides,
    );
    await captureShot(tester, 'first-large-0');
    await _tap(tester, 'Track my cycle');
    for (var page = 1; page < 7; page++) {
      await captureShot(tester, 'first-large-$page');
      await _tap(tester, 'Skip');
    }
    expect(tester.takeException(), isNull);
  });

  testShot('sheet at its lower stop', (tester) async {
    await pumpShotApp(tester, route: '/settings', overrides: _overrides);
    final context = tester.element(find.text('Your goal'));
    showAppSheet<void>(
      context: context,
      title: 'Library',
      startsHalf: true,
      child: Column(
        children: [
          for (var i = 0; i < 14; i++)
            const ListRow(icon: AppIcons.article, title: 'An article'),
        ],
      ),
    );
    await settleShot(tester);
    await captureShot(tester, 'first-sheet-half');
    expect(tester.takeException(), isNull);
  });

  for (final (name, page) in const <(String, Widget)>[
    ('predictions', PredictionsSettingsPage()),
    ('appearance', AppearanceSettingsPage()),
    ('about', AboutSettingsPage()),
    ('companion', CompanionSettingsPage()),
    ('export', CsvExportScreen()),
    ('excluded', ExcludedCyclesPage()),
  ]) {
    testShot('settings page $name', (tester) async {
      await pumpShotScreen(tester, page, height: 1300, overrides: _overrides);
      await captureShot(tester, 'first-page-$name');
      expect(tester.takeException(), isNull);
    });
  }
}
