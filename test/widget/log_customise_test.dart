import 'package:cyclecare/core/theme/app_colors.dart';
import 'package:cyclecare/core/theme/app_theme.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/application/log_layout_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/presentation/log_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A tracker whose selected day already records an ovulation test.
class _Tracker extends CycleTrackerController {
  _Tracker(this.log);
  final DailyLog? log;

  @override
  Future<CycleTrackerState> build() async => CycleTrackerState(
        periods: const [],
        logs: [if (log != null) log!],
        preferences: const CyclePreferences(onboardingCompleted: true),
        prediction: null,
        selectedDate: DateTime.now(),
      );
}

Widget _app({DailyLog? log}) => ProviderScope(
      overrides: [
        cycleTrackerControllerProvider.overrideWith(() => _Tracker(log)),
      ],
      child: MaterialApp(
        theme: AppTheme.light(AppPalette.pinkRose.seed),
        home: const LogScreen(),
      ),
    );

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

void main() {

  void size(WidgetTester tester) {
    tester.view.physicalSize = const Size(430, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('hiding a category in the sheet removes it from the log',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    size(tester);
    await tester.pumpWidget(_app());
    await _settle(tester);
    expect(find.byKey(const ValueKey('log-group-intimacy')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('log-customise')));
    await _settle(tester);
    expect(find.text('Customise the log'), findsWidgets);
    final toggle = find.byKey(const ValueKey('log-customise-toggle-intimacy'));
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await _settle(tester);

    final prefs = await SharedPreferences.getInstance();
    expect(
      LogLayout.decode(prefs.getString(LogLayoutNotifier.storageKey))!.hidden,
      {'intimacy'},
    );

    Navigator.of(tester.element(find.byType(LogScreen))).pop();
    await _settle(tester);
    expect(find.byKey(const ValueKey('log-group-intimacy')), findsNothing);
    expect(find.text('1 section switched off'), findsOneWidget);
  });

  testWidgets('a hidden category with values on this day still shows',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      LogLayoutNotifier.storageKey:
          const LogLayout(hidden: {'tests'}).encode(),
    });
    size(tester);
    final today = DateTime.now();
    await tester.pumpWidget(_app(
      log: DailyLog(
        date: DateTime(today.year, today.month, today.day),
        ovulationTest: 'Positive',
      ),
    ));
    await _settle(tester);
    expect(find.byKey(const ValueKey('log-group-tests')), findsOneWidget);
    expect(find.text('Switched off, has an entry'), findsOneWidget);
  });

  testWidgets('choosing a field in the search opens its closed section', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    size(tester);
    await tester.pumpWidget(_app());
    await _settle(tester);
    expect(find.byKey(const ValueKey('log-number-waterMl')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('log-search')));
    await _settle(tester);
    await tester.enterText(
      find.byKey(const ValueKey('log-search-field')),
      'water',
    );
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('log-hit-waterMl')));
    await _settle(tester);
    expect(find.byKey(const ValueKey('log-number-waterMl')), findsOneWidget);
  });
}
