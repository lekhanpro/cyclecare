// The real app, walked through its main pages on an iPhone simulator while
// tool/ios/screens.sh takes a picture of each. Made-up records only.
//
// It starts lib/main.dart itself, so the encrypted store, the Keychain, the
// shaders and the native side are the ones a person would have. The script and
// this file talk through small files in the app's own cache folder, because Dart
// sees no environment variables on iOS:
//   step                    what to do in this start
//   <name>.ready  the page is on screen     <name>.done  the picture is taken
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cyclecare/core/router/app_router.dart';
import 'package:cyclecare/core/services/notification_service.dart';
import 'package:cyclecare/core/storage/secure_preferences.dart';
import 'package:cyclecare/core/theme/glass_quality.dart';
import 'package:cyclecare/features/app/cyclecare_app.dart';
import 'package:cyclecare/features/settings/security_settings_screen.dart';
import 'package:cyclecare/main.dart' as app;
import 'package:cyclecare/widgets/refractive_pane.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

late final String _dir;
late final String _step;
final List<String> _errors = [];
final Map<String, Object?> _facts = {};

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _dir = '${(await getTemporaryDirectory()).path}/shots';
  _step = File('$_dir/step').readAsStringSync().trim();
  if (_step == 'seed') return _seed();
  final before = FlutterError.onError;
  FlutterError.onError = (details) {
    _errors.add(details.toString());
    before?.call(details);
  };
  ui.PlatformDispatcher.instance.onError = (error, stack) {
    _errors.add('$error\n$stack');
    return true;
  };
  await app.main();
  try {
    await (_step == 'first' ? _first() : _walk());
  } catch (error, stack) {
    _errors.add('walk: $error\n$stack');
  }
  _facts['errors'] = _errors;
  _write('report-$_step.json', const JsonEncoder.withIndent('  ').convert(_facts));
  _write('$_step.finished', '');
}

void _write(String name, String text) =>
    File('$_dir/$name').writeAsStringSync(text, flush: true);

/// Writes the records the way versions without encryption did, so the next
/// start has to move them into the encrypted store.
Future<void> _seed() async {
  runApp(const SizedBox());
  final seed =
      jsonDecode(File('$_dir/seed.json').readAsStringSync())
          as Map<String, dynamic>;
  final prefs = await SharedPreferences.getInstance();
  for (final MapEntry(:key, :value) in seed.entries) {
    final item = value as Map<String, dynamic>;
    switch (item['value']) {
      case final bool v:
        await prefs.setBool(key, v);
      case final int v:
        await prefs.setInt(key, v);
      case final double v:
        await prefs.setDouble(key, v);
      case final List<dynamic> v:
        await prefs.setStringList(key, v.cast<String>());
      case final v:
        await prefs.setString(key, '$v');
    }
  }
  _write('seed.finished', '');
}

Future<void> _shoot(String name, {int wait = 3500}) async {
  await Future<void>.delayed(Duration(milliseconds: wait));
  await SchedulerBinding.instance.endOfFrame.timeout(
    const Duration(milliseconds: 500),
    onTimeout: () {},
  );
  _write('$name.ready', '');
  final done = File('$_dir/$name.done');
  for (var i = 0; i < 300 && !done.existsSync(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 200));
  }
}

Element _find(bool Function(Widget) test) {
  Element? found;
  void visit(Element e) {
    if (found != null) return;
    if (test(e.widget)) {
      found = e;
    } else {
      e.visitChildren(visit);
    }
  }

  WidgetsBinding.instance.rootElement!.visitChildren(visit);
  return found ?? (throw StateError('not on screen'));
}

Future<void> _first() async {
  await _shoot('00-first-screen', wait: 12000);
  _note();
}

void _note() {
  final view = ui.PlatformDispatcher.instance.views.first;
  final store = SecurePreferences.instance;
  _facts.addAll({
    'os': Platform.operatingSystemVersion,
    'size': '${view.physicalSize / view.devicePixelRatio}',
    'safeTop': view.viewPadding.top / view.devicePixelRatio,
    'safeBottom': view.viewPadding.bottom / view.devicePixelRatio,
    'refreshRate': view.display.refreshRate,
    'recordsEncrypted': store?.active,
    'encryptionFailed': store?.unprotected,
    'shaderFilters': ui.ImageFilter.isShaderFilterSupported,
    'lensLoaded': LensProgram.program.value != null,
    'dropLoaded': LensProgram.drop.value != null,
    'paneLoaded': LensProgram.pane.value != null,
  });
}

