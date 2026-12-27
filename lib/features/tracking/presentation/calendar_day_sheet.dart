import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/app_settings_provider.dart';
import '../../../core/providers/today_provider.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../widgets/widgets.dart';
import '../../health/presentation/urgent_advice_card.dart';
import '../../modes/application/conceive_controller.dart';
import '../application/cycle_tracker_controller.dart';
import '../application/life_stage_provider.dart';
import '../application/log_preferences_controller.dart';
import '../domain/cycle_models.dart';
import '../domain/cycle_phase_model.dart';
import '../domain/day_probabilities.dart';
import '../domain/life_stage.dart';
import 'calendar_entries.dart';
import 'calendar_period_editor.dart';
import 'log_tiles.dart' show LogWrap;
import 'open_log.dart';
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
  final showOvulation = ref.watch(
    appSettingsSyncProvider.select((s) => s.showOvulation),
  );
  return (day) {
    var status = statusFor(day);
    // With the ovulation day hidden, its day is one of the fertile days.
    if (status == DayStatus.ovulation && !showOvulation) {
      status = DayStatus.fertile;
    }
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
  ///
  /// [ovulation] is false where ovulation may not be named (fertility not
  /// estimated, the ovulation day hidden, or a quiet day): its day is then
  /// follicular. While the period is late, the current cycle has no phase
  /// to name, as on Home's ring.
  static DayPlace? of(
    CycleTrackerState data,
    DateTime day,
    EstimatePolicy policy, {
    bool ovulation = true,
  }) {
    final place = _of(data, day, policy);
    if (place?.phase == CyclePhase.ovulation && !ovulation) {
      return DayPlace(cycleDay: place!.cycleDay, phase: CyclePhase.follicular);
    }
    return place;
  }

  static DayPlace? _of(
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
        phase:
            policy.phases &&
                forecast != null &&
                !forecast.isTimingUnknown &&
                !forecast.isLate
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

/// The cycle day and nameable phase of any day, with the person's settings
/// and quiet days. The day panel and Home read this, so they agree.
final dayPlaceProvider = Provider<DayPlace? Function(DateTime day)>((ref) {
  final data = ref.watch(cycleTrackerControllerProvider).valueOrNull;
  final policy = ref.watch(estimatePolicyProvider);
  final showOvulation = ref.watch(
    appSettingsSyncProvider.select((s) => s.showOvulation),
  );
  final quiet =
      policy.stage == LifeStage.tryingToConceive &&
      (data != null &&
          (ref.watch(conceiveChoicesProvider).valueOrNull?.isQuietOn(
                data.today,
              ) ??
              false));
  final ovulation = policy.fertility && showOvulation && !quiet;
  return (day) => data == null
      ? null
      : DayPlace.of(data, calendarDay(day), policy, ovulation: ovulation);
});

/// What can be done about a day.
enum DayAction { log, periodOn, periodOff, details, remove }

String dayTitle(DateTime day, DateTime today) => day == today
    ? 'Today, ${DateFormat.MMMd().format(day)}'
    : DateFormat(
        day.year == today.year ? 'EEEE, MMM d' : 'EEE, MMM d, y',
      ).format(day);

/// Everything known about one day, over another page.
///
/// A choice closes the sheet first and is carried out from the page, so the
/// change is seen there and its undo can be reached.
Future<void> showDaySheet(
  BuildContext context,
  WidgetRef ref,
  DateTime date,
) async {
  final day = calendarDay(date);
  final action = await showAppSheet<DayAction>(
    context: context,
    title: dayTitle(day, ref.read(todayProvider)),
    child: Builder(
      builder: (sheet) => DayPanel(
        day: day,
        showTitle: false,
        onAction: (action) => Navigator.of(sheet).pop(action),
      ),
    ),
  );
  if (action == null || !context.mounted) return;
  await carryOutDayAction(context, ref, day, action);
}

/// Does [action] at once. Everything that changes a record offers an undo.
Future<void> carryOutDayAction(
  BuildContext context,
  WidgetRef ref,
  DateTime day,
  DayAction action,
) async {
  switch (action) {
    case DayAction.log:
      openLog(context, ref, day: day);
    case DayAction.periodOn:
      await recordPeriodDay(context, ref, day, on: true);
    case DayAction.periodOff:
      await recordPeriodDay(context, ref, day, on: false);
    case DayAction.details || DayAction.remove:
      final period = ref
          .read(cycleTrackerControllerProvider)
          .valueOrNull
          ?.periodFor(day);
      if (period == null) return;
      if (action == DayAction.details) {
        await openPeriodEditor(context, ref, period);
        return;
      }
      final controller = ref.read(cycleTrackerControllerProvider.notifier);
      final change = await controller.deletePeriod(period.id);
      if (context.mounted) showPeriodChangeToast(context, controller, change);
  }
}

/// One day: where it is in the cycle, everything logged, and the ways to
/// change it. The calendar shows it under the grid, other pages in a sheet.
class DayPanel extends ConsumerWidget {
  const DayPanel({
    super.key,
    required this.day,
    required this.onAction,
    this.showTitle = true,
  });

  final DateTime day;
  final ValueChanged<DayAction> onAction;
  final bool showTitle;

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
    final place = ref.watch(dayPlaceProvider)(day);

    final muted = AppTextStyles.body(
      fontSize: 15,
      height: 1.4,
    ).copyWith(color: context.mutedColor);
    final facts = _facts(status, chance, period);

    // Beside the button there is no room for a large title.
    final large = MediaQuery.textScalerOf(context).scale(10) > 13;
    final title = !showTitle
        ? null
        : Semantics(
            header: true,
            child: Text(
              dayTitle(day, data.today),
              style: AppTextStyles.heading(
                fontSize: 22,
                height: 1.25,
              ).copyWith(color: context.inkColor),
            ),
          );

    final parts = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (large && title != null) title,
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!large) ?title,
                  if (place != null)
                    Text(
                      place.phase == null
                          ? 'Cycle day ${place.cycleDay}'
                          : 'Cycle day ${place.cycleDay}, '
                                '${place.phase!.label.toLowerCase()} (estimated)',
                      style: muted.copyWith(
                        color: context.inkColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  for (final fact in facts) Text(fact, style: muted),
                  if (place == null && facts.isEmpty && future)
                    Text('Nothing estimated for this day.', style: muted),
                ],
              ),
            ),
            if (!future) ...[
              const SizedBox(width: AppSpacing.md),
              _LogButton(
                editing: log?.hasObservations ?? false,
                onTap: () => onAction(DayAction.log),
              ),
            ],
          ],
        ),
        if (log != null)
          UrgentAdviceSlot(
            log: log,
            pregnant: policy.stage == LifeStage.pregnant,
          ),
        const SizedBox(height: AppSpacing.md),
        if (future)
          Text('You can log this day once it comes.', style: muted)
        else ...[
          _Logged(log: log, onLog: () => onAction(DayAction.log)),
          const SizedBox(height: AppSpacing.sm),
          SwitchRow(
            key: const ValueKey('day-period-switch'),
            title: 'Period day',
            value: period != null,
            showDivider: false,
            onChanged: (on) =>
                onAction(on ? DayAction.periodOn : DayAction.periodOff),
          ),
        ],
        if (period != null)
          Wrap(
            spacing: AppSpacing.lg,
            children: [
              TextButton(
                style: _link,
                onPressed: () => onAction(DayAction.details),
                child: const Text('Period details'),
              ),
              TextButton(
                style: _link.copyWith(
                  foregroundColor: WidgetStatePropertyAll(
                    AccentRoles.dangerText(Theme.of(context).brightness),
                  ),
                ),
                onPressed: () => onAction(DayAction.remove),
                child: const Text('Remove this period'),
              ),
            ],
          ),
      ],
    );
    // Without this the only button would swallow the day's words into its name.
    return Semantics(container: true, explicitChildNodes: true, child: parts);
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
      DayStatus.ovulation => [
        'Estimated ovulation day, not confirmed',
        'Most likely fertile',
      ],
      DayStatus.pms => ['Premenstrual days, estimated'],
      DayStatus.normal => const [],
    };
  }
}

