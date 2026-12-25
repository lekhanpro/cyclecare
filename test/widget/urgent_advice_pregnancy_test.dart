import 'package:cyclecare/features/health/domain/urgent_advice.dart';
import 'package:cyclecare/features/health/presentation/urgent_advice_card.dart';
import 'package:cyclecare/features/pregnancy/application/pregnancy_controller.dart';
import 'package:cyclecare/features/pregnancy/domain/pregnancy_state.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Pregnant extends PregnancyNotifier {
  @override
  Future<PregnancyState> build() async => const PregnancyState(isActive: true);
}

// Review: the slot's only caller (the bleeding sheet) never passed `pregnant`,
// so light bleeding during an active pregnancy showed no advice at all.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('bleeding during an active pregnancy raises the pregnancy card',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [pregnancyProvider.overrideWith(_Pregnant.new)],
        child: MaterialApp(
          home: Scaffold(
            body: UrgentAdviceSlot(
              log: DailyLog(
                date: DateTime(2026, 12, 25),
                flow: FlowIntensity.light,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text(urgentAdvice(UrgentReason.pregnancy).title),
      findsOneWidget,
    );
  });
}
