import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/app_settings_provider.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../patterns/domain/cycle_quiet.dart';
import '../../patterns/patterns.dart';
import '../application/cycle_review_providers.dart';
import '../application/life_stage_provider.dart';
import '../domain/cycle_deviations.dart';
import '../domain/cycle_story.dart';
import '../domain/insights_summary.dart' show Standing;
import '../domain/log_symbols.g.dart';
import 'insights_section.dart';
import 'open_log.dart';

/// The cycle review: twelve months of records in plain numbers, and the record checks
/// modelled on Apple Health's cycle-deviation notices.
///
/// Nothing here is a diagnosis. "Not enough records" is a separate state from
/// "checked, nothing found", and every finding ends with the care note.
class CycleReviewScreen extends ConsumerWidget {
  const CycleReviewScreen({super.key, this.checksFirst = false});

  /// Opened from a number the checks put a mark on, so they come first.
  final bool checksFirst;

  static const _year = 'Cycle review';
  static const _checks = 'Cycle pattern checks';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final story = ref.watch(cycleStoryProvider);
    final report = ref.watch(cycleDeviationReportProvider);
    final showChecks = ref.watch(appSettingsSyncProvider).showDeviationNotices;
    final year = [
      if (story?.hasData ?? true) ...[
        Text(
          'Only what you recorded. No estimates.',
          style: AppTextStyles.body(
            fontSize: 15,
            height: 1.45,
          ).copyWith(color: context.mutedColor),
        ),
        const SectionGap(),
      ],
      if (story == null)
        const SkeletonListRows()
      else
        _StorySection(story: story),
      // The averages above, day by day.
      if ((story?.periodsStarted ?? 0) >= 2 &&
          !cyclesAreQuiet(ref.watch(estimatePolicyProvider))) ...[
        const SizedBox(height: AppSpacing.md),
        const CompareCyclesCard(),
      ],
    ];
    final checks = [
      if (!showChecks)
        InfoBanner(
          icon: AppIcons.eyeOff,
          message:
              'Pattern checks are hidden. You can show them again in '
              'Settings, under predictions.',
          actionLabel: 'Show checks',
          onAction: () => ref
              .read(appSettingsProvider.notifier)
              .setShowDeviationNotices(true),
        )
      else if (report == null)
        const SkeletonListRows()
      else
        _ChecksSection(report: report),
    ];
    return GlassPageScaffold(
      title: checksFirst ? _checks : _year,
      children: [
        ...checksFirst ? checks : year,
        const SectionGap(large: true),
        SectionHeader(title: checksFirst ? _year : _checks),
        ...checksFirst ? year : checks,
      ],
    );
  }
}

class _StorySection extends ConsumerWidget {
  const _StorySection({required this.story});
  final CycleStory story;

  String _days(double value) => value.toStringAsFixed(value % 1 == 0 ? 0 : 1);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!story.hasData) {
      return NothingYet(
        symbol: 'year_review',
        title: 'Your story starts with a log',
        message:
            'Record a period or log a day and a summary of the last '
            'twelve months appears here.',
        actionLabel: 'Log today',
        onAction: () => openLog(context, ref),
      );
    }
    final range =
        '${DateFormat.yMMM().format(story.from)} to ${DateFormat.yMMM().format(story.to)}';
    final cycle = story.cyclesRecorded >= CycleStory.minSamples
        ? story.averageCycleLength
        : null;
    final period = story.averagePeriodLength;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          range,
          style: AppTextStyles.body(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.8,
          ).copyWith(color: context.mutedColor),
        ),
        const SizedBox(height: AppSpacing.sm),
        StatGrid(
          children: [
            StatTile(
              label: 'Periods started',
              value: '${story.periodsStarted}',
            ),
            StatTile(label: 'Days logged', value: '${story.loggedDays}'),
            if (cycle != null)
              StatTile(
                label: 'Average cycle',
                value: _days(cycle),
                unit: 'days',
                caption: 'From ${story.cyclesRecorded} cycles',
              ),
            if (period != null)
              StatTile(
                label: 'Average period',
                value: _days(period),
                unit: 'days',
                caption: 'From ${story.periodLengthSamples} with an end day',
              ),
          ],
        ),
        if (cycle == null) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Your average cycle appears after ${CycleStory.minSamples} '
            'recorded cycles.',
            style: AppTextStyles.body(
              fontSize: 13,
            ).copyWith(color: context.mutedColor),
          ),
        ],
        if (story.cyclesExcluded > 0) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            '${story.cyclesExcluded} ${story.cyclesExcluded == 1 ? 'cycle you excluded is' : 'cycles you excluded are'} left out of the averages.',
            style: AppTextStyles.body(
              fontSize: 13,
            ).copyWith(color: context.mutedColor),
          ),
        ],
        if (story.topSymptoms.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          _Most(
            title: 'Symptoms logged most',
            words: [for (final s in story.topSymptoms) (s.symptom, s.count)],
          ),
        ],
        if (story.topMoods.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          _Most(
            title: 'Moods logged most',
            words: [for (final m in story.topMoods) (m.mood, m.count)],
          ),
        ],
        if (story.mostCommonFlow case final flow?) ...[
          const SizedBox(height: AppSpacing.md),
          AppCard(
            child: ListRow(
              leading: AppSymbol(logSymbols['flow|${flow.label}']!, size: 44),
              title: 'Mostly ${flow.label.toLowerCase()} flow',
              subtitle:
                  'On ${story.mostCommonFlowDays} of '
                  '${countOf(story.flowDays, 'flow day')}',
              verticalPadding: 0,
              showDivider: false,
            ),
          ),
        ],
      ],
    );
  }
}

