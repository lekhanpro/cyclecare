import 'package:cyclecare/core/providers/app_settings_provider.dart';
import 'package:cyclecare/core/theme/app_colors.dart';
import 'package:cyclecare/core/theme/app_theme.dart';
import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/core/utils/units.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/application/log_autosave_controller.dart';
import 'package:cyclecare/features/tracking/application/log_preferences_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/presentation/log_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The real tracker, with a switch that makes writing fail.
class _Tracker extends CycleTrackerController {
  static bool failing = false;

  @override
  Future<LogSaveResult> patchLog(
    DateTime date,
    DailyLog Function(DailyLog latest) edit,
  ) => failing
      ? Future.error(StateError('no space'))
      : super.patchLog(date, edit);
}

void main() {
  late ProviderContainer container;
  final today = calendarDay(DateTime.now());

  Future<void> open(
    WidgetTester tester, {
    Map<String, Object> prefs = const {},
  }) async {
    _Tracker.failing = false;
    tester.view.physicalSize = const Size(430, 11000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(prefs);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [cycleTrackerControllerProvider.overrideWith(_Tracker.new)],
        child: MaterialApp(
          theme: AppTheme.light(AppPalette.pinkRose.seed),
          home: const LogScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    container = ProviderScope.containerOf(
      tester.element(find.byType(LogScreen)),
    );
  }

  CycleTrackerController tracker() =>
      container.read(cycleTrackerControllerProvider.notifier);
  CycleTrackerState state() =>
      container.read(cycleTrackerControllerProvider).requireValue;
  DailyLog? stored(DateTime day) => state().logFor(day);
  Finder option(String field, String label) =>
      find.byKey(ValueKey('log-option-$field-$label'));
  Finder key(String value) => find.byKey(ValueKey(value));

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.tap(target);
    await tester.pump(const Duration(milliseconds: 50));
  }

  Future<void> autosave(WidgetTester tester) async {
    await tester.pump(kLogAutosaveDelay);
    await tester.pumpAndSettle();
  }

  /// A number opens on a sheet of its own.
  Future<void> openNumber(WidgetTester tester, String field) async {
    await tester.tap(key('log-cell-$field'));
    await tester.pumpAndSettle();
  }

  Future<void> closeNumber(WidgetTester tester) async {
    await tester.tap(key('log-number-done'));
    await tester.pumpAndSettle();
  }

  testWidgets('a tap is saved without a button', (tester) async {
    await open(tester);
    await tap(tester, option('mood', 'Calm'));
    expect(stored(today), isNull);
    await autosave(tester);
    expect(stored(today)!.moods, ['Calm']);
    expect(find.text('Saved'), findsOneWidget);
  });

  testWidgets('water and moods recorded elsewhere are kept', (tester) async {
    await open(tester);
    await tap(tester, option('mood', 'Calm'));
    await tracker().patchLog(
      today,
      (log) => log.copyWith(waterMl: 250, moods: const ['Sad']),
    );
    await autosave(tester);
    expect(stored(today)!.waterMl, 250);
    expect(stored(today)!.moods, ['Sad', 'Calm']);
  });

  testWidgets('leaving a day saves it at once', (tester) async {
    await open(tester);
    await tap(tester, option('mood', 'Calm'));
    final yesterday = addCalendarDays(today, -1);
    await tracker().selectDate(yesterday);
    await tester.pumpAndSettle();
    await tap(tester, option('mood', 'Sad'));
    await autosave(tester);
    expect(stored(today)!.moods, ['Calm']);
    expect(stored(yesterday)!.moods, ['Sad']);
  });

  testWidgets('leaving the app saves without waiting', (tester) async {
    await open(tester);
    await tap(tester, option('mood', 'Calm'));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump(const Duration(milliseconds: 10));
    expect(stored(today)!.moods, ['Calm']);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
  });

  testWidgets('undo takes back one step at a time', (tester) async {
    await open(tester);
    expect(key('log-undo'), findsNothing);
    await tap(tester, option('mood', 'Calm'));
    await tap(tester, option('mood', 'Happy'));
    await autosave(tester);
    expect(stored(today)!.moods, ['Calm', 'Happy']);
    await tap(tester, key('log-undo'));
    await autosave(tester);
    expect(stored(today)!.moods, ['Calm']);
    await tap(tester, key('log-undo'));
    await autosave(tester);
    expect(stored(today), isNull);
    expect(key('log-undo'), findsNothing);
  });

  testWidgets('undo leaves what changed somewhere else since', (tester) async {
    await open(tester);
    await openNumber(tester, 'waterMl');
    await tester.enterText(key('log-number-waterMl'), '500');
    await autosave(tester);
    await closeNumber(tester);
    expect(find.text('500 ml', findRichText: true), findsOneWidget);
    await tracker().patchLog(today, (log) => log.copyWith(waterMl: 750));
    await tester.pumpAndSettle();
    await tap(tester, key('log-undo'));
    await autosave(tester);
    expect(stored(today)!.waterMl, 750);
  });

  testWidgets('a failed save keeps every change and offers a retry', (
    tester,
  ) async {
    await open(tester);
    _Tracker.failing = true;
    await tap(tester, option('mood', 'Calm'));
    await autosave(tester);
    expect(find.text('Your changes are still here.'), findsOneWidget);
    // Still shown as chosen, and still there after looking at another day.
    await tracker().selectDate(addCalendarDays(today, -1));
    await tester.pumpAndSettle();
    await tracker().selectDate(today);
    await tester.pumpAndSettle();
    _Tracker.failing = false;
    await tap(tester, find.text('Try again'));
    await autosave(tester);
    expect(stored(today)!.moods, ['Calm']);
    expect(find.text('Your changes are still here.'), findsNothing);
  });

  testWidgets('numbers are typed and stepped in the chosen units', (
    tester,
  ) async {
    await open(tester);
    await container
        .read(appSettingsProvider.notifier)
        .setTemperatureUnit(TemperatureUnit.fahrenheit);
    await tester.pumpAndSettle();
    await openNumber(tester, 'temperatureCelsius');
    await tester.enterText(key('log-number-temperatureCelsius'), '97.7');
    await autosave(tester);
    expect(stored(today)!.temperatureCelsius, closeTo(36.5, 1e-9));
    await tap(
      tester,
      find.bySemanticsLabel('More, Basal body temperature').first,
    );
    await autosave(tester);
    expect(
      tester
          .widget<TextField>(key('log-number-temperatureCelsius'))
          .controller!
          .text,
      '97.8',
    );

    // Celsius typed by habit is refused in Fahrenheit, and stays in the box.
    await tester.enterText(key('log-number-temperatureCelsius'), '36.6');
    await autosave(tester);
    expect(find.textContaining('Enter 93.2 to 109.4 °F'), findsOneWidget);
    expect(find.text('36.6'), findsOneWidget);
    expect(stored(today)!.temperatureCelsius, closeTo(36.556, 0.001));
  });

  testWidgets('no pain is a recorded zero, clearing it is not', (tester) async {
    await open(tester);
    await tap(tester, option('painLevel', '0'));
    await autosave(tester);
    expect(stored(today)!.painLevel, 0);
    await tap(tester, find.text('Clear'));
    await autosave(tester);
    expect(stored(today), isNull);
  });

  testWidgets(
    'bleeding starts a period, and undoing it takes the period back',
    (tester) async {
      await open(tester);
      await tap(tester, option('flow', 'Medium'));
      await autosave(tester);
      expect(state().periods, hasLength(1));
      expect(find.text('Period day 1'), findsOneWidget);
      await tap(tester, key('log-undo'));
      await autosave(tester);
      expect(state().periods, isEmpty);
      expect(key('log-period-question'), findsNothing);
    },
  );

  testWidgets('bleeding soon after a period asks before it is one', (
    tester,
  ) async {
    await open(tester);
    await tracker().upsertPeriod(
      startDate: addCalendarDays(today, -13),
      endDate: addCalendarDays(today, -9),
    );
    await tester.pumpAndSettle();
    await tap(tester, option('flow', 'Light'));
    await autosave(tester);
    expect(state().periods, hasLength(1));
    expect(find.text('Did your period start today?'), findsOneWidget);
    await tap(tester, find.text('No'));
    await tester.pumpAndSettle();
    expect(key('log-period-question'), findsNothing);
    expect(stored(today)!.flow, FlowIntensity.light);

    await tap(tester, option('flow', 'Medium'));
    await autosave(tester);
    await tap(tester, option('flow', 'Medium'));
    await autosave(tester);
    await tap(tester, option('flow', 'Heavy'));
    await autosave(tester);
    await tap(tester, find.text('Yes, it started'));
    await tester.pumpAndSettle();
    expect(state().periods, hasLength(2));
  });

  testWidgets('no flow after open bleeding offers to end the period', (
    tester,
  ) async {
    await open(tester);
    await tracker().startPeriod(addCalendarDays(today, -2));
    await tracker().setPeriodDay(addCalendarDays(today, -1), true);
    await tester.pumpAndSettle();
    await tap(tester, option('flow', 'None'));
    await autosave(tester);
    await tap(tester, find.textContaining('Yes, on'));
    await tester.pumpAndSettle();
    expect(state().periods.single.endDate, addCalendarDays(today, -1));
  });

  testWidgets('same as yesterday fills the day in one tap and one undo', (
    tester,
  ) async {
    await open(tester);
    await tracker().patchLog(
      addCalendarDays(today, -1),
      (log) => log.copyWith(
        moods: const ['Tired'],
        symptoms: const ['Cramps', 'Bloating'],
      ),
    );
    await tester.pumpAndSettle();
    await tap(tester, key('log-same-as-yesterday'));
    await autosave(tester);
    expect(stored(today)!.symptoms, ['Cramps', 'Bloating']);
    expect(key('log-same-as-yesterday'), findsNothing);
    await tap(tester, key('log-undo'));
    await autosave(tester);
    expect(stored(today), isNull);
  });

  testWidgets('private sections and their values can be hidden', (
    tester,
  ) async {
    await open(tester);
    await tracker().patchLog(
      today,
      (log) => log.copyWith(pregnancyTest: 'Negative'),
    );
    await tester.pumpAndSettle();
    expect(key('log-option-pregnancyTest-Negative'), findsOneWidget);
    expect(key('log-rail-tests'), findsOneWidget);
    await tap(tester, key('log-private-toggle'));
    await tester.pumpAndSettle();
    expect(key('log-rail-tests'), findsNothing);
    for (final group in ['tests', 'intimacy', 'fertility', 'personal']) {
      expect(key('log-group-$group'), findsNothing);
    }
    expect(find.textContaining('Negative'), findsNothing);
    expect(find.text('4 private sections hidden'), findsOneWidget);
    expect(find.text('Show private'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(LogPreferenceKeys.hidePrivate), isTrue);
    expect(stored(today)!.pregnancyTest, 'Negative');
  });

  testWidgets('a starred option is one tap away at the top', (tester) async {
    await open(tester);
    await tap(tester, key('log-search'));
    await tester.pumpAndSettle();
    await tester.enterText(key('log-search-field'), 'yoga');
    await tester.pumpAndSettle();
    await tap(tester, find.byTooltip('Keep Yoga at the top'));
    await tester.pumpAndSettle();
    Navigator.of(tester.element(key('log-search-field'))).pop();
    await tester.pumpAndSettle();
    await tap(tester, key('log-quick-exerciseType|Yoga'));
    await autosave(tester);
    expect(stored(today)!.exerciseTypes, ['Yoga']);
  });

  testWidgets('a ninth mood is refused with a reason', (tester) async {
    await open(tester);
    await tracker().patchLog(
      today,
      (log) => log.copyWith(
        moods: const [
          'Happy',
          'Calm',
          'Energetic',
          'Tired',
          'Sad',
          'Anxious',
          'Irritable',
          'Proud',
        ],
      ),
    );
    await tester.pumpAndSettle();
    await tap(tester, option('mood', 'Mood swings'));
    await tester.pump();
    expect(find.textContaining('up to 8 moods'), findsOneWidget);
    await autosave(tester);
    expect(stored(today)!.moods, hasLength(8));
  });

  testWidgets('a deleted entry comes back', (tester) async {
    await open(tester);
    await tap(tester, option('mood', 'Calm'));
    await autosave(tester);
    await tap(tester, key('log-delete'));
    await tester.pump(const Duration(seconds: 1));
    expect(stored(today), isNull);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(stored(today)!.moods, ['Calm']);
  });

  testWidgets('a future day opens today instead', (tester) async {
    await open(tester);
    await tracker().selectDate(addCalendarDays(today, 4));
    await tester.pumpAndSettle();
    expect(find.text('Today'), findsOneWidget);
  });
}
