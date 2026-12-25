import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/calendar_day.dart';
import '../../../widgets/widgets.dart';
import '../application/cycle_tracker_controller.dart';
import '../domain/cycle_models.dart';
import '../domain/insights_extras.dart';
import '../domain/insights_summary.dart';
import 'insights_charts.dart';
import 'insights_section.dart';

/// "3 Nov – 1 Dec", with a year where it is not this one.
String cycleSpan(InsightCycle cycle, DateTime today) {
  final from = DateFormat(
    cycle.start.year == today.year ? 'd MMM' : 'd MMM y',
  ).format(cycle.start);
  final next = cycle.next;
  if (next == null) return 'Since $from';
  final last = addCalendarDays(next, -1);
  final short = DateFormat('d MMM');
  return cycle.start.year == last.year && last.year != today.year
      ? '${short.format(cycle.start)} – ${DateFormat('d MMM y').format(last)}'
      : '$from – ${short.format(last)}';
}

/// Every recorded cycle as a bar, newest first.
class CycleHistorySection extends ConsumerStatefulWidget {
  const CycleHistorySection({
    super.key,
    required this.cycles,
    required this.prediction,
  });

  final List<InsightCycle> cycles;

  /// Null when estimates are paused or turned off.
  final CyclePrediction? prediction;

  @override
  ConsumerState<CycleHistorySection> createState() =>
      _CycleHistorySectionState();
}

class _CycleHistorySectionState extends ConsumerState<CycleHistorySection> {
  static const _first = 6;
  // One or two more are simply shown.
  late int _shown = widget.cycles.length <= _first + 2
      ? widget.cycles.length
      : _first;

  @override
  Widget build(BuildContext context) {
    final cycles = widget.cycles;
    final shown = cycles.take(_shown).toList();
    final finished = cycles.where((cycle) => !cycle.isCurrent).toList();
    final estimate = _estimate(cycles.first);
    final scale = math.min(
      60,
      [
        35,
        for (final cycle in shown) cycle.length ?? cycle.dayNow!,
        if (estimate != null) estimate.$2,
      ].reduce(math.max),
    );
    final today = ref.watch(
      cycleTrackerControllerProvider.select((s) => s.valueOrNull?.today),
    );
    final period = PhaseColors.of(context).period.fill;
    final gaps = {
      for (final gap
          in widget.prediction?.missedPeriodGaps ?? const <MissedPeriodGap>[])
        gap.eventId,
    };
    return InsightSection(
      title: 'Your cycles',
      answer: finished.isEmpty
          ? 'Day ${cycles.first.dayNow} of your first recorded cycle.'
          : '${countOf(finished.length, 'finished cycle')} recorded.',
      children: [
        Wrap(
          spacing: AppSpacing.lg,
          runSpacing: AppSpacing.xs,
          children: [
            _Key(color: period, label: 'Period'),
            if (estimate != null)
              _Key(
                color: period,
                outlined: true,
                label: 'Next period, estimated',
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        for (final cycle in shown)
          _CycleRow(
            cycle: cycle,
            today: today ?? cycle.start,
            scaleDays: scale,
            estimate: cycle.isCurrent ? estimate : null,
            maybeGap: gaps.contains(cycle.event.id),
            onTap: () => showCycleDetailSheet(
              context,
              cycle,
              maybeGap: gaps.contains(cycle.event.id),
            ),
          ),
        if (cycles.length > _shown)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              key: const ValueKey('insights-more-cycles'),
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              onPressed: () => setState(() => _shown += 12),
              child: Text(
                cycles.length - _shown <= 12
                    ? 'Show all ${cycles.length}'
                    : 'Show 12 more of ${cycles.length}',
              ),
            ),
          ),
      ],
    );
  }

  /// The days of [cycle] the next period is estimated to start on.
  (int, int)? _estimate(InsightCycle cycle) {
    final prediction = widget.prediction;
    if (prediction == null ||
        prediction.isTimingUnknown ||
        !cycle.isCurrent) {
      return null;
    }
    final from =
        calendarDaysBetween(cycle.start, prediction.periodRangeStart) + 1;
    final to = calendarDaysBetween(cycle.start, prediction.periodRangeEnd) + 1;
    return to < cycle.dayNow! || from < 1 ? null : (from, to);
  }
}

class _Key extends StatelessWidget {
  const _Key({required this.color, required this.label, this.outlined = false});
  final Color color;
  final String label;
  final bool outlined;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 18,
        height: 10,
        decoration: BoxDecoration(
          color: outlined ? null : color,
          borderRadius: BorderRadius.circular(AppRadii.pill),
          border: Border.all(color: color, width: 1.6),
        ),
      ),
      const SizedBox(width: 6),
      Flexible(child: Text(label, style: insightNote(context))),
    ],
  );
}

