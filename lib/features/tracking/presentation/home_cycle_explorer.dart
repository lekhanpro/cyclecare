import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../widgets/widgets.dart';
import '../domain/cycle_models.dart';
import '../domain/cycle_phase_model.dart';

/// A linked cycle-day explorer and educational hormone-pattern illustration.
///
/// The cycle geometry and dates come from [CyclePhaseModel]. Hormone curves are
/// static, independently normalized teaching profiles. They are never saved as
/// health records and never represented as measurements or predictions.
class HomeCycleExplorer extends StatefulWidget {
  const HomeCycleExplorer({
    super.key,
    required this.model,
    required this.prediction,
  });

  final CyclePhaseModel model;
  final CyclePrediction prediction;

  @override
  State<HomeCycleExplorer> createState() => _HomeCycleExplorerState();
}

class _HomeCycleExplorerState extends State<HomeCycleExplorer> {
  late int _selectedDay;
  _HormoneKey? _focusedHormone;
  _ChartRange _chartRange = _ChartRange.fullCycle;
  bool _chartExpanded = false;
  bool _dialFocused = false;
  bool _chartFocused = false;

  final FocusNode _dialFocusNode = FocusNode(debugLabel: 'Cycle dial');
  final FocusNode _chartFocusNode = FocusNode(debugLabel: 'Hormone chart');

  CyclePhaseModel get _model => widget.model;

  @override
  void initState() {
    super.initState();
    _selectedDay = _model.cycleDay;
  }

  @override
  void didUpdateWidget(HomeCycleExplorer oldWidget) {
    super.didUpdateWidget(oldWidget);
    final cycleChanged = oldWidget.model.cycleStart != _model.cycleStart ||
        oldWidget.model.cycleLength != _model.cycleLength;
    final todayChanged = oldWidget.model.today != _model.today;
    final followedToday = _selectedDay == oldWidget.model.cycleDay;

    if (cycleChanged || (todayChanged && followedToday)) {
      _selectedDay = _model.cycleDay;
    } else {
      _selectedDay = _selectedDay.clamp(1, _model.cycleLength);
    }
  }

  @override
  void dispose() {
    _dialFocusNode.dispose();
    _chartFocusNode.dispose();
    super.dispose();
  }

  DateTime get _selectedDate => _dateForDay(_model, _selectedDay);

  CyclePhaseSegment get _selectedSegment =>
      _model.segmentOnDay(_selectedDay);

  bool get _todayFallsInCycle =>
      !_model.today.isBefore(_model.cycleStart) &&
      !_model.today.isAfter(_model.cycleEnd);

  void _selectDay(num value) {
    final next = value.round().clamp(1, _model.cycleLength);
    if (next == _selectedDay) return;
    setState(() => _selectedDay = next);
  }

  void _selectPhase(CyclePhaseSegment segment) {
    final day = segment.containsDay(_selectedDay)
        ? _selectedDay
        : ((segment.startDay + segment.endDay) / 2).round();
    _selectDay(day);
  }

