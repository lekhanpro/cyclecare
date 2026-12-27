import '../../tracking/domain/cycle_models.dart';
import '../../tracking/domain/life_stage.dart';
import 'course.dart';
import 'course_catalog.dart';

/// Where someone is, as far as courses are concerned.
class CourseAudience {
  const CourseAudience({
    required this.goal,
    required this.stage,
    required this.afterLoss,
  });

  final TrackingGoal goal;
  final LifeStage stage;

  /// A pregnancy ended without a birth and no period has been recorded since.
  final bool afterLoss;

  /// Whether anything about periods or the cycle may be shown at all.
  bool get cyclic =>
      !afterLoss &&
      stage != LifeStage.pregnant &&
      stage != LifeStage.postpartum &&
      goal != TrackingGoal.pregnancy;
}

/// The courses to offer, most useful first.
///
/// Nothing cyclic in pregnancy, after a birth or after a loss: every course is
/// about periods, so none is offered then. In perimenopause "Understand your
/// cycle" is left out, because its typical cycle lengths would mislead while
/// cycles change. Otherwise the goal only sets the order.
List<Course> coursesFor(CourseAudience audience) {
  if (!audience.cyclic) return const [];
  final order = switch (audience.goal) {
    TrackingGoal.symptomWellness => const [
      CourseId.easierPeriods,
      CourseId.moodsBeforePeriod,
      CourseId.sleepBeforePeriod,
      CourseId.doctorAboutPain,
      CourseId.eatingAndIron,
      CourseId.understandCycle,
    ],
    TrackingGoal.tryingToConceive => const [
      CourseId.understandCycle,
      CourseId.eatingAndIron,
      CourseId.sleepBeforePeriod,
      CourseId.moodsBeforePeriod,
      CourseId.doctorAboutPain,
      CourseId.easierPeriods,
    ],
    TrackingGoal.perimenopause => const [
      CourseId.sleepBeforePeriod,
      CourseId.moodsBeforePeriod,
      CourseId.doctorAboutPain,
      CourseId.eatingAndIron,
      CourseId.easierPeriods,
    ],
    _ => const [
      CourseId.understandCycle,
      CourseId.easierPeriods,
      CourseId.moodsBeforePeriod,
      CourseId.sleepBeforePeriod,
      CourseId.eatingAndIron,
      CourseId.doctorAboutPain,
    ],
  };
  return [for (final id in order) courseOf(id)];
}