class _CycleRow extends StatelessWidget {
  const _CycleRow({
    required this.cycle,
    required this.today,
    required this.scaleDays,
    required this.estimate,
    required this.maybeGap,
    required this.onTap,
  });

  final InsightCycle cycle;
  final DateTime today;
  final int scaleDays;
  final (int, int)? estimate;

  /// A period in the middle was probably not recorded.
  final bool maybeGap;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final length = cycle.length;
    final span = cycleSpan(cycle, today);
    final value = length == null
        ? 'Day ${cycle.dayNow}'
        : countOf(length, 'day');
    final aside = cycle.excluded
        ? 'Left out'
        : maybeGap
        ? 'Maybe a gap'
        : length != null && !cycle.counts
        ? length > 90
              ? 'Maybe a gap'
              : 'Very short'
        : null;
    final strong = AppTextStyles.body(
      fontSize: 14,
      height: 1.3,
      fontWeight: FontWeight.w700,
    ).copyWith(color: context.inkColor);
    return Pressable(
      key: ValueKey('insights-cycle-${cycle.event.id}'),
      onTap: onTap,
      semanticLabel: span,
      semanticValue: [
        value,
        if (cycle.periodEnded)
          '${countOf(cycle.periodDays, 'day')} of bleeding'
        else
          'period end not recorded',
        if (aside != null) aside.toLowerCase(),
      ].join(', '),
      semanticHint: 'Tap for details',
      excludeChildSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    aside == null ? span : '$span · $aside',
                    style: insightNote(context),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(value, style: strong),
              ],
            ),
            const SizedBox(height: 5),
            CycleBar(
              days: length ?? cycle.dayNow!,
              periodDays: cycle.periodDays,
              scaleDays: scaleDays,
              estimate: estimate,
              hatched: cycle.excluded,
            ),
          ],
        ),
      ),
    );
  }
}

/// One cycle's facts, and whether estimates learn from it.
Future<void> showCycleDetailSheet(
  BuildContext context,
  InsightCycle cycle, {
  bool maybeGap = false,
}) => showAppSheet<void>(
  context: context,
  title: cycle.isCurrent ? 'This cycle' : 'Cycle details',
  child: CycleDetailPanel(cycle: cycle, maybeGap: maybeGap),
);

class CycleDetailPanel extends ConsumerWidget {
  const CycleDetailPanel({
    super.key,
    required this.cycle,
    this.maybeGap = false,
  });

  final InsightCycle cycle;

  /// Ask whether a period is missing from it.
  final bool maybeGap;

