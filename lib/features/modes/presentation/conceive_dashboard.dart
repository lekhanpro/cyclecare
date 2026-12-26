import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/calendar_day.dart';
import '../../../widgets/widgets.dart';
import '../../pregnancy/domain/pregnancy_lists.dart';
import '../../pregnancy/presentation/care_widgets.dart';
import '../../pregnancy/presentation/dating_sheet.dart';
import '../../pregnancy/presentation/pregnancy_lists_view.dart';
import '../../stages/presentation/fertility_chart_screen.dart'
    show fertilityChartAllowed;
import '../../stages/stage_routes.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../../tracking/application/life_stage_provider.dart';
import '../../tracking/application/log_preferences_controller.dart';
import '../application/conceive_controller.dart';
import '../domain/conceive_guidance.dart';
import 'conceive_chart.dart';

/// Trying to conceive: today, then the chart, then tests and preparation.
class ConceiveDashboard extends ConsumerWidget {
  const ConceiveDashboard({super.key, required this.data, this.onHome = false});

  final CycleTrackerState data;

  /// Home's ring already gives the fertile days, so they are not said twice.
  final bool onHome;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final policy = ref.watch(estimatePolicyProvider);
    final choices =
        ref.watch(conceiveChoicesProvider).valueOrNull ??
        const ConceiveChoices();
    final notifier = ref.read(conceiveChoicesProvider.notifier);
    final start = currentCycleStart(data.periods, today);
    // Tests, mucus and sex are private sections. While they are hidden,
    // nothing here says what was logged in them.
    final hidePrivate = ref.watch(logPrivacyProvider);
    final positive = hidePrivate
        ? null
        : openPositiveTest(
            periods: data.periods,
            logs: data.logs,
            today: today,
            dismissed: choices.dismissedTest,
          );

    if (positive != null) {
      return _PositiveTest(
        day: positive,
        lastPeriod: start,
        onLater: () => trySave(context, () => notifier.dismissTest(positive)),
      );
    }

    if (choices.isQuietOn(today)) {
      return CareCard(
        title: 'Fertility details are off for now',
        lines: [
          'They come back after '
              '${DateFormat.MMMd().format(choices.quietUntil!)}.',
        ],
        children: [
          const SizedBox(height: AppSpacing.lg),
          PrimaryButton(
            label: 'Log today',
            onPressed: () => openTodayLog(context, ref),
          ),
          const SizedBox(height: AppSpacing.sm),
          TextButton(
            onPressed: () =>
                trySave(context, () => notifier.setQuietUntil(null)),
            child: const Text('Show them now'),
          ),
        ],
      );
    }

