import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../widgets/phase_bar.dart';
import '../../../widgets/widgets.dart';
import '../application/cycle_tracker_controller.dart';
import '../domain/cycle_models.dart';
import '../domain/cycle_phase_model.dart';
import '../domain/phase_guidance.dart';
import 'home_hormone_chart.dart';
import 'home_status.dart';

/// A section that stays closed until it is asked for.
class HomeDisclosure extends StatelessWidget {
  const HomeDisclosure({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) => Theme(
    data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
    child: ExpansionTile(
      key: PageStorageKey('home-$title'),
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.only(bottom: AppSpacing.md),
      expansionAnimationStyle: Motion.of(context).reduced
          ? AnimationStyle.noAnimation
          : null,
      title: Text(
        title,
        style: AppTextStyles.body(
          fontSize: 16,
          height: 1.3,
          fontWeight: FontWeight.w600,
        ).copyWith(color: context.inkColor),
      ),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle!,
              style: AppTextStyles.footnote.copyWith(color: context.mutedColor),
            ),
      children: [child],
    ),
  );
}

/// The cycle laid out: the phase bar always, and every phase and window with
/// its dates one tap away.
class HomeThisCycle extends StatelessWidget {
  const HomeThisCycle({
    super.key,
    required this.data,
    required this.prediction,
    required this.model,
  });

  final CycleTrackerState data;
  final CyclePrediction prediction;
  final CyclePhaseModel model;

  @override
  Widget build(BuildContext context) => AppCard(
    key: const ValueKey('home-this-cycle'),
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.lg,
      AppSpacing.lg,
      AppSpacing.lg,
      AppSpacing.xs,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            'This cycle',
            style: AppTextStyles.headline.copyWith(color: context.inkColor),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        PhaseBar(model: model),
        HomeDisclosure(
          title: 'Phases and dates',
          child: _Phases(data: data, prediction: prediction, model: model),
        ),
      ],
    ),
  );
}

class _Phases extends StatefulWidget {
  const _Phases({
    required this.data,
    required this.prediction,
    required this.model,
  });

  final CycleTrackerState data;
  final CyclePrediction prediction;
  final CyclePhaseModel model;

  @override
  State<_Phases> createState() => _PhasesState();
}

class _PhasesState extends State<_Phases> {
  late CyclePhase _selected = widget.model.currentPhase;

