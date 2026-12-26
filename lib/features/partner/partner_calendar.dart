import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/providers/app_settings_provider.dart' show WeekStart;
import '../../core/theme/cyclecare_theme.dart';
import '../../core/utils/calendar_day.dart';
import '../../widgets/widgets.dart';
import '../tracking/domain/cycle_models.dart' show DayStatus;
import 'domain/partner_share_code.dart';
import 'partner_kit.dart';

/// One shared date or range on the partner's calendar.
class SharedPartnerEvent {
  const SharedPartnerEvent(
    this.title,
    this.start,
    this.end, {
    this.estimated = true,
    this.kind = SharedEventKind.period,
  });
  final String title;
  final DateTime start, end;

  /// False only for periods the owner recorded and chose to share.
  final bool estimated;
  final SharedEventKind kind;

  bool on(DateTime date) =>
      calendarDaysBetween(start, date) >= 0 &&
      calendarDaysBetween(date, end) >= 0;
}

enum SharedEventKind { period, fertile, ovulation, pms }

/// Every dated item in [snapshot], which should be [PartnerSnapshot.asOf] today
/// so that estimates that are over are gone. Recorded periods first, then estimates.
List<SharedPartnerEvent> partnerEvents(PartnerSnapshot snapshot) => [
  for (final p in snapshot.periods ?? const <SharedPeriod>[])
    SharedPartnerEvent(
      p.end == null ? 'Period started' : 'Recorded period',
      p.start,
      p.end ?? p.start,
      estimated: false,
    ),
  if (snapshot.nextPeriod != null)
    SharedPartnerEvent(
      'Period estimate',
      snapshot.nextPeriodEarliest ?? snapshot.nextPeriod!,
      snapshot.nextPeriodLatest ?? snapshot.nextPeriod!,
    ),
  for (final f in snapshot.forecasts ?? const <SharedPeriod>[])
    SharedPartnerEvent('Period estimate', f.start, f.end ?? f.start),
  if (snapshot.fertileStart != null && snapshot.fertileEnd != null)
    SharedPartnerEvent(
      'Fertile-window estimate',
      snapshot.fertileStart!,
      snapshot.fertileEnd!,
      kind: SharedEventKind.fertile,
    ),
  if (snapshot.ovulation != null)
    SharedPartnerEvent(
      'Ovulation estimate',
      snapshot.ovulation!,
      snapshot.ovulation!,
      kind: SharedEventKind.ovulation,
    ),
  if (snapshot.pmsStart != null && snapshot.pmsEnd != null)
    SharedPartnerEvent(
      'PMS-window estimate',
      snapshot.pmsStart!,
      snapshot.pmsEnd!,
      kind: SharedEventKind.pms,
    ),
];

/// The mark a day gets, in the same language as the owner's calendar. A recorded
/// period wins over an estimate.
DayStatus partnerDayStatus(List<SharedPartnerEvent> events, DateTime date) {
  final on = events.where((e) => e.on(date));
  if (on.any((e) => !e.estimated)) return DayStatus.period;
  bool has(SharedEventKind kind) => on.any((e) => e.kind == kind);
  if (has(SharedEventKind.period)) return DayStatus.predictedPeriod;
  if (has(SharedEventKind.ovulation)) return DayStatus.ovulation;
  if (has(SharedEventKind.fertile)) return DayStatus.fertile;
  if (has(SharedEventKind.pms)) return DayStatus.pms;
  return DayStatus.normal;
}

/// A month calendar of what was shared. It never fills in dates by itself.
class PartnerCalendar extends StatefulWidget {
  const PartnerCalendar({
    super.key,
    required this.snapshot,
    required this.today,
    this.weekStart = WeekStart.monday,
    this.day,
  });
  final PartnerSnapshot snapshot;

  /// The day to open on. Null is today.
  final DateTime? day;
  final DateTime today;
  final WeekStart weekStart;
  @override
  State<PartnerCalendar> createState() => _PartnerCalendarState();
}

class _PartnerCalendarState extends State<PartnerCalendar> {
  late DateTime _selected = calendarDay(widget.day ?? widget.today);
  late DateTime _month = DateTime(_selected.year, _selected.month);

  @override
  void didUpdateWidget(PartnerCalendar old) {
    super.didUpdateWidget(old);
    final day = widget.day;
    if (day != null && day != old.day) {
      _selected = calendarDay(day);
      _month = DateTime(day.year, day.month);
      return;
    }
    // Follow midnight, unless another day is being looked at.
    if (old.today != widget.today && _selected == calendarDay(old.today)) {
      _selected = calendarDay(widget.today);
    }
  }

  PhaseSwatch _swatch(BuildContext context, SharedEventKind kind) {
    final phases = PhaseColors.of(context);
    return switch (kind) {
      SharedEventKind.period => phases.period,
      SharedEventKind.fertile => phases.fertile,
      SharedEventKind.ovulation => phases.ovulation,
      SharedEventKind.pms => phases.luteal(),
    };
  }

