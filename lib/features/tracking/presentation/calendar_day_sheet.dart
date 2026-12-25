import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../widgets/widgets.dart';
import '../../health/presentation/urgent_advice_card.dart';
import '../application/cycle_tracker_controller.dart';
import '../application/life_stage_provider.dart';
import '../domain/cycle_models.dart';
import '../domain/cycle_phase_model.dart';
import '../domain/day_probabilities.dart';
import '../domain/life_stage.dart';
import '../domain/logging_catalog.dart';
import 'calendar_period_editor.dart';
import 'log_fields.dart';
import 'period_start_prompt.dart';

/// The chance of period bleeding on a day, or null where none may be shown.
final periodLikelihoodProvider = Provider<double? Function(DateTime day)>((
  ref,
) {
  final allowed = ref.watch(estimatePolicyProvider.select((p) => p.period));
  final days = ref.watch(
    cycleTrackerControllerProvider.select(
      (s) => switch (s.valueOrNull?.prediction) {
        final p? when !p.isTimingUnknown => p.days,
        _ => null,
      },
    ),
  );
  if (!allowed || days == null) return (_) => null;
  return days.periodOn;
});

/// Bleeding less likely than this is not marked: a calendar where every day is
/// a little bit possible says nothing.
const _worthMarking = 0.15;

const _fertility = {
  DayStatus.fertile,
  DayStatus.fertilePossible,
  DayStatus.ovulation,
};

/// How a day is marked on the calendar and the week strip: [dayStatusProvider],
/// with the likely days on both sides of the estimate shown as well.
final markedStatusProvider = Provider<DayStatus Function(DateTime day)>((ref) {
  final statusFor = ref.watch(dayStatusProvider);
  final chanceOf = ref.watch(periodLikelihoodProvider);
  // Once a period is late, ovulation came later than estimated or not at all.
  // Drawing a fertile window that keeps sliding forward would look like news.
  final lateUntil = ref.watch(
    cycleTrackerControllerProvider.select(
      (s) => switch (s.valueOrNull?.prediction) {
        final p? when p.isLate => p.nextPeriodStart,
        _ => null,
      },
    ),
  );
  return (day) {
    var status = statusFor(day);
    if (lateUntil != null &&
        !day.isAfter(lateUntil) &&
        _fertility.contains(status)) {
      status = DayStatus.normal;
    }
    if (status != DayStatus.normal && status != DayStatus.pms) return status;
    return (chanceOf(day) ?? 0) >= _worthMarking
        ? DayStatus.predictedPeriod
        : status;
  };
});

/// The cycle day and phase of any day, past or in progress.
class DayPlace {
  const DayPlace({required this.cycleDay, this.phase});

  final int cycleDay;

  /// Null where phases may not be shown or cannot be worked out.
  final CyclePhase? phase;

  /// Null before the first recorded period and past the current cycle's end.
  static DayPlace? of(
    CycleTrackerState data,
    DateTime day,
    EstimatePolicy policy,
  ) {
    if (!data.periods.any((p) => !calendarDay(p.startDate).isAfter(day))) {
      return null;
    }
    if (policy.stage == LifeStage.pregnant ||
        policy.stage == LifeStage.postpartum) {
      return null;
    }
    final starts = {for (final p in data.periods) calendarDay(p.startDate)};
    final start = starts
        .where((s) => !s.isAfter(day))
        .reduce((a, b) => a.isAfter(b) ? a : b);
    final next = starts
        .where((s) => s.isAfter(day))
        .fold<DateTime?>(null, (a, b) => a == null || b.isBefore(a) ? b : a);
    final cycleDay = calendarDaysBetween(start, day) + 1;
    final forecast = data.prediction;
    if (next == null) {
      final model = CyclePhaseModel.maybeFromPrediction(
        forecast,
        today: data.today,
      );
      final segment = model?.segmentFor(day);
      // Days after the estimated next start belong to a cycle that has no
      // first day yet.
      if (day.isAfter(data.today) && segment == null) return null;
      return DayPlace(
        cycleDay: cycleDay,
        phase: policy.phases && !(forecast?.isTimingUnknown ?? true)
            ? segment?.phase
            : null,
      );
    }
    final length = calendarDaysBetween(start, next);
    // A gap this long probably hides a period, so it has no phases to name.
    if (!policy.phases || forecast == null || length > 45) {
      return DayPlace(cycleDay: cycleDay);
    }
    final period = data.periodFor(start);
    return DayPlace(
      cycleDay: cycleDay,
      phase: cyclePhaseOnDay(
        cycleDay: cycleDay,
        periodLength: period?.endDate == null
            ? forecast.averagePeriodLength
            : calendarDaysBetween(start, period!.endDate!) + 1,
        ovulationDay: length - forecast.lutealLength + 1,
      ),
    );
  }
}

enum _DayAction { log, periodOn, periodOff, details, remove }

