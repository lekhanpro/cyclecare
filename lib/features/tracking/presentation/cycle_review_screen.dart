import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/app_settings_provider.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../application/cycle_review_providers.dart';
import '../domain/cycle_deviations.dart';
import '../domain/cycle_story.dart';

/// Cycle review: a year of records in plain numbers, and four record checks
/// modelled on Apple Health's cycle-deviation notices.
///
/// Nothing here is a diagnosis. "Not enough records" is a separate state from
/// "checked, nothing found", and every finding ends with the care note.
class CycleReviewScreen extends ConsumerWidget {
  const CycleReviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final story = ref.watch(cycleStoryProvider);
    final report = ref.watch(cycleDeviationReportProvider);
    final showChecks = ref.watch(appSettingsSyncProvider).showDeviationNotices;
    return GlassPageScaffold(
      title: 'Cycle review',
      children: [
        Text(
          'Your year, in records.',
          style: AppTextStyles.heading(fontSize: 30),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Built only from what you logged. Estimates and guesses are left out.',
          style: AppTextStyles.body(
            fontSize: 15,
            height: 1.45,
          ).copyWith(color: context.mutedColor),
        ),
        const SectionGap(),
        if (story == null)
          const SkeletonListRows()
        else
          _StorySection(story: story),
        const SectionGap(large: true),
        Semantics(
          header: true,
          child: const SectionHeader(
            title: 'Cycle pattern checks',
            subtitle: 'Four checks on your recorded periods',
          ),
        ),
        if (!showChecks)
          InfoBanner(
            icon: AppIcons.eyeOff,
            message:
                'Pattern checks are hidden. You can show them again in '
                'Settings › Calendar & predictions.',
            actionLabel: 'Show checks',
            onAction: () => ref
                .read(appSettingsProvider.notifier)
                .setShowDeviationNotices(true),
          )
        else if (report == null)
          const SkeletonListRows()
        else
          _ChecksSection(report: report),
      ],
    );
  }
}

class _StorySection extends StatelessWidget {
  const _StorySection({required this.story});
  final CycleStory story;

  String _days(double? value) =>
      value == null ? '—' : value.toStringAsFixed(value % 1 == 0 ? 0 : 1);

  @override
  Widget build(BuildContext context) {
    if (!story.hasData) {
      return EmptyStateView(
        icon: AppIcons.story,
        title: 'Your story starts with a log',
        message:
            'Record a period or log a day and a summary of the last '
            'twelve months appears here.',
        actionLabel: 'Log today',
        actionIcon: AppIcons.plus,
        onAction: () => context.go(AppRoutes.log),
      );
    }
    final range =
        '${DateFormat.yMMM().format(story.from)} – ${DateFormat.yMMM().format(story.to)}';
    final enough = story.cyclesRecorded >= CycleStory.minSamples;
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
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: StatTile(
                  label: 'Periods started',
                  value: '${story.periodsStarted}',
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: StatTile(
                  label: 'Days logged',
                  value: '${story.loggedDays}',
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: StatTile(
                  label: 'Longest streak',
                  value: '${story.longestStreak}',
                  unit: story.longestStreak == 1 ? 'day' : 'days',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: StatTile(
                  label: 'Average cycle',
                  value: enough ? _days(story.averageCycleLength) : '—',
                  unit: enough && story.averageCycleLength != null
                      ? 'days'
                      : null,
                  caption: enough
                      ? 'From ${story.cyclesRecorded} cycles'
                      : 'Needs ${CycleStory.minSamples} recorded cycles',
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: StatTile(
                  label: 'Average period',
                  value: _days(story.averagePeriodLength),
                  unit: story.averagePeriodLength == null ? null : 'days',
                  caption: story.periodLengthSamples == 0
                      ? 'Needs recorded end days'
                      : 'From ${story.periodLengthSamples} with an end day',
                ),
              ),
            ],
          ),
        ),
        if (story.cyclesExcluded > 0) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            '${story.cyclesExcluded} ${story.cyclesExcluded == 1 ? 'cycle you excluded is' : 'cycles you excluded are'} left out of the averages.',
            style: AppTextStyles.body(
              fontSize: 13,
            ).copyWith(color: context.mutedColor),
          ),
        ],
        if (story.topSymptoms.isNotEmpty || story.topMoods.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          GlassGroup(
            children: [
              if (story.topSymptoms.isNotEmpty)
                ListRow(
                  icon: AppIcons.symptoms,
                  title: 'Most logged symptoms',
                  subtitle: story.topSymptoms
                      .map((s) => '${s.symptom} (${s.count})')
                      .join(', '),
                  showDivider: false,
                ),
              if (story.topMoods.isNotEmpty)
                ListRow(
                  icon: AppIcons.moodHappy,
                  title: 'Most logged moods',
                  subtitle: story.topMoods
                      .map((m) => '${m.mood} (${m.count})')
                      .join(', '),
                  showDivider: false,
                ),
              if (story.mostCommonFlow != null)
                ListRow(
                  icon: AppIcons.flow,
                  title: 'Most common flow',
                  subtitle:
                      '${story.mostCommonFlow!.label}, on ${story.mostCommonFlowDays} of ${story.flowDays} flow days',
                  showDivider: false,
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _ChecksSection extends StatelessWidget {
  const _ChecksSection({required this.report});
  final CycleDeviationReport report;

  static IconData _icon(CycleDeviationKind kind) => switch (kind) {
    CycleDeviationKind.irregularCycles => AppIcons.cycle,
    CycleDeviationKind.infrequentPeriods => AppIcons.calendarRange,
    CycleDeviationKind.prolongedPeriods => AppIcons.flow,
    CycleDeviationKind.persistentSpotting => AppIcons.spotting,
    CycleDeviationKind.frequentCycles => AppIcons.calendarRange,
    CycleDeviationKind.longGap => AppIcons.calendar,
  };

  static String _status(DeviationStatus status) => switch (status) {
    DeviationStatus.detected => 'Pattern found',
    DeviationStatus.worthNoting => 'Worth noting',
    DeviationStatus.notDetected => 'Usual range',
    DeviationStatus.insufficientData => 'Not enough records yet',
    DeviationStatus.suppressed => 'Paused',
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
            icon: _icon(result.kind),
            status: _status(result.status),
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
    required this.icon,
    required this.status,
  });

  final CycleDeviationResult result;
  final IconData icon;
  final String status;

  @override
  Widget build(BuildContext context) {
    final detected = result.isDetected;
    final tone = detected ? AppColors.warning : context.accent.text;
    final toneSurface = detected
        ? AppColors.warning.withValues(alpha: context.isDark ? 0.24 : 0.12)
        : context.accent.surface;
    return MergeSemantics(
      child: AppCard(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: toneSurface,
                    borderRadius: BorderRadius.circular(AppRadii.tile + 2),
                  ),
                  child: Icon(icon, size: 18, color: tone),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    result.kind.label,
                    style: AppTextStyles.body(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ).copyWith(color: context.inkColor),
                  ),
                ),
                ListRowBadge(label: status),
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
