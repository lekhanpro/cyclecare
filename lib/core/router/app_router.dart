import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../providers/app_settings_provider.dart';
import '../../features/app/main_shell.dart';
import '../../features/app/tab_gate.dart';
import '../../features/auth/landing_screen.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/tracking/presentation/home_screen.dart';
import '../../features/tracking/presentation/period_start_prompt.dart';
import '../../features/tracking/presentation/cycle_review_screen.dart';
import '../../features/journal/presentation/journal_screen.dart';
import '../../features/self_care/presentation/self_care_screen.dart';
import '../../features/pregnancy/presentation/contraction_timer_screen.dart';
import '../../features/settings/presentation/csv_export_screen.dart';
import '../../features/tracking/presentation/calendar_screen.dart';
import '../../features/tracking/presentation/log_screen.dart';
import '../../features/tracking/presentation/insights_screen.dart';
import '../../features/pet/pet_screen.dart';
import '../../features/ai/ai_chat_screen.dart';
import '../../features/ai/ai_connection_screen.dart';
import '../../features/modes/mode_screens.dart';
import '../../features/tour/feature_tour.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/birth_control/birth_control_screen.dart';
import '../../features/pregnancy/pregnancy_screen.dart';
import '../../features/pregnancy/presentation/help_screen.dart';
import '../../features/partner/partner_hub_screen.dart';
import '../../features/partner/partner_shell.dart';
import '../../features/partner/safety/partner_gate.dart';
import '../../features/partner/safety/sharing_safely_screen.dart';
import '../../features/partner/application/partner_start.dart';
import '../../features/partner/data/partner_storage.dart';
import '../../features/health/health_screen.dart';
import '../../features/health_connect/presentation/health_connect_screen.dart';
import '../../features/health/presentation/breast_check_screen.dart';
import '../../features/education/education_screen.dart';
import '../../features/health/presentation/medicines_screen.dart';
import '../../features/reminders/reminders_screen.dart';
import '../../features/tracking/presentation/health_report_screen.dart';
import '../../features/period_care/period_care.dart';
import '../../features/splash/splash_screen.dart';
import '../../features/relax/feature_routes.dart';
import '../../features/stages/stage_routes.dart';
import '../../features/system/presentation/breathe_entry.dart';
import '../../features/together/together.dart';
import '../../features/system/presentation/discreet_screen.dart';
import '../../features/system/presentation/widgets_screen.dart';
import '../../features/tracking/application/cycle_tracker_controller.dart';
import '../theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';
import 'app_transitions.dart';
import 'rising_screen.dart';
import '../theme/app_icons.dart';
import '../../features/quick_words/quick_words.dart';
import '../../features/patterns/presentation/pattern_routes.dart';

// ─── Route names ─────────────────────────────────────────────────────────────
class AppRoutes {
  static const splash = '/';
  static const landing = '/landing';
  static const onboarding = '/onboarding';
  static const home = '/home';
  static const calendar = '/calendar';
  static const log = '/log';
  static const insights = '/insights';
  static const pet = '/pet';
  static const aiChat = '/ai-chat';
  static const settings = '/settings';
  static const birthControl = '/birth-control';
  static const pregnancy = '/pregnancy';
  static const pregnancyHelp = '/pregnancy-help';
  static const partner = '/partner';
  static const health = '/health';
  static const education = '/education';
  static const reminders = '/reminders';
  static const medicines = '/medicines';
  static const healthReport = '/health-report';
  static const mode = '/mode';
  static const modeIntroduction = '/mode-introduction';
  static const tour = '/tour';
  static const aiConnection = '/ai-connection';
  static const partnerDashboard = '/partner-dashboard';
  static const partnerSafety = '/partner/safety';
  static const journal = '/journal';
  static const selfCare = '/self-care';
  static const contractions = '/contractions';
  static const cycleReview = '/cycle-review';
  static const csvExport = '/export-csv';
  static const breastCheck = '/breast-check';
  static const periodProducts = '/period-products';
  static const painMap = '/pain-map';
  static const discreet = '/discreet';
  static const widgets = '/widgets';
  static const breathe = '/breathe';
  static const healthConnect = '/health-connect';
}

