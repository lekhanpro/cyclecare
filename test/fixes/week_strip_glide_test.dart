// Review 3.1, finding 20: a day chosen elsewhere while the week strip is still
// gliding from a flick is where the strip comes to rest.

import 'package:cyclecare/core/theme/app_theme.dart';
import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/widgets/week_strip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final _today = DateTime(2026, 6, 20);

void main() {
  late List<DateTime> chosen;
  late ValueNotifier<DateTime> selected;

  Future<void> pump(WidgetTester tester, {bool tapsOnly = false}) async {
    chosen = [];
    selected = ValueNotifier(_today);
    tester.view.physicalSize = const Size(350, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(const Color(0xFF793F58)),
        home: Scaffold(
          body: ValueListenableBuilder(
            valueListenable: selected,
            builder: (context, day, _) => WeekStrip(
              today: _today,
              selected: day,
              tapsOnly: tapsOnly,
              statusFor: (_) => DayStatus.normal,
              onSelected: (day) {
                chosen.add(day);
                selected.value = day;
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  double middle(WidgetTester tester, DateTime day) =>
      tester.getCenter(find.text('${day.day}')).dx;

  for (final wait in [60, 200, 400]) {
    testWidgets('Back to today $wait ms into a glide wins', (tester) async {
      await pump(tester);
      await tester.fling(find.byType(WeekStrip), const Offset(200, 0), 1600);
      await tester.pump(Duration(milliseconds: wait));
      // Still moving: the glide has not come to rest.
      selected.value = _today;
      await tester.pumpAndSettle();
      expect(selected.value, _today);
      expect(middle(tester, _today), closeTo(175, 0.5));
    });
  }

  testWidgets('a strip that only looks may rest anywhere', (tester) async {
    await pump(tester, tapsOnly: true);
    await tester.fling(find.byType(WeekStrip), const Offset(200, 0), 1600);
    await tester.pumpAndSettle();
    expect(chosen, isEmpty);
    // It rests where the flick took it, today far out of view.
    expect(find.text('${_today.day}'), findsNothing);
  });
}
