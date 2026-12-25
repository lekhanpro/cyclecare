import 'package:cyclecare/core/platform/privacy_screen_bridge.dart';
import 'package:cyclecare/core/platform/privacy_screen_sync.dart';
import 'package:cyclecare/core/services/security_service.dart';
import 'package:cyclecare/core/theme/cyclecare_theme.dart';
import 'package:cyclecare/features/app/app_lock_screen.dart';
import 'package:cyclecare/features/settings/application/app_lock_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_security.dart';

class _Bridge extends PrivacyScreenBridge {
  final List<bool> secure = [];

  @override
  Future<bool> setSecure(bool value) async {
    secure.add(value);
    return true;
  }
}

void main() {
  late FakeAuth auth;
  late DateTime now;
  late SecurityService security;
  late _Bridge bridge;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    auth = FakeAuth();
    now = DateTime(2026, 12, 26, 12);
    bridge = _Bridge();
    security = SecurityService(
      localAuth: auth,
      hasher: const FastHasher(),
      clock: () => now,
    );
  });

  Future<void> pump(
    WidgetTester tester, {
    double textScale = 1,
    Size size = const Size(390, 844),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          securityServiceProvider.overrideWithValue(security),
          privacyScreenBridgeProvider.overrideWithValue(bridge),
        ],
        child: MaterialApp.router(
          theme: AppTheme.light(AppPalette.values.first.seed),
          routerConfig: RouterConfig<Object>(
            routerDelegate: _OnePage(),
            backButtonDispatcher: RootBackButtonDispatcher(),
          ),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
              disableAnimations: true,
            ),
            child: PrivacyScreenSync(
              child: AppLockScreen(clock: () => now, child: child!),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  void state(WidgetTester tester, AppLifecycleState value) =>
      tester.binding.handleAppLifecycleStateChanged(value);

  Future<void> leave(WidgetTester tester) async {
    state(tester, AppLifecycleState.inactive);
    state(tester, AppLifecycleState.hidden);
    state(tester, AppLifecycleState.paused);
    await tester.pump();
  }

  Future<void> comeBack(WidgetTester tester) async {
    state(tester, AppLifecycleState.hidden);
    state(tester, AppLifecycleState.inactive);
    state(tester, AppLifecycleState.resumed);
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, String pin,
      {String submit = 'Unlock'}) async {
    for (final digit in pin.split('')) {
      await tester.tap(find.bySemanticsLabel(digit));
      await tester.pump();
    }
    await tester.tap(find.bySemanticsLabel(submit));
    await tester.pumpAndSettle();
  }

  final field = find.byKey(const ValueKey('draft'));

  testWidgets('without a lock the app opens at once', (tester) async {
    await pump(tester);
    expect(field, findsOneWidget);
    await leave(tester);
    await comeBack(tester);
    expect(field, findsOneWidget);
  });

  testWidgets('a cold start builds nothing until the right PIN',
      (tester) async {
    await security.setPin('2580');
    await pump(tester);
    expect(find.byKey(const ValueKey('draft'), skipOffstage: false),
        findsNothing);

    await type(tester, '1111');
    expect(find.text('That is not your PIN'), findsOneWidget);
    expect(field, findsNothing);

    await type(tester, '2580');
    expect(field, findsOneWidget);
  });

  testWidgets('a draft survives locking, hidden from touch and screen readers',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await security.setPin('2580');
    await pump(tester);
    await type(tester, '2580');
    await tester.enterText(field, 'half a thought');

    await leave(tester);
    await comeBack(tester);
    expect(find.text('Enter your PIN'), findsOneWidget);
    expect(field, findsNothing);
    expect(find.bySemanticsLabel(RegExp('half a thought')), findsNothing);
    expect(find.semantics.byValue('half a thought'), findsNothing);
    expect(tester.testTextInput.isVisible, isFalse);

    await type(tester, '2580');
    expect(find.text('half a thought'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('back never reaches the screen under the lock', (tester) async {
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        calls.add(call.method);
        return null;
      },
    );
    await security.setPin('2580');
    await pump(tester);
    await type(tester, '2580');
    await leave(tester);
    await comeBack(tester);
    _OnePage.pops = 0;

    await tester.tap(find.text('Forgot PIN?'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Enter your PIN'), findsOneWidget);
    expect(calls, isNot(contains('SystemNavigator.pop')));

    await tester.binding.handlePopRoute();
    expect(calls, contains('SystemNavigator.pop'));
    expect(_OnePage.pops, 0);
  });

  testWidgets('the grace period decides when it locks', (tester) async {
    await security.setPin('2580');
    await security.setGracePeriod(const Duration(minutes: 1));
    await pump(tester);
    await type(tester, '2580');

    await leave(tester);
    now = now.add(const Duration(seconds: 59));
    await comeBack(tester);
    expect(field, findsOneWidget);

    await leave(tester);
    now = now.add(const Duration(minutes: 1));
    await comeBack(tester);
    expect(field, findsNothing);
    await type(tester, '2580');

    // A clock set back while away is not a way around it.
    await leave(tester);
    now = now.subtract(const Duration(hours: 1));
    await comeBack(tester);
    expect(field, findsNothing);
  });

  testWidgets('a notification shade does not lock', (tester) async {
    await security.setPin('2580');
    await pump(tester);
    await type(tester, '2580');
    state(tester, AppLifecycleState.inactive);
    state(tester, AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(field, findsOneWidget);
  });

  testWidgets('biometrics open it, and a refusal leaves the PIN',
      (tester) async {
    await security.setPin('2580');
    await security.setBiometric(true);
    auth.answer = false;
    await pump(tester);
    expect(field, findsNothing);
    expect(find.text('Enter your PIN'), findsOneWidget);

    auth.answer = true;
    await tester.tap(find.text('Use face or fingerprint'));
    await tester.pumpAndSettle();
    expect(field, findsOneWidget);
    expect(auth.biometricOnly, everyElement(isTrue));
  });

  testWidgets('too many tries turn the keypad off and count down',
      (tester) async {
    await security.setPin('2580');
    await pump(tester);
    for (var i = 0; i <= SecurityService.freeAttempts; i++) {
      await type(tester, '1111');
    }
    expect(find.text('Too many tries'), findsOneWidget);
    expect(find.text('Try again in 0:30'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('2'));
    await tester.pump();
    expect(find.semantics.byValue('0 digits entered'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a forgotten PIN is replaced after the phone\'s own lock',
      (tester) async {
    await security.setPin('2580');
    await pump(tester);
    await tester.tap(find.text('Forgot PIN?'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use phone screen lock'));
    await tester.pumpAndSettle();

    await type(tester, '1234', submit: 'Continue');
    expect(find.text('Too easy to guess. Pick another.'), findsOneWidget);
    await type(tester, '1379', submit: 'Continue');
    await type(tester, '1370', submit: 'Continue');
    expect(find.textContaining('Those two were different'), findsOneWidget);
    await type(tester, '1379', submit: 'Continue');
    await type(tester, '1379', submit: 'Continue');
    expect(field, findsOneWidget);
    expect(await security.checkPin('1379'), isA<PinAccepted>());
  });

  testWidgets('without a phone lock the only way in is erasing',
      (tester) async {
    auth.deviceLock = false;
    await security.setPin('2580');
    await pump(tester);
    await tester.tap(find.text('Forgot PIN?'));
    await tester.pumpAndSettle();
    expect(find.text('Use phone screen lock'), findsNothing);
    await tester.tap(find.text('Erase and start over'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('erase-word')), findsOneWidget);
  });

  testWidgets('fits 320 px with text at 200%', (tester) async {
    await security.setPin('2580');
    await security.setBiometric(true);
    auth.answer = false;
    await pump(tester, textScale: 2, size: const Size(320, 568));
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Forgot PIN?'));
    await tester.tap(find.text('Forgot PIN?'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('the window is secure exactly while a lock is on',
      (tester) async {
    await pump(tester);
    expect(bridge.secure, [false]);

    await security.setPin('2580');
    final container =
        ProviderScope.containerOf(tester.element(find.byType(AppLockScreen)));
    container.invalidate(lockStatusProvider);
    await tester.pumpAndSettle();
    expect(bridge.secure, [false, true]);

    await security.turnOffLock('2580');
    container.invalidate(lockStatusProvider);
    await tester.pumpAndSettle();
    expect(bridge.secure, [false, true, false]);
  });
}

class _OnePage extends RouterDelegate<Object> with ChangeNotifier {
  static int pops = 0;

  @override
  Widget build(BuildContext context) => Navigator(
        onDidRemovePage: (_) {},
        pages: const [
          MaterialPage<void>(
            child: Scaffold(
              body: Center(child: TextField(key: ValueKey('draft'))),
            ),
          ),
        ],
      );

  @override
  Future<bool> popRoute() async {
    pops++;
    return true;
  }

  @override
  Future<void> setNewRoutePath(Object configuration) async {}
}
