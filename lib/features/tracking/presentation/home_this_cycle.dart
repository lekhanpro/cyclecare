import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../widgets/phase_bar.dart';
import '../../../widgets/widgets.dart';
import '../../education/domain/article_library.dart';
import '../../stories/domain/story.dart';
import '../../stories/domain/story_rules.dart';
import '../../stories/presentation/story_reader.dart';
import '../application/cycle_tracker_controller.dart';
import '../domain/cycle_models.dart';
import '../domain/cycle_phase_model.dart';
import 'home_hormone_chart.dart';
import 'home_status.dart';

/// The cycle laid out: the phase bar and the periods after it, then every phase
/// and window with its dates and what it is.
class HomeThisCycle extends StatefulWidget {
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
  State<HomeThisCycle> createState() => _HomeThisCycleState();
}

class _HomeThisCycleState extends State<HomeThisCycle> {
  /// Starts on the part the cycle is in.
  late final ScrollController _scroll = ScrollController(
    initialScrollOffset:
        math.max(0, _rows().indexWhere((row) => row.isCurrent)) *
        (_WindowCard.width + AppSpacing.md),
  );

  List<_Window> _rows() =>
      _windowsOf(widget.data, widget.prediction, widget.model);

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows();
    final large = MediaQuery.textScalerOf(context).scale(10) > 13;
    return Column(
      key: const ValueKey('home-this-cycle'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'This cycle'),
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PhaseBar(model: widget.model),
              if (LaterPeriods.has(widget.prediction)) ...[
                const Divider(height: AppSpacing.xxl + 1),
                LaterPeriods(prediction: widget.prediction),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (large)
          // At this size a card is a page wide, so they stand under each other.
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: _WindowCard(
                key: ValueKey('home-window-${row.name}'),
                window: row,
                wide: true,
              ),
            )
        else
          // Six cards as tall as the one with the most to say, so no word is cut
          // at any text size.
          Semantics(
            container: true,
            explicitChildNodes: true,
            label: 'Phases and dates',
            child: SingleChildScrollView(
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, row) in rows.indexed) ...[
                      if (i > 0) const SizedBox(width: AppSpacing.md),
                      _WindowCard(
                        key: ValueKey('home-window-${row.name}'),
                        window: row,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _Window {
  const _Window({
    required this.name,
    required this.start,
    required this.end,
    required this.tone,
    required this.symbol,
    required this.state,
    required this.detail,
    required this.story,
    this.isCurrent = false,
    this.note,
  });

  final String name;
  final DateTime start;
  final DateTime end;
  final AppTone tone;

  /// An `AppSymbol` name.
  final String symbol;
  final String state;
  final bool isCurrent;
  final String detail;

  /// More about it, a tap away.
  final Story Function() story;

  /// A second line under the dates.
  final String? note;
}

String _when(DateTime start, DateTime end, DateTime today) {
  if (end.isBefore(today)) return 'Passed';
  if (!start.isAfter(today)) return 'Now';
  final days = calendarDaysBetween(today, start);
  return days == 1 ? 'Tomorrow' : 'In $days days';
}

List<_Window> _windowsOf(
  CycleTrackerState data,
  CyclePrediction prediction,
  CyclePhaseModel model,
) {
  final today = model.today;

  _Window phase(CyclePhase phase, AppTone tone, String detail) {
    final segment = model.segmentOf(phase);
    // Past the estimate the model cannot place today in any phase.
    final current = phase == model.currentPhase && !prediction.isLate;
    final recorded =
        phase == CyclePhase.menstrual && data.periodFor(segment.start) != null;
    return _Window(
      name: phase.label,
      start: segment.start,
      end: segment.end,
      tone: tone,
      symbol: phaseSymbol(phase),
      state: current
          ? 'Now'
          : recorded
          ? 'Recorded'
          : _when(segment.start, segment.end, today),
      isCurrent: current,
      detail: detail,
      story: () => phaseStory(phase),
    );
  }

  _Window window(
    CycleOverlay overlay,
    String article,
    String detail, {
    String? note,
  }) {
    final fertile = overlay.kind == CycleOverlayKind.fertile;
    return _Window(
      note: note,
      name: overlay.kind.label,
      start: overlay.start,
      end: overlay.end,
      tone: fertile ? AppTone.sage : AppTone.peach,
      symbol: fertile ? 'fertile_window' : 'premenstrual_days',
      state: _when(overlay.start, overlay.end, today),
      detail: detail,
      story: () =>
          articleStory(articleById(article)!, eyebrow: 'Estimated days'),
    );
  }

  return [
    phase(
      CyclePhase.menstrual,
      AppTone.rose,
      'Days you logged are recorded, the rest estimated.',
    ),
    phase(
      CyclePhase.follicular,
      AppTone.sage,
      'From your period to estimated ovulation.',
    ),
    if (model.fertile case final fertile?)
      window(
        model.likelyFertile ?? fertile,
        'fertile-window',
        note: model.likelyFertile == null
            ? null
            : 'Possible ${estimatedRange(fertile.start, fertile.end)}',
        'You can be fertile outside these days. Not a way to avoid '
            'pregnancy.',
      ),
    if (model.showsOvulation)
      phase(
        CyclePhase.ovulation,
        AppTone.violet,
        'Estimated from your cycle length. Not a measurement.',
      ),
    phase(
      CyclePhase.luteal,
      AppTone.magenta,
      'From estimated ovulation to your next period.',
    ),
    if (model.pms case final pms?)
      window(pms, 'pms-pmdd', 'Some people notice changes in these days.'),
  ];
}

/// One phase or window: what it is called, when it is, and what it means.
class _WindowCard extends ConsumerWidget {
  const _WindowCard({super.key, required this.window, this.wide = false});

  final _Window window;
  final bool wide;

  static const double width = 224;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roles = window.tone.of(context);
    final range = estimatedRange(window.start, window.end);
    final muted = AppTextStyles.footnote.copyWith(color: context.mutedColor);
    return SpringPressable(
      onTap: () => openStory(context, ref, window.story()),
      growth: -4,
      borderRadius: BorderRadius.circular(AppRadii.card),
      semanticLabel:
          '${window.name}, $range, '
          '${window.note == null ? '' : '${window.note}, '}'
          '${window.state == 'Recorded' ? 'recorded' : '${window.state}, estimated'}. '
          '${window.detail}',
      semanticHint: 'Opens more about it',
      excludeChildSemantics: true,
      child: SizedBox(
        width: wide ? double.infinity : width,
        child: AppCard(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  AppSymbol(window.symbol, size: 44),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          window.name,
                          style: AppTextStyles.body(
                            fontSize: 16,
                            height: 1.3,
                            fontWeight: FontWeight.w700,
                          ).copyWith(color: context.inkColor),
                        ),
                        Text(
                          window.state,
                          style: muted.copyWith(
                            color: window.isCurrent ? roles.ink : null,
                            fontWeight: window.isCurrent
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                range[0].toUpperCase() + range.substring(1),
                style: AppTextStyles.body(
                  fontSize: 15,
                  height: 1.4,
                  fontWeight: FontWeight.w600,
                ).copyWith(color: context.inkColor),
              ),
              if (window.note != null)
                Text(
                  window.note!,
                  style: AppTextStyles.body(
                    fontSize: 14,
                    height: 1.4,
                  ).copyWith(color: context.inkColor),
                ),
              const SizedBox(height: AppSpacing.xs),
              Text(window.detail, style: muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// The periods after the next one. The next one is what the ring says.
class LaterPeriods extends StatelessWidget {
  const LaterPeriods({super.key, required this.prediction});

  static bool has(CyclePrediction prediction) =>
      prediction.upcomingCycles.length > 1;

  final CyclePrediction prediction;

  @override
  Widget build(BuildContext context) {
    final later = prediction.upcomingCycles.skip(1).take(2).toList();
    final dates = [for (final cycle in later) _date(context, cycle)];
    final large = MediaQuery.textScalerOf(context).scale(10) > 13;
    return Column(
      key: const ValueKey('home-later-periods'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            'Later periods, estimated',
            style: AppTextStyles.body(
              fontSize: 14,
              height: 1.3,
              fontWeight: FontWeight.w600,
            ).copyWith(color: context.mutedColor),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (large)
          for (final (i, date) in dates.indexed)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : AppSpacing.md),
              child: date,
            )
        else
          Row(
            children: [
              for (final (i, date) in dates.indexed) ...[
                if (i > 0) const SizedBox(width: AppSpacing.md),
                Expanded(child: date),
              ],
            ],
          ),
      ],
    );
  }

  /// The dates, and under them how wide the guess is: longer is less certain.
  Widget _date(BuildContext context, CycleForecast cycle) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        estimatedRange(cycle.periodStartEarliest, cycle.periodStartLatest),
        style: AppTextStyles.body(
          fontSize: 16,
          height: 1.35,
          fontWeight: FontWeight.w600,
        ).copyWith(color: context.inkColor),
      ),
      const SizedBox(height: 6),
      ExcludeSemantics(
        child: CustomPaint(
          size: Size(12.0 + cycle.rangeDays * 6, 10),
          painter: _SpreadPainter(PhaseColors.of(context).period.fill),
        ),
      ),
    ],
  );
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

/// How hormones usually move through a cycle, on the day the ring shows.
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
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SectionHeader(title: 'How hormones usually change'),
      HormoneChart(model: model, selectedDay: day, onDayChanged: onDayChanged),
    ],
  );
}
