import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/app_settings_provider.dart';
import '../../../core/services/haptics.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/calendar_day.dart';
import '../../../widgets/widgets.dart';
import '../domain/cycle_models.dart';

enum LogSaveStatus { idle, saving, saved, failed }

/// "Today", "Yesterday" or "Tue 22 Dec": the log's title.
String logDayTitle(DateTime day, DateTime today) => switch (calendarDaysBetween(
  day,
  today,
)) {
  0 => 'Today',
  1 => 'Yesterday',
  _ => DateFormat(day.year == today.year ? 'EEE d MMM' : 'd MMM y').format(day),
};

/// The day being logged and the few actions that belong to the whole of it.
/// Stays still while the page moves under it, up, down or to another day.
class LogHeader extends StatelessWidget {
  const LogHeader({
    super.key,
    required this.day,
    required this.today,
    required this.cycleDay,
    required this.status,
    required this.onClose,
    required this.onStep,
    required this.onPickDay,
    required this.onSearch,
  });

  final DateTime day;
  final DateTime today;
  final int? cycleDay;
  final LogSaveStatus status;
  final VoidCallback onClose;

  /// One day back (-1) or on (1).
  final ValueChanged<int> onStep;
  final VoidCallback onPickDay;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    final title = logDayTitle(day, today);
    final narrow = MediaQuery.sizeOf(context).width < AppLayout.narrowWidth;
    // The title shares the row with four buttons, so it grows less than the
    // rest and shrinks before it is cut.
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4);
    final note = AppTextStyles.body(
      fontSize: 13,
      height: 1.3,
    ).copyWith(color: context.mutedColor);
    Widget arrow(IconData icon, String label, int step, {bool on = true}) =>
        SpringPressable(
          key: ValueKey(step < 0 ? 'log-day-before' : 'log-day-after'),
          onTap: on ? () => onStep(step) : null,
          enabled: on,
          growth: 6,
          minimumSize: Size(narrow ? 40 : 44, AppLayout.minTouchTarget),
          semanticLabel: label,
          excludeChildSemantics: true,
          borderRadius: BorderRadius.circular(AppRadii.pill),
          child: Center(
            widthFactor: 1,
            child: Icon(
              icon,
              size: 20,
              color: on
                  ? context.inkColor
                  : context.inkColor.withValues(alpha: 0.24),
            ),
          ),
        );
    return Row(
      children: [
        GlassIconButton(
          key: const ValueKey('log-close'),
          icon: AppIcons.close,
          semanticLabel: 'Close the log',
          onTap: onClose,
        ),
        arrow(AppIcons.back, 'The day before', -1),
        Expanded(
          child: _Announced(
            status: status,
            child: SpringPressable(
              key: const ValueKey('log-date'),
              onTap: onPickDay,
              growth: 4,
              semanticLabel: '$title, ${DateFormat.yMMMMEEEEd().format(day)}',
              semanticValue: cycleDay == null ? null : 'Cycle day $cycleDay',
              semanticHint: 'Tap to choose another day',
              excludeChildSemantics: true,
              borderRadius: BorderRadius.circular(AppRadii.control),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      title,
                      maxLines: 1,
                      textScaler: scaler,
                      style: AppTextStyles.body(
                        fontSize: 20,
                        height: 1.2,
                        letterSpacing: -0.4,
                        fontWeight: FontWeight.w700,
                      ).copyWith(color: context.inkColor),
                    ),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      children: [
                        if (cycleDay != null)
                          Text(
                            'Cycle day $cycleDay',
                            textScaler: scaler,
                            style: note,
                          ),
                        if (cycleDay != null &&
                            status != LogSaveStatus.idle &&
                            status != LogSaveStatus.saving)
                          Text(' · ', textScaler: scaler, style: note),
                        _Status(status: status, scaler: scaler),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        arrow(
          AppIcons.forward,
          'The day after',
          1,
          on: calendarDaysBetween(day, today) > 0,
        ),
        GlassIconButton(
          key: const ValueKey('log-search'),
          icon: AppIcons.search,
          semanticLabel: 'Search what you can log',
          onTap: onSearch,
        ),
      ],
    );
  }
}

/// Says "Saved" to a screen reader. The words in the title are read as part of
/// the date button, which would stay silent.
class _Announced extends StatelessWidget {
  const _Announced({required this.status, required this.child});
  final LogSaveStatus status;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.center,
    children: [
      Semantics(header: true, child: child),
      if (_statusLabel(status) case final label when label.isNotEmpty)
        Positioned(
          bottom: 0,
          child: Semantics(
            container: true,
            liveRegion: true,
            label: label,
            child: const SizedBox.square(dimension: 1),
          ),
        ),
    ],
  );
}

