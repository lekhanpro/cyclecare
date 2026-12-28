import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/platform/app_restart.dart';
import 'core/platform/launch_route_bridge.dart';
import 'core/platform/reader_fields.dart';
import 'core/platform/system_appearance_sync.dart';
import 'core/platform/web_frame.dart';
import 'core/platform/web_releases.dart';
import 'core/services/notification_service.dart';
import 'core/services/security_service.dart';
import 'core/storage/encrypted_preferences_store.dart';
import 'core/storage/erase_hooks.dart';
import 'core/storage/erase_service.dart';
import 'core/storage/secure_preferences.dart';
import 'core/storage/web/open_web_host.dart';
import 'core/storage/web/web_host.dart';
import 'core/storage/web/web_records.dart';
import 'features/app/cyclecare_app.dart';
import 'features/app/storage_recovery_screen.dart';
import 'features/app/web/web_start.dart';
import 'features/partner/application/partner_erase.dart';
import 'features/settings/application/backup_transport.dart';
import 'features/settings/application/full_backup_service.dart';
import 'features/system/application/look_controller.dart';

Future<void> main() async {
  startWebFrame();
  WidgetsFlutterBinding.ensureInitialized();
  watchReaderFields();

  // Portrait only. Not awaited: it is on its way to Android long before the
  // records are open, and the first frame waits for those.
  unawaited(
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]),
  );

  // Android 15 and later always draw behind the system bars. Asking for it
  // makes older versions look the same.
  unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));

  // Registers the native route handler and reads the widget/shortcut intent
  // that launched the app. Routes only wait here; LaunchRouteListener opens
  // them after onboarding, and the app lock covers them until it is unlocked.
  unawaited(LaunchRouteBridge.instance.start());

  // Ends partner connections on the server while the credentials still exist.
  EraseHooks.register('Partner connections', erasePartnerData);

  // In a browser something may have to happen before the records can open:
  // the home screen, a passphrase, another tab.
  if (openWebHost() case final host?) return _runOnWeb(host);

  // Before the first frame: every screen reads its settings from here, so
  // waiting now is what avoids a flash of the wrong theme.
  var problem = await _openStorage();

  // Which icon and name the app has. Notifications carry them.
  await loadCurrentLook();

  runApp(
    AppRestart(
      builder: (context) {
        if (problem case final blocked?) {
          return StorageRecoveryApp(
            problem: blocked,
            onOpened: (opening) async {
              problem = null;
              if (opening is StoreOpened && opening.brandNew) {
                await _forgetOldPin();
              }
              await _settleStorage();
              if (context.mounted) AppRestart.of(context);
            },
          );
        }
        return const ProviderScope(
          child: SystemAppearanceSync(child: CycleCareApp()),
        );
      },
    ),
  );

  // Local notifications start after runApp and are never awaited here, so a
  // slow plugin cannot leave the user looking at a blank window.
  unawaited(_initLocalNotifications());
  unawaited(BackupTransport.deleteLeftovers());
}

void _runOnWeb(WebHost host) {
  final records = WebRecords(host)..install();
  runApp(
    WebFrame(
      child: AppRestart(
        builder: (_) => WebStart(
          records: records,
          settle: ({required brandNew}) async {
            if (brandNew) await _forgetOldPin();
            await _settleStorage();
            await loadCurrentLook();
          },
          app: (_) => const ProviderScope(
            child: SystemAppearanceSync(child: CycleCareApp()),
          ),
        ),
      ),
    ),
  );
  // After the first picture: it brings the whole app onto the device once.
  unawaited(
    WidgetsBinding.instance.waitUntilFirstFrameRasterized.then(
      (_) => WebReleases.instance.start(),
    ),
  );
  unawaited(_initLocalNotifications());
}

/// Opens the encrypted store beneath SharedPreferences. Returns the problem
/// when existing records cannot be read.
Future<StoreBlocked?> _openStorage() async {
  if (SecurePreferences.supported) {
    try {
      await EraseService().finishInterrupted();
      final opening = await SecurePreferences.install();
      if (opening is StoreBlocked) return opening;
      if (opening is StoreOpened && opening.brandNew) await _forgetOldPin();
    } catch (_) {
      return const StoreBlocked(StoreProblem.unreadable);
    }
  }
  await _settleStorage();
  return null;
}

/// iOS keeps Keychain items when an app is deleted. A new, empty install must
/// not ask for the PIN of the one before it.
Future<void> _forgetOldPin() async {
  try {
    await SecurityService().clearPin();
  } catch (_) {
    // The lock screen still offers a way past a forgotten PIN.
  }
}

/// Rolls back a restore that was cut short, before any screen reads records.
Future<void> _settleStorage() async {
  try {
    await const FullBackupService().finishInterrupted();
    await SharedPreferences.getInstance();
  } catch (_) {
    // The screens report storage they cannot read themselves.
  }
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