final _partnerRoleStoreProvider = FutureProvider<SharedPreferences>(
  (_) => SharedPreferences.getInstance());

// ─── Router notifier — drives GoRouter refresh ────────────────────────────────
class _RouterNotifier extends ChangeNotifier {
  _RouterNotifier(this._ref) {
    _ref.listen(_partnerRoleStoreProvider, (_, __) => notifyListeners());
    _ref.listen(appSettingsProvider, (_, __) => notifyListeners());
    _ref.listen<AsyncValue<CycleTrackerState>>(
      cycleTrackerControllerProvider,
      (before, after) {
        // A supporter who has just set up their own tracking opens on it.
        if (before?.valueOrNull?.preferences.onboardingCompleted == false &&
            after.valueOrNull?.preferences.onboardingCompleted == true &&
            _startsAsPartner) {
          setPartnerStart(partner: false);
        }
        notifyListeners();
      },
    );
  }

  final Ref _ref;

  bool get _startsAsPartner =>
      _ref.read(_partnerRoleStoreProvider).valueOrNull
          ?.getBool(PartnerKeys.startAsPartner) ??
      false;

  String? redirect(BuildContext context, GoRouterState state) {
    final tracker = _ref.read(cycleTrackerControllerProvider);
    final data = tracker.valueOrNull;
    final loc = state.matchedLocation;

    // Loading and failure are both unknown startup states. Neither is evidence
    // of a first run, so stay on Splash until real preferences are available.
    // A refresh error that retains previous data can keep the current route.
    if (data == null) {
      return loc == AppRoutes.splash ? null : AppRoutes.splash;
    }
    // Which space to open is not known yet either, nor whether estimates
    // were turned off: until settings load they read as on.
    if (loc == AppRoutes.splash &&
        (_ref.read(_partnerRoleStoreProvider).isLoading ||
            _ref.read(appSettingsProvider).isLoading)) {
      return null;
    }

    final onboarded = data.preferences.onboardingCompleted;
    // These work without tracking, on a partner's phone as well.
    if (loc == AppRoutes.partnerDashboard ||
        loc == AppRoutes.partnerSafety ||
        TogetherPaths.owns(loc)) {
      return null;
    }
    // Onboarding stays reachable: a supporter may start tracking too.
    if (_startsAsPartner &&
        (loc == AppRoutes.splash || loc == AppRoutes.landing)) {
      return AppRoutes.partnerDashboard;
    }
    if (!onboarded) {
      // Note: splash is deliberately NOT allowed here. Once loading finishes,
      // an un-onboarded user sitting on splash must be moved to landing —
      // returning null would leave them on the spinner indefinitely.
      if (loc == AppRoutes.landing ||
          loc == AppRoutes.onboarding) {
        return null;
      }
      return AppRoutes.landing;
    }

    if ([AppRoutes.splash, AppRoutes.landing, AppRoutes.onboarding].contains(loc)) {
      return AppRoutes.home;
    }

    return null;
  }
}

/// The app's router. It differs from [GoRouter] in one thing: the log is not a
/// place, it opens over one. Going to it, from a button, a widget, a reminder
/// or a link, puts it on top of what is in view, once, and closing it lands
/// there again.
class AppRouter extends GoRouter {
  AppRouter({
    required List<RouteBase> routes,
    required GoRouterRedirect redirect,
    super.refreshListenable,
    super.initialLocation,
    super.errorBuilder,
  }) : super.routingConfig(
         routingConfig: ValueNotifier(
           RoutingConfig(routes: routes, redirect: redirect),
         ),
       );

  /// Where nothing can open over: the app is starting or not set up yet.
  static const _before = {
    '',
    AppRoutes.splash,
    AppRoutes.landing,
    AppRoutes.onboarding,
  };

  String get topPath => topPathOf(this);

