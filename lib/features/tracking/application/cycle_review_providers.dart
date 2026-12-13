import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../birth_control/application/birth_control_controller.dart';
import '../../pregnancy/pregnancy_screen.dart' show pregnancyProvider;
import '../domain/cycle_deviations.dart';
import '../domain/cycle_models.dart';
import '../domain/cycle_story.dart';
import 'cycle_tracker_controller.dart';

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
  final method = ref.watch(birthControlProvider).valueOrNull?.method;
  if (method != null && method.hormoneTag == 'Hormonal') {
    return DeviationSuppression.hormonalContraception;
  }
  return DeviationSuppression.none;
});

/// The four record checks over everything recorded up to today.
final cycleDeviationReportProvider = Provider<CycleDeviationReport?>((ref) {
  final tracker = ref.watch(cycleTrackerControllerProvider).valueOrNull;
  if (tracker == null) return null;
  return detectCycleDeviations(
    periods: tracker.periods,
    logs: tracker.logs,
    suppression: ref.watch(deviationSuppressionProvider),
  );
});

/// The last twelve months, summarised from records only.
final cycleStoryProvider = Provider<CycleStory?>((ref) {
  final tracker = ref.watch(cycleTrackerControllerProvider).valueOrNull;
  if (tracker == null) return null;
  return buildCycleStory(
    periods: tracker.periods,
    logs: tracker.logs,
    preferences: tracker.preferences,
  );
});
