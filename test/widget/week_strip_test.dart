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

  Future<void> pump(WidgetTester tester, {bool reduced = false}) async {
    chosen = [];
    selected = ValueNotifier(_today);
    tester.view.physicalSize = const Size(350, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(const Color(0xFF793F58)),
        home: MediaQuery(
          data: MediaQueryData(
            size: const Size(350, 400),
            disableAnimations: reduced,
          ),
          child: Scaffold(
            body: ValueListenableBuilder(
              valueListenable: selected,
              builder: (context, day, _) => WeekStrip(
                today: _today,
                selected: day,
                statusFor: (_) => DayStatus.normal,
                onSelected: (day) {
                  chosen.add(day);
                  selected.value = day;
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  double middle(WidgetTester tester, DateTime day) =>
      tester.getCenter(find.text('${day.day}')).dx;

  testWidgets('today starts in the middle, seven days across', (tester) async {
    await pump(tester);
    expect(middle(tester, _today), closeTo(175, 0.5));
    expect(
      middle(tester, addCalendarDays(_today, 1)) - middle(tester, _today),
      closeTo(50, 0.5),
    );
    expect(find.text('Today'), findsOneWidget);
  });

  testWidgets('a drag chooses every day it passes and settles on one', (
    tester,
  ) async {
    await pump(tester);
    final gesture = await tester.startGesture(const Offset(100, 40));
    for (var i = 0; i < 8; i++) {
      await gesture.moveBy(const Offset(20, 0));
      await tester.pump(const Duration(milliseconds: 40));
    }
    await tester.pump(const Duration(milliseconds: 200));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(chosen, isNotEmpty);
    for (var i = 1; i < chosen.length; i++) {
      expect(calendarDaysBetween(chosen[i], chosen[i - 1]).abs(), 1);
    }
    expect(selected.value.isBefore(_today), isTrue);
    expect(middle(tester, selected.value), closeTo(175, 0.5));
  });

  testWidgets('a flick glides further than a page and still stops on a day', (
    tester,
  ) async {
    await pump(tester);
    await tester.fling(find.byType(WeekStrip), const Offset(200, 0), 1600);
    await tester.pumpAndSettle();
    expect(calendarDaysBetween(selected.value, _today), greaterThan(7));
    expect(middle(tester, selected.value), closeTo(175, 0.5));
  });

  testWidgets('a tapped day comes to the middle, once', (tester) async {
    await pump(tester);
    final day = addCalendarDays(_today, 2);
    await tester.tap(find.text('${day.day}'));
    await tester.pumpAndSettle();
    expect(chosen, [day]);
    expect(middle(tester, day), closeTo(175, 0.5));
  });

  testWidgets('chosen elsewhere, the strip follows without choosing', (
    tester,
  ) async {
    for (final reduced in [false, true]) {
      await pump(tester, reduced: reduced);
      final day = addCalendarDays(_today, -90);
      selected.value = day;
      await tester.pumpAndSettle();
      expect(chosen, isEmpty);
      expect(middle(tester, day), closeTo(175, 0.5));
    }
  });
}
