import 'package:cyclecare/core/theme/app_colors.dart';
import 'package:cyclecare/core/theme/app_theme.dart';
import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/presentation/log_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late ProviderContainer container;
  final today = calendarDay(DateTime.now());

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      ProviderScope(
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
  DailyLog? stored(DateTime day) =>
      container.read(cycleTrackerControllerProvider).requireValue.logFor(day);

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.text('Save my check-in'));
    await tester.pumpAndSettle();
  }

  testWidgets('water added on Home while the form is open is kept', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.text('Light').first);
    await tester.pump();
    await tracker().patchLog(today, (log) => log.copyWith(waterMl: 250));
    await tester.pumpAndSettle();
    await save(tester);
    expect(stored(today)!.waterMl, 250);
    expect(stored(today)!.flow, FlowIntensity.light);
  });

  testWidgets('leaving a day keeps its unsaved draft', (tester) async {
    await open(tester);
    await tester.tap(find.text('Light').first);
    await tester.pump();
    await tracker().selectDate(addCalendarDays(today, -1));
    await tester.pumpAndSettle();
    expect(stored(today), isNull);
    await tracker().selectDate(today);
    await tester.pumpAndSettle();
    await save(tester);
    expect(stored(today)!.flow, FlowIntensity.light);
  });

  testWidgets('bleeding soon after a period asks before starting another', (
    tester,
  ) async {
    await open(tester);
    await tracker().startPeriod(addCalendarDays(today, -14));
    await tracker().endPeriod(addCalendarDays(today, -10));
    await tester.tap(find.text('Medium').first);
    await tester.pump();
    await save(tester);
    int periods() => container
        .read(cycleTrackerControllerProvider)
        .requireValue
        .periods
        .length;
    expect(periods(), 1);
    await tester.tap(find.text('Start period'));
    await tester.pumpAndSettle();
    expect(periods(), 2);
  });

  testWidgets('a future day opens today instead', (tester) async {
    await open(tester);
    await tracker().selectDate(addCalendarDays(today, 4));
    await tester.pumpAndSettle();
    expect(find.textContaining('Today'), findsWidgets);
  });
}
