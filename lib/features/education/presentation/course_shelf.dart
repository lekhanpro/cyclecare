import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/utils/calendar_day.dart';
import '../../../widgets/widgets.dart';
import '../../courses/application/courses_controller.dart';
import '../../courses/domain/course.dart';
import '../../courses/domain/course_progress.dart';
import '../../courses/domain/fact_or_myth.dart';
import '../../courses/presentation/course_screen.dart';
import '../../pregnancy/application/pregnancy_controller.dart';
import '../../relax/feature_routes.dart';
import '../../stages/application/first_period_controller.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../../tracking/application/life_stage_provider.dart';
import '../application/library_rules.dart';

/// Courses that speak of sex or of getting pregnant. First period mode says
/// nothing about either.
const Set<CourseId> kNotInFirstPeriodMode = {
  CourseId.understandCycle,
  CourseId.doctorAboutPain,
};

/// The same for the daily card: ovulation, and bleeding after sex.
const Set<String> kFactsNotInFirstPeriodMode = {
  'ovulation-timing',
  'ovulation-day-14',
  'discharge-changes',
  'between-periods',
};

/// Whether it is known where this person is. A pregnancy or a loss that is
/// still being read must not look like neither.
final _stageKnownProvider = Provider<bool>(
  (ref) =>
      ref.watch(cycleTrackerControllerProvider).hasValue &&
      ref.watch(pregnancyProvider).hasValue &&
      ref.watch(postpartumProvider).hasValue &&
      ref.watch(firstPeriodModeProvider).hasValue,
);

/// Whether the page with every course suits now. It does not in first period
/// mode, where [libraryCoursesProvider] still has the ones that do.
final coursePageSuitsProvider = Provider<bool>(
  (ref) =>
      ref.watch(libraryCoursesProvider).isNotEmpty &&
      !ref.watch(firstPeriodModeOnProvider),
);

/// The courses to offer outside their own page, those under way first.
final libraryCoursesProvider = Provider<List<Course>>((ref) {
  if (!ref.watch(_stageKnownProvider)) return const [];
  final first = ref.watch(firstPeriodModeOnProvider);
  final offered = [
    for (final course in ref.watch(offeredCoursesProvider))
      if (!first || !kNotInFirstPeriodMode.contains(course.id)) course,
  ];
  final book = ref.watch(courseProgressProvider).valueOrNull;
  bool going(Course course) => _underWay(course, book?.of(course.id));
  return [...offered.where(going), ...offered.where((c) => !going(c))];
});

/// The ones somebody is in the middle of. Stopped and finished ones are not.
final coursesUnderWayProvider = Provider<List<Course>>((ref) {
  final book = ref.watch(courseProgressProvider).valueOrNull;
  return [
    for (final course in ref.watch(libraryCoursesProvider))
      if (_underWay(course, book?.of(course.id))) course,
  ];
});

bool _underWay(Course course, CourseProgress? progress) =>
    progress != null && progress.following && !_finished(course, progress);

bool _finished(Course course, CourseProgress progress) =>
    progress.ticked.length == course.days.length;

/// Today's fact or myth for the Library. None after a loss: a quiz is not what
/// anybody opens it for then.
final libraryFactProvider = Provider<FactOrMyth?>((ref) {
  if (!ref.watch(_stageKnownProvider) || ref.watch(afterLossProvider)) {
    return null;
  }
  if (!ref.watch(firstPeriodModeOnProvider)) {
    return ref.watch(factOfTheDayProvider);
  }
  return factOfTheDay(
    [
      for (final card in ref.watch(factsProvider))
        if (!kFactsNotInFirstPeriodMode.contains(card.id)) card,
    ],
    calendarDaysBetween(DateTime(2026), ref.watch(todayProvider)),
  );
});

/// The short courses as a shelf of the Library. One that is under way comes
/// first and says where it was left.
class CourseShelf extends ConsumerWidget {
  const CourseShelf({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final courses = ref.watch(libraryCoursesProvider);
    final book =
        ref.watch(courseProgressProvider).valueOrNull ??
        const CourseProgressBook();
    return PictureShelf(
      title: 'Short courses',
      onSeeAll: ref.watch(coursePageSuitsProvider)
          ? () => context.push(coursesPath)
          : null,
      itemCount: courses.length,
      itemBuilder: (context, i) {
        final course = courses[i];
        final progress = book.of(course.id);
        return PictureCard(
          key: ValueKey('library-course-${course.id.key}'),
          eyebrow: _underWay(course, progress)
              ? 'Carry on, day ${progress!.day + 1}'
              : '${course.days.length} small days',
          title: course.title,
          tone: course.tone,
          picture: PaperArt(course.scene, tone: course.tone),
          width: PictureShelf.width,
          height: PictureShelf.height,
          done: progress != null && _finished(course, progress),
          onTap: () => CourseScreen.open(context, course),
        );
      },
    );
  }
}
