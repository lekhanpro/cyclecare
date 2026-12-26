import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/app_settings_provider.dart';
import '../../../core/providers/today_provider.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/calendar_day.dart';
import '../../../widgets/widgets.dart';
import '../application/cycle_tracker_controller.dart';
import '../application/life_stage_provider.dart';
import '../domain/cycle_deviations.dart';
import '../domain/cycle_models.dart';
import '../domain/insights_extras.dart';
import '../domain/insights_summary.dart';
import 'calendar_screen.dart' show calendarDayRequestProvider;
import 'insights_all_cycles.dart';
import 'insights_charts.dart';
import 'insights_section.dart';
import 'log_tiles.dart' show recordedSymbol;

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

/// How cycles are drawn on this page and on the one with all of them.
@immutable
class CycleLook {
  const CycleLook({
    required this.today,
    required this.scaleDays,
    required this.lutealLength,
    required this.fertility,
    required this.ovulation,
    this.prediction,
    this.symptom,
  });

  /// Reads what may be shown. Every estimate goes through the policy.
  factory CycleLook.watch(
    WidgetRef ref,
    List<InsightCycle> cycles, {
    String? symptom,
  }) {
    final policy = ref.watch(estimatePolicyProvider);
    final tracker = ref.watch(cycleTrackerControllerProvider).valueOrNull;
    final prediction = tracker?.prediction;
    final look = CycleLook(
      today: ref.watch(todayProvider),
      scaleDays: 0,
      lutealLength:
          prediction?.lutealLength ??
          tracker?.preferences.lutealPhaseLength ??
          14,
      fertility: policy.fertility,
      ovulation:
          policy.fertility &&
          ref.watch(appSettingsSyncProvider.select((s) => s.showOvulation)),
      prediction: policy.period ? prediction : null,
      symptom: symptom,
    );
    return look._scaled(
      math.min(
        60,
        [
          35,
          for (final cycle in cycles) cycle.length ?? cycle.dayNow!,
          if (cycles.isNotEmpty) ?look._nextPeriod(cycles.first)?.$2,
        ].reduce(math.max),
      ),
    );
  }

  final DateTime today;

  /// Days the full width stands for, the same for every cycle.
  final int scaleDays;
  final int lutealLength;
  final bool fertility;
  final bool ovulation;

  /// Null when period estimates are paused or turned off.
  final CyclePrediction? prediction;

  /// The one shown under the bars, or null.
  final String? symptom;

  CycleLook _scaled(int days) => CycleLook(
    today: today,
    scaleDays: days,
    lutealLength: lutealLength,
    fertility: fertility,
    ovulation: ovulation,
    prediction: prediction,
    symptom: symptom,
  );

  /// A period in the middle was probably not recorded.
  bool maybeGap(InsightCycle cycle) =>
      prediction?.missedPeriodGaps.any((g) => g.eventId == cycle.event.id) ??
      false;

  /// The days of [cycle] the next period is estimated to start on.
  (int, int)? _nextPeriod(InsightCycle cycle) {
    final forecast = prediction;
    if (forecast == null || forecast.isTimingUnknown || !cycle.isCurrent) {
      return null;
    }
    final from =
        calendarDaysBetween(cycle.start, forecast.periodRangeStart) + 1;
    final to = calendarDaysBetween(cycle.start, forecast.periodRangeEnd) + 1;
    return to < cycle.dayNow! || from < 1 ? null : (from, to);
  }

  int? _ovulation(InsightCycle cycle) {
    if (!fertility) return null;
    if (!cycle.isCurrent) return cycle.estimatedOvulation(lutealLength);
    final forecast = prediction;
    // Late: ovulation came later than estimated, or not at all.
    if (forecast == null || forecast.isTimingUnknown || forecast.isLate) {
      return null;
    }
    final day = calendarDaysBetween(cycle.start, forecast.ovulationDate) + 1;
    return day < 1 ? null : day;
  }

