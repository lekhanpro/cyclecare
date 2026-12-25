import 'package:cyclecare/core/providers/app_settings_provider.dart';
import 'package:cyclecare/core/theme/cyclecare_theme.dart';
import 'package:cyclecare/features/partner/application/partner_live_controller.dart';
import 'package:cyclecare/features/partner/application/partner_policy.dart';
import 'package:cyclecare/features/partner/application/partner_providers.dart';
import 'package:cyclecare/features/partner/data/partner_config.dart';
import 'package:cyclecare/features/partner/data/partner_repository.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/cycle_prediction_service.dart';
import 'package:cyclecare/features/tracking/domain/life_stage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'fake_partner_server.dart';
import 'memory_partner_storage.dart';

/// Day 3 of a regular cycle, logged as calm with a little pain.
class SeededTracker extends CycleTrackerController {
  @override
  Future<CycleTrackerState> build() async {
    final today = DateTime.now();
    final start = DateTime(today.year, today.month, today.day - 2);
    final periods = [
      for (var i = 0; i < 4; i++)
        CycleEvent(
          id: 'p$i',
          startDate: DateTime(start.year, start.month, start.day - 28 * i),
          endDate: DateTime(start.year, start.month, start.day - 28 * i + 4),
        ),
    ];
    const preferences = CyclePreferences(
      profileName: 'Asha',
      onboardingCompleted: true,
    );
    return CycleTrackerState(
      periods: periods,
      logs: [DailyLog(date: today, mood: 'Calm', painLevel: 2)],
      preferences: preferences,
      prediction: const CyclePredictionService().buildPrediction(
        periods: periods,
        preferences: preferences,
      ),
      selectedDate: today,
    );
  }
}

final testPolicyProvider = StateProvider<EstimatePolicy?>(
  (_) => const EstimatePolicy(stage: LifeStage.cycling),
);

/// Points the partner feature at [server], with its own [storage]. Without a
/// server it is a build that was made without one.
List<Override> partnerOverrides({
  FakePartnerServer? server,
  MemoryPartnerStorage? storage,
}) {
  final config = server == null
      ? const PartnerServerConfig('', '')
      : fakePartnerConfig;
  final kept = storage ?? MemoryPartnerStorage();
  return [
    partnerConfigProvider.overrideWithValue(config),
    partnerStorageProvider.overrideWithValue(kept),
    partnerRepositoryProvider.overrideWith(
      (_) => PartnerRepository(
        config: config,
        storage: kept,
        client: (server ?? FakePartnerServer()).client(),
      ),
    ),
    partnerPolicyProvider.overrideWith((ref) => ref.watch(testPolicyProvider)),
    cycleTrackerControllerProvider.overrideWith(SeededTracker.new),
  ];
}

/// One phone showing [home]. Without a [server] it is a build that has none.
class PartnerTestApp extends StatelessWidget {
  const PartnerTestApp({
    super.key,
    required this.home,
    this.server,
    this.storage,
    this.dark = false,
    this.textScale = 1,
  });
  final Widget home;
  final FakePartnerServer? server;
  final MemoryPartnerStorage? storage;
  final bool dark;
  final double textScale;

  @override
  Widget build(BuildContext context) {
    return ProviderScope(
      overrides: partnerOverrides(server: server, storage: storage),
      child: MaterialApp(
        theme: AppTheme.light(AppPalette.pinkRose.seed),
        darkTheme: AppTheme.dark(AppPalette.pinkRose.seed),
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            disableAnimations: true,
          ),
          child: child!,
        ),
        home: home,
      ),
    );
  }
}
