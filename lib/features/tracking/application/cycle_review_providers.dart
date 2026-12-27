import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/calendar_day.dart';
import '../../birth_control/application/birth_control_controller.dart';
import '../../pregnancy/pregnancy_screen.dart' show pregnancyProvider;
import '../domain/cycle_deviations.dart';
import '../domain/cycle_models.dart';
import '../domain/cycle_story.dart';
import '../domain/logging_catalog_groups.dart';
import 'cycle_tracker_controller.dart';
import 'life_stage_provider.dart';
import 'log_preferences_controller.dart';

/// Why deviation checks are paused right now, if they are.
///
/// Bleeding patterns are expected to differ during pregnancy and on hormonal
/// contraception, so the checks say they are paused rather than reporting a
/// pattern that has an expected explanation.
final deviationSuppressionProvider = Provider<DeviationSuppression>((ref) {
  final goal = ref
      .watch(cycleTrackerControllerProvider)
      .valueOrNull
      ?.preferences
      .goal;
  final pregnancy = ref.watch(pregnancyProvider).valueOrNull;
  if (goal == TrackingGoal.pregnancy || (pregnancy?.isActive ?? false)) {
    return DeviationSuppression.pregnancy;
  }
  final tracker = ref.watch(cycleTrackerControllerProvider).valueOrNull;
  final postpartum = ref.watch(postpartumProvider).valueOrNull;
  if (postpartum != null &&
      !(tracker?.periods.any((p) => p.startDate.isAfter(postpartum.since)) ??
          false)) {
    return DeviationSuppression.postpartum;
  }
  final method = ref.watch(birthControlProvider).valueOrNull?.method;
  if (method != null && method.hormoneTag == 'Hormonal') {
    return DeviationSuppression.hormonalContraception;
  }
  return DeviationSuppression.none;
});

/// Every record check over everything recorded up to today.
final cycleDeviationReportProvider = Provider<CycleDeviationReport?>((ref) {
  final tracker = ref.watch(cycleTrackerControllerProvider).valueOrNull;
  if (tracker == null) return null;
  return detectCycleDeviations(
    // Bleeds that began on hormonal contraception are not evidence about
    // natural cycles, after it was stopped too.
    periods: [
      for (final event in tracker.periods)
        tracker.context.onHormones(calendarDay(event.startDate))
            ? event.copyWith(excludeFromPredictions: true)
            : event,
    ],
    logs: tracker.logs,
    referenceDate: tracker.today,
    suppression: ref.watch(deviationSuppressionProvider),
    age: tracker.preferences.profileBirthYear == null
        ? null
        : tracker.today.year - tracker.preferences.profileBirthYear!,
  );
});

/// The last twelve months, summarised from records only. The person's own
/// tags are left out while private sections are hidden.
final cycleStoryProvider = Provider<CycleStory?>((ref) {
  final tracker = ref.watch(cycleTrackerControllerProvider).valueOrNull;
  if (tracker == null) return null;
  return buildCycleStory(
    periods: tracker.periods,
    logs: visibleLogs(
      tracker.logs,
      hidePrivate: ref.watch(logPrivacyProvider),
    ),
    preferences: tracker.preferences,
  );
});