/// Everything known about one day, and the ways to change it.
///
/// A choice closes the sheet first and is carried out from the page, so the
/// change is seen on the calendar and its undo can be reached.
Future<void> showDaySheet(
  BuildContext context,
  WidgetRef ref,
  DateTime date,
) async {
  final day = calendarDay(date);
  final action = await showAppSheet<_DayAction>(
    context: context,
    title: DateFormat('EEEE, MMM d').format(day),
    child: _DaySheet(day: day),
  );
  if (action == null || !context.mounted) return;
  final controller = ref.read(cycleTrackerControllerProvider.notifier);
  switch (action) {
    case _DayAction.log:
      await controller.selectDate(day);
      if (context.mounted) context.go(AppRoutes.log);
    case _DayAction.periodOn:
      await recordPeriodDay(context, ref, day, on: true);
    case _DayAction.periodOff:
      await recordPeriodDay(context, ref, day, on: false);
    case _DayAction.details || _DayAction.remove:
      final period = ref
          .read(cycleTrackerControllerProvider)
          .valueOrNull
          ?.periodFor(day);
      if (period == null) return;
      if (action == _DayAction.details) {
        await openPeriodEditor(context, ref, period);
        return;
      }
      final change = await controller.deletePeriod(period.id);
      if (context.mounted) showPeriodChangeToast(context, controller, change);
  }
}

class _DaySheet extends ConsumerWidget {
  const _DaySheet({required this.day});

  final DateTime day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(cycleTrackerControllerProvider).valueOrNull;
    if (data == null) return const SizedBox.shrink();
    final policy = ref.watch(estimatePolicyProvider);
    final status = ref.watch(markedStatusProvider)(day);
    final chance = ref.watch(periodLikelihoodProvider)(day);
    final future = day.isAfter(data.today);
    final log = data.logFor(day);
    final period = data.periodFor(day);
    final place = DayPlace.of(data, day, policy);
    void close(_DayAction action) => Navigator.of(context).pop(action);

    final muted = AppTextStyles.body(
      fontSize: 15,
      height: 1.4,
    ).copyWith(color: context.mutedColor);
    final facts = _facts(status, chance, period);
    final notes = [
      if (log != null)
        for (final group in LoggingCatalog.groups)
          if (logGroupCount(group, log) > 0)
            (group.title, logGroupSummary(group, log)),
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (place != null)
          Text(
            place.phase == null
                ? 'Cycle day ${place.cycleDay}'
                : 'Cycle day ${place.cycleDay}, '
                      '${place.phase!.label.toLowerCase()} phase (estimated)',
            style: muted.copyWith(
              color: context.inkColor,
              fontWeight: FontWeight.w600,
            ),
          ),
        for (final fact in facts)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xxs),
            child: Text(fact, style: muted),
          ),
        if (place == null && facts.isEmpty && future)
          Text('Nothing estimated for this day.', style: muted),
        if (log != null) ...[
          const SizedBox(height: AppSpacing.lg),
          UrgentAdviceSlot(
            log: log,
            pregnant: policy.stage == LifeStage.pregnant,
          ),
        ],
        if (!future) ...[
          const SizedBox(height: AppSpacing.md),
          SwitchRow(
            key: const ValueKey('day-period-switch'),
            title: 'Period day',
            value: period != null,
            showDivider: false,
            onChanged: (on) =>
                close(on ? _DayAction.periodOn : _DayAction.periodOff),
          ),
        ],
        if (period != null)
          Wrap(
            spacing: AppSpacing.lg,
            children: [
              TextButton(
                style: _link,
                onPressed: () => close(_DayAction.details),
                child: const Text('Period details'),
              ),
              TextButton(
                style: _link.copyWith(
                  foregroundColor: WidgetStatePropertyAll(
                    AccentRoles.dangerText(Theme.of(context).brightness),
                  ),
                ),
                onPressed: () => close(_DayAction.remove),
                child: const Text('Remove this period'),
              ),
            ],
          ),
        if (notes.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          for (final (title, summary) in notes)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: MergeSemantics(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTextStyles.footnote.copyWith(
                        color: context.mutedColor,
                      ),
                    ),
                    Text(
                      summary,
                      style: AppTextStyles.body(
                        fontSize: 16,
                        height: 1.4,
                      ).copyWith(color: context.inkColor),
                    ),
                  ],
                ),
              ),
            ),
        ],
        const SizedBox(height: AppSpacing.md),
        if (future)
          Text('You can log this day once it comes.', style: muted)
        else
          GlassButton(
            key: const ValueKey('day-log'),
            label: notes.isEmpty ? 'Add log' : 'Edit log',
            icon: AppIcons.notes,
            expand: true,
            onPressed: () => close(_DayAction.log),
          ),
      ],
    );
  }

  static final _link = TextButton.styleFrom(
    padding: EdgeInsets.zero,
    minimumSize: const Size(0, AppLayout.minTouchTarget),
  );

  List<String> _facts(DayStatus status, double? chance, CycleEvent? period) {
    final percent = chance == null ? null : DayProbabilities.percent(chance);
    return switch (status) {
      DayStatus.period => [
        if (period == null)
          'Bleeding logged, not part of a period'
        else
          'Period day '
              '${calendarDaysBetween(period.startDate, day) + 1}, recorded',
        if (period?.excludeFromPredictions ?? false)
          'This cycle is left out of estimates.',
      ],
      DayStatus.spotting => ['Spotting recorded'],
      DayStatus.predictedPeriod => [
        percent == null
            ? 'Period estimated'
            : 'Chance of period bleeding: about $percent%, estimated',
      ],
      DayStatus.fertile => ['One of your most likely fertile days, estimated'],
      DayStatus.fertilePossible => ['Could be fertile, estimated'],
      DayStatus.ovulation => ['Estimated ovulation day, not confirmed', 'Most likely fertile'],
      DayStatus.pms => ['Premenstrual days, estimated'],
      DayStatus.normal => const [],
    };
  }
}
