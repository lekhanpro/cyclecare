import 'package:cyclecare/features/stages/application/first_period_controller.dart';
import 'package:cyclecare/core/providers/app_settings_provider.dart';
import 'package:cyclecare/features/tracking/application/log_preferences_controller.dart';
import 'package:cyclecare/features/birth_control/application/birth_control_controller.dart';
import 'package:cyclecare/features/modes/application/conceive_controller.dart';
import 'package:cyclecare/features/pregnancy/application/pregnancy_controller.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/application/life_stage_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The app's real providers over stored [prefs] (see `homeSeed`), loaded, so
/// a test reads what the screens read. Call inside `testWidgets`.
Future<ProviderContainer> seededContainer(
  WidgetTester tester,
  Map<String, Object> prefs,
) async {
  SharedPreferences.setMockInitialValues(prefs);
  final container = ProviderContainer();
  addTearDown(container.dispose);
  await tester.runAsync(() async {
    await container.read(appSettingsProvider.future);
    await container.read(birthControlProvider.future);
    await container.read(pregnancyProvider.future);
    await container.read(postpartumProvider.future);
    await container.read(conceiveChoicesProvider.future);
    await container.read(hormoneSpanProvider.future);
    await container.read(cycleTrackerControllerProvider.future);
    await container.read(firstPeriodModeProvider.future);
    // Not a future: it says no until it has looked.
    container.read(logPrivacyProvider);
    await Future<void>.delayed(const Duration(milliseconds: 20));
  });
  return container;
}
