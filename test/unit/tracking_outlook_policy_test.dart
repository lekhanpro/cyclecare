import 'dart:convert';

import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/stories/application/stories_provider.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shots/shot_harness.dart';
import '../support/home_seeds.dart';
import '../support/seeded_container.dart';

// Review 3.1, finding 5: "What usually comes next" follows the policy.
void main() {
  final today = ShotSeed.today;
  const lengths = [28, 28, 28, 28, 28, 28];

  /// Cramps three days ahead and ovulation pain a day ahead, in every past
  /// cycle, seen from cycle day 12.
  Map<String, Object> seed({Map<String, Object> extra = const {}}) {
    final logs = <DailyLog>[];
    var start = addCalendarDays(today, -11);
    for (final length in lengths) {
      start = addCalendarDays(start, -length);
      logs
        ..add(
          DailyLog(
            date: addCalendarDays(start, 12),
            symptoms: const ['Ovulation pain'],
          ),
        )
        ..add(
          DailyLog(
            date: addCalendarDays(start, 14),
            symptoms: const ['Cramps'],
          ),
        );
    }
    return homeSeed(cycleDay: 12, lengths: lengths, logs: logs, extra: extra);
  }

  Future<List<String>> said(WidgetTester tester, Map<String, Object> p) async {
    final container = await seededContainer(tester, p);
    // The outlook asks whether private sections are hidden, which is loading.
    container.read(symptomOutlookProvider);
    await tester.pump(const Duration(milliseconds: 20));
    return [
      for (final item in container.read(symptomOutlookProvider)) item.symptom,
    ];
  }

  testWidgets('with estimates on, both are named', (tester) async {
    expect(
      await said(tester, seed()),
      containsAll(['Cramps', 'Ovulation pain']),
    );
  });

  testWidgets('predictions off: nothing ahead is said', (tester) async {
    expect(
      await said(tester, seed(extra: const {'cc.predict_periods': false})),
      isEmpty,
    );
  });

  testWidgets('hormonal contraception: nothing ahead is said', (tester) async {
    expect(
      await said(tester, seed(extra: const {'cc.bc.method': 'pill'})),
      isEmpty,
    );
  });

  testWidgets('fertile window off: no ovulation sign ahead', (tester) async {
    final items = await said(
      tester,
      seed(extra: const {'cc.show_fertile': false}),
    );
    expect(items, contains('Cramps'));
    expect(items, isNot(contains('Ovulation pain')));
  });

  testWidgets('ovulation day hidden: no ovulation sign ahead', (tester) async {
    final items = await said(
      tester,
      seed(extra: const {'cc.show_ovulation': false}),
    );
    expect(items, isNot(contains('Ovulation pain')));
  });

  testWidgets('a quiet day while trying to conceive: no ovulation sign', (
    tester,
  ) async {
    final p = seed(
      extra: {
        'cc.conceive.v1': jsonEncode({
          'version': 1,
          'quietUntil': addCalendarDays(today, 3).toIso8601String(),
        }),
      },
    );
    final prefs = p['cyclecare.preferences.v1']! as String;
    p['cyclecare.preferences.v1'] = jsonEncode({
      ...jsonDecode(prefs) as Map<String, Object?>,
      'goal': TrackingGoal.tryingToConceive.name,
    });
    final items = await said(tester, p);
    expect(items, contains('Cramps'));
    expect(items, isNot(contains('Ovulation pain')));
  });

  testWidgets('a late period: nothing ahead is said', (tester) async {
    // Day 37 after three 28-day cycles is late, though older 40-day cycles
    // had cramps on day 38.
    const lengths = [28, 28, 28, 40, 40, 40];
    final logs = <DailyLog>[];
    var start = addCalendarDays(today, -36);
    for (final length in lengths) {
      start = addCalendarDays(start, -length);
      if (length == 40) {
        logs.add(
          DailyLog(
            date: addCalendarDays(start, 38),
            symptoms: const ['Cramps'],
          ),
        );
      }
    }
    final container = await seededContainer(
      tester,
      homeSeed(cycleDay: 37, lengths: lengths, logs: logs),
    );
    expect(
      container
          .read(cycleTrackerControllerProvider)
          .valueOrNull
          ?.prediction
          ?.isLate,
      isTrue,
    );
    expect(container.read(symptomOutlookProvider), isEmpty);
  });
}
