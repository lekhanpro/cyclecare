import 'package:cyclecare/core/theme/app_colors.dart';
import 'package:cyclecare/core/theme/app_icons.dart';
import 'package:cyclecare/core/theme/app_theme.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/application/log_autosave_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/logging_catalog.dart';
import 'package:cyclecare/features/tracking/presentation/log_day_page.dart';
import 'package:cyclecare/features/tracking/presentation/log_screen.dart';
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

Widget _app({bool dark = false}) => ProviderScope(
  overrides: [
    cycleTrackerControllerProvider.overrideWith(_RecordingController.new),
  ],
  child: MaterialApp(
    theme: dark
        ? AppTheme.dark(AppPalette.pinkRose.seed)
        : AppTheme.light(AppPalette.pinkRose.seed),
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

/// The page of the day in view.
final Finder _page = find.byWidgetPredicate(
  (w) => w is Scrollable && w.axis == Axis.vertical,
);

Future<void> _tapOption(WidgetTester tester, String field, String label) async {
  final finder = _option(field, label);
  await tester.scrollUntilVisible(finder, 120, scrollable: _page.first);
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
    size(tester, const Size(430, 11000));
    await tester.pumpWidget(_app());
    await _settle(tester);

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
    size(tester, const Size(430, 11000));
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

  testWidgets('every option can be reached by scrolling alone', (tester) async {
    size(tester, const Size(390, 844));
    await tester.pumpWidget(_app());
    await _settle(tester);
    final left = <String>{
      for (final group in LoggingCatalog.groups)
        for (final field in group.fields)
          if (field.kind != LogFieldKind.scale)
            for (final option in field.options)
              // Side by side in one control, found by its words instead.
              '${field.id}-${option.label}',
    }..removeWhere((id) => id.startsWith('temperatureContext'));
    final position = tester.state<ScrollableState>(_page.first).position;
    var built = 0;
    while (true) {
      final now = <String>{};
      for (final widget in tester.allWidgets) {
        if (widget.key case ValueKey<String>(
          :final value,
        ) when value.startsWith('log-option-')) {
          now.add(value.substring('log-option-'.length));
        }
      }
      for (final field in LoggingCatalog.fields) {
        final row = find.byKey(ValueKey('log-choice-${field.id}'));
        if (row.evaluate().isEmpty) continue;
        for (final option in field.options) {
          expect(
            find.descendant(of: row, matching: find.text(option.label)),
            findsOneWidget,
          );
          now.add('${field.id}-${option.label}');
        }
      }
      built = now.length > built ? now.length : built;
      left.removeAll(now);
      if (position.pixels >= position.maxScrollExtent) break;
      position.jumpTo(
        (position.pixels + 400).clamp(0, position.maxScrollExtent),
      );
      await tester.pump();
    }
    expect(left, isEmpty);
    // Never a wall: only what is near the screen exists.
    expect(built, lessThan(110));
  });

  testWidgets('no arrow opens anything on the page', (tester) async {
    size(tester, const Size(390, 9000));
    await tester.pumpWidget(_app());
    await _settle(tester);
    expect(find.byType(ExpansionTile), findsNothing);
    expect(find.byIcon(AppIcons.down), findsNothing);
    expect(find.textContaining(RegExp('^More (moods|symptoms)')), findsNothing);
    expect(find.textContaining('Show all'), findsNothing);
    // The rail is the only thing that scrolls sideways, the days aside.
    final sideways = find.descendant(
      of: find.byType(LogDayPage),
      matching: find.byWidgetPredicate(
        (w) => w is Scrollable && w.axis == Axis.horizontal,
      ),
    );
    expect(
      sideways.evaluate().where(
        (e) => e.findAncestorWidgetOfExactType<TextField>() == null,
      ),
      isEmpty,
    );
  });

  testWidgets('flow is on the first screen', (tester) async {
    size(tester, const Size(390, 844));
    await tester.pumpWidget(_app());
    await _settle(tester);
    for (final option in LoggingCatalog.field('flow')!.options) {
      final box = tester.getRect(_option('flow', option.label));
      expect(box.height, greaterThanOrEqualTo(48));
      expect(box.bottom, lessThan(844 - 80));
    }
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

  for (final dark in [false, true]) {
    testWidgets('the whole page fits 320 points at 200% text, dark: $dark', (
      tester,
    ) async {
      size(tester, const Size(320, 40000));
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(_app(dark: dark));
      await _settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('log-text-notes')), findsOneWidget);
    });
  }
}
