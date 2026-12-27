import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/app_settings_provider.dart';
import '../../../core/providers/today_provider.dart';
import '../../../core/services/haptics.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/calendar_day.dart';
import '../../../widgets/swipe_pages.dart';
import '../../../widgets/widgets.dart';
import '../../pregnancy/presentation/care_widgets.dart';
import '../application/birth_control_controller.dart';

/// Every pill of a month as a dot, always open. Tap a day, then say taken,
/// missed or nothing, on the same card.
class DoseMonth extends ConsumerStatefulWidget {
  const DoseMonth({super.key});

  @override
  ConsumerState<DoseMonth> createState() => _DoseMonthState();
}

class _DoseMonthState extends ConsumerState<DoseMonth> {
  /// Check-ins are kept for about two years.
  static const _months = 25;

  int _page = _months - 1;
  late DateTime _day = ref.read(todayProvider);

  DateTime _monthAt(int page, DateTime today) =>
      DateTime(today.year, today.month - (_months - 1 - page));

  Future<void> _record(CheckInStatus status) async {
    final ok = await trySave(
      context,
      () => ref.read(birthControlProvider.notifier).recordDay(_day, status),
    );
    if (ok) Haptics.commit();
  }

  Future<void> _clearAll(DateTime today) async {
    final confirmed = await confirmAction(
      context,
      title: 'Clear check-in history?',
      message:
          'Every recorded day is removed from this phone. Your method and '
          'pack stay.',
      confirmLabel: 'Clear',
    );
    if (!confirmed || !mounted) return;
    await trySave(context, () async {
      await ref
          .read(birthControlProvider.notifier)
          .recordDay(today, CheckInStatus.unrecorded);
      await ref.read(birthControlCheckInsProvider.notifier).clearAll();
    });
  }

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    final stats = ref.watch(birthControlAdherenceProvider);
    final any = ref.watch(
      birthControlCheckInsProvider.select((all) => all.isNotEmpty),
    );
    final month = _monthAt(_page, today);
    final inMonth = _day.year == month.year && _day.month == month.month;
    final large = MediaQuery.textScalerOf(context).scale(10) > 13;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Previous month',
                onPressed: _page == 0 ? null : () => setState(() => _page--),
                icon: const Icon(AppIcons.back, size: 18),
              ),
              Expanded(
                child: Semantics(
                  header: true,
                  liveRegion: true,
                  child: Text(
                    (large ? DateFormat.yMMM() : DateFormat.yMMMM()).format(
                      month,
                    ),
                    key: const ValueKey('dose-month-title'),
                    textAlign: TextAlign.center,
                    style: careTitle(context),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Next month',
                onPressed: _page == _months - 1
                    ? null
                    : () => setState(() => _page++),
                icon: const Icon(AppIcons.forward, size: 18),
              ),
            ],
          ),
          SwipePages(
            index: _page,
            count: _months,
            onChanged: (page) => setState(() => _page = page),
            builder: (context, page) => _MonthGrid(
              month: _monthAt(page, today),
              selected: _day,
              onSelected: (day) => setState(() => _day = day),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          _DayChoice(day: inMonth ? _day : null, onChanged: _record),
          const SizedBox(height: AppSpacing.md),
          Text(
            stats.hasData
                ? 'Last ${stats.windowDays} days: ${stats.takenInWindow} '
                      'taken, ${stats.missedInWindow} missed'
                : 'Nothing recorded in the last ${stats.windowDays} days',
            textAlign: TextAlign.center,
            style: careBody(context, size: 13),
          ),
          if (any)
            TextButton(
              onPressed: () => _clearAll(today),
              child: const Text('Clear history'),
            ),
        ],
      ),
    );
  }
}

/// The chosen day and what was recorded for it, always in the same place.
class _DayChoice extends ConsumerWidget {
  const _DayChoice({required this.day, required this.onChanged});

