// Found while sweeping after review 3.1: the bleeding detail sheet copied the
// day when it opened and saved all ten bleeding fields from that copy, so a
// flow recorded elsewhere meanwhile was put back to the old value.

import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/health/presentation/bleeding_detail_sheet.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/pregnancy/fakes.dart';

void main() {
  final today = DateTime(2026, 12, 26);

  testWidgets('saving the detail keeps a flow recorded since it opened', (
    tester,
  ) async {
    final world = TestWorld(today.add(const Duration(hours: 10)));
    seed(
      periods: [period(addCalendarDays(today, -1))],
      logs: [DailyLog(date: today, flow: FlowIntensity.medium)],
    );
    final container = world.container();
    await pumpScreen(
      tester,
      container,
      Builder(
        builder: (context) => Center(
          child: TextButton(
            onPressed: () => showBleedingDetailSheet(context),
            child: const Text('open'),
          ),
        ),
      ),
      size: const Size(390, 2400),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // Clots: yes.
    await tester.tap(find.text('Yes').first);
    await tester.pumpAndSettle();

    // Meanwhile the flow is changed on Home.
    await container
        .read(cycleTrackerControllerProvider.notifier)
        .patchLog(today, (log) => log.copyWith(flow: FlowIntensity.heavy));
    await tester.pump();

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final log = container
        .read(cycleTrackerControllerProvider)
        .requireValue
        .logFor(today)!;
    expect(log.largeClots, isTrue);
    expect(log.flow, FlowIntensity.heavy);
  });
}
