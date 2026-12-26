import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../pregnancy/application/pregnancy_controller.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../../tracking/application/life_stage_provider.dart';
import '../../tracking/domain/cycle_models.dart';
import '../../tracking/domain/life_stage.dart';
import '../domain/may_be_pregnant.dart';
import '../domain/urgent_advice.dart';
import '../presentation/urgent_advice_card.dart'
    show dismissedAdviceProvider, DismissedAdviceNotifier;

/// Whether someone may be pregnant on a day, for urgent advice. The one
/// answer every screen that records bleeding, pain or a symptom uses.
///
/// A followed pregnancy or the pregnancy goal, or a positive test in the
/// [positiveTestCountsDays] before the day, in any goal and whether or not
/// its card was put away with "Not now".
final mayBePregnantProvider = Provider<bool Function(DateTime day)>((ref) {
  final pregnant =
      (ref.watch(pregnancyProvider).valueOrNull?.isActive ?? false) ||
      ref.watch(estimatePolicyProvider).stage == LifeStage.pregnant;
  final logs =
      ref.watch(cycleTrackerControllerProvider).valueOrNull?.logs ?? const [];
  final tests = positiveTestDays(logs);
  final ended = ref.watch(postpartumProvider).valueOrNull?.since;
  return (day) => mayBePregnantOn(
    day,
    pregnant: pregnant,
    positiveTests: tests,
    endedOn: ended,
  );
});

/// The advice to show for [log], or null when there is none or it was
/// closed for that day. Every place that shows advice for a saved day comes
/// through here, so they all agree.
UrgentAdvice? shownUrgentAdvice(
  WidgetRef ref,
  DailyLog? log, {
  bool pregnant = false,
}) {
  if (log == null) return null;
  final advice = urgentAdviceFor(
    log,
    pregnant: pregnant || ref.watch(mayBePregnantProvider)(log.date),
  );
  if (advice == null) return null;
  final closed = ref
      .watch(dismissedAdviceProvider)
      .contains(DismissedAdviceNotifier.id(log.date, advice.reason));
  return closed ? null : advice;
}
