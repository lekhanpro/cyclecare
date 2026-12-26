import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../pregnancy/presentation/care_widgets.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../application/hot_flush_controller.dart';
import '../domain/perimenopause_guidance.dart';

/// This month beside the five before it. Only counts: nothing is scored, and a
/// month without a record says so instead of showing none.
class PerimenopauseMonths extends ConsumerWidget {
  const PerimenopauseMonths({
    super.key,
    required this.data,
    required this.hormonal,
  });

  final CycleTrackerState data;

  /// Bleeds on hormonal contraception are not cycles and are not compared.
  final bool hormonal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final months = changeMonths(
      periods: data.periods,
      logs: data.logs,
      flushes: [
        for (final f in ref.watch(hotFlushesProvider).valueOrNull ?? const [])
          f.at,
      ],
      today: ref.watch(todayProvider),
    );
    final charts = [
      _MonthsCard(
        title: 'Hot flushes',
        icon: AppIcons.hotFlash,
        tone: AppTone.clay,
        months: months,
        value: (m) => m.flushes,
      ),
      _MonthsCard(
        title: 'Nights with sweats',
        icon: AppIcons.nightSweat,
        tone: AppTone.violet,
        months: months,
        value: (m) => m.sweatDays,
      ),
      _MonthsCard(
        title: 'Sleep, hours a night',
        icon: AppIcons.sleep,
        tone: AppTone.blue,
        months: months,
        digits: 1,
        value: (m) => m.sleepHours,
        note: switch (months.last.sleepNights) {
          0 => null,
          1 => 'From 1 night this month.',
          final nights => 'From $nights nights this month.',
        },
      ),
      if (!hormonal)
        _MonthsCard(
          title: 'Days between bleeds',
          icon: AppIcons.period,
          tone: AppTone.rose,
          months: months,
          value: (m) => m.daysBetweenBleeds,
          note: 'Counted in the month the next bleed began.',
        ),
    ].where((card) => card.hasValues).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: 'Month by month',
          subtitle: charts.isEmpty ? null : 'A dash means nothing was logged',
        ),
        if (charts.isEmpty)
          const CareCard(
            title: 'Nothing to compare yet',
            lines: ['Log flushes, sleep, symptoms or bleeding to start.'],
          )
        else
          for (final card in charts) ...[
            card,
            if (card != charts.last) const SizedBox(height: AppSpacing.md),
          ],
        const SizedBox(height: AppSpacing.md),
        GlassButton(
          label: 'Log sleep and symptoms',
          icon: AppIcons.plus,
          kind: GlassButtonKind.tonal,
          expand: true,
          onPressed: () => openTodayLog(context, ref),
        ),
      ],
    );
  }
}

class _MonthsCard extends StatelessWidget {
  const _MonthsCard({
    required this.title,
    required this.icon,
    required this.tone,
    required this.months,
    required this.value,
    this.digits = 0,
    this.note,
  });

  final String title;
  final IconData icon;
  final AppTone tone;
  final List<ChangeMonth> months;
  final num? Function(ChangeMonth month) value;
  final int digits;
  final String? note;

  bool get hasValues => months.any((m) => value(m) != null);

  String _show(num? value) =>
      value == null ? '–' : value.toStringAsFixed(digits);

  String _sentence() {
    final now = value(months.last);
    final before = [for (final m in months.take(months.length - 1)) ?value(m)]
      ..sort();
    final range = before.isEmpty
        ? null
        : _show(before.first) == _show(before.last)
        ? _show(before.first)
        : '${_show(before.first)} to ${_show(before.last)}';
    return [
      now == null
          ? 'Nothing logged yet this month.'
          : 'So far this month: ${_show(now)}.',
      if (range != null) 'The five months before: $range.',
      ?note,
    ].join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final roles = tone.of(context);
    final most = [
      for (final m in months) ?value(m),
    ].fold<num>(0, (a, b) => a > b ? a : b);
    final small = careBody(context, size: 12);
    return CareCard(
      icon: icon,
      tone: tone,
      title: title,
      children: [
        const SizedBox(height: AppSpacing.md),
        Semantics(
          image: true,
          label: [
            for (final m in months)
              '${DateFormat.MMMM().format(m.month)} '
                  '${value(m) == null ? 'not logged' : _show(value(m))}',
          ].join(', '),
          excludeSemantics: true,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final m in months)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Column(
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            _show(value(m)),
                            style: careTitle(context, size: 13).copyWith(
                              color: value(m) == null
                                  ? context.mutedColor
                                  : context.inkColor,
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Container(
                          height: value(m) == null || most == 0
                              ? 3
                              : 3 + 61 * value(m)! / most,
                          decoration: BoxDecoration(
                            color: value(m) == null
                                ? context.lineColor
                                : m == months.last
                                ? roles.solid
                                : roles.solid.withValues(alpha: 0.38),
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            DateFormat.MMM().format(m.month),
                            style: m == months.last
                                ? small.copyWith(
                                    color: context.inkColor,
                                    fontWeight: FontWeight.w700,
                                  )
                                : small,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(_sentence(), style: careBody(context, size: 13)),
      ],
    );
  }
}