  @override
  void go(String location, {Object? extra}) {
    if (Uri.parse(location).path != AppRoutes.log) {
      super.go(location, extra: extra);
      return;
    }
    if (_before.contains(topPath)) {
      super.go(AppRoutes.home);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (topPath == AppRoutes.home) push<void>(location, extra: extra);
      });
      return;
    }
    push<void>(location, extra: extra);
  }

  @override
  Future<T?> push<T extends Object?>(String location, {Object? extra}) {
    if (Uri.parse(location).path == AppRoutes.log && topPath == AppRoutes.log) {
      return Future.value();
    }
    return super.push<T>(location, extra: extra);
  }
}

/// The path of the page on top of [router], pushed pages included, which the
/// address go_router reports leaves out.
String topPathOf(GoRouter router) =>
    router.routerDelegate.currentConfiguration.isEmpty
    ? ''
    : router.routerDelegate.state.matchedLocation;

// ─── Router provider ─────────────────────────────────────────────────────────
final appRouterProvider = Provider<GoRouter>((ref) {
  final notifier = _RouterNotifier(ref);

  return AppRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: notifier,
    redirect: notifier.redirect,
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        builder: (_, __) => const SplashScreen(),
      ),
      // Root-level screens fade rather than slide: there is no spatial
      // "back" relationship between landing and onboarding.
      GoRoute(
        path: AppRoutes.landing,
        pageBuilder: (_, __) => fadePage(child: const LandingScreen()),
      ),
      GoRoute(
        path: AppRoutes.onboarding,
        pageBuilder: (_, __) => fadePage(child: const OnboardingScreen()),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => MainShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(
                path: AppRoutes.home,
                builder: (_, route) => PeriodStartActionHandler(
                  action: route.uri.queryParameters['action'],
                  child: const HomeScreen(),
                )),
          ]),
          StatefulShellBranch(preload: TabGate.buildsAhead, routes: [
            GoRoute(
                path: AppRoutes.calendar,
                builder: (_, __) => const TabGate(child: CalendarScreen())),
          ]),
          StatefulShellBranch(preload: TabGate.buildsAhead, routes: [
            GoRoute(
                path: AppRoutes.insights,
                builder: (_, __) => const TabGate(child: InsightsScreen())),
          ]),
          StatefulShellBranch(preload: TabGate.buildsAhead, routes: [
            GoRoute(
                path: AppRoutes.pet,
                builder: (_, __) => const TabGate(child: PetScreen())),
          ]),
        ],
      ),
      // The log opens over the screen in view, not beside it. See [AppRouter].
      GoRoute(
        path: AppRoutes.log,
        pageBuilder: (_, state) => risingScreenPage(
          key: state.pageKey,
          child: LogScreen(section: state.extra as String?),
        ),
      ),
      // Chat interrupts the current task, so it rises like a sheet.
      GoRoute(
        path: AppRoutes.aiChat,
        pageBuilder: (_, __) => modalPage(child: const AIChatScreen()),
      ),
      GoRoute(path: AppRoutes.aiConnection,
        pageBuilder: (_, __) => pushPage(child: const AIConnectionScreen())),
      GoRoute(path: AppRoutes.mode,
        pageBuilder: (_, __) => pushPage(child: const ModeDashboardScreen())),
      GoRoute(path: AppRoutes.modeIntroduction,
        pageBuilder: (_, __) => pushPage(child: const ModeIntroductionScreen())),
      GoRoute(path: AppRoutes.tour,
        pageBuilder: (_, __) => pushPage(child: const FeatureTourScreen())),
      // Everything below is a drill-down from Home or Settings and uses the
      // iOS-style push so the back gesture matches the way it arrived.
      GoRoute(
        path: AppRoutes.settings,
        pageBuilder: (_, __) => pushPage(child: const SettingsScreen()),
      ),
      GoRoute(
        path: AppRoutes.birthControl,
        pageBuilder: (_, __) => pushPage(child: const BirthControlScreen()),
      ),
      GoRoute(
        path: AppRoutes.pregnancy,
        pageBuilder: (_, __) => pushPage(child: const PregnancyScreen()),
      ),
      GoRoute(
        path: AppRoutes.pregnancyHelp,
        pageBuilder: (_, __) => pushPage(child: const PregnancyHelpScreen()),
      ),
      GoRoute(
        path: AppRoutes.partner,
        pageBuilder: (_, __) =>
            pushPage(child: const PartnerGate(child: PartnerHubScreen())),
      ),
      GoRoute(
        path: AppRoutes.partnerSafety,
        pageBuilder: (_, __) => pushPage(child: const SharingSafelyScreen()),
      ),
      // The v1 one-off share screen is part of the partner hub now; old
      // links land there.
      GoRoute(path: '/partner-snapshot',
        pageBuilder: (_, __) =>
            pushPage(child: const PartnerGate(child: PartnerHubScreen()))),
      GoRoute(path: AppRoutes.partnerDashboard,
        pageBuilder: (_, __) =>
            pushPage(child: const PartnerGate(child: PartnerShell()))),
      GoRoute(
        path: AppRoutes.health,
        pageBuilder: (_, __) => pushPage(child: const HealthScreen()),
      ),
      GoRoute(
        path: AppRoutes.healthConnect,
        pageBuilder: (_, __) => pushPage(child: const HealthConnectScreen()),
      ),
      GoRoute(
        path: AppRoutes.education,
        pageBuilder: (_, __) => pushPage(child: const EducationScreen()),
      ),
      GoRoute(
        path: AppRoutes.reminders,
        pageBuilder: (_, __) => pushPage(child: const RemindersScreen()),
      ),
      GoRoute(
        path: AppRoutes.medicines,
        pageBuilder: (_, __) => pushPage(child: const MedicinesScreen()),
      ),
      GoRoute(
        path: AppRoutes.healthReport,
        pageBuilder: (_, __) => pushPage(child: const HealthReportScreen()),
      ),
      GoRoute(
        path: AppRoutes.journal,
        pageBuilder: (_, __) => pushPage(child: const JournalScreen()),
      ),
      GoRoute(
        path: AppRoutes.selfCare,
        pageBuilder: (_, __) => pushPage(child: const SelfCareScreen()),
      ),
      GoRoute(
        path: AppRoutes.contractions,
        pageBuilder: (_, __) => pushPage(child: const ContractionTimerScreen()),
      ),
      GoRoute(
        path: AppRoutes.cycleReview,
        pageBuilder: (_, __) => pushPage(child: const CycleReviewScreen()),
      ),
      GoRoute(
        path: AppRoutes.csvExport,
        pageBuilder: (_, __) => pushPage(child: const CsvExportScreen()),
      ),
      GoRoute(path: AppRoutes.breastCheck, pageBuilder: (_, __) => pushPage(child: const BreastCheckScreen())),
      GoRoute(path: QuickWordsScreen.route, pageBuilder: (_, state) => pushPage(
        child: QuickWordsScreen(day: DateTime.tryParse(state.uri.queryParameters['day'] ?? '')))),
      ...relaxAndCourseRoutes,
      ...patternRoutes,
      ...stageRoutes,
      ...togetherRoutes,
      GoRoute(path: AppRoutes.periodProducts, pageBuilder: (_, __) => pushPage(child: const PeriodProductsScreen())),
      GoRoute(path: AppRoutes.painMap, pageBuilder: (_, __) => pushPage(child: const PainMapScreen())),
      GoRoute(path: AppRoutes.discreet, pageBuilder: (_, __) => pushPage(child: const DiscreetScreen())),
      GoRoute(path: AppRoutes.widgets, pageBuilder: (_, __) => pushPage(child: const WidgetsScreen())),
      GoRoute(path: AppRoutes.breathe, pageBuilder: (_, __) => pushPage(child: const BreatheEntry())),
    ],
    errorBuilder: (context, state) => Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final gutter = AppLayout.pageGutterFor(constraints.maxWidth);
            return SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: gutter,
                vertical: AppSpacing.xxl,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - AppSpacing.xxl * 2)
                      .clamp(0.0, double.infinity),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: AppLayout.maxContentWidth,
                    ),
                    child: EmptyState(
                      icon: AppIcons.exploreOff,
                      title: 'We could not open that page',
                      message: 'The link may be old or incomplete. Return to '
                          'CycleCare to keep using your saved data.',
                      actionLabel: 'Back to CycleCare',
                      onAction: () => context.go(AppRoutes.home),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    ),
  );
});