String _statusLabel(LogSaveStatus status) => switch (status) {
  // Said once, when it is true: "saving" on every tap is noise.
  LogSaveStatus.idle || LogSaveStatus.saving => '',
  LogSaveStatus.saved => 'Saved',
  LogSaveStatus.failed => 'Not saved yet',
};

class _Status extends StatelessWidget {
  const _Status({required this.status, required this.scaler});
  final LogSaveStatus status;
  final TextScaler scaler;

  @override
  Widget build(BuildContext context) {
    final label = _statusLabel(status);
    final icon = switch (status) {
      LogSaveStatus.idle || LogSaveStatus.saving => null,
      LogSaveStatus.saved => AppIcons.check,
      LogSaveStatus.failed => AppIcons.warning,
    };
    final color = status == LogSaveStatus.failed
        ? AccentRoles.dangerText(Theme.of(context).brightness)
        : PhaseColors.of(context).follicular.text;
    return ExcludeSemantics(
      child: AnimatedOpacity(
        opacity: label.isEmpty ? 0 : 1,
        duration: Motion.of(context)(AppDurations.fast),
        child: Row(
          key: const ValueKey('log-status'),
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 13, color: color),
              const SizedBox(width: 3),
            ],
            Text(
              label,
              textScaler: scaler,
              style: AppTextStyles.body(
                fontSize: 13,
                height: 1.35,
                fontWeight: FontWeight.w600,
              ).copyWith(color: color),
            ),
          ],
        ),
      ),
    );
  }
}

/// One week at a time, the current one last. Swipe for earlier weeks.
class LogWeekStrip extends StatefulWidget {
  const LogWeekStrip({
    super.key,
    required this.selected,
    required this.today,
    required this.weekStart,
    required this.statusFor,
    required this.hasLogFor,
    required this.onSelected,
  });

  final DateTime selected;
  final DateTime today;
  final WeekStart weekStart;
  final DayStatus Function(DateTime day) statusFor;
  final bool Function(DateTime day) hasLogFor;
  final ValueChanged<DateTime> onSelected;

  @override
  State<LogWeekStrip> createState() => _LogWeekStripState();
}

class _LogWeekStripState extends State<LogWeekStrip> {
  late final _pages = PageController(initialPage: _pageOf(widget.selected));

  DateTime _weekOf(DateTime day) {
    final lead = widget.weekStart == WeekStart.sunday
        ? day.weekday % 7
        : day.weekday - 1;
    return addCalendarDays(calendarDay(day), -lead);
  }

  int _pageOf(DateTime day) => math.max(
    0,
    calendarDaysBetween(_weekOf(day), _weekOf(widget.today)) ~/ 7,
  );