  CycleBarMarks marksFor(InsightCycle cycle) {
    final day = _ovulation(cycle);
    return CycleBarMarks(
      flow: cycle.flow,
      fertile: day == null ? null : (math.max(1, day - 5), day),
      ovulation: ovulation ? day : null,
      nextPeriod: _nextPeriod(cycle),
      symptom: symptom == null ? null : cycle.symptomDays[symptom] ?? const [],
    );
  }
}

/// The latest cycles as bars, with one symptom under them.
class CycleHistorySection extends ConsumerStatefulWidget {
  const CycleHistorySection({super.key, required this.cycles});

  final List<InsightCycle> cycles;

  /// Shown here. The rest are on a page of their own.
  static const shown = 6;

  @override
  ConsumerState<CycleHistorySection> createState() =>
      _CycleHistorySectionState();
}

class _CycleHistorySectionState extends ConsumerState<CycleHistorySection> {
  late String? _symptom = cycleSymptoms(widget.cycles).firstOrNull;

  @override
  Widget build(BuildContext context) {
    final cycles = widget.cycles;
    final shown = cycles.take(CycleHistorySection.shown).toList();
    final finished = cycles.where((cycle) => !cycle.isCurrent).length;
    final look = CycleLook.watch(ref, shown, symptom: _symptom);
    return InsightSection(
      title: 'Your cycles',
      answer: finished == 0
          ? 'Day ${cycles.first.dayNow} of your first recorded cycle.'
          : '${countOf(finished, 'finished cycle')} recorded.',
      children: [
        CycleKey(look: look, cycles: shown),
        SymptomChoice(
          symptoms: cycleSymptoms(cycles),
          value: _symptom,
          bleed: 18,
          onChanged: (symptom) => setState(() => _symptom = symptom),
        ),
        DayAxis(days: look.scaleDays),
        for (final cycle in shown) CycleRow(cycle: cycle, look: look),
        if (cycles.length > shown.length)
          ListRow(
            key: const ValueKey('insights-all-cycles'),
            title: 'See all cycles',
            showChevron: true,
            showDivider: false,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => AllCyclesPage(symptom: _symptom),
              ),
            ),
          ),
      ],
    );
  }
}

/// Symptoms worth offering under the bars: logged in the last year of cycles,
/// most days first.
List<String> cycleSymptoms(List<InsightCycle> cycles) {
  final days = <String, int>{};
  for (final cycle in cycles.take(kRecentCycles + 1)) {
    for (final (name, count) in cycle.symptoms) {
      days[name] = (days[name] ?? 0) + count;
    }
  }
  return days.keys.toList()..sort((a, b) => days[b]!.compareTo(days[a]!));
}

/// Chooses the one symptom shown under the bars. A long set runs off the edge
/// of the card.
class SymptomChoice extends StatelessWidget {
  const SymptomChoice({
    super.key,
    required this.symptoms,
    required this.value,
    required this.onChanged,
    this.bleed = 0,
  });

  final List<String> symptoms;
  final String? value;
  final ValueChanged<String?> onChanged;

  /// The padding the row runs through on both sides.
  final double bleed;