  Future<void> _exclude(
    BuildContext context,
    WidgetRef ref,
    CycleEvent event,
    bool excluded,
  ) async {
    try {
      await ref
          .read(cycleTrackerControllerProvider.notifier)
          .upsertPeriod(
            startDate: event.startDate,
            endDate: event.endDate,
            flow: event.flow,
            symptoms: event.symptoms,
            notes: event.notes,
            existingId: event.id,
            excludeFromPredictions: excluded,
            predictionExclusionReason: event.predictionExclusionReason,
          );
    } catch (_) {
      if (!context.mounted) return;
      showAppToast(
        context,
        message: 'Could not save. Your records are unchanged.',
        kind: ToastKind.error,
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final date = DateFormat('EEE d MMM y');
    // Read again, so the switch shows what is stored.
    final event =
        ref
            .watch(cycleTrackerControllerProvider)
            .valueOrNull
            ?.periods
            .where((period) => period.id == cycle.event.id)
            .firstOrNull ??
        cycle.event;
    final length = cycle.length;
    final days = length ?? cycle.dayNow!;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (label, value) in [
          ('Period started', date.format(cycle.start)),
          (
            'Bleeding',
            cycle.periodEnded
                ? '${countOf(cycle.periodDays, 'day')}, to '
                      '${DateFormat('d MMM').format(event.lastRecordedDay)}'
                : 'End not recorded',
          ),
          if (length != null)
            ('Cycle length', countOf(length, 'day'))
          else
            ('Today', 'Day ${cycle.dayNow}'),
          ('Logged', '${cycle.loggedDays} of ${countOf(days, 'day')}'),
          if (cycle.symptoms.isNotEmpty)
            (
              'Symptoms',
              [
                for (final (name, count) in cycle.symptoms.take(5))
                  '$name ($count)',
              ].join(', '),
            ),
        ])
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: MergeSemantics(
              child: Wrap(
                spacing: AppSpacing.lg,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Text(label, style: insightNote(context)),
                  Text(
                    value,
                    style: insightBody(
                      context,
                    ).copyWith(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
        if (maybeGap && !event.lengthConfirmed) ...[
          const SizedBox(height: AppSpacing.sm),
          InfoBanner(
            title: 'Is a period missing here?',
            message:
                'This is much longer than your other cycles. If you had a '
                'period in between, add it in the calendar.',
            actionLabel: 'It was this long',
            onAction: () => ref
                .read(cycleTrackerControllerProvider.notifier)
                .confirmCycleLength(event.id),
          ),
        ] else if (length != null && !cycle.counts && !cycle.excluded)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Text(
              length > 90
                  ? 'Gaps over 90 days are not counted, because a period may '
                        'not have been recorded.'
                  : 'Cycles under 15 days are not counted, because bleeding '
                        'between periods can look like one.',
              style: insightNote(context),
            ),
          ),
        if (!cycle.isCurrent) ...[
          const SizedBox(height: AppSpacing.sm),
          SwitchRow(
            key: const ValueKey('insights-exclude'),
            title: 'Leave out of estimates',
            description:
                event.predictionExclusionReason ??
                'For a cycle that was not usual for you, like after illness.',
            value: event.excludeFromPredictions,
            onChanged: (excluded) => _exclude(context, ref, event, excluded),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        PrimaryButton(
          label: 'Open in calendar',
          icon: AppIcons.calendar,
          outlined: true,
          onPressed: () {
            ref
                .read(cycleTrackerControllerProvider.notifier)
                .selectDate(cycle.start);
            Navigator.of(context).pop();
            context.go(AppRoutes.calendar);
          },
        ),
      ],
    );
  }
}

/// How much cycle length varies, in words and as one dot for each cycle.
class RegularitySection extends StatelessWidget {
  const RegularitySection({
    super.key,
    required this.regularity,
    required this.lengths,
  });

  final RegularityScore regularity;
  final List<int> lengths;

  @override
  Widget build(BuildContext context) {
    final spread = regularity.longest - regularity.shortest;
    return InsightSection(
      title: 'How regular they are',
      answer: spread == 0
          ? 'All ${regularity.longest} days long.'
          : '${regularity.shortest} to ${regularity.longest} days, so they '
                'vary by up to ${countOf(spread, 'day')}.',
      note:
          'Your last ${regularity.cycles} counted cycles, one dot each. '
          '${spread <= 7
              ? 'A difference of up to 7 to 9 days is usually described as regular.'
              : spread <= 9
              ? 'A difference of up to 7 to 9 days is usually described as regular, depending on age.'
              : 'That is more than the 7 to 9 days usually described as regular. It is often harmless, but worth mentioning at an appointment, sooner if it is new for you.'}',
      children: [
        DotLine(values: lengths, label: (value) => countOf(value, 'day')),
      ],
    );
  }
}

/// How far recent estimates were from the period that came.
class AccuracySection extends StatelessWidget {
  const AccuracySection({super.key, required this.accuracy});
  final PredictionAccuracy accuracy;

  @override
  Widget build(BuildContext context) {
    final checks = accuracy.checks;
    final off = accuracy.averageAbsoluteError;
    final text = off.toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '');
    final ranged = checks.where((c) => c.withinRange != null).length;
    return InsightSection(
      title: 'How close estimates came',
      answer: checks.length == 1
          ? 'The last estimate was off by ${countOf(checks.single.errorDays.abs(), 'day')}.'
          : 'The last ${checks.length} estimates were off by $text '
                '${text == '1' ? 'day' : 'days'} on average.',
      note:
          '${ranged == 0 ? '' : '${accuracy.insideRange} of $ranged periods '
                    'started inside the range shown. '}'
          'Worked out again for each period from what was recorded before it.',
      children: [
        DotLine(
          values: [for (final check in checks) check.errorDays],
          label: (value) => countOf(value, 'day'),
          zeroLabel: 'On the day',
        ),
      ],
    );
  }
}
