import 'package:cyclecare/core/theme/app_colors.dart';
import 'package:cyclecare/core/theme/app_theme.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/presentation/log_screen.dart';
import 'package:cyclecare/features/tracking/presentation/log_tiles.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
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
  Future<void> saveLog(DailyLog log) async {
    saved.add(log);
    final current = state.requireValue;
    state = AsyncData(CycleTrackerState(
      periods: current.periods,
      logs: [log],
      preferences: current.preferences,
      prediction: current.prediction,
      selectedDate: current.selectedDate,
    ));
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

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;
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

    expect(find.byType(LogTile), findsWidgets);

    await tester.tap(find.widgetWithText(LogTile, 'Medium'));
    await _settle(tester);
    await tester.tap(find.widgetWithText(LogTile, 'Calm'));
    await _settle(tester);
    await tester.tap(find.widgetWithText(LogTile, 'Cramps'));
    await _settle(tester);

    await tester.tap(find.text('Save log'));
    await _settle(tester);

    expect(_RecordingController.saved, hasLength(1));
    final log = _RecordingController.saved.single;
    expect(log.flow, FlowIntensity.medium);
    expect(log.mood, 'Calm');
    expect(log.symptoms, contains('Cramps'));
  });

  testWidgets('tapping a selected mood clears it', (tester) async {
    size(tester, const Size(430, 3000));
    await tester.pumpWidget(_app());
    await _settle(tester);

    await tester.tap(find.widgetWithText(LogTile, 'Calm'));
    await _settle(tester);
    await tester.tap(find.widgetWithText(LogTile, 'Calm'));
    await _settle(tester);
    await tester.tap(find.widgetWithText(LogTile, 'Medium'));
    await _settle(tester);
    await tester.tap(find.text('Save log'));
    await _settle(tester);

    expect(_RecordingController.saved.single.mood, isNull);
  });

  testWidgets('no overflow on a small phone at large text', (tester) async {
    size(tester, const Size(360, 3000));
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(_app());
    await _settle(tester);
    expect(tester.takeException(), isNull);
  });
}