  @override
  Widget build(BuildContext context) {
    if (symptoms.isEmpty) return const SizedBox(height: AppSpacing.sm);
    final height = math.max(
      48.0,
      MediaQuery.textScalerOf(context).scale(15) * 1.3 + 14,
    );
    // The tick of a chosen pill stands over its edge.
    const over = 4.0;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: 'Symptom under each cycle',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md - over),
        child: SizedBox(
          height: height + over * 2,
          child: LayoutBuilder(
            builder: (context, constraints) => OverflowBox(
              maxWidth: constraints.maxWidth + bleed * 2,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.symmetric(horizontal: bleed),
                itemCount: symptoms.length + 1,
                separatorBuilder: (_, __) =>
                    const SizedBox(width: AppSpacing.sm),
                itemBuilder: (context, i) {
                  if (i == 0) {
                    return ItemPill(
                      label: 'None',
                      exclusive: true,
                      selected: value == null,
                      onTap: () => onChanged(null),
                    );
                  }
                  final symptom = symptoms[i - 1];
                  return ItemPill(
                    key: ValueKey('insights-lane-$symptom'),
                    label: symptom,
                    symbol: recordedSymbol(symptom),
                    icon: AppIcons.tag,
                    tone: AppTone.violet,
                    exclusive: true,
                    selected: value == symptom,
                    onTap: () => onChanged(symptom),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// What the parts of a bar mean. Only what is drawn is listed.
class CycleKey extends StatelessWidget {
  const CycleKey({super.key, required this.look, required this.cycles});

  final CycleLook look;
  final List<InsightCycle> cycles;

  @override
  Widget build(BuildContext context) {
    final phases = PhaseColors.of(context);
    final marks = [for (final cycle in cycles) look.marksFor(cycle)];
    Widget swatch(Widget child) =>
        SizedBox(width: 24, height: 11, child: Center(child: child));
    Widget outline(Color color) => swatch(
      DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadii.pill),
          border: Border.all(color: color, width: 1.6),
        ),
        child: const SizedBox.expand(),
      ),
    );
    return Wrap(
      spacing: AppSpacing.md,
      runSpacing: AppSpacing.xs,
      children: [
        for (final (mark, label) in [
          (
            swatch(
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadii.pill),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final flow in const [
                      FlowIntensity.light,
                      FlowIntensity.medium,
                      FlowIntensity.heavy,
                    ])
                      Expanded(
                        child: ColoredBox(color: flowShade(context, flow)),
                      ),
                  ],
                ),
              ),
            ),
            'Period, light to heavy',
          ),
          if (marks.any((m) => m.fertile != null))
            (outline(phases.fertile.text), 'Fertile days, estimated'),
          if (marks.any((m) => m.ovulation != null))
            (
              swatch(
                Container(
                  width: 11,
                  height: 11,
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: phases.ovulation.text,
                      width: 1.6,
                    ),
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: phases.ovulation.text,
                    ),
                  ),
                ),
              ),
              'Ovulation, estimated',
            ),
          if (marks.any((m) => m.nextPeriod != null))
            (outline(phases.period.text), 'Next period, estimated'),
        ])
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ExcludeSemantics(child: mark),
              const SizedBox(width: 6),
              Flexible(child: Text(label, style: insightNote(context))),
            ],
          ),
      ],
    );
  }
}

/// One cycle: its dates, its length and its bar. A tap opens the details.
class CycleRow extends StatelessWidget {
  const CycleRow({super.key, required this.cycle, required this.look});

  final InsightCycle cycle;
  final CycleLook look;

