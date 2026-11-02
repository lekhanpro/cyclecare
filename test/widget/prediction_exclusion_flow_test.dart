import 'package:cyclecare/core/theme/app_colors.dart';
import 'package:cyclecare/core/theme/app_theme.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/data/cycle_repository.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/presentation/calendar_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'calendar exclusions can be saved and reversed without losing record',
    (tester) async {
      tester.view.physicalSize = const Size(430, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final repository = CycleRepository(await SharedPreferences.getInstance());
      final now = DateUtils.dateOnly(DateTime.now());
      await repository.savePeriods([
        CycleEvent(
          id: 'retained',
          startDate: now.subtract(const Duration(days: 2)),
          endDate: now.add(const Duration(days: 2)),
          flow: FlowIntensity.heavy,
          symptoms: const ['Cramps'],
          notes: 'Original note',
        ),
      ]);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            cycleRepositoryProvider.overrideWith((ref) async => repository),
          ],
          child: MaterialApp(
            theme: AppTheme.light(AppPalette.pinkRose.seed),
            home: const CalendarScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit dates'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Exclude this cycle from estimates'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Travel');
      await tester.tap(find.text('Save period'));
      await tester.pumpAndSettle();
      var saved = repository.loadPeriods().single;
      expect(saved.excludeFromPredictions, isTrue);
      expect(saved.predictionExclusionReason, 'Travel');
      expect(saved.flow, FlowIntensity.heavy);
      expect(saved.notes, 'Original note');
      expect(saved.symptoms, ['Cramps']);
      expect(
        find.textContaining('Cycle excluded from estimates'),
        findsOneWidget,
      );
      await tester.tap(find.text('Edit dates'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Exclude this cycle from estimates'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save period'));
      await tester.pumpAndSettle();
      saved = repository.loadPeriods().single;
      expect(saved.excludeFromPredictions, isFalse);
      expect(saved.predictionExclusionReason, isNull);
      expect(saved.id, 'retained');
      expect(tester.takeException(), isNull);
    },
  );
}