  String _phaseName(CyclePhase phase) {
    if (phase == CyclePhase.ovulation && !_model.showsOvulation) {
      return 'Mid-cycle';
    }
    return phase.label;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(
          title: 'Explore your cycle',
          subtitle: 'Choose a day to see how the whole estimate fits together',
        ),
        _buildCycleCard(context),
        const SizedBox(height: AppSpacing.lg),
        _buildHormoneCard(context),
      ],
    );
  }

  Widget _buildCycleCard(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final phases = PhaseColors.of(context);
    final selectedPhase = _selectedSegment.phase;
    final selectedSwatch = phases.phase(selectedPhase);
    final selectedDate = DateFormat('EEEE, MMM d').format(_selectedDate);
    final selectedIsToday =
        _todayFallsInCycle && _selectedDay == _model.cycleDay;
    final cycleRange = _dateRange(_model.cycleStart, _model.cycleEnd);

    return AppCard(
      emphasis: CardEmphasis.raised,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final scale = MediaQuery.textScalerOf(context).scale(1);
              final stacked = constraints.maxWidth < 300 || scale > 1.45;
              final title = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    cycleRange.toUpperCase(),
                    style: text.labelSmall?.copyWith(
                      color: context.mutedColor,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.7,
                    ),
                  ),
                  Semantics(
                    header: true,
                    child: Text(
                      'Your cycle',
                      style: text.titleLarge?.copyWith(
                        color: context.inkColor,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              );
              final status = Text(
                'Day $_selectedDay of ${_model.cycleLength}',
                style: text.labelLarge?.copyWith(
                  color: selectedSwatch.text,
                  fontWeight: FontWeight.w900,
                ),
              );

              if (stacked) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [title, const SizedBox(height: AppSpacing.sm), status],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: title),
                  const SizedBox(width: AppSpacing.md),
                  Flexible(child: status),
                ],
              );
            },
          ),
          const SizedBox(height: AppSpacing.lg),
          LayoutBuilder(
            builder: (context, constraints) {
              final scale = MediaQuery.textScalerOf(context).scale(1);
              final ceiling = scale > 1.45 ? 288.0 : 304.0;
              final size = math.min(constraints.maxWidth, ceiling);
              return Center(
                child: _InteractiveCycleDial(
                  size: size,
                  model: _model,
                  selectedDay: _selectedDay,
                  selectedDate: selectedDate,
                  phaseName: _phaseName(selectedPhase),
                  phases: phases,
                  focusNode: _dialFocusNode,
                  focused: _dialFocused,
                  onFocusChanged: (value) {
                    if (_dialFocused == value) return;
                    setState(() => _dialFocused = value);
                  },
                  onSelected: _selectDay,
                ),
              );
            },
          ),
          const SizedBox(height: AppSpacing.md),
          Semantics(
            container: true,
            value: 'Day $_selectedDay of ${_model.cycleLength}, '
                '$selectedDate, ${_phaseName(selectedPhase)} phase'
                '${selectedIsToday ? ', today' : ''}',
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: selectedSwatch.surface,
                borderRadius: BorderRadius.circular(AppRadii.control),
                border: Border.all(
                  color: selectedSwatch.border,
                  width: AppStrokes.hairline,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ExcludeSemantics(
                    child: Icon(
                      _phaseIcon(selectedPhase),
                      color: selectedSwatch.text,
                      size: AppSpacing.xl,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${_phaseName(selectedPhase)} phase',
                          style: text.titleSmall?.copyWith(
                            color: context.inkColor,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          '$selectedDate · cycle day $_selectedDay'
                          '${selectedIsToday ? ' · Today' : ''}',
                          style: text.bodySmall?.copyWith(
                            color: context.mutedColor,
                          ),
                        ),
                        if (!_todayFallsInCycle &&
                            _selectedDay == _model.cycleDay) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'Today is past this estimated cycle, so the dial '
                            'is resting on its latest modeled day.',
                            style: text.bodySmall?.copyWith(
                              color: context.mutedColor,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  'Tap or drag the dial to explore.',
                  style: text.bodySmall?.copyWith(color: context.mutedColor),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              TextButton.icon(
                onPressed: _selectedDay == _model.cycleDay
                    ? null
                    : () => _selectDay(_model.cycleDay),
                icon: const Icon(AppIcons.undo, size: AppSpacing.lg),
                label: const Text('Today'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, AppLayout.minTouchTarget),
                ),
              ),
            ],
          ),
          _DaySlider(
            label: 'Explore cycle day',
            day: _selectedDay,
            cycleLength: _model.cycleLength,
            onChanged: _selectDay,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Choose a phase',
            style: text.labelLarge?.copyWith(
              color: context.inkColor,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          _PhaseChoices(
            model: _model,
            selectedPhase: selectedPhase,
            phaseName: _phaseName,
            onSelected: _selectPhase,
          ),
          const SizedBox(height: AppSpacing.lg),
          _ForecastStrip(prediction: widget.prediction),
        ],
      ),
    );
  }

  Widget _buildHormoneCard(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final motion = Motion.of(context);
    final phases = PhaseColors.of(context);
    final visuals = _hormoneVisuals(phases);
    final bounds = _chartBounds(_model, _selectedDay, _chartRange);
    final selectedDate = DateFormat('MMM d').format(_selectedDate);
    final selectedPhaseName = _phaseName(_selectedSegment.phase);
    final trends = {
      for (final visual in visuals)
        visual.profile.key: visual.profile.trendAt(_model, _selectedDay),
    };
    final chartSummary = _chartSummary(
      selectedDay: _selectedDay,
      selectedDate: selectedDate,
      phaseName: selectedPhaseName,
      visuals: visuals,
      trends: trends,
    );
    final focused = _focusedHormone == null
        ? null
        : visuals.firstWhere(
            (visual) => visual.profile.key == _focusedHormone,
          );

    return AppCard(
      emphasis: CardEmphasis.raised,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'UNDERSTAND YOUR CYCLE',
                      style: text.labelSmall?.copyWith(
                        color: context.mutedColor,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.7,
                      ),
                    ),
                    Semantics(
                      header: true,
                      child: Text(
                        'Hormone patterns',
                        style: text.titleLarge?.copyWith(
                          color: context.inkColor,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'A source-informed illustration of a cycle, scaled to '
                      'the current estimate.',
                      style: text.bodySmall?.copyWith(
                        color: context.mutedColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Semantics(
                expanded: _chartExpanded,
                child: IconButton(
                  onPressed: () =>
                      setState(() => _chartExpanded = !_chartExpanded),
                  tooltip:
                      _chartExpanded ? 'Compact hormone chart' : 'Expand hormone chart',
                  icon: Icon(
                    _chartExpanded
                        ? Icons.close_fullscreen_rounded
                        : Icons.open_in_full_rounded,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          SegmentedTabs<_ChartRange>(
            height: AppLayout.minTouchTarget,
            semanticLabel: 'Hormone chart time range',
            value: _chartRange,
            onChanged: (value) => setState(() => _chartRange = value),
            segments: const [
              SegmentOption(
                value: _ChartRange.fullCycle,
                label: 'Full cycle',
              ),
              SegmentOption(
                value: _ChartRange.selectedPhase,
                label: 'This phase',
                semanticLabel: 'Selected phase',
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: _AllHormonesButton(
              selected: _focusedHormone == null,
              onTap: () => setState(() => _focusedHormone = null),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            runSpacing: AppSpacing.xs,
            children: [
              Text(
                'Relative pattern · each curve normalized separately',
                style: text.labelSmall?.copyWith(color: context.mutedColor),
              ),
              Text(
                'Cycle day',
                style: text.labelSmall?.copyWith(color: context.mutedColor),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          AnimatedContainer(
            duration: motion(AppDurations.normal),
            curve: AppCurves.out,
            height: _chartHeight(context, _chartExpanded),
            child: _InteractiveHormoneChart(
              model: _model,
              selectedDay: _selectedDay,
              domainStart: bounds.$1,
              domainEnd: bounds.$2,
              visuals: visuals,
              focusedHormone: _focusedHormone,
              summary: chartSummary,
              focusNode: _chartFocusNode,
              focused: _chartFocused,
              onFocusChanged: (value) {
                if (_chartFocused == value) return;
                setState(() => _chartFocused = value);
              },
              onSelected: _selectDay,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  'Day $_selectedDay · $selectedDate · $selectedPhaseName',
                  style: text.labelLarge?.copyWith(
                    color: context.inkColor,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              TextButton.icon(
                onPressed: _selectedDay == _model.cycleDay
                    ? null
                    : () => _selectDay(_model.cycleDay),
                icon: const Icon(AppIcons.undo, size: AppSpacing.lg),
                label: const Text('Today'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, AppLayout.minTouchTarget),
                ),
              ),
            ],
          ),
          _DaySlider(
            label: 'Explore hormone pattern by cycle day',
            day: _selectedDay,
            cycleLength: _model.cycleLength,
            onChanged: _selectDay,
          ),
          const SizedBox(height: AppSpacing.md),
          _HormoneReadingGrid(
            visuals: visuals,
            trends: trends,
            focusedHormone: _focusedHormone,
            onFocused: (key) => setState(() => _focusedHormone = key),
          ),
          const SizedBox(height: AppSpacing.md),
          _PatternExplanation(
            swatch: PhaseColors.of(context).phase(_selectedSegment.phase),
            title: focused == null
                ? '$selectedPhaseName phase'
                : '${focused.profile.name} pattern',
            body: focused == null
                ? _phaseExplanation(_selectedSegment.phase, _model.showsOvulation)
                : focused.profile.copy,
          ),
          const SizedBox(height: AppSpacing.md),
          Semantics(
            container: true,
            label: 'Educational illustration disclaimer',
            value: 'Educational illustration, not your measured hormone levels. '
                'Each curve is normalized separately, so heights cannot be '
                'compared between hormones.',
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: context.accentColor.withOpacity(
                  context.isDark ? 0.14 : 0.055,
                ),
                borderRadius: BorderRadius.circular(AppRadii.control),
                border: Border.all(
                  color: context.lineColor,
                  width: AppStrokes.hairline,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ExcludeSemantics(
                    child: Icon(
                      AppIcons.help,
                      size: AppSpacing.xl,
                      color: context.accentColor,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: 'Educational illustration, not your measured '
                                'hormone levels. ',
                            style: text.bodySmall?.copyWith(
                              color: context.inkColor,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          TextSpan(
                            text: 'Each curve is normalized separately, so '
                                'their heights cannot compare concentrations.',
                            style: text.bodySmall?.copyWith(
                              color: context.mutedColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InteractiveCycleDial extends StatelessWidget {
  const _InteractiveCycleDial({
    required this.size,
    required this.model,
    required this.selectedDay,
    required this.selectedDate,
    required this.phaseName,
    required this.phases,
    required this.focusNode,
    required this.focused,
    required this.onFocusChanged,
    required this.onSelected,
  });

  final double size;
  final CyclePhaseModel model;
  final int selectedDay;
  final String selectedDate;
  final String phaseName;
  final PhaseColors phases;
  final FocusNode focusNode;
  final bool focused;
  final ValueChanged<bool> onFocusChanged;
  final ValueChanged<num> onSelected;

  void _selectAt(Offset position) {
    final centre = Offset(size / 2, size / 2);
    final delta = position - centre;
    var angle = math.atan2(delta.dy, delta.dx) + math.pi / 2;
    if (angle < 0) angle += math.pi * 2;
    final day = (angle / (math.pi * 2) * model.cycleLength).floor() + 1;
    onSelected(day);
  }

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    final phase = model.segmentOnDay(selectedDay).phase;
    final value = 'Day $selectedDay of ${model.cycleLength}, $selectedDate, '
        '$phaseName phase';

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.arrowRight):
            () => onSelected(selectedDay + 1),
        const SingleActivator(LogicalKeyboardKey.arrowUp):
            () => onSelected(selectedDay + 1),
        const SingleActivator(LogicalKeyboardKey.arrowLeft):
            () => onSelected(selectedDay - 1),
        const SingleActivator(LogicalKeyboardKey.arrowDown):
            () => onSelected(selectedDay - 1),
        const SingleActivator(LogicalKeyboardKey.home): () => onSelected(1),
        const SingleActivator(LogicalKeyboardKey.end):
            () => onSelected(model.cycleLength),
      },
      child: Focus(
        focusNode: focusNode,
        onFocusChange: onFocusChanged,
        child: Semantics(
          container: true,
          label: 'Cycle day explorer',
          value: value,
          hint: 'Tap or drag around the dial. Use arrow keys to change day.',
          onIncrease: () => onSelected(selectedDay + 1),
          onDecrease: () => onSelected(selectedDay - 1),
          increasedValue: selectedDay < model.cycleLength
              ? 'Day ${selectedDay + 1}'
              : null,
          decreasedValue: selectedDay > 1 ? 'Day ${selectedDay - 1}' : null,
          child: ExcludeSemantics(
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (details) {
                  focusNode.requestFocus();
                  _selectAt(details.localPosition);
                },
                onPanStart: (details) {
                  focusNode.requestFocus();
                  _selectAt(details.localPosition);
                },
                onPanUpdate: (details) => _selectAt(details.localPosition),
                child: AnimatedContainer(
                  duration: motion(AppDurations.fast),
                  curve: AppCurves.out,
                  width: size,
                  height: size,
                  padding: const EdgeInsets.all(AppSpacing.xs),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: focused
                        ? Border.all(
                            color: Theme.of(context).colorScheme.primary,
                            width: AppStrokes.focus,
                          )
                        : null,
                  ),
                  child: RepaintBoundary(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        CustomPaint(
                          painter: _CycleDialPainter(
                            model: model,
                            selectedDay: selectedDay,
                            phases: phases,
                            trackColor: context.lineColor,
                            surfaceColor: context.cardColor,
                            inkColor: context.inkColor,
                          ),
                        ),
                        Center(
                          child: SizedBox.square(
                            dimension: size * 0.51,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    selectedDay == model.cycleDay
                                        ? 'CURRENT ESTIMATE'
                                        : 'EXPLORING',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          color: context.mutedColor,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.6,
                                        ),
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  Text(
                                    'Day $selectedDay',
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineMedium
                                        ?.copyWith(
                                          color: context.inkColor,
                                          fontWeight: FontWeight.w900,
                                        ),
                                  ),
                                  Text(
                                    DateFormat('MMM d').format(
                                      _dateForDay(model, selectedDay),
                                    ),
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelMedium
                                        ?.copyWith(color: context.mutedColor),
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  Text(
                                    '$phaseName phase',
                                    textAlign: TextAlign.center,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelMedium
                                        ?.copyWith(
                                          color: phases.phase(phase).text,
                                          fontWeight: FontWeight.w900,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CycleDialPainter extends CustomPainter {
  const _CycleDialPainter({
    required this.model,
    required this.selectedDay,
    required this.phases,
    required this.trackColor,
    required this.surfaceColor,
    required this.inkColor,
  });

  final CyclePhaseModel model;
  final int selectedDay;
  final PhaseColors phases;
  final Color trackColor;
  final Color surfaceColor;
  final Color inkColor;

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    final centre = size.center(Offset.zero);
    final stroke = (side * 0.064).clamp(15.0, 20.0).toDouble();
    final radius = side / 2 - stroke * 1.55;
    final rect = Rect.fromCircle(center: centre, radius: radius);
    const start = -math.pi / 2;

    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );

    for (final segment in model.segments) {
      canvas.drawArc(
        rect,
        start + segment.fractionStart * math.pi * 2,
        segment.fractionWidth * math.pi * 2 + 0.002,
        false,
        Paint()
          ..color = phases.phase(segment.phase).band
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.butt,
      );
    }

    final tickPaint = Paint()
      ..color = inkColor.withOpacity(0.46)
      ..strokeCap = StrokeCap.round;
    for (var index = 0; index < model.cycleLength; index++) {
      final angle = start + (index + 0.5) / model.cycleLength * math.pi * 2;
      final major = index == 0 || (index + 1) % 7 == 0;
      final inner = radius + stroke / 2 + 7;
      final outer = inner + (major ? 8 : 4);
      tickPaint.strokeWidth = major ? 1.7 : 1;
      canvas.drawLine(
        centre + Offset(math.cos(angle), math.sin(angle)) * inner,
        centre + Offset(math.cos(angle), math.sin(angle)) * outer,
        tickPaint,
      );
    }

    if (model.cycleDay != selectedDay) {
      final todayAngle =
          start + (model.cycleDay - 0.5) / model.cycleLength * math.pi * 2;
      final todayCentre = centre +
          Offset(math.cos(todayAngle), math.sin(todayAngle)) * radius;
      canvas.drawCircle(
        todayCentre,
        4,
        Paint()
          ..color = surfaceColor
          ..style = PaintingStyle.fill,
      );
      canvas.drawCircle(
        todayCentre,
        3.5,
        Paint()
          ..color = inkColor.withOpacity(0.72)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }

    final selectedAngle =
        start + (selectedDay - 0.5) / model.cycleLength * math.pi * 2;
    final markerCentre = centre +
        Offset(math.cos(selectedAngle), math.sin(selectedAngle)) * radius;
    final selectedPhase = model.segmentOnDay(selectedDay).phase;
    final swatch = phases.phase(selectedPhase);
    canvas.drawCircle(markerCentre, 10, Paint()..color = surfaceColor);
    canvas.drawCircle(markerCentre, 8, Paint()..color = swatch.fillStrong);
    canvas.drawCircle(markerCentre, 3, Paint()..color = swatch.onFillStrong);
  }

  @override
  bool shouldRepaint(_CycleDialPainter oldDelegate) =>
      oldDelegate.model != model ||
      oldDelegate.selectedDay != selectedDay ||
      oldDelegate.phases.brightness != phases.brightness ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.surfaceColor != surfaceColor ||
      oldDelegate.inkColor != inkColor;
}

class _DaySlider extends StatelessWidget {
  const _DaySlider({
    required this.label,
    required this.day,
    required this.cycleLength,
    required this.onChanged,
  });

  final String label;
  final int day;
  final int cycleLength;
  final ValueChanged<num> onChanged;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: label,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: context.mutedColor,
                      ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                'Day $day',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: context.inkColor,
                      fontWeight: FontWeight.w900,
                    ),
              ),
            ],
          ),
          Slider(
            min: 1,
            max: cycleLength.toDouble(),
            divisions: math.max(1, cycleLength - 1),
            value: day.toDouble(),
            label: 'Day $day',
            semanticFormatterCallback: (value) =>
                'Day ${value.round()} of $cycleLength',
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _PhaseChoices extends StatelessWidget {
  const _PhaseChoices({
    required this.model,
    required this.selectedPhase,
    required this.phaseName,
    required this.onSelected,
  });

  final CyclePhaseModel model;
  final CyclePhase selectedPhase;
  final String Function(CyclePhase phase) phaseName;
  final ValueChanged<CyclePhaseSegment> onSelected;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 560 && scale <= 1.3
            ? 4
            : constraints.maxWidth >= 300 && scale <= 1.5
                ? 2
                : 1;
        final width =
            (constraints.maxWidth - AppSpacing.sm * (columns - 1)) / columns;
        return Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final segment in model.segments)
              SizedBox(
                width: width,
                child: _PhaseChoice(
                  segment: segment,
                  label: phaseName(segment.phase),
                  selected: segment.phase == selectedPhase,
                  onTap: () => onSelected(segment),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _PhaseChoice extends StatelessWidget {
  const _PhaseChoice({
    required this.segment,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final CyclePhaseSegment segment;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final swatch = PhaseColors.of(context).phase(segment.phase);
    final motion = Motion.of(context);
    final radius = BorderRadius.circular(AppRadii.compact);
    return Pressable(
      onTap: onTap,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      semanticLabel: '$label phase, ${segment.dayRangeLabel}',
      semanticHint: 'Select this phase',
      excludeChildSemantics: true,
      borderRadius: radius,
      child: AnimatedContainer(
        duration: motion(AppDurations.fast),
        curve: AppCurves.out,
        constraints: const BoxConstraints(
          minHeight: AppLayout.minTouchTarget,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: selected ? swatch.surface : Colors.transparent,
          borderRadius: radius,
          border: Border.all(
            color: selected ? swatch.fill : context.lineColor,
            width: selected ? AppStrokes.selected : AppStrokes.hairline,
          ),
        ),
        child: Row(
          children: [
            Icon(_phaseIcon(segment.phase), size: 18, color: swatch.text),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    label,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: context.inkColor,
                          fontWeight: FontWeight.w900,
                        ),
                  ),
                  Text(
                    segment.dayRangeLabel,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: context.mutedColor,
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ForecastStrip extends StatelessWidget {
  const _ForecastStrip({required this.prediction});

  final CyclePrediction prediction;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final dates = _dateRange(
      dateOnly(prediction.nextPeriodStart),
      dateOnly(prediction.nextPeriodEnd),
    );
    final status = prediction.isLate
        ? prediction.daysLate == 1
            ? '1 day past estimate'
            : '${prediction.daysLate} days past estimate'
        : prediction.daysUntilPeriod == 0
            ? 'Estimated today'
            : prediction.daysUntilPeriod == 1
                ? 'In about 1 day'
                : 'In about ${prediction.daysUntilPeriod} days';

    return Semantics(
      container: true,
      label: 'Next period estimate',
      value: '$dates. $status. This forecast stays anchored to today while '
          'you explore other cycle days.',
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: context.accentColor.withOpacity(context.isDark ? 0.14 : 0.06),
          borderRadius: BorderRadius.circular(AppRadii.control),
          border: Border.all(
            color: context.lineColor,
            width: AppStrokes.hairline,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(
              child: Icon(
                AppIcons.calendarRange,
                color: context.accentColor,
                size: AppSpacing.xl,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Next period estimate',
                    style: text.labelMedium?.copyWith(
                      color: context.mutedColor,
                    ),
                  ),
                  Text(
                    dates,
                    style: text.titleSmall?.copyWith(
                      color: context.inkColor,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    '$status · anchored to today',
                    style: text.bodySmall?.copyWith(
                      color: context.mutedColor,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _ChartRange { fullCycle, selectedPhase }

enum _HormoneKey { estrogen, progesterone, lh, fsh }

class _HormonePoint {
  const _HormonePoint(this.day, this.value);

  final double day;
  final double value;
}

/// Static source-informed teaching profile from `redesign/home-precision.js`.
/// Values are synthetic normalized shape controls, not clinical data.
class _HormoneProfile {
  _HormoneProfile({
    required this.key,
    required this.name,
    required this.shortName,
    required this.points,
    required this.copy,
  }) : tangents = _shapePreservingTangents(points);

  final _HormoneKey key;
  final String name;
  final String shortName;
  final List<_HormonePoint> points;
  final String copy;
  final List<double> tangents;

  double valueAtReferenceDay(double day) {
    final clamped = day.clamp(points.first.day, points.last.day).toDouble();
    var index = 0;
    while (index < points.length - 2 && clamped > points[index + 1].day) {
      index++;
    }
    final a = points[index];
    final b = points[index + 1];
    final width = b.day - a.day;
    final t = ((clamped - a.day) / width).clamp(0.0, 1.0);
    final t2 = t * t;
    final t3 = t2 * t;
    return (2 * t3 - 3 * t2 + 1) * a.value +
        (t3 - 2 * t2 + t) * width * tangents[index] +
        (-2 * t3 + 3 * t2) * b.value +
        (t3 - t2) * width * tangents[index + 1];
  }

  double valueAt(CyclePhaseModel model, double cycleDay) =>
      valueAtReferenceDay(_referenceDayFor(model, cycleDay));

  _HormoneTrend trendAt(CyclePhaseModel model, int cycleDay) {
    final value = valueAt(model, cycleDay.toDouble());
    final before = valueAt(model, math.max(1, cycleDay - 0.35));
    final after = valueAt(
      model,
      math.min(model.cycleLength.toDouble(), cycleDay + 0.35),
    );
    final delta = after - before;
    final level = value < 0.22
        ? _HormoneLevel.lower
        : value < 0.6
            ? _HormoneLevel.moderate
            : _HormoneLevel.higher;
    final direction = delta.abs() < 0.016
        ? _HormoneDirection.steady
        : delta > 0
            ? _HormoneDirection.rising
            : _HormoneDirection.falling;
    return _HormoneTrend(level: level, direction: direction);
  }

  static List<double> _shapePreservingTangents(List<_HormonePoint> points) {
    final dx = <double>[];
    final slopes = <double>[];
    for (var index = 0; index < points.length - 1; index++) {
      final width = points[index + 1].day - points[index].day;
      dx.add(width);
      slopes.add((points[index + 1].value - points[index].value) / width);
    }

    return List<double>.generate(points.length, (index) {
      if (index == 0) return slopes.first;
      if (index == points.length - 1) return slopes.last;
      if (slopes[index - 1] * slopes[index] <= 0) return 0;
      final a = 2 * dx[index] + dx[index - 1];
      final b = dx[index] + 2 * dx[index - 1];
      return (a + b) / (a / slopes[index - 1] + b / slopes[index]);
    });
  }
}

class _HormoneVisual {
  const _HormoneVisual({required this.profile, required this.color});

  final _HormoneProfile profile;
  final Color color;
}

enum _HormoneLevel {
  lower('Lower'),
  moderate('Moderate'),
  higher('Higher');

  const _HormoneLevel(this.label);
  final String label;
}

enum _HormoneDirection {
  rising('Rising', Icons.trending_up_rounded),
  falling('Falling', Icons.trending_down_rounded),
  steady('Steady', Icons.trending_flat_rounded);

  const _HormoneDirection(this.label, this.icon);
  final String label;
  final IconData icon;
}

class _HormoneTrend {
  const _HormoneTrend({required this.level, required this.direction});

  final _HormoneLevel level;
  final _HormoneDirection direction;
}

final List<_HormoneProfile> _profiles = [
  _HormoneProfile(
    key: _HormoneKey.estrogen,
    name: 'Estrogen',
    shortName: 'E2',
    points: const [
      _HormonePoint(1, .12),
      _HormonePoint(4, .10),
      _HormonePoint(7, .24),
      _HormonePoint(10, .49),
      _HormonePoint(12.5, .9),
      _HormonePoint(14, .63),
      _HormonePoint(16, .26),
      _HormonePoint(19, .38),
      _HormonePoint(21, .47),
      _HormonePoint(24, .35),
      _HormonePoint(26, .16),
      _HormonePoint(28, .10),
    ],
    copy: 'A larger illustrative rise before ovulation and a smaller rise '
        'during the luteal phase.',
  ),
  _HormoneProfile(
    key: _HormoneKey.progesterone,
    name: 'Progesterone',
    shortName: 'P4',
    points: const [
      _HormonePoint(1, .055),
      _HormonePoint(8, .05),
      _HormonePoint(12, .055),
      _HormonePoint(14, .075),
      _HormonePoint(15, .13),
      _HormonePoint(17, .4),
      _HormonePoint(20, .8),
      _HormonePoint(22, .9),
      _HormonePoint(24, .73),
      _HormonePoint(26, .37),
      _HormonePoint(28, .075),
    ],
    copy: 'Usually illustrated lower before ovulation, then higher during the '
        'luteal phase.',
  ),
  _HormoneProfile(
    key: _HormoneKey.lh,
    name: 'LH',
    shortName: 'LH',
    points: const [
      _HormonePoint(1, .09),
      _HormonePoint(7, .10),
      _HormonePoint(11, .12),
      _HormonePoint(12.5, .15),
      _HormonePoint(13.3, .3),
      _HormonePoint(14.2, .94),
      _HormonePoint(15, .5),
      _HormonePoint(15.8, .18),
      _HormonePoint(17, .095),
      _HormonePoint(23, .08),
      _HormonePoint(28, .09),
    ],
    copy: 'A short illustrative surge near ovulation rather than a sustained '
        'rise.',
  ),
  _HormoneProfile(
    key: _HormoneKey.fsh,
    name: 'FSH',
    shortName: 'FSH',
    points: const [
      _HormonePoint(1, .26),
      _HormonePoint(3, .32),
      _HormonePoint(6, .22),
      _HormonePoint(9, .15),
      _HormonePoint(12, .20),
      _HormonePoint(14, .40),
      _HormonePoint(15.5, .29),
      _HormonePoint(18, .16),
      _HormonePoint(22, .12),
      _HormonePoint(26, .17),
      _HormonePoint(28, .24),
    ],
    copy: 'Supports follicle development, with a smaller illustrative rise '
        'near ovulation.',
  ),
];

List<_HormoneVisual> _hormoneVisuals(PhaseColors phases) => [
      _HormoneVisual(profile: _profiles[0], color: phases.period.text),
      _HormoneVisual(profile: _profiles[1], color: phases.luteal().text),
      _HormoneVisual(profile: _profiles[2], color: phases.ovulation.text),
      _HormoneVisual(profile: _profiles[3], color: phases.follicular.text),
    ];

class _InteractiveHormoneChart extends StatelessWidget {
  const _InteractiveHormoneChart({
    required this.model,
    required this.selectedDay,
    required this.domainStart,
    required this.domainEnd,
    required this.visuals,
    required this.focusedHormone,
    required this.summary,
    required this.focusNode,
    required this.focused,
    required this.onFocusChanged,
    required this.onSelected,
  });

  final CyclePhaseModel model;
  final int selectedDay;
  final double domainStart;
  final double domainEnd;
  final List<_HormoneVisual> visuals;
  final _HormoneKey? focusedHormone;
  final String summary;
  final FocusNode focusNode;
  final bool focused;
  final ValueChanged<bool> onFocusChanged;
  final ValueChanged<num> onSelected;

  void _selectAt(Offset position, Size size) {
    final plot = _chartPlotRect(size);
    final fraction = ((position.dx - plot.left) / plot.width).clamp(0.0, 1.0);
    onSelected(domainStart + (domainEnd - domainStart) * fraction);
  }

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    final selectedDate =
        DateFormat('MMM d').format(_dateForDay(model, selectedDay));
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.arrowRight):
            () => onSelected(selectedDay + 1),
        const SingleActivator(LogicalKeyboardKey.arrowUp):
            () => onSelected(selectedDay + 1),
        const SingleActivator(LogicalKeyboardKey.arrowLeft):
            () => onSelected(selectedDay - 1),
        const SingleActivator(LogicalKeyboardKey.arrowDown):
            () => onSelected(selectedDay - 1),
        const SingleActivator(LogicalKeyboardKey.home): () => onSelected(1),
        const SingleActivator(LogicalKeyboardKey.end):
            () => onSelected(model.cycleLength),
      },
      child: Focus(
        focusNode: focusNode,
        onFocusChange: onFocusChanged,
        child: Semantics(
          container: true,
          label: 'Interactive educational hormone chart',
          value: summary,
          hint: 'Tap or drag across the chart. Use arrow keys to change day.',
          onIncrease: () => onSelected(selectedDay + 1),
          onDecrease: () => onSelected(selectedDay - 1),
          increasedValue: selectedDay < model.cycleLength
              ? 'Day ${selectedDay + 1}'
              : null,
          decreasedValue: selectedDay > 1 ? 'Day ${selectedDay - 1}' : null,
          child: ExcludeSemantics(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final size = Size(constraints.maxWidth, constraints.maxHeight);
                final plot = _chartPlotRect(size);
                final span = math.max(1.0, domainEnd - domainStart);
                final selectedX = plot.left +
                    (selectedDay - domainStart).clamp(0.0, span) /
                        span *
                        plot.width;
                final tooltipWidth = math.min(144.0, constraints.maxWidth * .52);
                final tooltipLeft = (selectedX - tooltipWidth / 2).clamp(
                  AppSpacing.xs,
                  math.max(AppSpacing.xs,
                      constraints.maxWidth - tooltipWidth - AppSpacing.xs),
                );

                return MouseRegion(
                  cursor: SystemMouseCursors.precise,
                  onHover: (event) => _selectAt(event.localPosition, size),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (details) {
                      focusNode.requestFocus();
                      _selectAt(details.localPosition, size);
                    },
                    onHorizontalDragStart: (details) {
                      focusNode.requestFocus();
                      _selectAt(details.localPosition, size);
                    },
                    onHorizontalDragUpdate: (details) =>
                        _selectAt(details.localPosition, size),
                    child: AnimatedContainer(
                      duration: motion(AppDurations.fast),
                      curve: AppCurves.out,
                      decoration: BoxDecoration(
                        color: context.canvasColor.withOpacity(
                          context.isDark ? 0.28 : 0.52,
                        ),
                        borderRadius: BorderRadius.circular(AppRadii.control),
                        border: Border.all(
                          color: focused
                              ? Theme.of(context).colorScheme.primary
                              : context.lineColor,
                          width: focused
                              ? AppStrokes.focus
                              : AppStrokes.hairline,
                        ),
                      ),
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: RepaintBoundary(
                              child: CustomPaint(
                                painter: _HormoneChartPainter(
                                  model: model,
                                  selectedDay: selectedDay,
                                  domainStart: domainStart,
                                  domainEnd: domainEnd,
                                  visuals: visuals,
                                  focusedHormone: focusedHormone,
                                  gridColor: context.lineColor,
                                  surfaceColor: context.cardColor,
                                  labelColor: context.mutedColor,
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            left: tooltipLeft,
                            top: AppSpacing.xs,
                            width: tooltipWidth,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: context.elevatedCardColor,
                                borderRadius:
                                    BorderRadius.circular(AppRadii.compact),
                                border: Border.all(
                                  color: context.lineColor,
                                  width: AppStrokes.hairline,
                                ),
                                boxShadow: AppElevation.low(context.isDark),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.sm,
                                  vertical: AppSpacing.xs,
                                ),
                                child: Text(
                                  '$selectedDate · Day $selectedDay',
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(
                                        color: context.inkColor,
                                        fontWeight: FontWeight.w900,
                                      ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _HormoneChartPainter extends CustomPainter {
  const _HormoneChartPainter({
    required this.model,
    required this.selectedDay,
    required this.domainStart,
    required this.domainEnd,
    required this.visuals,
    required this.focusedHormone,
    required this.gridColor,
    required this.surfaceColor,
    required this.labelColor,
  });

  final CyclePhaseModel model;
  final int selectedDay;
  final double domainStart;
  final double domainEnd;
  final List<_HormoneVisual> visuals;
  final _HormoneKey? focusedHormone;
  final Color gridColor;
  final Color surfaceColor;
  final Color labelColor;

  @override
  void paint(Canvas canvas, Size size) {
    final plot = _chartPlotRect(size);
    final span = math.max(1.0, domainEnd - domainStart);
    double x(double day) =>
        plot.left + (day - domainStart) / span * plot.width;
    double y(double value) => plot.bottom - value * plot.height;

    canvas.save();
    canvas.clipRect(plot);
    for (final segment in model.segments) {
      final from = math.max(domainStart, segment.startDay.toDouble());
      final to = math.min(domainEnd, segment.endDay.toDouble());
      if (to < from) continue;
      final swatch = PhaseColors.forBrightness(
        ThemeData.estimateBrightnessForColor(surfaceColor),
      ).phase(segment.phase);
      final right = to == from ? x(to) + 2 : x(to);
      canvas.drawRect(
        Rect.fromLTRB(x(from), plot.top, right, plot.bottom),
        Paint()..color = swatch.surface.withOpacity(0.42),
      );
    }

    final grid = Paint()
      ..color = gridColor.withOpacity(0.8)
      ..strokeWidth = AppStrokes.hairline;
    for (final value in const [0.0, 0.5, 1.0]) {
      canvas.drawLine(Offset(plot.left, y(value)), Offset(plot.right, y(value)), grid);
    }

    _HormoneVisual? focused;
    if (focusedHormone != null) {
      focused = visuals.firstWhere(
        (visual) => visual.profile.key == focusedHormone,
      );
      final area = _pathFor(focused, plot, span, x, y)
        ..lineTo(plot.right, plot.bottom)
        ..lineTo(plot.left, plot.bottom)
        ..close();
      canvas.drawPath(
        area,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              focused.color.withOpacity(0.22),
              focused.color.withOpacity(0.015),
            ],
          ).createShader(plot),
      );
    }

    for (final visual in visuals) {
      final muted = focusedHormone != null &&
          focusedHormone != visual.profile.key;
      canvas.drawPath(
        _pathFor(visual, plot, span, x, y),
        Paint()
          ..color = visual.color.withOpacity(muted ? 0.25 : 0.94)
          ..style = PaintingStyle.stroke
          ..strokeWidth = muted ? 1.2 : 2.3
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    final selectedX = x(selectedDay.toDouble().clamp(domainStart, domainEnd));
    canvas.drawLine(
      Offset(selectedX, plot.top),
      Offset(selectedX, plot.bottom),
      Paint()
        ..color = labelColor.withOpacity(0.78)
        ..strokeWidth = 1.2,
    );
    for (final visual in visuals) {
      final muted = focusedHormone != null &&
          focusedHormone != visual.profile.key;
      final point = Offset(
        selectedX,
        y(visual.profile.valueAt(model, selectedDay.toDouble())),
      );
      canvas.drawCircle(point, 5, Paint()..color = surfaceColor);
      canvas.drawCircle(
        point,
        3.4,
        Paint()..color = visual.color.withOpacity(muted ? 0.35 : 1),
      );
    }
    canvas.restore();

    _paintAxisLabel(canvas, 'Higher', Offset(6, plot.top - 5));
    _paintAxisLabel(
      canvas,
      'Moderate',
      Offset(6, plot.top + plot.height / 2 - 5),
    );
    _paintAxisLabel(canvas, 'Lower', Offset(6, plot.bottom - 10));

    final ticks = domainEnd - domainStart > 8
        ? <double>[
            domainStart,
            domainStart + span / 4,
            domainStart + span / 2,
            domainStart + span * .75,
            domainEnd,
          ]
        : <double>[domainStart, domainStart + span / 2, domainEnd];
    final uniqueDays = <int>{for (final tick in ticks) tick.round()}.toList();
    for (final day in uniqueDays) {
      final painter = TextPainter(
        text: TextSpan(
          text: '$day',
          style: TextStyle(
            color: labelColor,
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(
        canvas,
        Offset(
          (x(day.toDouble()) - painter.width / 2)
              .clamp(plot.left, plot.right - painter.width),
          plot.bottom + 8,
        ),
      );
    }
  }

  Path _pathFor(
    _HormoneVisual visual,
    Rect plot,
    double span,
    double Function(double day) x,
    double Function(double value) y,
  ) {
    final path = Path();
    final samples = math.max(72, (plot.width / 2.4).round());
    for (var index = 0; index <= samples; index++) {
      final day = domainStart + span * index / samples;
      final point = Offset(x(day), y(visual.profile.valueAt(model, day)));
      if (index == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    return path;
  }

  void _paintAxisLabel(Canvas canvas, String label, Offset offset) {
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          color: labelColor,
          fontSize: 9,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: 40);
    painter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(_HormoneChartPainter oldDelegate) =>
      oldDelegate.model != model ||
      oldDelegate.selectedDay != selectedDay ||
      oldDelegate.domainStart != domainStart ||
      oldDelegate.domainEnd != domainEnd ||
      oldDelegate.focusedHormone != focusedHormone ||
      oldDelegate.gridColor != gridColor ||
      oldDelegate.surfaceColor != surfaceColor ||
      oldDelegate.labelColor != labelColor;
}

class _AllHormonesButton extends StatelessWidget {
  const _AllHormonesButton({required this.selected, required this.onTap});

  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    final radius = BorderRadius.circular(AppRadii.compact);
    return Pressable(
      onTap: onTap,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      semanticLabel: 'All hormones',
      semanticHint: 'Show every illustrative curve',
      excludeChildSemantics: true,
      borderRadius: radius,
      minimumSize: const Size(0, AppLayout.minTouchTarget),
      child: AnimatedContainer(
        duration: motion(AppDurations.fast),
        curve: AppCurves.out,
        constraints: const BoxConstraints(minHeight: AppLayout.minTouchTarget),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? context.accentColor.withOpacity(context.isDark ? .22 : .1)
              : Colors.transparent,
          borderRadius: radius,
          border: Border.all(
            color: selected ? context.accentColor : context.lineColor,
            width: selected ? AppStrokes.selected : AppStrokes.hairline,
          ),
        ),
        child: Text(
          'All hormones',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: selected ? context.accentColor : context.mutedColor,
                fontWeight: FontWeight.w900,
              ),
        ),
      ),
    );
  }
}

class _HormoneReadingGrid extends StatelessWidget {
  const _HormoneReadingGrid({
    required this.visuals,
    required this.trends,
    required this.focusedHormone,
    required this.onFocused,
  });

  final List<_HormoneVisual> visuals;
  final Map<_HormoneKey, _HormoneTrend> trends;
  final _HormoneKey? focusedHormone;
  final ValueChanged<_HormoneKey> onFocused;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 340 && scale <= 1.45 ? 2 : 1;
        final width =
            (constraints.maxWidth - AppSpacing.sm * (columns - 1)) / columns;
        return Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final visual in visuals)
              SizedBox(
                width: width,
                child: _HormoneReadingButton(
                  visual: visual,
                  trend: trends[visual.profile.key]!,
                  selected: focusedHormone == visual.profile.key,
                  muted: focusedHormone != null &&
                      focusedHormone != visual.profile.key,
                  onTap: () => onFocused(visual.profile.key),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _HormoneReadingButton extends StatelessWidget {
  const _HormoneReadingButton({
    required this.visual,
    required this.trend,
    required this.selected,
    required this.muted,
    required this.onTap,
  });

  final _HormoneVisual visual;
  final _HormoneTrend trend;
  final bool selected;
  final bool muted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final motion = Motion.of(context);
    final radius = BorderRadius.circular(AppRadii.control);
    return Pressable(
      onTap: onTap,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      semanticLabel: visual.profile.name,
      semanticValue:
          '${trend.direction.label}, ${trend.level.label.toLowerCase()} in the illustration',
      semanticHint: 'Focus this illustrative curve',
      excludeChildSemantics: true,
      borderRadius: radius,
      child: AnimatedOpacity(
        opacity: muted ? .62 : 1,
        duration: motion(AppDurations.fast),
        child: AnimatedContainer(
          duration: motion(AppDurations.fast),
          curve: AppCurves.out,
          constraints: const BoxConstraints(minHeight: 76),
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: selected ? visual.color.withOpacity(.1) : Colors.transparent,
            borderRadius: radius,
            border: Border.all(
              color: selected ? visual.color : context.lineColor,
              width: selected ? AppStrokes.selected : AppStrokes.hairline,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: AppSpacing.md,
                height: AppSpacing.md,
                margin: const EdgeInsets.only(top: AppSpacing.xs),
                decoration: BoxDecoration(
                  color: visual.color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      visual.profile.name,
                      style: text.labelMedium?.copyWith(
                        color: context.inkColor,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Row(
                      children: [
                        Icon(
                          trend.direction.icon,
                          size: AppSpacing.lg,
                          color: visual.color,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Flexible(
                          child: Text(
                            trend.direction.label,
                            style: text.labelMedium?.copyWith(
                              color: context.inkColor,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      '${trend.level.label} in the illustration',
                      style: text.labelSmall?.copyWith(
                        color: context.mutedColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PatternExplanation extends StatelessWidget {
  const _PatternExplanation({
    required this.swatch,
    required this.title,
    required this.body,
  });

  final PhaseSwatch swatch;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: swatch.surface,
        borderRadius: BorderRadius.circular(AppRadii.control),
        border: Border.all(
          color: swatch.border,
          width: AppStrokes.hairline,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: Container(
              width: AppSpacing.md,
              height: AppSpacing.md,
              margin: const EdgeInsets.only(top: AppSpacing.xs),
              decoration: BoxDecoration(
                color: swatch.fill,
                shape: BoxShape.circle,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: context.inkColor,
                        fontWeight: FontWeight.w900,
                      ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  body,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: context.mutedColor,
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

(DateTime, DateTime) _cycleDates(CyclePhaseModel model) =>
    (model.cycleStart, model.cycleEnd);

(double, double) _chartBounds(
  CyclePhaseModel model,
  int selectedDay,
  _ChartRange range,
) {
  if (range == _ChartRange.fullCycle) {
    return (1, model.cycleLength.toDouble());
  }
  final segment = model.segmentOnDay(selectedDay);
  var from = math.max(1, segment.startDay - 1).toDouble();
  var to = math.min(model.cycleLength, segment.endDay + 1).toDouble();
  if (to <= from) {
    from = math.max(1, selectedDay - 1).toDouble();
    to = math.min(model.cycleLength, selectedDay + 1).toDouble();
  }
  return (from, to);
}

double _referenceDayFor(CyclePhaseModel model, double cycleDay) {
  final day = cycleDay.clamp(1.0, model.cycleLength.toDouble());
  final periodEnd = model.segmentOf(CyclePhase.menstrual).endDay.toDouble();
  final ovulationDay = model.segmentOf(CyclePhase.ovulation).startDay.toDouble();
  final cycleEnd = model.cycleLength.toDouble();

  double map(
    double value,
    double inputStart,
    double inputEnd,
    double outputStart,
    double outputEnd,
  ) {
    if (inputEnd <= inputStart) return outputEnd;
    final t = ((value - inputStart) / (inputEnd - inputStart)).clamp(0.0, 1.0);
    return outputStart + (outputEnd - outputStart) * t;
  }

  if (day <= periodEnd) return map(day, 1, periodEnd, 1, 5);
  if (day <= ovulationDay) {
    return map(day, periodEnd, ovulationDay, 5, 15);
  }
  return map(day, ovulationDay, cycleEnd, 15, 28);
}

Rect _chartPlotRect(Size size) {
  final right = math.max(58.0, size.width - 10);
  final bottom = math.max(82.0, size.height - 30);
  return Rect.fromLTRB(50, 42, right, bottom);
}

double _chartHeight(BuildContext context, bool expanded) {
  final scale = MediaQuery.textScalerOf(context).scale(1);
  final base = expanded ? 330.0 : 238.0;
  return base + (scale - 1).clamp(0.0, 1.0) * 42;
}

String _chartSummary({
  required int selectedDay,
  required String selectedDate,
  required String phaseName,
  required List<_HormoneVisual> visuals,
  required Map<_HormoneKey, _HormoneTrend> trends,
}) {
  final readings = visuals.map((visual) {
    final trend = trends[visual.profile.key]!;
    return '${visual.profile.name} ${trend.direction.label.toLowerCase()}, '
        '${trend.level.label.toLowerCase()}';
  }).join('. ');
  return 'Day $selectedDay, $selectedDate, $phaseName phase. $readings. '
      'Educational illustration, not measured hormone levels.';
}

String _phaseExplanation(CyclePhase phase, bool showsOvulation) => switch (phase) {
      CyclePhase.menstrual =>
        'The illustrative patterns begin lower around the start of a cycle.',
      CyclePhase.follicular =>
        'Estrogen generally rises as a dominant follicle develops.',
      CyclePhase.ovulation => showsOvulation
          ? 'A short LH surge is associated with ovulation. Timing varies.'
          : 'The illustration includes a short mid-cycle transition. Timing varies.',
      CyclePhase.luteal =>
        'Progesterone generally rises after ovulation and falls before the next period.',
    };

DateTime _dateForDay(CyclePhaseModel model, int day) => DateTime(
      model.cycleStart.year,
      model.cycleStart.month,
      model.cycleStart.day + day - 1,
    );

String _dateRange(DateTime start, DateTime end) {
  final startFormat = DateFormat(start.year == end.year ? 'MMM d' : 'MMM d, y');
  final endFormat = DateFormat('MMM d, y');
  return '${startFormat.format(start)} – ${endFormat.format(end)}';
}

IconData _phaseIcon(CyclePhase phase) => switch (phase) {
      CyclePhase.menstrual => AppIcons.period,
      CyclePhase.follicular => AppIcons.basics,
      CyclePhase.ovulation => AppIcons.ovulation,
      CyclePhase.luteal => AppIcons.luteal,
    };