    final newPeriod =
        start != null &&
        calendarDaysBetween(start, today) <= 3 &&
        data.periods.length > 1;
    final fertile = policy.fertility
        ? fertileDaysFrom(data.prediction, today)
        : null;
    final likely = fertile == null
        ? null
        : mostLikelyFertile(data.prediction!, fertile);
    final chart = hidePrivate
        ? null
        : ConceiveChart.from(
            analytics: data.analytics,
            prediction: data.prediction,
            showFertility: policy.fertility,
            today: today,
          );
    final charted = chart != null && !chart.isEmpty;
    // Both pages are built from tests, mucus and sex, so there is no way in
    // while those are hidden, nor in a part of life they do not belong to.
    final tools = !hidePrivate && fertilityChartAllowed(policy);
    final advice = seekHelpAdvice(
      birthYear: data.preferences.profileBirthYear,
      tryingSince: choices.tryingSince,
      today: today,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (newPeriod) ...[
          CareCard(
            title: 'Not this month',
            lines: const [
              'Your period has started. That can be hard to see.',
              'There is nothing you need to do today.',
            ],
            children: [
              const SizedBox(height: AppSpacing.md),
              OutlinedButton(
                onPressed: () => trySave(
                  context,
                  () => notifier.setQuietUntil(addCalendarDays(today, 6)),
                ),
                child: const Text('Hide fertility details for a week'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (!onHome)
          AppCard(
            emphasis: CardEmphasis.floating,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Estimated fertile days',
                  style: careBody(context, size: 13),
                ),
                const SizedBox(height: AppSpacing.xs),
                Semantics(
                  header: true,
                  child: Text(
                    fertile == null
                        ? 'No estimate yet'
                        : dayRange(likely!.start, likely.end),
                    style: AppTextStyles.heading(
                      fontSize: 28,
                      height: 1.15,
                    ).copyWith(color: context.inkColor),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  fertile != null
                      ? fertileStatus(fertile, today, likely: likely)
                      : !policy.fertility
                      ? policy.explanation ??
                            'Fertile days are turned off in '
                                'Settings.'
                      : 'Log a period to see an estimate.',
                  style: careBody(context),
                ),
                if (fertile != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  _FertileStrip(days: fertile, likely: likely!, today: today),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Less likely, but possible: '
                    '${dayRange(fertile.start, fertile.end)}.',
                    style: careBody(context),
                  ),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton(
                      style: careLinkStyle,
                      onPressed: () => _explain(context),
                      child: const Text('Why these days?'),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                PrimaryButton(
                  label: 'Log today’s signs',
                  icon: AppIcons.plus,
                  onPressed: () => openTodayLog(context, ref),
                ),
              ],
            ),
          ),
        if (onHome && (charted || tools))
          const SectionHeader(title: 'Trying to conceive'),
        if (charted) ...[
          if (!onHome) const SectionGap(),
          ConceiveChartCard(chart: chart),
        ],
        if (tools) ...[
          if (!onHome || charted) const SizedBox(height: AppSpacing.md),
          GlassGroup(
            dividerInset: 72,
            padding: EdgeInsets.zero,
            children: [
              ListRow(
                key: const ValueKey('open-fertility-chart'),
                symbol: 'fertility_chart',
                title: 'Fertility chart',
                subtitle: 'All your signs together, one cycle at a time',
                showDivider: false,
                showChevron: true,
                onTap: () => context.push(StageRoutes.fertilityChart),
              ),
              // There is nothing to wait for on the days a period has begun.
              if (!newPeriod)
                ListRow(
                  key: const ValueKey('open-two-week-wait'),
                  symbol: 'two_week_wait',
                  title: 'Waiting to test',
                  subtitle: 'What is known, and when a test can tell you',
                  showDivider: false,
                  showChevron: true,
                  onTap: () => context.push(StageRoutes.twoWeekWait),
                ),
            ],
          ),
        ],
        if (!onHome || charted || tools) const SectionGap(),
        const SectionHeader(title: 'When to test'),
        if (fertile != null) ...[
          CareCard(
            symbol: 'lh_test_due',
            title: 'Ovulation test',
            lines: [
              today.isBefore(lhTestingStart(fertile))
                  ? 'From about '
                        '${DateFormat.MMMd().format(lhTestingStart(fertile))}. '
                        'The leaflet in your kit says how often.'
                  : today.isAfter(fertile.ovulation)
                  ? 'Next useful in your next cycle.'
                  : 'A good time to use one. The leaflet in your kit says '
                        'how often.',
            ],
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        CareCard(
          symbol: 'pregnancy_test_not_taken',
          title: 'Pregnancy test',
          lines: pregnancyTestAdvice(
            prediction: policy.period ? data.prediction : null,
            logs: hidePrivate ? const [] : data.logs,
            today: today,
          ),
        ),
        const SectionGap(),
        const SectionHeader(
          title: 'Before you conceive',
          subtitle: 'From the NHS',
        ),
        const ChecklistCard(
          kind: PregnancyListKind.preconception,
          suggestions: preconceptionChecklist,
        ),
        const SectionGap(),
        CareCard(
          symbol: 'appointment',
          title: advice.isTime
              ? 'Time to ask for help'
              : 'When to ask for help',
          lines: advice.lines,
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                style: careLinkStyle,
                onPressed: () =>
                    _tryingSince(context, notifier, choices, today),
                child: Text(
                  choices.tryingSince == null
                      ? 'Add when you started trying'
                      : 'Trying since '
                            '${DateFormat.yMMM().format(choices.tryingSince!)}',
                ),
              ),
            ),
          ],
        ),
        const SectionGap(),
        const SourceLinks(sources: conceiveSources),
      ],
    );
  }

  void _explain(BuildContext context) => showAppSheet<void>(
    context: context,
    title: 'Why these days?',
    child: Builder(
      builder: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(data.prediction!.ovulationBasis, style: careBody(sheet)),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Sperm can live for several days, so the days before ovulation '
            'count too.',
            style: careBody(sheet),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'This is an estimate. You can be fertile outside it, so it is not '
            'a way to avoid pregnancy.',
            style: careBody(sheet),
          ),
        ],
      ),
    ),
  );

  Future<void> _tryingSince(
    BuildContext context,
    ConceiveChoicesNotifier notifier,
    ConceiveChoices choices,
    DateTime today,
  ) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: choices.tryingSince ?? today,
      firstDate: DateTime(today.year - 10),
      lastDate: today,
      helpText: 'When did you start trying?',
    );
    if (picked == null || !context.mounted) return;
    await trySave(context, () => notifier.setTryingSince(picked));
  }
}

