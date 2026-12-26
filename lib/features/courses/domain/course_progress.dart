import 'course.dart';
import 'course_catalog.dart';

/// Where someone is in one course. No dates, no streak: only the day they
/// were on, the page of it, and which small activities they ticked.
class CourseProgress {
  const CourseProgress({
    this.day = 0,
    this.page = 0,
    this.ticked = const {},
    this.following = true,
  });

  /// The day last opened, from 0.
  final int day;

  /// The page of [day] last seen, from 0.
  final int page;

  /// Days whose activity is ticked.
  final Set<int> ticked;

  /// False after "Stop": the place is kept, and the course leaves "Carry on".
  final bool following;

  CourseProgress copyWith({
    int? day,
    int? page,
    Set<int>? ticked,
    bool? following,
  }) => CourseProgress(
    day: day ?? this.day,
    page: page ?? this.page,
    ticked: ticked ?? this.ticked,
    following: following ?? this.following,
  );

  Map<String, Object> toJson() => {
    'day': day,
    'page': page,
    'ticked': (ticked.toList()..sort()),
    'following': following,
  };

  /// Reads what [toJson] wrote for [course], keeping every number inside it.
  static CourseProgress? fromJson(Object? json, Course course) {
    if (json is! Map) return null;
    int index(Object? value, int length) =>
        value is int ? value.clamp(0, length - 1) : 0;
    final day = index(json['day'], course.days.length);
    final ticked = json['ticked'];
    return CourseProgress(
      day: day,
      page: index(json['page'], course.days[day].pages.length + 1),
      ticked: {
        if (ticked is List)
          for (final value in ticked)
            if (value is int && value >= 0 && value < course.days.length) value,
      },
      following: json['following'] != false,
    );
  }
}

/// Progress in every course started, by course.
class CourseProgressBook {
  const CourseProgressBook([this.courses = const {}]);

  final Map<CourseId, CourseProgress> courses;

  CourseProgress? of(CourseId id) => courses[id];

  CourseProgressBook put(CourseId id, CourseProgress progress) =>
      CourseProgressBook({...courses, id: progress});

  CourseProgressBook remove(CourseId id) =>
      CourseProgressBook({...courses}..remove(id));

  Map<String, Object> toJson() => {
    for (final MapEntry(:key, :value) in courses.entries)
      key.key: value.toJson(),
  };

  /// Unknown courses and damaged entries are left out; the rest open.
  static CourseProgressBook fromJson(Object? json) {
    if (json is! Map) return const CourseProgressBook();
    final courses = <CourseId, CourseProgress>{};
    for (final MapEntry(:key, :value) in json.entries) {
      final id = CourseId.byKey(key as String?);
      if (id == null) continue;
      final progress = CourseProgress.fromJson(value, courseOf(id));
      if (progress != null) courses[id] = progress;
    }
    return CourseProgressBook(courses);
  }
}
