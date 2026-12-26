import 'package:go_router/go_router.dart';

import '../../core/router/app_transitions.dart';
import 'presentation/after_birth_screen.dart';
import 'presentation/baby_movements_screen.dart';
import 'presentation/fertility_chart_screen.dart';
import 'presentation/first_period_screen.dart';
import 'presentation/pregnancy_checklist_screen.dart';
import 'presentation/pregnancy_foods_screen.dart';
import 'presentation/two_week_wait_screen.dart';

/// Paths of the life stage tools. Other screens link here; none of these
/// pages changes the screens that link to them.
abstract final class StageRoutes {
  static const babyMovements = '/baby-movements';
  static const pregnancyChecklist = '/pregnancy-checklist';
  static const pregnancyFoods = '/pregnancy-foods';
  static const fertilityChart = '/fertility-chart';
  static const twoWeekWait = '/two-week-wait';
  static const firstPeriod = '/first-period';
  static const afterBirth = '/after-birth';
}

/// Added to the app router in one line.
final List<RouteBase> stageRoutes = [
  GoRoute(
    path: StageRoutes.babyMovements,
    pageBuilder: (_, __) => pushPage(child: const BabyMovementsScreen()),
  ),
  GoRoute(
    path: StageRoutes.pregnancyChecklist,
    pageBuilder: (_, __) => pushPage(child: const PregnancyChecklistScreen()),
  ),
  GoRoute(
    path: StageRoutes.pregnancyFoods,
    pageBuilder: (_, __) => pushPage(child: const PregnancyFoodsScreen()),
  ),
  GoRoute(
    path: StageRoutes.fertilityChart,
    pageBuilder: (_, __) => pushPage(child: const FertilityChartScreen()),
  ),
  GoRoute(
    path: StageRoutes.twoWeekWait,
    pageBuilder: (_, __) => pushPage(child: const TwoWeekWaitScreen()),
  ),
  GoRoute(
    path: StageRoutes.firstPeriod,
    pageBuilder: (_, __) => pushPage(child: const FirstPeriodScreen()),
  ),
  GoRoute(
    path: StageRoutes.afterBirth,
    pageBuilder: (_, __) => pushPage(child: const AfterBirthScreen()),
  ),
];