  @override
  void didUpdateWidget(LogWeekStrip old) {
    super.didUpdateWidget(old);
    final page = _pageOf(widget.selected);
    if (old.selected == widget.selected && old.today == widget.today ||
        !_pages.hasClients ||
        _pages.page?.round() == page) {
      return;
    }
    if (Motion.of(context).reduced) {
      _pages.jumpToPage(page);
    } else {
      _pages.animateToPage(
        page,
        duration: AppDurations.normal,
        curve: AppCurves.out,
      );
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Seven days have to fit the narrowest phone, so digits stop growing where
    // two of them would no longer fit a seventh of the row.
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.6);
    final height =
        scaler.scale(12) * 1.3 + math.max(38, scaler.scale(16) + 16) + 20;
    return SizedBox(
      height: height,
      child: PageView.builder(
        controller: _pages,
        reverse: true,
        itemBuilder: (context, page) {
          final week = addCalendarDays(_weekOf(widget.today), -7 * page);
          return Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(child: _day(addCalendarDays(week, i), scaler)),
            ],
          );
        },
      ),
    );
  }

  Widget _day(DateTime day, TextScaler scaler) => _StripDay(
    key: ValueKey('log-day-${DateFormat('yyyy-MM-dd').format(day)}'),
    day: day,
    scaler: scaler,
    selected: day == calendarDay(widget.selected),
    isToday: day == widget.today,
    status: widget.statusFor(day),
    hasLog: widget.hasLogFor(day),
    onTap: day.isAfter(widget.today)
        ? null
        : () {
            Haptics.selection();
            widget.onSelected(day);
          },
  );
}

class _StripDay extends StatelessWidget {
  const _StripDay({
    super.key,
    required this.day,
    required this.scaler,
    required this.selected,
    required this.isToday,
    required this.status,
    required this.hasLog,
    required this.onTap,
  });

  final DateTime day;
  final TextScaler scaler;
  final bool selected;
  final bool isToday;
  final DayStatus status;
  final bool hasLog;

  /// Null for a day that has not happened.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final accent = context.accent;
    final phases = PhaseColors.of(context);
    final future = onTap == null;
    final ink = selected
        ? accent.onFill
        : future
        ? context.subtleColor
        : isToday
        ? accent.text
        : context.inkColor;
    return Pressable(
      onTap: onTap,
      haptic: false,
      selected: selected,
      semanticLabel: cycleDateSemanticLabel(
        day: day,
        status: status,
        selected: selected,
        today: isToday,
        hasLog: hasLog,
      ),
      excludeChildSemantics: true,
      child: Column(
        children: [
          Text(
            DateFormat.E().format(day).substring(0, 1),
            textScaler: scaler,
            style: AppTextStyles.body(
              fontSize: 12,
              height: 1.3,
              fontWeight: FontWeight.w600,
            ).copyWith(color: isToday ? accent.text : context.mutedColor),
          ),
          const SizedBox(height: 2),
          Expanded(
            child: Center(
              child: AnimatedContainer(
                duration: Motion.of(context)(AppDurations.fast),
                width: math.max(38, scaler.scale(16) + 14),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected
                      ? accent.fill
                      : accent.fill.withValues(alpha: 0),
                ),
                child: Text(
                  '${day.day}',
                  textScaler: scaler,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.visible,
                  style: AppTextStyles.body(
                    fontSize: 16,
                    height: 1.2,
                    letterSpacing: -0.3,
                    fontWeight: selected || isToday
                        ? FontWeight.w700
                        : FontWeight.w500,
                  ).copyWith(color: ink),
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          // Told apart by shape: a filled bar is a recorded period, an outline
          // is an estimate, a dot is something logged.
          SizedBox(
            height: 6,
            child: switch (status) {
              DayStatus.period => _bar(phases.period.fill, filled: true),
              DayStatus.predictedPeriod => _bar(
                phases.period.fill,
                filled: false,
              ),
              DayStatus.fertile ||
              DayStatus.ovulation => _bar(phases.fertile.fill, filled: false),
              DayStatus.fertilePossible => _bar(
                phases.fertile.fill.withValues(alpha: 0.45),
                filled: false,
              ),
              _ when hasLog => Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: context.mutedColor,
                ),
              ),
              _ => const SizedBox.shrink(),
            },
          ),
        ],
      ),
    );
  }

  Widget _bar(Color color, {required bool filled}) => Container(
    width: 16,
    height: 6,
    decoration: BoxDecoration(
      color: filled ? color : null,
      borderRadius: BorderRadius.circular(AppRadii.pill),
      border: Border.all(color: color, width: 1.4),
    ),
  );
}
