import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/app_settings_provider.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../../tracking/application/life_stage_provider.dart';
import '../../tracking/domain/cycle_models.dart';
import '../../tracking/domain/life_stage.dart';
import 'settings_rows.dart';

class PredictionsSettingsPage extends ConsumerWidget {
  const PredictionsSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsSyncProvider);
    final notifier = ref.read(appSettingsProvider.notifier);
    final policy = ref.watch(estimatePolicyProvider);
    final tracker = ref.watch(cycleTrackerControllerProvider).valueOrNull;
    final preferences = tracker?.preferences;
    // First period mode has nothing about fertility, so its rows are gone.
    // A switch that cannot change anything right now is shown disabled, under
    // the sentence that says why.
    final fertilityMatters = policy.pause == EstimatePause.none;
    final excluded =
        tracker?.periods.where((p) => p.excludeFromPredictions).length ?? 0;

    Future<void> savePreferences(CyclePreferences next) => saveSetting(
      context,
      () => ref
          .read(cycleTrackerControllerProvider.notifier)
          .updatePreferences(next),
    );

    return GlassPageScaffold(
      title: 'Predictions',
      children: [
        if (policy.explanation case final reason?) ...[
          InfoBanner(
            icon: AppIcons.pauseCircle,
            tone: AppColors.info,
            message: reason,
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        SettingsGroup(
          children: [
            SettingsSwitchRow(
              symbol: 'period_coming',
              title: 'Estimate my next period',
              subtitle: 'Off keeps your records and stops every estimate',
              value: settings.predictPeriods,
              onChanged: (on) =>
                  saveSetting(context, () => notifier.setPredictPeriods(on)),
            ),
            if (!policy.firstPeriods)
              SettingsSwitchRow(
                symbol: 'fertile_window',
                title: 'Fertile window',
                subtitle: 'An estimate, never contraception',
                value: settings.showFertileWindow,
                enabled: fertilityMatters,
                onChanged: (on) => saveSetting(
                  context,
                  () => notifier.setShowFertileWindow(on),
                ),
              ),
            if (!policy.firstPeriods)
              SettingsSwitchRow(
                symbol: 'phase_ovulation',
                title: 'Ovulation day',
                subtitle: 'The single estimated day',
                value: settings.showOvulation,
                enabled: fertilityMatters && settings.showFertileWindow,
                onChanged: (on) =>
                    saveSetting(context, () => notifier.setShowOvulation(on)),
              ),
            SettingsSwitchRow(
              symbol: 'insights',
              title: 'Cycle pattern checks',
              subtitle:
                  'Notes when your records look irregular, long or '
                  'infrequent',
              value: settings.showDeviationNotices,
              onChanged: (on) => saveSetting(
                context,
                () => notifier.setShowDeviationNotices(on),
              ),
            ),
          ],
        ),
        if (preferences != null) ...[
          const SectionGap(),
          SettingsGroup(
            title: 'Your usual lengths',
            subtitle: 'A starting point. Recorded cycles take over.',
            children: [
              SettingsStepperRow(
                symbol: 'cycle_basics',
                title: 'Usual cycle length',
                subtitle: 'First day of one period to the next',
                value: preferences.averageCycleLength,
                min: 18,
                max: 90,
                onChanged: (v) => savePreferences(
                  preferences.copyWith(averageCycleLength: v),
                ),
              ),
              SettingsStepperRow(
                symbol: 'period',
                title: 'Usual period length',
                subtitle: 'Days of bleeding',
                value: preferences.averagePeriodLength,
                min: 1,
                max: 14,
                onChanged: (v) => savePreferences(
                  preferences.copyWith(averagePeriodLength: v),
                ),
              ),
              if (!policy.firstPeriods)
                SettingsStepperRow(
                  symbol: 'phase_luteal',
                  title: 'Luteal phase',
                  subtitle: preferences.lutealPhaseLengthChosen
                      ? 'Ovulation to period. You set this.'
                      : 'Ovulation to period. Learned from LH tests and '
                            'temperature when you log them.',
                  value: preferences.lutealPhaseLength,
                  min: 9,
                  max: 18,
                  onChanged: (v) => savePreferences(
                    preferences.copyWith(lutealPhaseLength: v),
                  ),
                ),
              if (preferences.lutealPhaseLengthChosen && !policy.firstPeriods)
                SettingsNavRow(
                  icon: AppIcons.restore,
                  title: 'Let CycleCare learn it',
                  opens: false,
                  subtitle:
                      'Goes back to the typical 13 days until your '
                      'records show yours',
                  onTap: () => savePreferences(
                    preferences.copyWith(
                      lutealPhaseLength:
                          const CyclePreferences().lutealPhaseLength,
                      lutealPhaseLengthChosen: false,
                    ),
                  ),
                ),
            ],
          ),
          const SectionGap(),
          SettingsGroup(
            children: [
              SettingsNavRow(
                symbol: 'goal_track_cycle',
                title: 'Cycles left out',
                subtitle: 'Skip an unusual cycle without deleting it',
                value: excluded == 0 ? 'None' : '$excluded',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const ExcludedCyclesPage(),
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Every recorded period, with a switch for whether its cycle counts.
class ExcludedCyclesPage extends ConsumerWidget {
  const ExcludedCyclesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final periods = [
      ...?ref.watch(cycleTrackerControllerProvider).valueOrNull?.periods,
    ]..sort((a, b) => b.startDate.compareTo(a.startDate));

    return GlassPageScaffold(
      title: 'Cycles left out',
      children: [
        Text(
          'Illness, travel, stress or emergency contraception can make one '
          'cycle unusual. Switch it off and estimates ignore it. The record '
          'stays.',
          style: AppTextStyles.body(
            fontSize: 15,
            height: 1.45,
          ).copyWith(color: context.mutedColor),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (periods.isEmpty)
          const EmptyState(
            symbol: 'period',
            title: 'No periods yet',
            message: 'Recorded periods appear here.',
          )
        else
          SettingsGroup(
            children: [
              for (final period in periods)
                SettingsSwitchRow(
                  symbol: 'period',
                  title: DateFormat('d MMM yyyy').format(period.startDate),
                  subtitle: period.excludeFromPredictions
                      ? 'Left out'
                            '${period.predictionExclusionReason?.isNotEmpty ?? false ? ': ${period.predictionExclusionReason}' : ''}'
                      : null,
                  value: !period.excludeFromPredictions,
                  onChanged: (counts) => saveSetting(
                    context,
                    () => ref
                        .read(cycleTrackerControllerProvider.notifier)
                        .upsertPeriod(
                          existingId: period.id,
                          startDate: period.startDate,
                          endDate: period.endDate,
                          flow: period.flow,
                          symptoms: period.symptoms,
                          notes: period.notes,
                          excludeFromPredictions: !counts,
                          predictionExclusionReason: counts
                              ? null
                              : period.predictionExclusionReason,
                        ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