/// The fertile days one by one: filled where most likely, ringed today.
class _FertileStrip extends StatelessWidget {
  const _FertileStrip({
    required this.days,
    required this.likely,
    required this.today,
  });

  final FertileDays days;
  final ({DateTime start, DateTime end}) likely;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final all = calendarDayRange(days.start, days.end).toList();
    // A very uncertain estimate is a range in words, not rows of dots.
    if (all.length > 14) return const SizedBox.shrink();
    final swatch = PhaseColors.of(context).fertile;
    // The range is written out right above and below.
    return ExcludeSemantics(
      child: Column(
        children: [
          for (var row = 0; row < all.length; row += 7) ...[
            if (row > 0) const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                for (var i = row; i < row + 7; i++)
                  Expanded(
                    child: i >= all.length
                        ? const SizedBox.shrink()
                        : Column(
                            children: [
                              Text(
                                DateFormat.E().format(all[i]).substring(0, 1),
                                textScaler: TextScaler.noScaling,
                                style: careBody(context, size: 12),
                              ),
                              const SizedBox(height: AppSpacing.xxs),
                              SizedBox.square(
                                dimension: 32,
                                child: _disc(context, all[i], swatch),
                              ),
                            ],
                          ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _disc(BuildContext context, DateTime day, PhaseSwatch swatch) {
    final sure = !day.isBefore(likely.start) && !day.isAfter(likely.end);
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: sure ? swatch.fillStrong : swatch.surface,
        border: calendarDaysBetween(today, day) == 0
            ? Border.all(color: context.inkColor, width: 2)
            : null,
      ),
      child: Center(
        child: Text(
          '${day.day}',
          textScaler: TextScaler.noScaling,
          style: AppTextStyles.body(
            fontSize: 13,
            height: 1,
            fontWeight: FontWeight.w600,
          ).copyWith(color: sure ? swatch.onFillStrong : context.inkColor),
        ),
      ),
    );
  }
}

/// After a positive test: calm, and nothing assumed.
class _PositiveTest extends ConsumerWidget {
  const _PositiveTest({
    required this.day,
    required this.lastPeriod,
    required this.onLater,
  });

  final DateTime day;
  final DateTime? lastPeriod;
  final VoidCallback onLater;

  @override
  Widget build(BuildContext context, WidgetRef ref) => CareCard(
    title: 'You logged a positive test',
    lines: [
      'On ${DateFormat.MMMd().format(day)}. A positive result is very likely '
          'to be right.',
      'You can move to pregnancy tracking when you are ready. Whatever you '
          'decide next, a doctor, midwife or clinic can talk it through.',
    ],
    children: [
      const SizedBox(height: AppSpacing.lg),
      PrimaryButton(
        key: const ValueKey('start-pregnancy'),
        label: 'Set up pregnancy tracking',
        onPressed: () =>
            openPregnancyDates(context, ref, lastPeriod: lastPeriod),
      ),
      const SizedBox(height: AppSpacing.sm),
      PrimaryButton(label: 'Not now', outlined: true, onPressed: onLater),
    ],
  );
}
