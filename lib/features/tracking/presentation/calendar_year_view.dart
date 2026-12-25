import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/app_settings_provider.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../domain/cycle_models.dart';
import '../../../core/theme/app_icons.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Year view
//
// Twelve mini-months, for seeing the rhythm of a whole year at once and for
// jumping a long way without swiping month by month.
//
// Each mini-month is painted, not built from widgets. Twelve months of up to 42
// day cells is ~500 widgets with their own semantics, which is slow to build
// and far too much for a screen reader. Instead each month is one tappable
// unit with a one-line summary as its label, and the dots are a picture.
// ─────────────────────────────────────────────────────────────────────────────

class CalendarYearView extends StatelessWidget {
  const CalendarYearView({
    super.key,
    required this.year,
    required this.today,
    required this.statusFor,
    required this.weekStart,
    required this.onOpenMonth,
    required this.onYearChanged,
  });

  final int year;
  final DateTime today;
  final DayStatus Function(DateTime day) statusFor;
  final WeekStart weekStart;
  final ValueChanged<DateTime> onOpenMonth;
  final ValueChanged<int> onYearChanged;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AppCard(
      emphasis: CardEmphasis.floating,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Previous year',
                onPressed: () => onYearChanged(year - 1),
                icon: const Icon(AppIcons.back),
              ),
              Expanded(
                child: Text(
                  '$year',
                  textAlign: TextAlign.center,
                  style: text.titleLarge?.copyWith(
                    color: context.inkColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Next year',
                onPressed: () => onYearChanged(year + 1),
                icon: const Icon(AppIcons.forward),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          LayoutBuilder(builder: (context, constraints) {
            // Three across on a phone, four once there is room, and two when
            // large text would not fit a month's name.
            final style = Theme.of(context).textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
            );
            final scaler = MediaQuery.textScalerOf(context);
            var nameWidth = 0.0, nameHeight = 0.0;
            for (var m = 1; m <= 12; m++) {
              final label = TextPainter(
                text: TextSpan(
                  text: DateFormat('MMM').format(DateTime(year, m)),
                  style: style,
                ),
                textScaler: scaler,
                textDirection: Directionality.of(context),
                maxLines: 1,
              )..layout();
              nameWidth = math.max(nameWidth, label.width);
              nameHeight = math.max(nameHeight, label.height);
              label.dispose();
            }
            double across(int columns) =>
                (constraints.maxWidth - AppSpacing.md * (columns - 1)) /
                columns;
            var columns = constraints.maxWidth >= 520 ? 4 : 3;
            while (columns > 2 &&
                across(columns) - AppSpacing.sm * 2 < nameWidth) {
              columns--;
            }
            final width = across(columns);
            final inner = width - AppSpacing.sm * 2;
            // The dots keep six rows of a seventh of the width under the name.
            final height = math.max(
              width / 0.82,
              AppSpacing.sm * 2 +
                  nameHeight +
                  AppSpacing.xs +
                  inner * 6 / 7 +
                  1,
            );
            return GridView(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                mainAxisSpacing: AppSpacing.md,
                crossAxisSpacing: AppSpacing.md,
                mainAxisExtent: height,
              ),
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                for (var m = 1; m <= 12; m++)
                  _MiniMonth(
                    month: DateTime(year, m),
                    statusFor: statusFor,
                    weekStart: weekStart,
                    today: today,
                    onTap: () => onOpenMonth(DateTime(year, m)),
                  ),
              ],
            );
          }),
        ],
      ),
    );
  }
}

class _MiniMonth extends StatelessWidget {
  const _MiniMonth({
    required this.month,
    required this.statusFor,
    required this.weekStart,
    required this.today,
    required this.onTap,
  });

  final DateTime month;
  final DayStatus Function(DateTime day) statusFor;
  final WeekStart weekStart;
  final DateTime today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final isCurrent = today.year == month.year && today.month == month.month;
    final days = DateTime(month.year, month.month + 1, 0).day;
    final statuses = <DayStatus>[
      for (var d = 1; d <= days; d++) statusFor(DateTime(month.year, month.month, d)),
    ];
    int count(DayStatus status) => statuses.where((s) => s == status).length;
    final recorded = count(DayStatus.period);
    final estimated = count(DayStatus.predictedPeriod);
    final name = DateFormat('MMMM').format(month);

    return Pressable(
      onTap: onTap,
      semanticLabel: [
        '$name ${month.year}',
        if (recorded > 0) '$recorded period days recorded',
        if (estimated > 0) '$estimated period days estimated',
      ].join(', '),
      semanticHint: 'Opens the month',
      excludeChildSemantics: true,
      borderRadius: BorderRadius.circular(AppRadii.compact),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadii.compact),
          border: Border.all(
            color: isCurrent ? context.accentColor : context.lineColor,
            width: isCurrent ? AppStrokes.selected : AppStrokes.hairline,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              DateFormat('MMM').format(month),
              style: text.labelLarge?.copyWith(
                color: isCurrent ? context.accentColor : context.inkColor,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Expanded(
              child: CustomPaint(
                size: Size.infinite,
                painter: _MiniMonthPainter(
                  month: month,
                  statuses: statuses,
                  weekStart: weekStart,
                  phases: PhaseColors.of(context),
                  empty: context.lineColor,
                  today: today,
                  todayColor: context.inkColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniMonthPainter extends CustomPainter {
  _MiniMonthPainter({
    required this.month,
    required this.statuses,
    required this.weekStart,
    required this.phases,
    required this.empty,
    required this.today,
    required this.todayColor,
  });

  final DateTime month;
  final List<DayStatus> statuses;
  final WeekStart weekStart;
  final PhaseColors phases;
  final Color empty;
  final DateTime today;
  final Color todayColor;

  @override
  void paint(Canvas canvas, Size size) {
    final first = DateTime(month.year, month.month);
    final lead = (first.weekday - weekStart.weekday + 7) % 7;
    final cell = size.width / 7;
    final r = (cell * 0.32).clamp(1.5, 5.0);

    for (var i = 0; i < statuses.length; i++) {
      final slot = lead + i;
      final c = Offset(
        (slot % 7) * cell + cell / 2,
        (slot ~/ 7) * cell + cell / 2,
      );
      if (c.dy > size.height) break;
      final s = statuses[i];
      // Solid is recorded and a ring is estimated, as in the month grid.
      void ring(Color color) => canvas.drawCircle(
        c,
        r - 0.6,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
      switch (s) {
        case DayStatus.period:
          canvas.drawCircle(c, r, Paint()..color = phases.period.fill);
        case DayStatus.spotting:
          canvas.drawCircle(c, r * 0.6, Paint()..color = phases.period.fill);
        case DayStatus.predictedPeriod:
          ring(phases.period.fill);
        case DayStatus.fertile:
          ring(phases.fertile.fill);
        case DayStatus.ovulation:
          ring(phases.ovulation.fill);
          canvas.drawCircle(c, r * 0.35, Paint()..color = phases.ovulation.fill);
        case DayStatus.pms:
        case DayStatus.normal:
          canvas.drawCircle(c, r * 0.45, Paint()..color = empty);
      }
      if (DateTime(month.year, month.month, i + 1) == today) {
        canvas.drawCircle(
          c,
          r + 2,
          Paint()
            ..color = todayColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_MiniMonthPainter old) =>
      old.month != month ||
      old.today != today ||
      old.weekStart != weekStart ||
      old.phases.brightness != phases.brightness ||
      !_sameList(old.statuses, statuses);

  static bool _sameList(List<DayStatus> a, List<DayStatus> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