/// The few things logged on the most days, as pictures side by side.
class _Most extends StatelessWidget {
  const _Most({required this.title, required this.words});
  final String title;
  final List<(String word, int days)> words;

  @override
  Widget build(BuildContext context) {
    final large = MediaQuery.textScalerOf(context).scale(10) > 13;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              title,
              style: insightBody(context).copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          if (large)
            RecordedCounts(counts: words)
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (word, days) in words)
                  Expanded(
                    child: MergeSemantics(
                      child: Column(
                        children: [
                          WordSymbol(word, size: 56),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            word,
                            textAlign: TextAlign.center,
                            style: insightBody(context).copyWith(
                              height: 1.25,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            countOf(days, 'day'),
                            textAlign: TextAlign.center,
                            style: insightNote(context),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _ChecksSection extends StatelessWidget {
  const _ChecksSection({required this.report});
  final CycleDeviationReport report;

  static String _symbol(CycleDeviationKind kind) => switch (kind) {
    CycleDeviationKind.irregularCycles => 'cycle_basics',
    CycleDeviationKind.infrequentPeriods => 'condition_absent_periods',
    CycleDeviationKind.prolongedPeriods => 'bleeding',
    CycleDeviationKind.persistentSpotting => 'flow_spotting',
    CycleDeviationKind.frequentCycles => 'goal_track_cycle',
    CycleDeviationKind.longGap => 'late_period',
  };

  static CalmMark _mark(DeviationStatus status) => switch (status) {
    DeviationStatus.detected => const CalmMark(
      standing: Standing.worthNoting,
      label: 'Pattern found',
    ),
    DeviationStatus.worthNoting => const CalmMark(
      standing: Standing.worthNoting,
    ),
    DeviationStatus.notDetected => const CalmMark(standing: Standing.usual),
    DeviationStatus.insufficientData => const CalmMark(
      standing: Standing.notYet,
    ),
    DeviationStatus.suppressed => const CalmMark(
      standing: Standing.notYet,
      label: 'Paused',
    ),
  };

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (report.isSuppressed) ...[
          InfoBanner(
            icon: AppIcons.pauseCircle,
            title: 'Checks are paused',
            message: report.suppression.explanation,
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        for (final result in report.results) ...[
          _CheckCard(
            result: result,
            symbol: _symbol(result.kind),
            mark: _mark(result.status),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        Text(
          deviationCareNote,
          style: AppTextStyles.body(
            fontSize: 13,
            height: 1.45,
          ).copyWith(color: context.mutedColor),
        ),
      ],
    );
  }
}

class _CheckCard extends StatelessWidget {
  const _CheckCard({
    required this.result,
    required this.symbol,
    required this.mark,
  });

  final CycleDeviationResult result;
  final String symbol;
  final CalmMark mark;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: AppCard(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                AppSymbol(symbol, size: 44),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        result.kind.label,
                        style: AppTextStyles.body(
                          fontSize: 16,
                          height: 1.3,
                          fontWeight: FontWeight.w600,
                        ).copyWith(color: context.inkColor),
                      ),
                      const SizedBox(height: 2),
                      mark,
                    ],
                  ),
                ),
              ],
            ),
            if (result.status != DeviationStatus.suppressed &&
                result.body.trim().isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                result.body,
                style: AppTextStyles.body(
                  fontSize: 14,
                  height: 1.5,
                ).copyWith(color: context.mutedColor),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
