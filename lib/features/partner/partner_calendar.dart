import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_icons.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';
import 'domain/partner_share_code.dart';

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

  bool on(DateTime date) {
    final d = DateTime(date.year, date.month, date.day);
    return !d.isBefore(DateTime(start.year, start.month, start.day)) &&
        !d.isAfter(DateTime(end.year, end.month, end.day));
  }
}

enum SharedEventKind { period, fertile, ovulation, pms }

/// Every dated item in [snapshot]. Recorded periods first, then estimates.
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

/// A compact month calendar of what was shared. It never fills in unshared
/// periods or predicts further cycles.
class PartnerCalendar extends StatefulWidget {
  const PartnerCalendar({super.key, required this.snapshot, this.today});
  final PartnerSnapshot snapshot;
  final DateTime? today;
  @override
  State<PartnerCalendar> createState() => _PartnerCalendarState();
}

class _PartnerCalendarState extends State<PartnerCalendar> {
  late final DateTime _today = widget.today ?? DateTime.now();
  late DateTime _month = DateTime(_today.year, _today.month);
  late DateTime _selected = DateTime(_today.year, _today.month, _today.day);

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
    final events = partnerEvents(widget.snapshot);
    final first = DateTime(_month.year, _month.month, 1);
    final count = DateUtils.getDaysInMonth(_month.year, _month.month);
    final offset = first.weekday % 7;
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
                  for (final label in ['S', 'M', 'T', 'W', 'T', 'F', 'S'])
                    Expanded(
                      child: ExcludeSemantics(
                        child: Text(
                          label,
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
                  final isToday = DateUtils.isSameDay(day, _today);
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
            _Legend(
              filled: true,
              swatch: PhaseColors.of(context).period,
              label: 'Recorded period',
            ),
            _Legend(
              filled: false,
              swatch: PhaseColors.of(context).period,
              label: 'Estimate',
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        GlassGroup(
          // ListRow has no gutter of its own; the group supplies it.
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          dividerInset: 56,
          title: DateFormat('EEEE d MMMM').format(_selected),
          children: [
            if (dayEvents.isEmpty)
              const ListRow(
                icon: AppIcons.calendar,
                title: 'Nothing shared for this date',
                showDivider: false,
              ),
            for (final event in dayEvents)
              ListRow(
                icon: event.estimated ? AppIcons.calendarRange : AppIcons.flow,
                iconColor: _swatch(context, event.kind).text,
                iconBackground: _swatch(context, event.kind).surface,
                title: event.title,
                subtitle: event.estimated
                    ? 'Shared estimate, not a certainty'
                    : 'Recorded and shared by them',
                showDivider: false,
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Only the dates in the latest update are shown. An estimate is not a '
          'recorded period or confirmation of ovulation.',
          style: AppTextStyles.body(
            fontSize: 13,
            height: 1.45,
          ).copyWith(color: context.mutedColor),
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
      Text(
        label,
        style: AppTextStyles.body(
          fontSize: 12,
        ).copyWith(color: context.mutedColor),
      ),
    ],
  );
}
