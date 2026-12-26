// Bring your history. Run with --dart-define=SHOTS=true; writes
// build/shots/history-import-*.png.
import 'dart:convert';

import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/presentation/period_import_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'shot_harness.dart';

DateTime _ago(int days) => ShotSeed.today.subtract(Duration(days: days));
String _d(DateTime d) => d.toIso8601String().substring(0, 10);

String _clue() => jsonEncode([
  for (final (ago, option) in [
    (39, 'light'),
    (38, 'heavy'),
    (37, 'medium'),
    (36, 'light'),
    (12, 'medium'),
    (11, 'heavy'),
    (10, 'light'),
  ])
    {
      'date': _d(_ago(ago)),
      'type': 'period',
      'value': {'option': option},
    },
  {
    'date': _d(_ago(20)),
    'type': 'bbt',
    'value': {'temperature': 36.55},
  },
]);

Map<String, Object> _seed() => ShotSeed.encode(
  periods: [CycleEvent(id: 'mine', startDate: _ago(40), endDate: _ago(36))],
  logs: [DailyLog(date: _ago(38), flow: FlowIntensity.medium)],
  preferences: const CyclePreferences(
    profileName: 'Ava',
    onboardingCompleted: true,
  ),
);

final _picker = importFilePickerProvider.overrideWithValue(
  () async =>
      ImportPick('measurements.json', () => Stream.value(utf8.encode(_clue()))),
);

void main() {
  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    testShot('history import $mode', (tester) async {
      await pumpShotScreen(
        tester,
        const PeriodImportScreen(),
        dark: dark,
        prefs: _seed(),
        height: 3000,
        overrides: [_picker],
      );
      await captureShot(tester, 'history-import-steps-$mode');
      await tester.tap(find.byKey(const ValueKey('import-choose')));
      await settleShot(tester);
      await captureShot(tester, 'history-import-plan-$mode');
    });
  }
  testShot('history import 320 at 200 percent', (tester) async {
    await pumpShotScreen(
      tester,
      const PeriodImportScreen(),
      prefs: _seed(),
      width: 320,
      height: 4000,
      textScale: 2,
      overrides: [_picker],
    );
    await tester.tap(find.byKey(const ValueKey('import-choose')));
    await settleShot(tester);
    await captureShot(tester, 'history-import-320-200');
  });
}