  @override
  Widget build(BuildContext context) {
    final model = widget.model;
    final tip = PhaseGuidance.tipFor(_selected, day: model.dayToday);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final row in _windowRows(
          context,
          widget.data,
          widget.prediction,
          model,
        ))
          _WindowRow(key: ValueKey('home-window-${row.name}'), row: row),
        const SizedBox(height: AppSpacing.lg),
        PhaseTabs(
          model: model,
          selected: _selected,
          onSelected: (phase) => setState(() => _selected = phase),
        ),
        const SizedBox(height: AppSpacing.md),
        AnimatedSwitcher(
          duration: Motion.of(context)(AppDurations.fast),
          child: Column(
            key: ValueKey(_selected),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tip.title,
                style: AppTextStyles.headline.copyWith(color: context.inkColor),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                tip.body,
                style: AppTextStyles.body(
                  fontSize: 14,
                  height: 1.45,
                ).copyWith(color: context.mutedColor),
              ),
              TextButton(
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                onPressed: () => context.push(AppRoutes.education),
                child: const Text('Read more in the library'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _WindowRowData {
  const _WindowRowData({
    required this.name,
    required this.start,
    required this.end,
    required this.swatch,
    required this.icon,
    required this.state,
    required this.detail,
    this.isCurrent = false,
    this.note,
  });

  final String name;
  final DateTime start;
  final DateTime end;
  final PhaseSwatch swatch;
  final IconData icon;
  final String state;
  final bool isCurrent;
  final String detail;

  /// A second line under the dates.
  final String? note;
}

String _when(DateTime start, DateTime end, DateTime today) {
  if (end.isBefore(today)) return 'Passed';
  if (!start.isAfter(today)) return 'Now';
  final days = calendarDaysBetween(today, start);
  return days == 1 ? 'Tomorrow' : 'In $days days';
}

List<_WindowRowData> _windowRows(
  BuildContext context,
  CycleTrackerState data,
  CyclePrediction prediction,
  CyclePhaseModel model,
) {
  final colors = PhaseColors.of(context);
  final today = model.today;

  _WindowRowData phase(CyclePhase phase, String detail) {
    final segment = model.segmentOf(phase);
    // Past the estimate the model cannot place today in any phase.
    final current = phase == model.currentPhase && !prediction.isLate;
    final recorded =
        phase == CyclePhase.menstrual && data.periodFor(segment.start) != null;
    return _WindowRowData(
      name: phase.label,
      start: segment.start,
      end: segment.end,
      swatch: colors.phase(phase),
      icon: phaseIcon(phase),
      state: current
          ? 'Now'
          : recorded
          ? 'Recorded'
          : _when(segment.start, segment.end, today),
      isCurrent: current,
      detail: detail,
    );
  }

  _WindowRowData window(
    CycleOverlay overlay,
    String detail, {
    String? note,
  }) => _WindowRowData(
    note: note,
    name: overlay.kind.label,
    start: overlay.start,
    end: overlay.end,
    swatch: overlay.kind == CycleOverlayKind.fertile
        ? colors.fertile
        : colors.pms,
    icon: overlay.kind == CycleOverlayKind.fertile
        ? AppIcons.fertile
        : AppIcons.pms,
    state: _when(overlay.start, overlay.end, today),
    detail: detail,
  );

  return [
    phase(
      CyclePhase.menstrual,
      'Your period. Days you logged are recorded, the rest are estimated.',
    ),
    phase(
      CyclePhase.follicular,
      'The days between your period and estimated ovulation.',
    ),
    if (model.fertile case final fertile?)
      window(
        model.likelyFertile ?? fertile,
        note: model.likelyFertile == null
            ? null
            : 'Possible ${estimatedRange(fertile.start, fertile.end)}',
        'Days when pregnancy is more likely, estimated. You can be fertile '
        'outside them, so this is not a way to avoid pregnancy.',
      ),
    if (model.showsOvulation)
      phase(
        CyclePhase.ovulation,
        'Estimated from your cycle length and the days after ovulation. It '
        'is not a measurement.',
      ),
    phase(
      CyclePhase.luteal,
      'From the day after estimated ovulation to your next period.',
    ),
    if (model.pms case final pms?)
      window(
        pms,
        'The days before a period, when some people notice changes. Others '
        'notice none.',
      ),
  ];
}

class _WindowRow extends StatelessWidget {
  const _WindowRow({super.key, required this.row});

  final _WindowRowData row;

  @override
  Widget build(BuildContext context) {
    final range = estimatedRange(row.start, row.end);
    return ListRow(
      title: row.name,
      subtitle: row.note == null ? range : 'Most likely $range\n${row.note}',
      icon: row.icon,
      iconTileSize: 36,
      verticalPadding: 9,
      iconColor: row.swatch.text,
      iconBackground: row.swatch.surface,
      trailing: row.isCurrent
          ? ListRowBadge(
              label: row.state,
              color: row.swatch.text,
              background: row.swatch.surface,
            )
          : Text(
              row.state,
              style: AppTextStyles.footnote.copyWith(color: context.mutedColor),
            ),
      semanticLabel:
          '${row.name}, $range, '
          '${row.note == null ? '' : '${row.note}, '}'
          '${row.state == 'Recorded' ? 'recorded' : '${row.state}, estimated'}',
      onTap: () => showAppSheet<void>(
        context: context,
        title: row.name,
        child: Builder(
          builder: (sheet) => Text(
            row.detail,
            style: AppTextStyles.body(
              fontSize: 16,
            ).copyWith(color: sheet.inkColor),
          ),
        ),
      ),
    );
  }
}

/// The periods after the next one. The next one is what the ring says.
class HomeLaterPeriods extends StatelessWidget {
  const HomeLaterPeriods({super.key, required this.prediction});

  final CyclePrediction prediction;

  @override
  Widget build(BuildContext context) {
    final later = prediction.upcomingCycles.skip(1).take(2).toList();
    return AppCard(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              'Later periods',
              style: AppTextStyles.headline.copyWith(color: context.inkColor),
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            'Estimated starts. Further ahead is less certain.',
            style: AppTextStyles.footnote.copyWith(color: context.mutedColor),
          ),
          for (final cycle in later)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.md),
              child: Row(
                children: [
                  ExcludeSemantics(
                    child: CustomPaint(
                      size: Size(12.0 + cycle.rangeDays * 6, 14),
                      painter: _SpreadPainter(
                        PhaseColors.of(context).period.fill,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      estimatedRange(
                        cycle.periodStartEarliest,
                        cycle.periodStartLatest,
                      ),
                      style: AppTextStyles.body(
                        fontSize: 15,
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                      ).copyWith(color: context.inkColor),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// How wide a range is, as an outlined capsule: longer means less certain.
class _SpreadPainter extends CustomPainter {
  const _SpreadPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final shape = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(0.8),
      const Radius.circular(7),
    );
    canvas
      ..drawRRect(shape, Paint()..color = color.withValues(alpha: 0.18))
      ..drawRRect(
        shape,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = color,
      );
  }

  @override
  bool shouldRepaint(_SpreadPainter old) => old.color != color;
}

/// The hormone picture, kept for people who want it.
class HomeHormones extends StatelessWidget {
  const HomeHormones({
    super.key,
    required this.model,
    required this.day,
    required this.onDayChanged,
  });

  final CyclePhaseModel model;
  final int day;
  final ValueChanged<int> onDayChanged;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.lg,
      vertical: AppSpacing.xs,
    ),
    child: HomeDisclosure(
      title: 'How hormones usually change',
      subtitle: 'A general picture, not your levels',
      child: HormoneChart(
        model: model,
        selectedDay: day,
        onDayChanged: onDayChanged,
      ),
    ),
  );
}