/// Everything logged that day as pills. Each one opens the log on that day.
class _Logged extends ConsumerWidget {
  const _Logged({required this.log, required this.onLog});

  final DailyLog? log;
  final VoidCallback onLog;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hidePrivate = ref.watch(logPrivacyProvider);
    final units = ref.watch(appSettingsSyncProvider.select((s) => s.units));
    final entries = log == null
        ? const <DayEntry>[]
        : dayEntries(log!, units: units, hidePrivate: hidePrivate);
    final note = dayNote(log, hidePrivate: hidePrivate);
    final words = AppTextStyles.body(fontSize: 15, height: 1.45);
    if (entries.isEmpty && note == null) {
      return Text(
        'Nothing logged',
        style: words.copyWith(color: context.mutedColor),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LogWrap(
          children: [
            for (final entry in entries)
              ItemPill(
                label: entry.label,
                symbol: entry.symbol,
                icon: entry.icon,
                tone: entry.tone,
                semanticHint: 'Opens the log',
                onTap: onLog,
              ),
          ],
        ),
        if (note != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Text(
              '“$note”',
              style: words.copyWith(color: context.inkColor),
            ),
          ),
      ],
    );
  }
}

class _LogButton extends StatelessWidget {
  const _LogButton({required this.editing, required this.onTap});

  final bool editing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SpringPressable(
    key: const ValueKey('day-log'),
    onTap: onTap,
    growth: 6,
    semanticLabel: editing ? 'Edit log' : 'Add log',
    excludeChildSemantics: true,
    borderRadius: BorderRadius.circular(AppRadii.pill),
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: context.accent.surface,
        shape: BoxShape.circle,
      ),
      child: SizedBox.square(
        dimension: 52,
        child: Icon(AppIcons.plus, size: 24, color: context.accent.onSurface),
      ),
    ),
  );
}