  @override
  Widget build(BuildContext context) {
    final events = partnerEvents(widget.snapshot.asOf(widget.today));
    final first = DateTime(_month.year, _month.month, 1);
    final count = DateUtils.getDaysInMonth(_month.year, _month.month);
    final offset = (first.weekday - widget.weekStart.weekday) % 7;
    final dayEvents = events.where((e) => e.on(_selected)).toList();
    final large = MediaQuery.textScalerOf(context).scale(14) > 22;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.md,
          ),
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: 'Previous month',
                    onPressed: () => setState(
                      () => _month = DateTime(_month.year, _month.month - 1),
                    ),
                    icon: const Icon(AppIcons.back),
                  ),
                  Expanded(
                    child: Text(
                      DateFormat('MMMM yyyy').format(_month),
                      textAlign: TextAlign.center,
                      style: AppTextStyles.body(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ).copyWith(color: context.inkColor),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Next month',
                    onPressed: () => setState(
                      () => _month = DateTime(_month.year, _month.month + 1),
                    ),
                    icon: const Icon(AppIcons.forward),
                  ),
                ],
              ),
              Row(
                children: [
                  for (var i = 0; i < 7; i++)
                    Expanded(
                      child: ExcludeSemantics(
                        child: Text(
                          'MTWTFSS'[(widget.weekStart.weekday - 1 + i) % 7],
                          textAlign: TextAlign.center,
                          style: AppTextStyles.body(
                            fontSize: 12,
                          ).copyWith(color: context.mutedColor),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              GridView.builder(
                shrinkWrap: true,
                // A scroll view adds the safe-area inset by default, which
                // showed as an empty first week.
                padding: EdgeInsets.zero,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisExtent: large ? 60 : 46,
                ),
                itemCount: offset + count,
                itemBuilder: (context, index) {
                  if (index < offset) return const SizedBox();
                  final day = DateTime(
                    _month.year,
                    _month.month,
                    index - offset + 1,
                  );
                  final onDay = events.where((e) => e.on(day)).toList();
                  final selected = DateUtils.isSameDay(day, _selected);
                  final isToday = DateUtils.isSameDay(day, widget.today);
                  final recorded = onDay.where((e) => !e.estimated).firstOrNull;
                  final estimate = onDay.where((e) => e.estimated).firstOrNull;
                  final swatch = recorded != null
                      ? _swatch(context, recorded.kind)
                      : estimate != null
                      ? _swatch(context, estimate.kind)
                      : null;
                  return Pressable(
                    onTap: () => setState(() => _selected = day),
                    haptic: false,
                    selected: selected,
                    semanticLabel: [
                      DateFormat('EEEE d MMMM').format(day),
                      if (isToday) 'today',
                      for (final e in onDay) e.title,
                    ].join(', '),
                    excludeChildSemantics: true,
                    minimumSize: Size.zero,
                    borderRadius: BorderRadius.circular(AppRadii.calendarDay),
                    child: Padding(
                      padding: const EdgeInsets.all(2),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: recorded != null
                              ? swatch!.fill
                              : estimate != null
                              ? swatch!.surface
                              : null,
                          borderRadius: BorderRadius.circular(
                            AppRadii.calendarDay,
                          ),
                          border: selected
                              ? Border.all(
                                  color: context.accent.text,
                                  width: AppStrokes.selected,
                                )
                              : estimate != null && recorded == null
                              ? Border.all(color: swatch!.border)
                              : null,
                        ),
                        child: Center(
                          child: Text(
                            '${day.day}',
                            style:
                                AppTextStyles.body(
                                  fontSize: 14,
                                  fontWeight: isToday || selected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ).copyWith(
                                  color: recorded != null
                                      ? swatch!.onFill
                                      : estimate != null
                                      ? swatch!.text
                                      : context.inkColor,
                                ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.lg,
          runSpacing: AppSpacing.xs,
          children: [
            // Only what this calendar can show, one entry per colour.
            for (final (kind, estimated) in {
              for (final e in events) (e.kind, e.estimated),
            })
              _Legend(
                filled: !estimated,
                swatch: _swatch(context, kind),
                label: switch (kind) {
                  SharedEventKind.period =>
                    estimated ? 'Estimated start of period' : 'Recorded period',
                  SharedEventKind.fertile => 'Fertile window, estimated',
                  SharedEventKind.ovulation => 'Ovulation, estimated',
                  SharedEventKind.pms => 'Days before the period, estimated',
                },
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        PartnerGroup(
          title: DateFormat('EEEE d MMMM').format(_selected),
          children: [
            if (dayEvents.isEmpty)
              const ListRow(
                title: 'Nothing shared for this date',
                showDivider: false,
              ),
            for (final event in dayEvents)
              ListRow(
                symbol: switch (event.kind) {
                  SharedEventKind.period =>
                    event.estimated ? 'period_coming' : 'period',
                  SharedEventKind.fertile => 'fertile_window',
                  SharedEventKind.ovulation => 'phase_ovulation',
                  SharedEventKind.pms => 'premenstrual_days',
                },
                title: event.title,
                subtitle: event.estimated
                    ? 'An estimate, not a certainty'
                    : 'Logged by them',
                showDivider: false,
              ),
          ],
        ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({
    required this.filled,
    required this.swatch,
    required this.label,
  });
  final bool filled;
  final PhaseSwatch swatch;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 14,
        height: 14,
        decoration: BoxDecoration(
          color: filled ? swatch.fill : swatch.surface,
          borderRadius: BorderRadius.circular(4),
          border: filled ? null : Border.all(color: swatch.border),
        ),
      ),
      const SizedBox(width: AppSpacing.xs),
      Flexible(child: PartnerText.muted(label, size: 13)),
    ],
  );
}
