import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_settings_provider.dart';
import '../../../core/providers/today_provider.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/units.dart';
import '../../../core/utils/calendar_day.dart';
import '../../../widgets/widgets.dart';
import '../application/cycle_review_providers.dart';
import '../application/cycle_tracker_controller.dart';
import '../application/insights_controller.dart';
import '../application/life_stage_provider.dart';
import '../domain/insights_extras.dart';
import '../domain/insights_summary.dart';
import '../domain/life_stage.dart';
import 'calendar_screen.dart' show calendarEditRequestProvider;
import 'insights_cycles.dart';
import 'insights_patterns.dart';
import 'insights_section.dart';
import 'period_import_screen.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Insights
//
// One finding in words, then the cycles it came from, then everything that can
// be counted: how regular they are, how close estimates came, what symptoms
// come when, sleep and mood across the cycle, temperature, pain.
//
// A section appears once there is enough for it to say something. What is
// still missing is named once, at the end, with a way to add it, instead of a
// page of empty cards.
//
// The counting is in domain/insights_summary.dart. These widgets only say it.
// ─────────────────────────────────────────────────────────────────────────────

class InsightsScreen extends ConsumerStatefulWidget {
  const InsightsScreen({super.key});

  @override
  ConsumerState<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends ConsumerState<InsightsScreen> {
  /// What was last shown. The tab stays alive in the background, where nothing
  /// is worked out again until someone looks.
  AsyncValue<InsightsSummary> _shown = const AsyncLoading();

  @override
  Widget build(BuildContext context) {
    if (TickerMode.valuesOf(context).enabled) {
      _shown = ref.watch(insightsProvider);
    }
    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: GlassAppBar(title: const Text('Insights')),
      body: _shown.when(
        skipLoadingOnReload: true,
        loading: () => _page(context, const [
          SizedBox(height: AppSpacing.md),
          SkeletonListRows(
            count: 5,
            semanticLabel: 'Working out your insights',
          ),
        ]),
        error: (_, __) => _page(context, [
          EmptyState(
            icon: AppIcons.refresh,
            title: 'Could not open your insights',
            message: 'Your records are still on this phone.',
            actionLabel: 'Try again',
            onAction: () => ref.invalidate(insightsProvider),
          ),
        ]),
        data: (summary) => summary.cycles.isEmpty
            ? _page(context, const [_NoPeriods()])
            : _page(context, _sections(context, summary)),
      ),
    );
  }

  Widget _page(BuildContext context, List<Widget> children) => LayoutBuilder(
    builder: (context, constraints) {
      final side = constraints.maxWidth > AppLayout.maxContentWidth
          ? (constraints.maxWidth - AppLayout.maxContentWidth) / 2 +
                AppSpacing.xxl
          : constraints.maxWidth < AppLayout.narrowWidth
          ? AppSpacing.md
          : AppSpacing.lg;
      return ListView.separated(
        padding: EdgeInsets.fromLTRB(
          side,
          AppSpacing.sm + MediaQuery.paddingOf(context).top,
          side,
          AppSpacing.xxl + MediaQuery.paddingOf(context).bottom,
        ),
        itemCount: children.length,
        separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
        itemBuilder: (_, index) => children[index],
      );
    },
  );

  List<Widget> _sections(BuildContext context, InsightsSummary summary) {
    final policy = ref.watch(estimatePolicyProvider);
    final units = ref.watch(appSettingsSyncProvider.select((s) => s.units));
    final tracker = ref.watch(cycleTrackerControllerProvider).valueOrNull;
    final between =
        policy.stage == LifeStage.pregnant ||
        policy.stage == LifeStage.postpartum;
    final cycles = [
      for (final cycle in summary.cycles)
        // A cycle does not run through a pregnancy.
        if (!between || !cycle.isCurrent) cycle,
    ];
    final accuracy = summary.accuracy;
    final repeating = [
      for (final row in summary.symptoms)
        if (row.cycles >= 2) row,
    ];
    return [
      FindingCard(
        finding: between && summary.finding.kind == FindingKind.firstCycle
            ? Finding(FindingKind.none, policy.explanation!, '')
            : summary.finding,
      ),
      if (cycles.isNotEmpty)
        CycleHistorySection(
          cycles: cycles,
          prediction: policy.period ? tracker?.prediction : null,
        ),
      if (summary.regularity case final regularity?)
        RegularitySection(
          regularity: regularity,
          lengths: [
            for (final cycle in summary.cycles.where((c) => c.counts))
              cycle.length!,
          ].take(regularity.cycles).toList(),
        ),
      if (policy.period && accuracy != null)
        AccuracySection(accuracy: accuracy)
      else if (!policy.period && policy.explanation != null && !between)
        InsightNote(text: policy.explanation!),
      if (repeating.isNotEmpty)
        SymptomTimingSection(
          rows: repeating,
          summary: summary,
          periodDays: tracker?.preferences.averagePeriodLength ?? 5,
        ),
      if (PartsSection.hasEnough(summary)) PartsSection(summary: summary),
      if (summary.temperatures.isNotEmpty)
        TemperatureSection(
          cycles: summary.temperatures,
          unit: units.temperature,
          // A cover line is about ovulation, so it follows fertility.
          coverLine: policy.fertility,
        ),
      if (summary.pain.painDays >= 3) PainSection(summary: summary),
      if (summary.weights.length >= 3)
        WeightSection(weights: summary.weights, unit: units.weight),
      if (_missing(context, summary, units) case final missing
          when missing.isNotEmpty)
        MissingSection(items: missing),
      const _More(),
      const InsightNote(
        text:
            'These are counts of what you logged. They cannot say why '
            'something happens, and they are not a diagnosis.',
      ),
    ];
  }