int _pointer = 900;

/// A finger from the left edge to the right, as Flutter would be told of it.
Future<void> _swipeBack({Future<void> Function()? halfway}) async {
  final binding = GestureBinding.instance;
  final id = _pointer++;
  const y = 420.0;
  final clock = Stopwatch()..start();
  var at = const Offset(3, y);
  binding.handlePointerEvent(PointerDownEvent(pointer: id, position: at));
  for (var x = 13.0; x < 380; x += 12) {
    final next = Offset(x, y);
    binding.handlePointerEvent(
      PointerMoveEvent(
        pointer: id,
        position: next,
        delta: next - at,
        timeStamp: clock.elapsed,
      ),
    );
    at = next;
    await Future<void>.delayed(const Duration(milliseconds: 16));
    if (halfway != null && x > 170) {
      await halfway();
      halfway = null;
    }
  }
  binding.handlePointerEvent(
    PointerUpEvent(pointer: id, position: at, timeStamp: clock.elapsed),
  );
  await Future<void>.delayed(const Duration(milliseconds: 900));
}

Future<void> _walk() async {
  await Future<void>.delayed(const Duration(seconds: 5));
  final container = ProviderScope.containerOf(
    _find((w) => w is CycleCareApp),
  );
  final router = container.read(appRouterProvider);
  String where() =>
      router.routerDelegate.currentConfiguration.last.matchedLocation;
  _note();
  _facts['glass'] = container.read(glassQualityProvider).tier.name;
  _facts['openedAt'] = where();

  await _shoot('01-today');
  // The log opens over the page it was called from.
  unawaited(router.push('/log'));
  await _shoot('02-log');
  router.pop();
  await Future<void>.delayed(const Duration(seconds: 1));
  for (final (name, route) in const [
    ('03-calendar', '/calendar'),
    ('04-insights', '/insights'),
    ('05-care', '/pet'),
    ('06-settings', '/settings'),
  ]) {
    router.go(route);
    await _shoot(name);
  }

  router.go('/home');
  await Future<void>.delayed(const Duration(seconds: 1));
  unawaited(router.push('/settings'));
  await Future<void>.delayed(const Duration(seconds: 2));
  final pushed = where();
  await _swipeBack(halfway: () => _shoot('07-back-swipe-halfway', wait: 300));
  _facts['backSwipe'] = '$pushed -> ${where()}';
  await _shoot('08-after-back-swipe', wait: 1000);

  for (final (name, route) in const [
    ('09-reminders', '/reminders'),
    ('10-relax', '/relax'),
    ('11-partner', '/partner'),
    ('12-report', '/health-report'),
  ]) {
    unawaited(router.push(route));
    await _shoot(name);
    router.pop();
    await Future<void>.delayed(const Duration(milliseconds: 700));
  }
  final navigator = router.routerDelegate.navigatorKey.currentState!;
  unawaited(
    navigator.push(
      MaterialPageRoute<void>(builder: (_) => const SecuritySettingsScreen()),
    ),
  );
  await _shoot('13-privacy-and-lock');
  navigator.pop();

  await _notifications();
}

/// The buttons under a reminder, and what the system took. Nobody can press
/// "Allow" here, so nothing is delivered.
Future<void> _notifications() async {
  try {
    final plugin = FlutterLocalNotificationsPlugin();
    final service = NotificationService();
    final environment = await service.environment();
    _facts['notificationAccess'] = environment.access.name;
    await service.scheduleOneTimeNotification(
      id: 4711,
      title: 'Test',
      body: 'Test',
      scheduledDate: DateTime.now().add(const Duration(days: 1)),
    );
    _facts['waitingNotices'] =
        (await plugin.pendingNotificationRequests()).length;
  } catch (error) {
    _facts['notificationError'] = '$error';
  }
}
