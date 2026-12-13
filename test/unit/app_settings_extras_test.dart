import 'package:cyclecare/core/providers/app_settings_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// reduceTransparency, hydrationGoalMl and showDeviationNotices: additive
/// settings that must default safely, persist, and never disturb older keys.
void main() {
  Future<ProviderContainer> open() async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await container.read(appSettingsProvider.future);
    return container;
  }

  test('defaults: glass on, no water goal, deviation notices on', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final container = await open();
    final settings = container.read(appSettingsSyncProvider);
    expect(settings.reduceTransparency, isFalse);
    expect(settings.hydrationGoalMl, isNull);
    expect(settings.showDeviationNotices, isTrue);
    expect(const AppSettings().hydrationGoalMl, isNull);
  });

  test('existing stored settings still load alongside the new keys', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'cc.privacy': true,
      'cc.show_fertile': false,
      'cc.dark': true,
    });
    final container = await open();
    final settings = container.read(appSettingsSyncProvider);
    expect(settings.privacyMode, isTrue);
    expect(settings.showFertileWindow, isFalse);
    expect(settings.isDark, isTrue);
    expect(settings.reduceTransparency, isFalse);
    expect(settings.showDeviationNotices, isTrue);
  });

  test('each new setting round-trips through a fresh launch', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final container = await open();
    final notifier = container.read(appSettingsProvider.notifier);
    await notifier.setReduceTransparency(true);
    await notifier.setHydrationGoalMl(2000);
    await notifier.setShowDeviationNotices(false);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('cc.reduce_transparency'), isTrue);
    expect(prefs.getInt('cc.hydration_goal_ml'), 2000);
    expect(prefs.getBool('cc.deviation_notices'), isFalse);

    final reopened = await open();
    final reloaded = reopened.read(appSettingsSyncProvider);
    expect(reloaded.reduceTransparency, isTrue);
    expect(reloaded.hydrationGoalMl, 2000);
    expect(reloaded.showDeviationNotices, isFalse);
  });

  test('the water goal can be cleared back to no goal', () async {
    SharedPreferences.setMockInitialValues(
      <String, Object>{'cc.hydration_goal_ml': 1500},
    );
    final container = await open();
    expect(container.read(appSettingsSyncProvider).hydrationGoalMl, 1500);

    await container.read(appSettingsProvider.notifier).setHydrationGoalMl(null);
    expect(container.read(appSettingsSyncProvider).hydrationGoalMl, isNull);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('cc.hydration_goal_ml'), isFalse);

    final reopened = await open();
    expect(reopened.read(appSettingsSyncProvider).hydrationGoalMl, isNull);
  });

  test('copyWith keeps the goal unless it is passed, and can clear it', () {
    const withGoal = AppSettings(hydrationGoalMl: 1800);
    expect(withGoal.copyWith(privacyMode: true).hydrationGoalMl, 1800);
    expect(withGoal.copyWith(hydrationGoalMl: null).hydrationGoalMl, isNull);
    expect(withGoal.copyWith(hydrationGoalMl: 2500).hydrationGoalMl, 2500);
  });

  test('goal bounds are inclusive at 250 and 6000 ml', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final container = await open();
    final notifier = container.read(appSettingsProvider.notifier);
    await notifier.setHydrationGoalMl(250);
    expect(container.read(appSettingsSyncProvider).hydrationGoalMl, 250);
    await notifier.setHydrationGoalMl(6000);
    expect(container.read(appSettingsSyncProvider).hydrationGoalMl, 6000);
  });

  test('an out-of-range goal is rejected and nothing changes', () async {
    SharedPreferences.setMockInitialValues(
      <String, Object>{'cc.hydration_goal_ml': 2000},
    );
    final container = await open();
    final notifier = container.read(appSettingsProvider.notifier);
    for (final bad in [249, 6001, 0, -500]) {
      await expectLater(
        notifier.setHydrationGoalMl(bad),
        throwsA(isA<ArgumentError>()),
        reason: '$bad ml',
      );
    }
    expect(container.read(appSettingsSyncProvider).hydrationGoalMl, 2000);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('cc.hydration_goal_ml'), 2000);
  });

  test('a stored out-of-range or wrong-type goal reads as no goal', () async {
    for (final stored in <Object>[100, 9000, 'lots', true]) {
      SharedPreferences.setMockInitialValues(
        <String, Object>{'cc.hydration_goal_ml': stored},
      );
      final container = await open();
      expect(
        container.read(appSettingsSyncProvider).hydrationGoalMl,
        isNull,
        reason: 'stored $stored',
      );
    }
  });
}