  /// Null while another month is in view.
  final DateTime? day;
  final ValueChanged<CheckInStatus> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final day = this.day;
    final today = ref.watch(todayProvider);
    final taken = day == null
        ? null
        : ref.watch(
            birthControlCheckInsProvider.select((all) => all[bcDateKey(day)]),
          );
    void Function()? choose(CheckInStatus status) =>
        day == null ? null : () => onChanged(status);
    return Column(
      children: [
        Text(
          day == null
              ? 'Tap a day to change it'
              : calendarDaysBetween(today, day) == 0
              ? 'Today'
              : DateFormat.MMMEd().format(day),
          key: const ValueKey('dose-day'),
          textAlign: TextAlign.center,
          style: careTitle(context, size: 15),
        ),
        const SizedBox(height: AppSpacing.sm),
        // Hidden rather than taken away, so the card never changes height and
        // no button moves under a finger.
        _Kept(
          visible: day != null,
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              ItemPill(
                label: 'Taken',
                symbol: 'medicine_taken',
                tone: AppTone.sage,
                selected: taken == true,
                exclusive: true,
                semanticHint: taken == true ? 'Removes the mark' : null,
                onTap: choose(
                  taken == true
                      ? CheckInStatus.unrecorded
                      : CheckInStatus.taken,
                ),
              ),
              ItemPill(
                label: 'Missed',
                symbol: 'medicine_not_taken',
                tone: AppTone.honey,
                selected: taken == false,
                exclusive: true,
                semanticHint: taken == false ? 'Removes the mark' : null,
                onTap: choose(
                  taken == false
                      ? CheckInStatus.unrecorded
                      : CheckInStatus.missed,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Kept extends StatelessWidget {
  const _Kept({required this.visible, required this.child});

  final bool visible;
  final Widget child;

  @override
  Widget build(BuildContext context) => Visibility(
    visible: visible,
    maintainSize: true,
    maintainAnimation: true,
    maintainState: true,
    child: child,
  );
}

class _MonthGrid extends ConsumerWidget {
  const _MonthGrid({
    required this.month,
    required this.selected,
    required this.onSelected,
  });

  final DateTime month;
  final DateTime selected;
  final ValueChanged<DateTime> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final pack = ref.watch(pillPackProvider);
    final checkIns = ref.watch(birthControlCheckInsProvider);
    final weekStart = ref.watch(
      appSettingsSyncProvider.select((s) => s.weekStart.weekday),
    );
    final lead = (month.weekday - weekStart) % 7;
    final days = DateTime(month.year, month.month + 1, 0).day;
    final hasBreaks = pack.isConfigured && pack.layout.breakDays > 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Text(
                    'MTWTFSS'[(weekStart - 1 + i) % 7],
                    textAlign: TextAlign.center,
                    textScaler: TextScaler.noScaling,
                    style: careBody(context, size: 12),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        for (var row = 0; row * 7 < lead + days; row++)
          Row(
            children: [
              for (var i = row * 7 - lead; i < row * 7 - lead + 7; i++)
                Expanded(
                  child: i < 0 || i >= days
                      ? const SizedBox.shrink()
                      : _dot(
                          DateTime(month.year, month.month, i + 1),
                          today,
                          pack,
                          checkIns,
                        ),
                ),
            ],
          ),
        const SizedBox(height: AppSpacing.sm),
        ExcludeSemantics(
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.xs,
            children: [
              const _Key(DoseMark.taken, 'Taken'),
              const _Key(DoseMark.missed, 'Missed'),
              if (hasBreaks) const _Key(DoseMark.pause, 'Break'),
            ],
          ),
        ),
      ],
    );
  }

  Widget _dot(
    DateTime day,
    DateTime today,
    PillPackSettings pack,
    Map<String, bool> checkIns,
  ) {
    final slot = pack.dayOfPack(day);
    return _DoseDay(
      day: day,
      slot: slot,
      offset: calendarDaysBetween(today, day),
      isBreak: slot != null && pack.isBreakDay(slot),
      taken: checkIns[bcDateKey(day)],
      selected: calendarDaysBetween(selected, day) == 0,
      onTap: () => onSelected(day),
    );
  }
}

enum DoseMark { taken, missed, pause, open }

class _DoseDay extends StatelessWidget {
  const _DoseDay({
    required this.day,
    required this.slot,
    required this.offset,
    required this.isBreak,
    required this.taken,
    required this.selected,
    required this.onTap,
  });

  final DateTime day;
  final int? slot;

  /// Days from today.
  final int offset;
  final bool isBreak;
  final bool? taken;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final future = offset > 0;
    final isToday = offset == 0;
    void choose() {
      Haptics.selection();
      onTap();
    }

    return Semantics(
      button: !future,
      selected: selected,
      label: [
        DateFormat.MMMEd().format(day),
        if (isToday) 'today',
        if (slot != null) 'day $slot of the pack',
        if (isBreak) 'break or placebo day',
        switch (taken) {
          true => 'taken',
          false => 'missed',
          null => future ? 'to come' : 'not recorded',
        },
      ].join(', '),
      excludeSemantics: true,
      onTap: future ? null : choose,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: future ? null : choose,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.calendarDay),
            color: selected
                ? GlassTokens.well(Theme.of(context).brightness)
                : null,
          ),
          child: SizedBox(
            height: 54,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${day.day}',
                  // The cell cannot grow, and the day under it is spelled out.
                  textScaler: MediaQuery.textScalerOf(
                    context,
                  ).clamp(maxScaleFactor: 1.3),
                  style:
                      AppTextStyles.body(
                        fontSize: 13,
                        height: 1.1,
                        fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
                      ).copyWith(
                        color: isToday
                            ? context.accent.text
                            : future
                            ? context.subtleColor
                            : context.inkColor,
                      ),
                ),
                const SizedBox(height: 4),
                DoseDot(
                  mark: switch (taken) {
                    true => DoseMark.taken,
                    false => DoseMark.missed,
                    null => isBreak ? DoseMark.pause : DoseMark.open,
                  },
                  faint: future,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Taken is filled with a tick, missed is a ring with a cross, a break day is
/// dashed. Shape says it, colour only helps.
class DoseDot extends StatelessWidget {
  const DoseDot({super.key, required this.mark, this.faint = false});

  static const double diameter = 24;

  final DoseMark mark;
  final bool faint;

  @override
  Widget build(BuildContext context) {
    final sage = AppTone.sage.of(context);
    final honey = AppTone.honey.of(context);
    return SizedBox.square(
      dimension: diameter,
      child: CustomPaint(
        painter: _DotPainter(
          mark: mark,
          color: switch (mark) {
            DoseMark.taken => sage.solid,
            DoseMark.missed => honey.border,
            _ =>
              faint
                  ? context.lineColor
                  : context.mutedColor.withValues(alpha: 0.55),
          },
        ),
        child: switch (mark) {
          DoseMark.taken => Icon(AppIcons.check, size: 15, color: sage.onSolid),
          DoseMark.missed => Icon(AppIcons.close, size: 13, color: honey.ink),
          _ => null,
        },
      ),
    );
  }
}

class _DotPainter extends CustomPainter {
  const _DotPainter({required this.mark, required this.color});

  final DoseMark mark;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final circle = (Offset.zero & size).deflate(0.75);
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5
      ..style = mark == DoseMark.taken
          ? PaintingStyle.fill
          : PaintingStyle.stroke;
    if (mark != DoseMark.pause) {
      canvas.drawOval(circle, paint);
      return;
    }
    const dashes = 9;
    const step = 2 * 3.141592653589793 / dashes;
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc(circle, i * step, step * 0.5, false, paint);
    }
  }

  @override
  bool shouldRepaint(_DotPainter old) => old.mark != mark || old.color != color;
}

class _Key extends StatelessWidget {
  const _Key(this.mark, this.label);

  final DoseMark mark;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Transform.scale(scale: 0.7, child: DoseDot(mark: mark)),
      const SizedBox(width: AppSpacing.xxs),
      Text(label, style: careBody(context, size: 12)),
    ],
  );
}
