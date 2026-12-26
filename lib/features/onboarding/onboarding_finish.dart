import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/providers/app_settings_provider.dart';
import '../../core/providers/today_provider.dart';
import '../../core/utils/calendar_day.dart';
import '../birth_control/application/birth_control_controller.dart';
import '../birth_control/domain/birth_control_method.dart';
import '../health/application/health_controller.dart';
import '../pet/pet_models.dart';
import '../pregnancy/application/postpartum_records_controller.dart';
import '../pregnancy/pregnancy_screen.dart' show pregnancyProvider;
import '../stages/application/first_period_controller.dart';
import '../tour/contextual_tips.dart';
import '../tracking/application/cycle_tracker_controller.dart';
import '../tracking/application/life_stage_provider.dart';
import 'companion_choice.dart';
import 'onboarding_answers.dart';

/// What the person asked to be reminded about.
typedef OnboardingReminders = ({bool period, bool pill, bool checkIn});

/// Saves first run.
///
/// Everything that changes an estimate is written before the period dates, and
/// the "finished" flag comes last. Home therefore never shows an estimate the
/// answers ruled out, and a failure half way leaves first run open so it can
/// simply be tried again. Nothing already recorded is removed or replaced.
Future<void> finishOnboarding(
  ProviderContainer container,
  OnboardingAnswers answers, {
  required OnboardingReminders reminders,
  required PetType? companion,
}) async {
  final settings = container.read(appSettingsProvider.notifier);
  await container.read(appSettingsProvider.future);
  await settings.setPredictPeriods(answers.predict);

  if (answers.method != BirthControlMethod.none) {
    await container.read(birthControlProvider.future);
    await container
        .read(birthControlProvider.notifier)
        .setMethod(answers.method);
  }
  if (answers.pcos) await _addCondition(container, 'pcos');
  if (answers.perimenopause) await _addCondition(container, 'perimenopause');

  final today = container.read(todayProvider);
  final firstPeriods = container.read(firstPeriodModeProvider.notifier);
  if (answers.firstPeriods) {
    await firstPeriods.turnOn(today: today);
  } else if ((await container.read(firstPeriodModeProvider.future)).on) {
    await firstPeriods.turnOff();
  }
  if (answers.recent != RecentPregnancy.none) {
    await container.read(postpartumProvider.future);
    // Bleeding a file brought in is in the records already. Unless the person
    // called it a period, it does not end the pause.
    final asked = answers.periodsReturned
        ? const <DateTime>{}
        : answers.bleedsToAskAbout.toSet();
    final periods = (await container.read(
      cycleTrackerControllerProvider.future,
    )).periods;
    await container
        .read(postpartumProvider.notifier)
        .begin(
          answers.recentDate ?? today,
          birth: answers.recent == RecentPregnancy.birth,
          notReturns: {
            for (final period in periods)
              if (asked.contains(calendarDay(period.startDate))) period.id,
          },
        );
    if (answers.recent == RecentPregnancy.birth && answers.recentDate != null) {
      // The year after a birth, with its warning signs and tools, is counted
      // from this record, as when a pregnancy tracked here ends in one.
      // The page asks for a rough day; a birth date is never made up.
      final day = calendarDay(answers.recentDate!);
      final records = await container.read(postpartumRecordsProvider.future);
      if (records.birth != day) {
        await container
            .read(postpartumRecordsProvider.notifier)
            .startAfterBirth(day);
      }
    }
  }
  if (answers.isPregnant && answers.dueDate != null) {
    await container.read(pregnancyProvider.future);
    await container.read(pregnancyProvider.notifier).activate(answers.dueDate!);
  }
  await saveCompanionChoice(container.read, companion);
  await container.read(contextualTipsProvider.notifier).restart();

  final tracker = container.read(cycleTrackerControllerProvider.notifier);
  final recorded = (await container.read(
    cycleTrackerControllerProvider.future,
  )).periods.map((p) => calendarDay(p.startDate)).toSet();
  final starts = answers.startsNewestFirst;
  // Oldest first, so each new start closes the cycle before it.
  for (final start in starts.reversed) {
    if (!recorded.contains(start)) await tracker.logPeriodStart(start);
  }
  final base = const OnboardingAnswers().preferencesFrom(
    (await container.read(cycleTrackerControllerProvider.future)).preferences,
  );
  await tracker.completeOnboarding(
    lastPeriodStart: starts.firstOrNull,
    cycleLength: answers.cycleLength ?? base.averageCycleLength,
    periodLength: answers.periodLength ?? base.averagePeriodLength,
    goal: answers.effectiveGoal,
    profileBirthYear: answers.birthYear,
    periodReminderEnabled: reminders.period,
    pillReminderEnabled: reminders.pill,
    dailyLogReminderEnabled: reminders.checkIn,
  );
  // Saving a start moves the shared selected day there; Log must open today.
  await tracker.selectDate(today);
}

Future<void> _addCondition(ProviderContainer container, String id) async {
  final conditions = container.read(myConditionsProvider.notifier);
  // The list loads in the background and an early write would replace it.
  await SharedPreferences.getInstance();
  await Future<void>.delayed(Duration.zero);
  if (!conditions.has(id)) await conditions.toggle(id);
}
