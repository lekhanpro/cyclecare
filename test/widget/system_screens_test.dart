import 'package:cyclecare/core/services/security_service.dart';
import 'package:cyclecare/core/theme/cyclecare_theme.dart';
import 'package:cyclecare/features/pet/pet_models.dart';
import 'package:cyclecare/features/settings/application/app_lock_controller.dart';
import 'package:cyclecare/features/system/data/system_bridge.dart';
import 'package:cyclecare/features/system/domain/app_look.dart';
import 'package:cyclecare/features/system/domain/look_switch.dart';
import 'package:cyclecare/features/system/presentation/discreet_screen.dart';
import 'package:cyclecare/features/system/presentation/widgets_screen.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../shots/shot_harness.dart' show ShotSeed;

class _Phone extends SystemBridge {
  Set<AppLook> shown = {AppLook.classic};
  bool takesIcons = true;
  bool pins = true;
  final pinned = <HomeWidgetKind>[];
  int told = 0;

  @override
  Future<LooksShown?> looks() async => (shown: {...shown}, chosen: null);

  @override
  Future<bool> setLook(AppLook look, {required bool on}) async {
    if (!takesIcons) return false;
    on ? shown.add(look) : shown.remove(look);
    return true;
  }

  @override
  Future<void> lookChanged() async => told++;

  @override
  Future<bool> canPin() async => pins;

  @override
  Future<bool> pin(HomeWidgetKind kind) async {
    pinned.add(kind);
    return true;
  }
}

void main() {
  late _Phone phone;
  setUp(() => phone = _Phone());
  tearDown(() => CurrentLook.value = AppLook.classic);

  Future<void> open(
    WidgetTester tester,
    Widget screen, {
    bool locked = false,
    CompanionState pet = const CompanionState(),
    double height = 6000,
    double scale = 1,
    double width = 390,
  }) async {
    tester.view
      ..physicalSize = Size(width, height)
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final seed = ShotSeed.encode(
      periods: const [],
      logs: const [],
      preferences: const CyclePreferences(onboardingCompleted: true),
      pet: pet,
    );
    SharedPreferences.setMockInitialValues(seed);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          systemBridgeProvider.overrideWithValue(phone),
          lockStatusProvider.overrideWith(
            (_) async => LockStatus(
              enabled: locked,
              type: LockType.pin,
              biometricAvailable: false,
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light(const Color(0xFF793F58)),
          home: MotionScope(reduced: true, child: screen),
        ),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('an icon is chosen, then used', (tester) async {
    final semantics = tester.ensureSemantics();
    await open(tester, const DiscreetScreen());
    expect(find.text('In use'), findsOneWidget);
    expect(find.textContaining('Some launchers'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('look-notes')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      tester.getSemantics(find.byKey(const ValueKey('look-notes'))),
      isSemantics(label: 'Notes', isSelected: true, isButton: true),
    );
    // Nothing changes until it is confirmed.
    expect(phone.shown, {AppLook.classic});

    await tester.tap(find.text('Use Notes'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(phone.shown, {AppLook.notes});
    expect(phone.told, 1);
    expect(CurrentLook.value, AppLook.notes);
    expect(find.text('In use'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    semantics.dispose();
  });

  testWidgets('says so when the phone keeps its icon', (tester) async {
    phone.takesIcons = false;
    await open(tester, const DiscreetScreen());
    await tester.tap(find.byKey(const ValueKey('look-moon')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Use Moon'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Your phone kept the icon it had'), findsOneWidget);
    expect(CurrentLook.value, AppLook.classic);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a widget is asked for from its card', (tester) async {
    await open(tester, const WidgetsScreen());
    for (final kind in HomeWidgetKind.values) {
      await tester.tap(find.byKey(ValueKey('add-${kind.name}')));
      await tester.pump();
    }
    expect(phone.pinned, HomeWidgetKind.values);
    expect(find.text('Widgets show no details now'), findsNothing);
  });

  testWidgets('a hidden companion is not offered', (tester) async {
    await open(
      tester,
      const WidgetsScreen(),
      pet: const CompanionState(visibility: CompanionVisibility.hide),
    );
    expect(find.text('Quick log'), findsOneWidget);
    expect(find.textContaining('ompanion'), findsNothing);
  });

  testWidgets('with the app lock the page says why there are no details', (
    tester,
  ) async {
    phone.pins = false;
    await open(tester, const WidgetsScreen(), locked: true);
    expect(find.textContaining('The app lock is on'), findsOneWidget);
    expect(find.textContaining('Tap to open'), findsWidgets);
    // A launcher that cannot be asked gets words instead of buttons.
    expect(find.text('Add'), findsNothing);
    expect(find.text('Place one from your home screen'), findsOneWidget);
  });

  for (final (name, screen) in [
    ('app icon', const DiscreetScreen()),
    ('widgets', const WidgetsScreen()),
  ]) {
    testWidgets('the $name page fits a small phone with large text', (
      tester,
    ) async {
      await open(tester, screen, width: 320, scale: 2, height: 9000);
      expect(tester.takeException(), isNull);
    });
  }
}
