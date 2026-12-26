import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/utils/calendar_day.dart';
import '../../education/application/library_rules.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../../tracking/application/life_stage_provider.dart';
import '../../tracking/domain/cycle_models.dart';
import '../domain/course.dart';
import '../domain/course_progress.dart';
import '../domain/course_rules.dart';
import '../domain/fact_or_myth.dart';

/// Who the courses are for, from the goal and the life stage.
final courseAudienceProvider = Provider<CourseAudience>((ref) {
  final goal =
      ref.watch(cycleTrackerControllerProvider).valueOrNull?.preferences.goal ??
      TrackingGoal.trackPeriods;
  final policy = ref.watch(estimatePolicyProvider);
  return CourseAudience(
    goal: goal,
    stage: policy.stage,
    afterLoss: ref.watch(afterLossProvider),
    firstPeriods: policy.firstPeriods,
  );
});

final offeredCoursesProvider = Provider<List<Course>>(
  (ref) => coursesFor(ref.watch(courseAudienceProvider)),
);

/// The fact or myth cards this person may see.
final factsProvider = Provider<List<FactOrMyth>>(
  (ref) {
    final audience = ref.watch(courseAudienceProvider);
    return factsFor(
      cyclic: audience.cyclic,
      firstPeriods: audience.firstPeriods,
    );
  },
);

/// One card a day, the same all day.
final factOfTheDayProvider = Provider<FactOrMyth?>((ref) {
  final today = ref.watch(todayProvider);
  return factOfTheDay(
    ref.watch(factsProvider),
    calendarDaysBetween(DateTime(2026), today),
  );
});

final courseProgressProvider =
    AsyncNotifierProvider<CourseProgressNotifier, CourseProgressBook>(
      CourseProgressNotifier.new,
    );

/// Where someone is in each course. Saved on every change, one write at a
/// time, so two quick taps never undo each other.
class CourseProgressNotifier extends AsyncNotifier<CourseProgressBook> {
  static const storageKey = 'cc.courses.progress.v1';

  Future<void> _pending = Future.value();

  @override
  Future<CourseProgressBook> build() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(storageKey);
    if (raw == null) return const CourseProgressBook();
    try {
      return CourseProgressBook.fromJson(jsonDecode(raw));
    } on FormatException {
      return const CourseProgressBook();
    }
  }

  Future<void> _change(
    CourseProgressBook Function(CourseProgressBook book) change,
  ) {
    final task = _pending.then((_) async {
      final next = change(await future);
      state = AsyncData(next);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(storageKey, jsonEncode(next.toJson()));
    });
    _pending = task.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return task;
  }

  /// Starts [id], or goes on where it was left after a stop.
  Future<void> follow(CourseId id) => _change(
    (book) => book.put(
      id,
      (book.of(id) ?? const CourseProgress()).copyWith(following: true),
    ),
  );

  /// Remembers the place: [day] and its [page].
  Future<void> visit(CourseId id, int day, int page) => _change(
    (book) => book.put(
      id,
      (book.of(id) ?? const CourseProgress()).copyWith(day: day, page: page),
    ),
  );

  Future<void> setTicked(CourseId id, int day, bool ticked) => _change((book) {
    final progress = book.of(id) ?? const CourseProgress();
    return book.put(
      id,
      progress.copyWith(
        ticked: ticked
            ? {...progress.ticked, day}
            : ({...progress.ticked}..remove(day)),
      ),
    );
  });

  /// Leaves "Carry on". The place and ticks are kept for later.
  Future<void> stop(CourseId id) => _change((book) {
    final progress = book.of(id);
    return progress == null
        ? book
        : book.put(id, progress.copyWith(following: false));
  });

  /// Puts back [progress] exactly, to undo [restart].
  Future<void> restore(CourseId id, CourseProgress progress) =>
      _change((book) => book.put(id, progress));

  /// Starts again from day 1, with no ticks.
  Future<void> restart(CourseId id) =>
      _change((book) => book.put(id, const CourseProgress()));
}