  /// What would show more, most useful first, each with a way to do it.
  List<MissingInsight> _missing(
    BuildContext context,
    InsightsSummary summary,
    Units units,
  ) => [
    if (summary.completed < minCyclesForInsight)
      MissingInsight(
        title: 'How regular your cycles are',
        needs:
            'Needs $minCyclesForInsight finished cycles. You have '
            '${summary.completed}.',
        action: 'Add past periods',
        onTap: () => _addPastPeriods(context, ref),
      ),
    if (summary.symptoms.every((row) => row.cycles < 2))
      MissingInsight(
        title: 'When symptoms come',
        needs: 'Needs the same symptom logged in 2 cycles.',
        action: 'Log today',
        onTap: () => _logToday(context),
      ),
    if (!PartsSection.hasEnough(summary))
      MissingInsight(
        title: 'Sleep, energy and mood across your cycle',
        needs:
            'Needs $kMinDaysPerPart logged days during periods and '
            '$kMinDaysPerPart at other times, in finished cycles.',
        action: 'Log today',
        onTap: () => _logToday(context),
      ),
  ];

  void _logToday(BuildContext context) {
    final tracker = ref.read(cycleTrackerControllerProvider);
    if (tracker.valueOrNull case final state?) {
      ref.read(cycleTrackerControllerProvider.notifier).selectDate(state.today);
    }
    context.go(AppRoutes.log);
  }
}

/// Opens the calendar ready to mark days, a cycle back from today.
void _addPastPeriods(BuildContext context, WidgetRef ref) {
  ref.read(calendarEditRequestProvider.notifier).state = addCalendarDays(
    ref.read(todayProvider),
    -28,
  );
  context.go(AppRoutes.calendar);
}

/// Nothing recorded: say what this page needs and offer both ways to do it.
class _NoPeriods extends ConsumerWidget {
  const _NoPeriods();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.xxxl),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EmptyState(
          icon: AppIcons.chart,
          title: 'Start with your last few periods',
          message:
              'Dates you remember are enough. Three finished cycles show how '
              'regular they are.',
          actionLabel: 'Add past periods',
          onAction: () => _addPastPeriods(context, ref),
        ),
        Center(
          child: TextButton(
            key: const ValueKey('insights-import'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const PeriodImportScreen(),
              ),
            ),
            child: const Text('Import from a file'),
          ),
        ),
      ],
    ),
  );
}

/// The two pages that go further with the same records.
class _More extends ConsumerWidget {
  const _More();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final showChecks = ref.watch(
      appSettingsSyncProvider.select((s) => s.showDeviationNotices),
    );
    final report = showChecks ? ref.watch(cycleDeviationReportProvider) : null;
    final found = report == null
        ? 0
        : report.detected.length + report.worthNoting.length;
    return GlassGroup(
      children: [
        ListRow(
          key: const ValueKey('insights-cycle-review'),
          icon: found > 0 ? AppIcons.deviation : AppIcons.story,
          title: 'Cycle review',
          subtitle: switch (found) {
            0 => 'Your year, and checks for unusual patterns',
            1 => '1 pattern worth a look',
            _ => '$found patterns worth a look',
          },
          showChevron: true,
          onTap: () => context.push(AppRoutes.cycleReview),
        ),
        ListRow(
          icon: AppIcons.pdf,
          title: 'Report for an appointment',
          subtitle: 'Choose what to include, then share it',
          showDivider: false,
          showChevron: true,
          onTap: () => context.push(AppRoutes.healthReport),
        ),
      ],
    );
  }
}
