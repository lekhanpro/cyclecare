import 'dart:convert';

import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/application/history_importer.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/presentation/period_import_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../shots/shot_harness.dart';

DateTime _ago(int days) => ShotSeed.today.subtract(Duration(days: days));
String _d(DateTime d) => d.toIso8601String().substring(0, 10);

/// A Clue file: a period that clashes with the one recorded (a day earlier,
/// heavier on day two), a new period and a temperature.
String _clue() => jsonEncode([
  for (final (ago, option) in [
    (39, 'light'),
    (38, 'heavy'),
    (37, 'medium'),
    (36, 'light'),
    (10, 'medium'),
    (9, 'heavy'),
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

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await settleShot(tester, frames: 6);
}

Future<ProviderContainer> _open(WidgetTester tester) async {
  await pumpShotScreen(
    tester,
    const PeriodImportScreen(),
    prefs: _seed(),
    height: 2400,
    overrides: [
      importFilePickerProvider.overrideWithValue(
        () async => ImportPick(
          'measurements.json',
          () => Stream.value(utf8.encode(_clue())),
        ),
      ),
    ],
  );
  final container = ProviderScope.containerOf(
    tester.element(find.byType(PeriodImportScreen)),
  );
  await _tap(tester, find.byKey(const ValueKey('import-choose')));
  return container;
}

CycleTrackerState _data(ProviderContainer c) =>
    c.read(cycleTrackerControllerProvider).requireValue;

void main() {
  testWidgets('keep mine: what is recorded stays, the new is added, undo', (
    tester,
  ) async {
    final container = await _open(tester);
    expect(find.text('Found in this Clue file'), findsOneWidget);
    expect(find.text('2 clashes with what you recorded'), findsOneWidget);
    expect(find.text('To add'), findsOneWidget);
    expect(find.text('Keep mine'), findsOneWidget);

    await _tap(tester, find.byKey(const ValueKey('import-add')));
    final data = _data(container);
    final mine = data.periods.firstWhere((p) => p.id == 'mine');
    expect(calendarDayOf(mine.startDate), _ago(40));
    expect(data.logFor(_ago(38))!.flow, FlowIntensity.medium);
    expect(data.logFor(_ago(9))!.flow, FlowIntensity.heavy);
    expect(data.logFor(_ago(20))!.temperatureCelsius, 36.55);
    expect(data.periods, hasLength(2));
    final stored = (await SharedPreferences.getInstance()).getString(
      historyImportUndoKey,
    );
    expect(stored, isNotNull);

    await _tap(tester, find.byKey(const ValueKey('import-undo')));
    await _tap(tester, find.text('Undo import').last);
    final after = _data(container);
    expect(after.periods.map((p) => p.id), ['mine']);
    expect(calendarDayOf(after.periods.single.startDate), _ago(40));
    expect(after.logFor(_ago(38))!.flow, FlowIntensity.medium);
    expect(after.logFor(_ago(20)), isNull);
    expect(
      (await SharedPreferences.getInstance()).getString(historyImportUndoKey),
      isNull,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('use theirs replaces only the clashes, and undo puts them back', (
    tester,
  ) async {
    final container = await _open(tester);
    await _tap(tester, find.text('Use theirs'));
    expect(find.text('Import 9 changes'), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('import-add')));
    var data = _data(container);
    expect(
      calendarDayOf(data.periods.firstWhere((p) => p.id == 'mine').startDate),
      _ago(39),
    );
    expect(data.logFor(_ago(38))!.flow, FlowIntensity.heavy);

    // The toast's own undo.
    await _tap(tester, find.text('Undo'));
    data = _data(container);
    expect(
      calendarDayOf(data.periods.firstWhere((p) => p.id == 'mine').startDate),
      _ago(40),
    );
    expect(data.logFor(_ago(38))!.flow, FlowIntensity.medium);
    expect(data.periods, hasLength(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a broken file says so and adds nothing', (tester) async {
    await pumpShotScreen(
      tester,
      const PeriodImportScreen(),
      prefs: _seed(),
      height: 2000,
      overrides: [
        importFilePickerProvider.overrideWithValue(
          () async => ImportPick(
            'export.xml',
            () => Stream.value(utf8.encode('<HealthData><Record type="')),
          ),
        ),
      ],
    );
    await _tap(tester, find.byKey(const ValueKey('import-choose')));
    expect(find.textContaining('No cycle records found'), findsOneWidget);
    expect(find.byKey(const ValueKey('import-add')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('fits 320 wide at 200 percent with a plan', (tester) async {
    await pumpShotScreen(
      tester,
      const PeriodImportScreen(),
      prefs: _seed(),
      width: 320,
      height: 3000,
      textScale: 2,
      dark: true,
      overrides: [
        importFilePickerProvider.overrideWithValue(
          () async =>
              ImportPick('m.json', () => Stream.value(utf8.encode(_clue()))),
        ),
      ],
    );
    await _tap(tester, find.byKey(const ValueKey('import-choose')));
    expect(find.byKey(const ValueKey('import-found')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

DateTime calendarDayOf(DateTime d) => DateTime(d.year, d.month, d.day);
