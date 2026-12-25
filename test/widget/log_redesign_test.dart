import 'package:cyclecare/core/theme/app_colors.dart';
import 'package:cyclecare/core/theme/app_theme.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/application/log_autosave_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/logging_catalog.dart';
import 'package:cyclecare/features/tracking/presentation/log_screen.dart';
import 'package:cyclecare/features/tracking/presentation/log_tiles.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Records what the screen saves instead of writing to storage.
class _RecordingController extends CycleTrackerController {
  static final saved = <DailyLog>[];

  @override
  Future<CycleTrackerState> build() async => CycleTrackerState(
    periods: const [],
    logs: const [],
    preferences: const CyclePreferences(onboardingCompleted: true),
    prediction: null,
    selectedDate: DateTime.now(),
  );

  @override
  Future<LogSaveResult> patchLog(
    DateTime date,
    DailyLog Function(DailyLog latest) edit,
  ) async {
    final current = state.requireValue;
    final log = edit(current.logFor(date) ?? DailyLog(date: date));
    saved.add(log);
    state = AsyncData(
      CycleTrackerState(
        periods: current.periods,
        logs: [log],
        preferences: current.preferences,
        prediction: current.prediction,
        selectedDate: current.selectedDate,
      ),
    );
    return LogSaveResult(log: log);
  }
}

Widget _app() => ProviderScope(
  overrides: [
    cycleTrackerControllerProvider.overrideWith(_RecordingController.new),
  ],
  child: MaterialApp(
    theme: AppTheme.light(AppPalette.pinkRose.seed),
    home: const LogScreen(),
  ),
);

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

/// Catalogue option tiles carry a stable key, so a test never depends on a
/// label appearing only once across 204 choices.
Finder _option(String field, String label) =>
    find.byKey(ValueKey('log-option-$field-$label'));

Future<void> _tapOption(WidgetTester tester, String field, String label) async {
  final finder = _option(field, label);
  await tester.scrollUntilVisible(
    finder,
    120,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.tap(finder);
  await _settle(tester);
}

Future<void> _autosave(WidgetTester tester) async {
  await tester.pump(kLogAutosaveDelay);
  await _settle(tester);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    _RecordingController.saved.clear();
  });

  void size(WidgetTester tester, Size s) {
    tester.view.physicalSize = s;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('flow and mood tiles save into the log', (tester) async {
    size(tester, const Size(430, 3000));
    await tester.pumpWidget(_app());
    await _settle(tester);

    // Flow and mood are the two groups the screen opens with.
    expect(find.byType(LogTile), findsWidgets);

    await _tapOption(tester, 'flow', 'Medium');
    await _tapOption(tester, 'mood', 'Calm');

    await _autosave(tester);

    final log = _RecordingController.saved.last;
    expect(find.text('Saved'), findsOneWidget);
    expect(log.flow, FlowIntensity.medium);
    expect(log.mood, 'Calm');
  });

  testWidgets('re-tapping a recorded tile leaves the field unlogged', (
    tester,
  ) async {
    size(tester, const Size(430, 3000));
    await tester.pumpWidget(_app());
    await _settle(tester);

    await _tapOption(tester, 'mood', 'Calm');
    await _tapOption(tester, 'mood', 'Calm');
    // Something else has to change, or there is nothing to save.
    await _tapOption(tester, 'flow', 'Medium');
    await _autosave(tester);

    final log = _RecordingController.saved.last;
    expect(log.mood, isNull, reason: 'a cleared field is not logged');
    expect(log.flow, FlowIntensity.medium);
  });

  testWidgets('a closed group opens and records into it', (tester) async {
    size(tester, const Size(430, 6000));
    await tester.pumpWidget(_app());
    await _settle(tester);

    // Movement starts closed, so its options are not built at all.
    expect(_option('exerciseType', 'Yoga'), findsNothing);

    final header = find.descendant(
      of: find.byKey(const ValueKey('log-group-movement')),
      matching: find.text('Movement and appetite'),
    );
    await tester.scrollUntilVisible(
      header,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(header);
    await _settle(tester);

    await _tapOption(tester, 'exerciseType', 'Yoga');
    await _autosave(tester);

    expect(_RecordingController.saved.last.exerciseTypes, ['Yoga']);
  });

  testWidgets('flow is six drops in one row, on the first screen', (
    tester,
  ) async {
    size(tester, const Size(390, 844));
    await tester.pumpWidget(_app());
    await _settle(tester);
    final drops = [
      for (final label in [
        'None',
        'Spotting',
        'Light',
        'Medium',
        'Heavy',
        'Very heavy',
      ])
        tester.getRect(_option('flow', label)),
    ];
    expect(drops.map((r) => r.top).toSet(), hasLength(1));
    expect(drops.every((r) => r.width >= 48 && r.height >= 48), isTrue);
    expect(drops.first.bottom, lessThan(400));
  });

  testWidgets('moods are never a wall: a few, then one family at a time', (
    tester,
  ) async {
    size(tester, const Size(390, 2000));
    await tester.pumpWidget(_app());
    await _settle(tester);
    Finder moods() => find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('log-option-mood-'),
    );
    expect(moods(), findsNWidgets(8));
    await tester.tap(find.byKey(const ValueKey('log-more-mood')));
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('log-family-Tired')));
    await _settle(tester);
    expect(moods(), findsNWidgets(4));
  });

  testWidgets('every option says its name and whether it is on', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    size(tester, const Size(390, 2000));
    await tester.pumpWidget(_app());
    await _settle(tester);
    await _tapOption(tester, 'flow', 'Heavy');
    expect(
      tester.getSemantics(_option('flow', 'Heavy')),
      isSemantics(label: 'Heavy', isSelected: true, isButton: true),
    );
    expect(
      tester.getSemantics(_option('flow', 'Light')),
      isSemantics(label: 'Light', isSelected: false),
    );
    await _autosave(tester);
    handle.dispose();
  });

  testWidgets('everything opened fits 320 points at 200% text', (tester) async {
    size(tester, const Size(320, 14000));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(_app());
    await _settle(tester);
    for (final group in LoggingCatalog.groups) {
      if (const {'flow', 'mood', 'symptoms'}.contains(group.id)) continue;
      final box = tester.getRect(find.byKey(ValueKey('log-group-${group.id}')));
      await tester.tapAt(box.topLeft + const Offset(120, 24));
      await _settle(tester);
    }
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('log-text-notes')), findsOneWidget);
  });
}
