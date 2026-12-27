// Found while sweeping after review 3.1: undoing "Delete this day" wrote the
// whole deleted day back, over anything recorded for it in the meantime.

import 'package:cyclecare/core/theme/app_colors.dart';
import 'package:cyclecare/core/theme/app_theme.dart';
import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/application/log_autosave_controller.dart';
import 'package:cyclecare/features/tracking/presentation/log_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('undo brings the day back without losing what came after', (
    tester,
  ) async {
    final today = calendarDay(DateTime.now());
    tester.view.physicalSize = const Size(430, 11000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(const {});
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light(AppPalette.pinkRose.seed),
          home: const LogScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(LogScreen)),
    );
    final tracker = container.read(cycleTrackerControllerProvider.notifier);

    await tester.tap(find.byKey(const ValueKey('log-option-mood-Calm')));
    await tester.pump(kLogAutosaveDelay);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('log-delete')));
    await tester.pump(const Duration(milliseconds: 400));

    // Water added on Home while the toast is up.
    await tracker.patchLog(today, (log) => log.copyWith(waterMl: 750));
    await tester.pump();

    expect(find.text('Undo'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    final back = container
        .read(cycleTrackerControllerProvider)
        .requireValue
        .logFor(today)!;
    expect(back.moods, ['Calm']);
    expect(back.waterMl, 750);
  });
}
