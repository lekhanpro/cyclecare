import 'package:go_router/go_router.dart';

import '../../core/router/app_transitions.dart';
import '../courses/presentation/courses_screen.dart';
import 'presentation/relax_screen.dart';

/// The Relax hub.
const String relaxPath = '/relax';

/// Short courses, with fact or myth inside.
const String coursesPath = '/courses';

/// Routes of Relax and Courses, spread into the app's routes in
/// `core/router/app_router.dart` with one line, so that shared file barely
/// changes.
final List<RouteBase> relaxAndCourseRoutes = [
  GoRoute(
    path: relaxPath,
    pageBuilder: (_, __) => pushPage(child: const RelaxScreen()),
  ),
  GoRoute(
    path: coursesPath,
    pageBuilder: (_, __) => pushPage(child: const CoursesScreen()),
  ),
];