  @override
  Widget build(BuildContext context) {
    final length = cycle.length;
    final span = cycleSpan(cycle, look.today);
    final maybeGap = look.maybeGap(cycle);
    final marks = look.marksFor(cycle);
    final value = length == null
        ? 'Day ${cycle.dayNow}'
        : countOf(length, 'day');
    final aside = cycle.excluded
        ? 'Left out'
        : cycle.hormonal
        ? 'On hormones'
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
    final symptomDays = marks.symptom;
    return Pressable(
      key: ValueKey('insights-cycle-${cycle.event.id}'),
      onTap: () => showCycleDetailSheet(context, cycle, maybeGap: maybeGap),
      semanticLabel: span,
      semanticValue: [
        value,
        if (cycle.periodEnded)
          '${countOf(cycle.periodDays, 'day')} of bleeding'
        else
          'period end not recorded',
        if (aside != null) aside.toLowerCase(),
        if (marks.fertile case (final from, final to)?)
          'estimated fertile days $from to $to',
        if (marks.ovulation case final day?) 'estimated ovulation day $day',
        if (symptomDays != null)
          symptomDays.isEmpty
              ? '${look.symptom} not logged'
              : '${look.symptom} on ${symptomDays.length == 1 ? 'day' : 'days'} '
                    '${symptomDays.join(', ')}',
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
              scaleDays: look.scaleDays,
              marks: marks,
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
        if (cycle.symptoms.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text('Days with symptoms', style: insightNote(context)),
          const SizedBox(height: 6),
          RecordedCounts(counts: cycle.symptoms.take(6).toList()),
          const SizedBox(height: 6),
        ],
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
        ] else if (cycle.hormonal)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Text(
              'This began while you used hormonal contraception, so it is '
              'not counted as a cycle and no ovulation is placed in it.',
              style: insightNote(context),
            ),
          )
        else if (length != null && !cycle.counts && !cycle.excluded)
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
            ref.read(calendarDayRequestProvider.notifier).state = cycle.start;
            // The sheet may be over the page with all the cycles.
            Navigator.of(context).popUntil((route) => route.isFirst);
            context.go(AppRoutes.calendar);
          },
        ),
      ],
    );
  }
}

/// How long each cycle was, over the range usually described.
///
/// The band and the sentence that judges the spread follow the pattern
/// checks: left out where they are paused (hormonal contraception, pregnancy,
/// after a birth or loss) or hidden, and in the first years of periods worded
/// as the check words it, with 21 to 45 days.
class RegularitySection extends StatelessWidget {
  const RegularitySection({
    super.key,
    required this.regularity,
    required this.cycles,
    this.report,
    this.age,
  });

  final RegularityScore regularity;

  /// The counted ones, newest first.
  final List<InsightCycle> cycles;

  /// The pattern checks. Null when the person hid them.
  final CycleDeviationReport? report;
  final int? age;

  @override
  Widget build(BuildContext context) {
    final spread = regularity.longest - regularity.shortest;
    final band = DeviationThresholds.usualCycleDays(age);
    final oldestFirst = cycles.take(regularity.cycles).toList().reversed;
    final report = this.report;
    final judged = report != null && !report.isSuppressed;
    final teen = age != null && age! < DeviationThresholds.teenAge;
    return InsightSection(
      title: 'How regular they are',
      answer: spread == 0
          ? 'All ${regularity.longest} days long.'
          : '${regularity.shortest} to ${regularity.longest} days, so they '
                'vary by up to ${countOf(spread, 'day')}.',
      note: !judged
          ? report?.suppression.explanation
          : teen
          ? 'In the first years of periods, ${band.$1} to ${band.$2} days is '
                'usual, and cycles often vary.'
                '${report.of(CycleDeviationKind.irregularCycles).isWorthNoting ? ' $deviationNoteCare' : ''}'
          : spread <= 7
          ? 'A difference of up to 7 to 9 days is usually described as regular.'
          : spread <= 9
          ? 'A difference of up to 7 to 9 days is usually described as regular, depending on age.'
          : 'That is more than the 7 to 9 days usually described as regular. It is often harmless, but worth mentioning at an appointment, sooner if it is new for you.',
      children: [
        TrendLine(
          values: [for (final cycle in oldestFirst) cycle.length!],
          labels: [
            for (final cycle in oldestFirst)
              DateFormat.MMM().format(cycle.start),
          ],
          band: band,
          showBand: judged,
        ),
        if (judged) ...[
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              ExcludeSemantics(
                child: Container(
                  width: 18,
                  height: 11,
                  decoration: BoxDecoration(
                    color: PhaseColors.of(context).fertile.surface,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Usual range${teen ? ' at your age' : ''}, '
                  '${band.$1} to ${band.$2} days',
                  style: insightNote(context),
                ),
              ),
            ],
          ),
        ],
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
          zeroLabel: 'On the day',
        ),
      ],
    );
  }
}
