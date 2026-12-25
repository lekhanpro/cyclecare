import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/pregnancy/application/appointments_controller.dart';
import 'package:cyclecare/features/pregnancy/application/movement_controller.dart';
import 'package:cyclecare/features/pregnancy/application/postpartum_records_controller.dart';
import 'package:cyclecare/features/pregnancy/application/pregnancy_lists_controller.dart';
import 'package:cyclecare/features/pregnancy/domain/pregnancy_lists.dart';
import 'package:cyclecare/features/pregnancy/pregnancy_screen.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/application/life_stage_provider.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/life_stage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

void main() {
  group('dates', () {
    PregnancyState at(DateTime due, DateTime today) =>
        PregnancyState(isActive: true, dueDate: due, today: today);

    test('gestation is completed weeks and days', () {
      final lmp = DateTime(2026, 4, 1);
      final due = PregnancyDating.lastPeriod.dueFrom(lmp);
      expect(due, DateTime(2027, 1, 6), reason: 'across the October change');
      expect(due.hour, 0);
      final state = at(due, addCalendarDays(lmp, 10 * 7 + 2));
      expect(state.weeksPregnant, 10);
      expect(state.dayOfWeek, 2);
      expect(state.gestationLabel, '10 weeks + 2 days');
      expect(at(due, addCalendarDays(lmp, 8)).gestationLabel, '1 week + 1 day');
    });

    test('days to go never lose a day, and the due date is not overdue', () {
      final due = DateTime(2026, 3, 30);
      // Late in the evening before, and across the March clock change.
      final eve = at(due, DateTime(2026, 3, 29, 23, 50));
      expect(eve.daysToDue, 1);
      expect(eve.dueLabel, '1 day to go');
      final day = at(due, DateTime(2026, 3, 30, 9));
      expect(day.isOverdue, isFalse);
      expect(day.dueLabel, 'Due today');
      final after = at(due, DateTime(2026, 4, 2));
      expect(after.isOverdue, isTrue);
      expect(after.dueLabel, '3 days past your due date');
      expect(after.gestationLabel, '40 weeks + 3 days');
      expect(at(due, DateTime(2026, 4, 14)).isBeyondRange, isTrue);
    });

    test('every dating method agrees with the others', () {
      final lmp = DateTime(2026, 5, 4);
      final conception = addCalendarDays(lmp, 14);
      final due = PregnancyDating.lastPeriod.dueFrom(lmp);
      expect(PregnancyDating.conception.dueFrom(conception), due);
      expect(
        PregnancyDating.ivfDay5.dueFrom(addCalendarDays(conception, 5)),
        due,
      );
      expect(
        PregnancyDating.ivfDay3.dueFrom(addCalendarDays(conception, 3)),
        due,
      );
      expect(PregnancyDating.dueDate.dueFrom(due), due);
    });

    test('a due date up to two weeks ago can still be entered', () {
      final today = DateTime(2026, 12, 26);
      expect(
        PregnancyDating.dueDate.rangeOn(today).first,
        DateTime(2026, 12, 12),
      );
      expect(PregnancyDating.lastPeriod.rangeOn(today).last, today);
    });
  });

  group('one state', () {
    // The prediction engine reads the real clock, so these follow it, with
    // room for a period to be logged afterwards.
    final today = addCalendarDays(DateTime.now(), -100);
    late TestWorld world;

    setUp(() => world = TestWorld(today.add(const Duration(hours: 10))));

    TrackingGoal goalOf(ProviderContainer c) =>
        c.read(cycleTrackerControllerProvider).requireValue.preferences.goal;

    Future<ProviderContainer> open() async {
      final c = world.container();
      c.listen(pregnancyProvider, (_, __) {});
      await c.read(cycleTrackerControllerProvider.future);
      await c.read(pregnancyProvider.future);
      await c.read(postpartumProvider.future);
      await Future<void>.delayed(Duration.zero);
      return c;
    }

    test('turning it on moves the goal, a mistake moves it back', () async {
      seed(goal: TrackingGoal.tryingToConceive);
      final c = await open();
      await c
          .read(pregnancyProvider.notifier)
          .activate(addCalendarDays(today, 200));
      expect(goalOf(c), TrackingGoal.pregnancy);
      expect(c.read(estimatePolicyProvider).stage, LifeStage.pregnant);

      await c.read(pregnancyProvider.notifier).deactivate();
      expect(goalOf(c), TrackingGoal.tryingToConceive);
      expect(c.read(pregnancyProvider).requireValue.isActive, isFalse);
      expect(c.read(postpartumProvider).value, isNull);
      expect(c.read(estimatePolicyProvider).period, isTrue);
    });

    test('moving the goal elsewhere turns pregnancy off', () async {
      seed();
      final c = await open();
      await c
          .read(pregnancyProvider.notifier)
          .activate(addCalendarDays(today, 200));
      final tracker = c.read(cycleTrackerControllerProvider).requireValue;
      await c
          .read(cycleTrackerControllerProvider.notifier)
          .updatePreferences(
            tracker.preferences.copyWith(goal: TrackingGoal.symptomWellness),
          );
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(c.read(pregnancyProvider).requireValue.isActive, isFalse);
      expect(goalOf(c), TrackingGoal.symptomWellness);
    });

    test('an install where the two disagreed keeps the pregnancy', () async {
      final due = addCalendarDays(today, 100);
      seed(
        extra: {
          'cc.preg.active': true,
          'cc.preg.dueDate': due.toIso8601String(),
        },
      );
      final c = await open();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(goalOf(c), TrackingGoal.pregnancy);
      final state = c.read(pregnancyProvider).requireValue;
      expect(state.dueDate, due);
      expect(state.dating, isNull);
    });

    test('dates can be edited, and survive a restart', () async {
      seed();
      final c = await open();
      final notifier = c.read(pregnancyProvider.notifier);
      await notifier.activate(addCalendarDays(today, 200));
      final transfer = addCalendarDays(today, -30);
      await notifier.activate(
        PregnancyDating.ivfDay5.dueFrom(transfer),
        dating: PregnancyDating.ivfDay5,
        datingDate: transfer,
      );
      final again = await open();
      final state = again.read(pregnancyProvider).requireValue;
      expect(state.dating, PregnancyDating.ivfDay5);
      expect(state.datingDate, transfer);
      expect(state.dueDate, addCalendarDays(transfer, 261));
    });

    test('a birth starts after-birth care and keeps the gap out of cycle '
        'lengths', () async {
      final lmp = addCalendarDays(today, -278);
      seed(
        periods: [
          for (var i = 0; i < 4; i++) period(addCalendarDays(lmp, -28 * i)),
        ],
      );
      final c = await open();
      await c
          .read(pregnancyProvider.notifier)
          .activate(PregnancyDating.lastPeriod.dueFrom(lmp));
      await c.read(pregnancyProvider.notifier).endWithBirth(today);

      expect(c.read(pregnancyProvider).requireValue.isActive, isFalse);
      expect(c.read(postpartumProvider).requireValue!.birth, isTrue);
      expect(c.read(postpartumModeProvider), isTrue);
      expect(c.read(afterBirthHelpProvider), isTrue);
      expect(goalOf(c), TrackingGoal.trackPeriods);
      expect(c.read(estimatePolicyProvider).period, isFalse);

      final before = c.read(cycleTrackerControllerProvider).requireValue;
      final last = before.periods.first;
      expect(last.startDate, lmp);
      expect(last.excludeFromPredictions, isTrue);
      expect(last.predictionExclusionReason, pregnancyExclusionReason);
      expect(
        before.periods.skip(1).any((p) => p.excludeFromPredictions),
        isFalse,
      );

      // The first period brings estimates back, still from 28-day cycles.
      world.now = addCalendarDays(today, 90);
      final later = await open();
      await later
          .read(cycleTrackerControllerProvider.notifier)
          .logPeriodStart(addCalendarDays(today, 88));
      expect(later.read(estimatePolicyProvider).period, isTrue);
      final prediction = later
          .read(cycleTrackerControllerProvider)
          .requireValue
          .prediction!;
      expect(prediction.averageCycleLength, 28);
      expect(prediction.excludedCycles, 1);
    });

    test('a short loss does not become a 60-day cycle', () async {
      final lmp = addCalendarDays(today, -45);
      seed(
        goal: TrackingGoal.tryingToConceive,
        periods: [
          for (var i = 0; i < 5; i++) period(addCalendarDays(lmp, -29 * i)),
        ],
      );
      final c = await open();
      await c
          .read(pregnancyProvider.notifier)
          .activate(PregnancyDating.lastPeriod.dueFrom(lmp));
      await c.read(pregnancyProvider.notifier).endWithoutBirth(today);
      expect(c.read(postpartumProvider).requireValue!.birth, isFalse);
      expect(c.read(postpartumModeProvider), isFalse);
      expect(c.read(afterBirthHelpProvider), isFalse);
      // Not back to conception tips by default.
      expect(goalOf(c), TrackingGoal.trackPeriods);

      world.now = addCalendarDays(today, 20);
      final later = await open();
      await later
          .read(cycleTrackerControllerProvider.notifier)
          .logPeriodStart(addCalendarDays(today, 17));
      final data = later.read(cycleTrackerControllerProvider).requireValue;
      expect(data.prediction!.longestCycle, 29);
    });

    test('a loss cancels appointment reminders and keeps the visits', () async {
      seed();
      final c = await open();
      await c
          .read(pregnancyProvider.notifier)
          .activate(addCalendarDays(today, 200));
      final visits = c.read(appointmentsProvider.notifier);
      await visits.add(
        Appointment(
          id: 'scan',
          title: 'Scan',
          dateTime: addCalendarDays(today, 9),
          reminderMinutes: 1440,
          questions: const ['How long does it take?'],
        ),
      );
      expect(world.reminders.scheduled['scan'], addCalendarDays(today, 8));
      await c.read(pregnancyProvider.notifier).endWithoutBirth(today);
      expect(world.reminders.scheduled, isEmpty);
      final kept = c.read(appointmentsProvider).single;
      expect(kept.reminderMinutes, isNull);
      expect(kept.questions, ['How long does it take?']);
    });

    test('a later pregnancy starts with clean lists', () async {
      seed();
      final c = await open();
      final notifier = c.read(pregnancyProvider.notifier);
      final lists = c.read(pregnancyListsProvider.notifier);
      await notifier.activate(addCalendarDays(today, 200));
      await lists.toggle('todo.book');
      await lists.toggle('pre.folic');
      await lists.add(PregnancyListKind.todo, 'Ask my sister');
      // A mistake is not a new pregnancy.
      await notifier.deactivate();
      await notifier.activate(addCalendarDays(today, 200));
      expect(
        c.read(pregnancyListsProvider).requireValue.done,
        contains('todo.book'),
      );
      await notifier.endWithoutBirth(today);
      await notifier.activate(addCalendarDays(today, 250));
      final after = c.read(pregnancyListsProvider).requireValue;
      expect(after.done, {'pre.folic'});
      expect(after.added.single.text, 'Ask my sister');
    });
  });

  test(
    'the old kick count reads as one dated note and is not deleted',
    () async {
      seed(
        extra: {
          'cc.preg.kicks': 7,
          'cc.preg.kickSession': '2026-12-01T10:00:00.000',
        },
      );
      final c = TestWorld(DateTime(2026, 12, 26)).container();
      final notes = await c.read(movementNotesProvider.future);
      expect(notes.single.text, contains('7 movements'));
      await c.read(movementNotesProvider.notifier).add('Busy after dinner');
      expect(c.read(movementNotesProvider).requireValue, hasLength(2));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('cc.preg.kicks'), 7);
    },
  );

  test(
    'a full appointment list says so instead of dropping the entry',
    () async {
      seed();
      final c = TestWorld(DateTime(2026, 12, 26)).container();
      final notifier = c.read(appointmentsProvider.notifier);
      final visit = Appointment(
        id: '',
        title: 'Visit',
        dateTime: DateTime(2027),
      );
      await notifier.add(visit);
      for (var i = 1; i < AppointmentsNotifier.maxAppointments; i++) {
        await notifier.add(visit.copyWith(id: 'a$i'));
      }
      await expectLater(notifier.add(visit), throwsStateError);
    },
  );
}
