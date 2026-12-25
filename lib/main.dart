import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/data/latest.dart' as tz;

import 'core/platform/launch_route_bridge.dart';
import 'core/services/notification_service.dart';
import 'features/app/cyclecare_app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Timezone data for local notifications
  tz.initializeTimeZones();

  // Portrait only
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // Transparent status bar
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );

  // Registers the native route handler and reads the widget/shortcut intent
  // that launched the app. Routes only wait here; LaunchRouteListener opens
  // them after the app lock and onboarding.
  unawaited(LaunchRouteBridge.instance.start());

  runApp(
    const ProviderScope(
      child: CycleCareApp(),
    ),
  );

  // Local notifications start after runApp and are never awaited here, so a
  // slow plugin cannot leave the user looking at a blank window.
  unawaited(_initLocalNotifications());
}

Future<void> _initLocalNotifications() async {
  final notifications = NotificationService();
  try {
    await notifications.initialize();
  } catch (_) {}
  // A reminder tapped while the app was closed launches it; open the screen
  // the reminder is about once the app is unlocked. Never throws.
  LaunchRouteBridge.instance.offerUri(
    await notifications.launchUriFromAppLaunch(),
  );
}
