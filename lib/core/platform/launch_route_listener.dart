import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/tracking/application/cycle_tracker_controller.dart';
import '../providers/today_provider.dart';
import '../router/app_router.dart';
import 'launch_route_bridge.dart';

/// What to do with a waiting launch route right now.
enum LaunchNavigation {
  /// The app is still starting, or on a first-run screen. Keep the route.
  wait,

  /// Onboarding is not finished. Opening a screen now would skip it, and
  /// holding the route would ambush the person after onboarding. Discard it.
  drop,

  /// A tab of the main shell: replace the location.
  go,

  /// A drill-down screen, or the log: open it over the current location.
  push,

  /// Already showing that screen.
  stay,
}

/// Locations a launch route must not interrupt.
const Set<String> _transientLocations = {
  '',
  AppRoutes.splash,
  AppRoutes.landing,
  AppRoutes.onboarding,
  AppRoutes.modeIntroduction,
  AppRoutes.tour,
};

/// Tabs of the main shell, reached with `go` rather than `push`.
const Set<String> _shellLocations = {
  AppRoutes.home,
  AppRoutes.calendar,
  AppRoutes.insights,
  AppRoutes.pet,
};

/// Pure decision for [LaunchRouteListener], kept apart so it can be tested
/// without a router.
LaunchNavigation decideLaunchNavigation({
  required String route,
  required bool trackerReady,
  required bool onboarded,
  required String currentLocation,
}) {
  if (!trackerReady) return LaunchNavigation.wait;
  if (!onboarded) return LaunchNavigation.drop;
  final current = Uri.tryParse(currentLocation)?.path ?? '';
  if (_transientLocations.contains(current)) return LaunchNavigation.wait;
  final target = Uri.parse(route).path;
  if (_shellLocations.contains(target)) return LaunchNavigation.go;
  if (current == target) return LaunchNavigation.stay;
  return LaunchNavigation.push;
}

/// Opens routes from widgets, launcher shortcuts and notifications.
///
/// It may navigate while the app lock is up. The lock covers every route, so
/// the screen a widget or notification asked for is ready underneath and seen
/// only after unlocking.
///
/// It waits for the tracker to load and for first-run screens to finish,
/// and discards routes when onboarding is incomplete, so a shortcut can never
/// skip onboarding. Every route has already passed the allow-list in
/// `launch_routes.dart`. Renders [child] unchanged.
class LaunchRouteListener extends ConsumerStatefulWidget {
  const LaunchRouteListener({
    super.key,
    required this.child,
    this.bridge,
    this.router,
  });

  final Widget child;

  /// Defaults to [LaunchRouteBridge.instance].
  final LaunchRouteBridge? bridge;

  /// Defaults to the app's router from [appRouterProvider].
  final GoRouter? router;

  @override
  ConsumerState<LaunchRouteListener> createState() =>
      _LaunchRouteListenerState();
}

class _LaunchRouteListenerState extends ConsumerState<LaunchRouteListener> {
  late final LaunchRouteBridge _bridge;
  late final GoRouter _router;
  bool _scheduled = false;

  @override
  void initState() {
    super.initState();
    _bridge = widget.bridge ?? LaunchRouteBridge.instance;
    _router = widget.router ?? ref.read(appRouterProvider);
    _bridge.addListener(_schedule);
    _router.routerDelegate.addListener(_schedule);
    ref.listenManual(cycleTrackerControllerProvider, (_, __) => _schedule());
    // Idempotent: registers the native handler and reads the launch intent
    // once per process, however often the lock remounts this widget.
    _bridge.start();
    _schedule();
  }

  @override
  void dispose() {
    _bridge.removeListener(_schedule);
    _router.routerDelegate.removeListener(_schedule);
    super.dispose();
  }

  /// Navigation waits for the end of the frame: listeners can fire while the
  /// router or the tree is mid-build.
  void _schedule() {
    if (_scheduled || !mounted) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      _deliver();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _deliver() {
    if (!mounted) return;
    final route = _bridge.pending;
    if (route == null) return;
    final tracker = ref.read(cycleTrackerControllerProvider).valueOrNull;
    final decision = decideLaunchNavigation(
      route: route,
      trackerReady: tracker != null,
      onboarded: tracker?.preferences.onboardingCompleted ?? false,
      currentLocation: topPathOf(_router),
    );
    // Opened from outside, the log is for today, whatever day was last seen.
    if (route == AppRoutes.log &&
        (decision == LaunchNavigation.push ||
            decision == LaunchNavigation.stay)) {
      ref
          .read(cycleTrackerControllerProvider.notifier)
          .selectDate(ref.read(todayProvider));
    }
    switch (decision) {
      case LaunchNavigation.wait:
        return;
      case LaunchNavigation.drop:
      case LaunchNavigation.stay:
        _bridge.take();
      case LaunchNavigation.go:
        _bridge.take();
        _router.go(route);
      case LaunchNavigation.push:
        _bridge.take();
        _router.push(route);
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
