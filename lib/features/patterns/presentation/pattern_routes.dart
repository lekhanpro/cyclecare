import 'package:go_router/go_router.dart';

import '../../../core/router/app_transitions.dart';
import 'compare_cycles_screen.dart';
import 'patterns_screen.dart';
import 'your_year_screen.dart';

/// The three insight pages. Added to the app's router in one line.
abstract final class PatternRoutes {
  static const patterns = '/patterns';
  static const compareCycles = '/compare-cycles';
  static const yourYear = '/your-year';
}

final List<RouteBase> patternRoutes = [
  GoRoute(
    path: PatternRoutes.patterns,
    pageBuilder: (_, __) => pushPage(child: const PatternsScreen()),
  ),
  GoRoute(
    path: PatternRoutes.compareCycles,
    pageBuilder: (_, __) => pushPage(child: const CompareCyclesScreen()),
  ),
  GoRoute(path: PatternRoutes.yourYear, pageBuilder: (_, __) => yourYearPage()),
];
