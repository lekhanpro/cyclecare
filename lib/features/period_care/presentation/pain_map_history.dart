import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../pregnancy/presentation/care_widgets.dart';
import '../../tracking/application/life_stage_provider.dart';
import '../../tracking/domain/cycle_models.dart';
import '../application/pain_map_controller.dart';
import 'body_figure.dart';

/// Where it hurt most, by phase and over the months.
class PainMapHistory extends ConsumerStatefulWidget {
  const PainMapHistory({super.key});

  @override
  ConsumerState<PainMapHistory> createState() => _PainMapHistoryState();
}

class _PainMapHistoryState extends ConsumerState<PainMapHistory> {
  int _months = 6;
  CyclePhase? _phase;

  static String _days(int n) => '$n ${n == 1 ? 'day' : 'days'}';

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    final from = DateTime(today.year, today.month - _months, today.day + 1);
    final all = ref.watch(painMapProvider).valueOrNull ?? const <PainMapDay>[];
    if (!all.any((d) => d.marks.isNotEmpty)) {
      return const EmptyState(
        icon: AppIcons.pain,
        title: 'Nothing marked yet',
        message:
            'Mark where it hurts on a day it does. After a few days you see '
            'which places come back, and when.',
      );
    }
    final days = [
      for (final day in all)
        if (!day.day.isBefore(from) && !day.day.isAfter(today)) day,
    ];
    final phaseOf = ref.watch(painPhaseProvider);
    final byPhase = phaseOf == null
        ? const <CyclePhase, List<PainMapDay>>{}
        : painByPhase(days, phaseOf);
    final phase = byPhase.containsKey(_phase) ? _phase : null;
    final summary = PainMapSummary.of(phase == null ? days : byPhase[phase]!);
    final months = painByMonth(days);
    final note = careBody(context, size: 13);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedTabs<int>(
          semanticLabel: 'How far back',
          segments: const [
            SegmentOption(value: 3, label: '3 months'),
            SegmentOption(value: 6, label: '6 months'),
            SegmentOption(value: 12, label: 'A year'),
          ],
          value: _months,
          onChanged: (v) => setState(() => _months = v),
        ),
        if (byPhase.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              ItemPill(
                label: 'Whole cycle',
                symbol: 'goal_track_cycle',
                exclusive: true,
                selected: phase == null,
                onTap: () => setState(() => _phase = null),
              ),
              for (final option in CyclePhase.values)
                if (byPhase.containsKey(option))
                  ItemPill(
                    key: ValueKey('phase-${option.name}'),
                    label: _name(option),
                    symbol: 'phase_${option.name}',
                    exclusive: true,
                    selected: phase == option,
                    onTap: () => setState(() => _phase = option),
                  ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Phases are estimated from the periods you recorded.',
            style: note,
          ),
        ] else if (ref.watch(estimatePolicyProvider).explanation case final why?
            when phaseOf == null) ...[
          const SizedBox(height: AppSpacing.md),
          Text(why, style: note),
        ],
        const SizedBox(height: AppSpacing.lg),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  summary.days == 0
                      ? 'Nothing marked in this time'
                      : 'Marked on ${_days(summary.days)}',
                  style: careTitle(context),
                ),
              ),
              if (summary.days > 0)
                Text('More rings, more of those days.', style: note),
              const SizedBox(height: AppSpacing.md),
              Center(child: BodyPair(levels: summary.levels, height: 320)),
            ],
          ),
        ),
        if (summary.places.isNotEmpty) ...[
          const SectionGap(),
          const SectionHeader(title: 'Where it hurt most'),
          AppCard(
            child: Column(
              children: [
                for (final (i, entry) in summary.places.take(6).indexed) ...[
                  if (i > 0) const SizedBox(height: AppSpacing.lg),
                  _PlaceBar(
                    label: entry.place.label,
                    value: '${entry.days} of ${_days(summary.days)}',
                    share: entry.days / summary.days,
                    detail:
                        '${painStrengthLabel(entry.strength.round())} on '
                        'average',
                  ),
                ],
              ],
            ),
          ),
        ],
        if (phase == null && byPhase.length > 1) ...[
          const SectionGap(),
          const SectionHeader(
            title: 'By phase',
            subtitle: 'Estimated from your recorded periods',
          ),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Column(
              children: [
                for (final MapEntry(key: phase, value: marked) in _inOrder(
                  byPhase,
                ))
                  ListRow(
                    leading: AppSymbol('phase_${phase.name}', size: 44),
                    title: _name(phase),
                    subtitle: () {
                      final sum = PainMapSummary.of(marked);
                      return 'Mostly ${sum.places.first.place.label.toLowerCase()}, '
                          '${sum.places.first.days} of ${_days(sum.days)}';
                    }(),
                    showDivider: phase != _inOrder(byPhase).last.key,
                  ),
              ],
            ),
          ),
        ],
        if (months.length > 1) ...[
          const SectionGap(),
          const SectionHeader(title: 'Over the months'),
          Rail(
            height: 172 + MediaQuery.textScalerOf(context).scale(46),
            bleed: AppLayout.pageGutterFor(MediaQuery.sizeOf(context).width),
            semanticLabel: 'Pain by month',
            itemCount: months.length,
            itemBuilder: (context, i) {
              final MapEntry(key: month, value: marked) = months.entries
                  .elementAt(i);
              return AppCard(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  children: [
                    BodyPair(
                      levels: PainMapSummary.of(marked).levels,
                      height: 148,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      DateFormat.yMMM().format(month),
                      style: careTitle(context, size: 14),
                    ),
                    Text(_days(marked.length), style: note),
                  ],
                ),
              );
            },
          ),
        ],
        const SectionGap(),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: ListRow(
            leading: const AppSymbol('report_for_doctor', size: 44),
            title: 'Take it to a doctor',
            subtitle: 'The picture is part of your report',
            showChevron: true,
            showDivider: false,
            onTap: () => context.push(AppRoutes.healthReport),
          ),
        ),
      ],
    );
  }

  static List<MapEntry<CyclePhase, List<PainMapDay>>> _inOrder(
    Map<CyclePhase, List<PainMapDay>> byPhase,
  ) =>
      byPhase.entries.toList()
        ..sort((a, b) => a.key.index.compareTo(b.key.index));

  static String _name(CyclePhase phase) => switch (phase) {
    CyclePhase.menstrual => 'Period',
    CyclePhase.follicular => 'After a period',
    CyclePhase.ovulation => 'Around ovulation',
    CyclePhase.luteal => 'Before a period',
  };
}

/// A place, how many days, and the same as a line.
class _PlaceBar extends StatelessWidget {
  const _PlaceBar({
    required this.label,
    required this.value,
    required this.share,
    required this.detail,
  });

  final String label;
  final String value;
  final double share;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final roles = AppTone.rose.of(context);
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: AppSpacing.md,
            children: [
              Text(label, style: careTitle(context, size: 15)),
              Text(value, style: careBody(context)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadii.pill),
            child: Stack(
              children: [
                Container(height: 8, color: roles.surface),
                FractionallySizedBox(
                  widthFactor: share.clamp(.03, 1),
                  child: Container(
                    height: 8,
                    decoration: BoxDecoration(
                      color: roles.solid,
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(detail, style: careBody(context, size: 13)),
        ],
      ),
    );
  }
}
