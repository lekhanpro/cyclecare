// Found while sweeping after review 3.1: an imported period that overlaps one
// already recorded was merged under the imported id, so "Undo import"
// deleted the person's own period.

import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/period_editing.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/pregnancy/fakes.dart';

void main() {
  final today = DateTime(2026, 6, 20);
  DateTime june(int d) => DateTime(2026, 6, d);

  test('a new period joining a recorded one keeps the recorded id', () {
    final book = PeriodBook(
      [
        CycleEvent(
          id: 'mine',
          startDate: june(1),
          endDate: june(5),
          notes: 'heavy first day',
        ),
      ],
      today: today,
      newId: () => 'x',
    );
    final edit = book.put(
      CycleEvent(id: 'import-1-0', startDate: june(3), endDate: june(7)),
    );
    final saved = edit.periods.single;
    expect(saved.id, 'mine');
    expect(calendarDay(saved.startDate), june(1));
    expect(saved.lastRecordedDay, june(7));
    expect(saved.notes, contains('heavy first day'));
  });

  test('undoing an import never removes a period recorded before it', () async {
    final world = TestWorld(today.add(const Duration(hours: 9)));
    seed(
      periods: [CycleEvent(id: 'mine', startDate: june(1), endDate: june(5))],
    );
    final container = world.container();
    final tracker = container.read(cycleTrackerControllerProvider.notifier);
    await container.read(cycleTrackerControllerProvider.future);
    await tracker.upsertPeriod(
      startDate: june(3),
      endDate: june(7),
      existingId: 'import-1-0',
    );
    // What "Undo import" does with the batch's ids.
    await tracker.deletePeriod('import-1-0');
    final periods = container
        .read(cycleTrackerControllerProvider)
        .requireValue
        .periods;
    expect(periods.map((p) => p.id), ['mine']);
  });
}
