import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/platform/hand_out.dart';
import '../../core/providers/app_settings_provider.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/glass.dart';
import '../../widgets/liquid_backdrop.dart';
import '../../widgets/refractive_pane.dart';
import '../tracking/application/cycle_tracker_controller.dart';
import 'app_lock_screen.dart';
import 'unsaved_frame.dart';
import 'web_notices.dart';
import 'web/look_around_frame.dart';
import '../health_connect/application/health_connect_controller.dart';
import '../reminders/application/reminders_controller.dart';
import '../tour/feature_tour.dart';
import '../partner/application/partner_live_controller.dart';
import '../widgets/presentation/home_widget_sync.dart';
import '../../core/platform/launch_route_listener.dart';
import '../../core/platform/privacy_screen_sync.dart';
import '../../core/platform/web_frame.dart';

class CycleCareApp extends ConsumerWidget {
  const CycleCareApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    LensProgram.ensureLoaded();
    ref.watch(remindersControllerProvider);
    ref.watch(healthConnectLifecycleProvider);
    final router = ref.watch(appRouterProvider);
    HandOut.navigator = router.routerDelegate.navigatorKey;
    webCanGoBack = router.canPop;
    final settingsState = ref.watch(appSettingsProvider);
    final settings = settingsState.settings;
    final trackerState = ref.watch(cycleTrackerControllerProvider);
    final glassTier = ref.watch(glassQualityProvider.select((q) => q.tier));
    final startupReady =
        settingsState.valueOrNull != null && trackerState.valueOrNull != null;

    return MaterialApp.router(
      title: 'CycleCare',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(settings.palette.seed),
      darkTheme: AppTheme.dark(settings.palette.seed),
      themeMode: settings.themeMode,
      routerConfig: router,
      builder: (context, child) {
        final media = MediaQuery.maybeOf(context);
        final platformReduced = media?.disableAnimations ?? true;
        final reduced =
            !startupReady ||
            switch (settings.motionPreference) {
              AppMotionPreference.system => platformReduced,
              AppMotionPreference.play => false,
              AppMotionPreference.pause => true,
            };

        Widget app = MotionScope(
          reduced: reduced,
          // Settings > Reduce transparency (or the platform's high-contrast
          // setting) makes every surface opaque, whatever tier this phone
          // draws glass at.
          child: GlassPreferences(
            reduceTransparency: settings.reduceTransparency,
            tier: glassTier,
            // The unscoped root backdrop sits behind the navigator, so the
            // lock screen and anything drawn outside a route still stand on
            // the ambient wallpaper. Each route paints (and scopes) its own.
            child: LiquidBackdrop(
              establishScope: false,
              // Platform links: Privacy mode -> FLAG_SECURE, the Android home
              // screen widgets' snapshot, and widget/shortcut/notification
              // routes (opened only after onboarding; the lock screen still
              // covers whatever route is underneath until it is unlocked).
              child: PrivacyScreenSync(
                child: HomeWidgetSync(
                  child: LaunchRouteListener(
                    router: router,
                    child: AppLockScreen(
                      child: WebNotices(
                        router: router,
                        child: PartnerSyncBoundary(
                          child: FeatureTourHost(
                            router: router,
                            child: child ?? const SizedBox.shrink(),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        // Always there: with it only sometimes, switching motion built everything
        // below anew and threw the open settings page away. It reads the insets
        // where it stands, inside the SafeArea below, which has used up the
        // sides already.
        final content = app;
        app = Builder(
          builder: (context) => MediaQuery(
            data:
                MediaQuery.maybeOf(context)?.copyWith(
                  disableAnimations: reduced,
                ) ??
                MediaQueryData(disableAnimations: reduced),
            child: content,
          ),
        );
        // One horizontal viewport contract for every route, including pushed
        // settings/readers and dialogs. SafeArea removes the consumed insets
        // from descendants, so page gutters cannot count a cutout twice.
        return SafeArea(
          top: false,
          bottom: false,
          child: SizedBox.expand(
            key: const ValueKey('app-safe-viewport'),
            child: UnsavedFrame(
              navigator: router.routerDelegate.navigatorKey,
              child: LookAroundFrame(child: app),
            ),
          ),
        );
      },
    );
  }
}
