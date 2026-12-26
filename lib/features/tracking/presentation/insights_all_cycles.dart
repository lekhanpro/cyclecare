import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../patterns/patterns.dart';
import '../application/insights_controller.dart';
import '../application/life_stage_provider.dart';
import '../domain/insights_summary.dart';
import '../domain/life_stage.dart';
import 'insights_charts.dart';
import 'insights_cycles.dart';

/// Every recorded cycle, newest first, a heading for each year. Only the ones
/// near the screen are built.
class AllCyclesPage extends ConsumerStatefulWidget {
  const AllCyclesPage({super.key, this.symptom});

  /// Chosen on the page before.
  final String? symptom;

  @override
  ConsumerState<AllCyclesPage> createState() => _AllCyclesPageState();
}

class _AllCyclesPageState extends ConsumerState<AllCyclesPage> {
  late String? _symptom = widget.symptom;

  /// How many finished cycles to show. Null is all of them.
  int? _last;

  @override
  Widget build(BuildContext context) {
    final stage = ref.watch(estimatePolicyProvider.select((p) => p.stage));
    final between =
        stage == LifeStage.pregnant || stage == LifeStage.postpartum;
    final all = [
      for (final cycle
          in ref.watch(insightsProvider).valueOrNull?.cycles ??
              const <InsightCycle>[])
        // A cycle does not run through a pregnancy.
        if (!between || !cycle.isCurrent) cycle,
    ];
    final last = _last;
    final running = all.isNotEmpty && all.first.isCurrent ? 1 : 0;
    final cycles = last == null ? all : all.take(last + running).toList();
    final look = CycleLook.watch(ref, cycles, symptom: _symptom);
    final rows = <Object>[
      for (final (i, cycle) in cycles.indexed) ...[
        if (i == 0 || cycles[i - 1].start.year != cycle.start.year)
          cycle.start.year,
        cycle,
      ],
    ];
    final head = [
      if (!between && all.length >= 2)
        const Padding(
          padding: EdgeInsets.only(bottom: AppSpacing.lg),
          child: CompareCyclesCard(),
        ),
      SegmentedTabs<int?>(
        semanticLabel: 'Cycles',
        segments: const [
          SegmentOption(value: null, label: 'All'),
          SegmentOption(value: 3, label: '3', semanticLabel: 'Last 3'),
          SegmentOption(value: 6, label: '6', semanticLabel: 'Last 6'),
          SegmentOption(value: 12, label: '12', semanticLabel: 'Last 12'),
        ],
        value: _last,
        onChanged: (last) => setState(() => _last = last),
      ),
      SymptomChoice(
        symptoms: cycleSymptoms(all),
        value: _symptom,
        bleed: AppSpacing.lg,
        onChanged: (symptom) => setState(() => _symptom = symptom),
      ),
      CycleKey(look: look, cycles: cycles),
      const SizedBox(height: AppSpacing.md),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: DayAxis(days: look.scaleDays),
      ),
    ];
    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: GlassAppBar(title: const Text('All cycles')),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final side = constraints.maxWidth > AppLayout.maxContentWidth
              ? (constraints.maxWidth - AppLayout.maxContentWidth) / 2 +
                    AppSpacing.lg
              : AppSpacing.lg;
          return ListView.builder(
            padding: EdgeInsets.fromLTRB(
              side,
              AppSpacing.sm + MediaQuery.paddingOf(context).top,
              side,
              AppSpacing.xxl + MediaQuery.paddingOf(context).bottom,
            ),
            itemCount: head.length + rows.length,
            itemBuilder: (context, i) {
              if (i < head.length) return head[i];
              return switch (rows[i - head.length]) {
                final int year => Padding(
                  padding: const EdgeInsets.only(
                    top: AppSpacing.lg,
                    bottom: AppSpacing.sm,
                  ),
                  child: Semantics(
                    header: true,
                    child: Text(
                      '$year',
                      style: AppTextStyles.heading(
                        fontSize: 17,
                      ).copyWith(color: context.inkColor),
                    ),
                  ),
                ),
                final InsightCycle cycle => Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: DecoratedBox(
                    decoration: GlassDecoration.of(
                      context,
                      material: GlassMaterial.thick,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: AppSpacing.xs,
                      ),
                      child: CycleRow(cycle: cycle, look: look),
                    ),
                  ),
                ),
                _ => const SizedBox.shrink(),
              };
            },
          );
        },
      ),
    );
  }
}
