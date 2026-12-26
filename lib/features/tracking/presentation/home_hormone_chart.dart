import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_accents.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/phase_colors.dart';
import '../../../widgets/widgets.dart';
import '../domain/cycle_models.dart';
import '../domain/cycle_phase_model.dart';
import '../domain/hormone_illustration.dart';
import 'home_cycle_dial.dart' show cycleDayDate, cycleDayValueText;

// ─────────────────────────────────────────────────────────────────────────────
// Educational hormone-pattern chart (design: section.hormone-card.
// precision-hormones). Relative, independently normalised illustration
// curves — never a measurement, a unit or a personal level.
//
// The explored day is owned by the parent and shared with the cycle dial.
// The crosshair, dots and tooltip follow the pointer with no animation, so
// direct scrubbing never lags behind the finger.
// ─────────────────────────────────────────────────────────────────────────────

enum HormoneChartRange { cycle, phase }

/// Curve colour for [kind]. The redesign's `--h-*` hormone hues have no
/// production token, so each curve borrows the phase hue it is most
/// associated with; the label, not the colour, identifies it.
Color hormoneColor(PhaseColors colors, HormoneKind kind) => switch (kind) {
  HormoneKind.estrogen => colors.period.fill,
  HormoneKind.progesterone => colors.luteal().fill,
  HormoneKind.lh => colors.ovulation.fill,
  HormoneKind.fsh => colors.follicular.fill,
};

/// Text-safe variant of [hormoneColor].
Color hormoneTextColor(PhaseColors colors, HormoneKind kind) => switch (kind) {
  HormoneKind.estrogen => colors.period.text,
  HormoneKind.progesterone => colors.luteal().text,
  HormoneKind.lh => colors.ovulation.text,
  HormoneKind.fsh => colors.follicular.text,
};

class HormoneChart extends StatefulWidget {
  const HormoneChart({
    super.key,
    required this.model,
    required this.selectedDay,
    required this.onDayChanged,
  });

  final CyclePhaseModel model;

  /// 1-based explored cycle day, shared with the cycle dial.
  final int selectedDay;
  final ValueChanged<int> onDayChanged;

  @override
  State<HormoneChart> createState() => _HormoneChartState();
}

class _HormoneChartState extends State<HormoneChart> {
  HormoneKind? _focus;
  HormoneChartRange _range = HormoneChartRange.cycle;
  bool _stageFocused = false;

  final FocusNode _stageNode = FocusNode(debugLabel: 'hormone-chart-stage');

  /// One stable node per readout, so keyboard focus survives the rebuild a
  /// focus change triggers.
  final Map<HormoneKind, FocusNode> _readoutNodes = {
    for (final k in HormoneKind.values)
      k: FocusNode(debugLabel: 'hormone-readout-${k.name}'),
  };

  int get _length => widget.model.cycleLength;
  int get _day => widget.selectedDay.clamp(1, _length);

  @override
  void dispose() {
    _stageNode.dispose();
    for (final n in _readoutNodes.values) {
      n.dispose();
    }
    super.dispose();
  }

  (int, int) _bounds(int day) {
    if (_range == HormoneChartRange.cycle) return (1, _length);
    final seg = widget.model.segmentOnDay(day);
    var from = math.max(1, seg.startDay - 1);
    var to = math.min(_length, seg.endDay + 1);
    if (to <= from) {
      from = math.max(1, from - 1);
      to = math.min(_length, to + 1);
    }
    return (from, to);
  }

  void _select(int day) {
    final clamped = day.clamp(1, _length);
    if (clamped != widget.selectedDay) widget.onDayChanged(clamped);
  }

  void _fromLocal(double dx, double width) {
    final (from, to) = _bounds(_day);
    final s = width / HormoneChartPainter.viewWidth;
    final t =
        (dx / s - HormoneChartPainter.left) / HormoneChartPainter.plotWidth;
    _select((from + t * (to - from)).round().clamp(from, to));
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.arrowUp) {
      _select(_day + 1);
    } else if (key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.arrowDown) {
      _select(_day - 1);
    } else if (key == LogicalKeyboardKey.home) {
      _select(1);
    } else if (key == LogicalKeyboardKey.end) {
      _select(_length);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final model = widget.model;
    final day = _day;
    final colors = PhaseColors.of(context);
    final phase = model.segmentOnDay(day).phase;
    final ill = HormoneIllustration(
      cycleLength: _length,
      ovulationDay: model.segmentOf(CyclePhase.ovulation).startDay,
    );
    return Semantics(
      container: true,
      label: 'Interactive educational hormone chart',
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.xs,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            _rangeControl(),
            const SizedBox(height: AppSpacing.lg),
            _stage(context, ill, day),
            const SizedBox(height: AppSpacing.md),
            _line(context, phase, exploring: day != model.cycleDay),
            const SizedBox(height: AppSpacing.md),
            _readouts(context, ill, day, colors),
            const SizedBox(height: AppSpacing.xs),
            const _Note(),
          ],
        ),
      ),
    );
  }

  /// What the picture shows here, in one line, and the way back to today.
  Widget _line(
    BuildContext context,
    CyclePhase phase, {
    required bool exploring,
  }) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _focus?.label ?? '${phase.label} phase',
              key: const ValueKey('hormone-pattern-title'),
              style: AppTextStyles.body(
                fontSize: 15,
                height: 1.3,
                fontWeight: FontWeight.w700,
              ).copyWith(color: context.inkColor),
            ),
            const SizedBox(height: 2),
            Text(
              _focus?.patternCopy ?? hormonePhaseCopy(phase),
              style: AppTextStyles.body(
                fontSize: 14,
                height: 1.4,
              ).copyWith(color: context.mutedColor),
            ),
          ],
        ),
      ),
      // Its place is kept, so the words do not move under a finger.
      Visibility(
        visible: exploring,
        maintainSize: true,
        maintainAnimation: true,
        maintainState: true,
        child: Pressable(
          key: const ValueKey('hormone-today'),
          onTap: () => _select(widget.model.cycleDay),
          semanticLabel: 'Back to today',
          excludeChildSemantics: true,
          borderRadius: BorderRadius.circular(AppRadii.pill),
          child: SizedBox.square(
            dimension: AppLayout.minTouchTarget,
            child: Icon(AppIcons.undo, size: 20, color: context.accent.text),
          ),
        ),
      ),
    ],
  );

  Widget _stage(BuildContext context, HormoneIllustration ill, int day) {
    final model = widget.model;
    final (from, to) = _bounds(day);
    final colors = PhaseColors.of(context);
    final textScale =
        MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3).scale(11) /
        11;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final s = width / HormoneChartPainter.viewWidth;
        const bottom = 172.0;
        final height = (bottom + 45) * s + (textScale - 1) * 22;
        final cursorX =
            s *
            (HormoneChartPainter.left +
                (day - from) / math.max(1, to - from) * 280);
        final tipX = cursorX.clamp(width * 0.18, width * 0.82);
        // Clear of the name on the highest curve, however large the words are.
        final tipScale = MediaQuery.textScalerOf(
          context,
        ).clamp(maxScaleFactor: 1.4).scale(1);
        final tipTop = math.min(
          -2.0,
          (bottom - 0.94 * (bottom - 35)) * s -
              3 -
              12.1 * textScale -
              (13.2 * tipScale + 8),
        );

        return Semantics(
          slider: true,
          focusable: true,
          label: 'Scrub hormone patterns by cycle day',
          value: cycleDayValueText(model, day),
          increasedValue: day < _length
              ? cycleDayValueText(model, day + 1)
              : null,
          decreasedValue: day > 1 ? cycleDayValueText(model, day - 1) : null,
          onIncrease: day < _length ? () => _select(day + 1) : null,
          onDecrease: day > 1 ? () => _select(day - 1) : null,
          child: Focus(
            focusNode: _stageNode,
            onKeyEvent: _onKey,
            // A frame for a keyboard. A finger knows where it is.
            onFocusChange: (focused) => setState(
              () => _stageFocused =
                  focused &&
                  FocusManager.instance.highlightMode ==
                      FocusHighlightMode.traditional,
            ),
            child: MouseRegion(
              cursor: SystemMouseCursors.precise,
              onHover: (e) => _fromLocal(e.localPosition.dx, width),
              child: GestureDetector(
                key: const ValueKey('hormone-chart-stage'),
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) {
                  _stageNode.requestFocus();
                  _fromLocal(d.localPosition.dx, width);
                },
                onHorizontalDragStart: (d) =>
                    _fromLocal(d.localPosition.dx, width),
                onHorizontalDragUpdate: (d) =>
                    _fromLocal(d.localPosition.dx, width),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: _stageFocused
                          ? colors.ovulation.fill
                          : Colors.transparent,
                      width: 2,
                    ),
                  ),
                  child: SizedBox(
                    width: width,
                    height: height,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned.fill(
                          child: ExcludeSemantics(
                            child: CustomPaint(
                              key: const ValueKey('hormone-chart-paint'),
                              painter: HormoneChartPainter(
                                illustration: ill,
                                from: from,
                                to: to,
                                day: day,
                                bottom: bottom,
                                focus: _focus,
                                phaseBands: [
                                  for (final seg in model.segments)
                                    (
                                      seg.startDay,
                                      seg.endDay,
                                      colors.phase(seg.phase).fill,
                                    ),
                                ],
                                curveColors: {
                                  for (final k in HormoneKind.values)
                                    k: hormoneColor(colors, k),
                                },
                                dateLabels: {
                                  for (var d = from; d <= to; d++)
                                    d: _short(cycleDayDate(model, d)),
                                },
                                line: context.lineColor,
                                muted: context.mutedColor,
                                paper: context.cardColor,
                                cursor: context.accent.fill,
                                textScale: textScale,
                              ),
                            ),
                          ),
                        ),
                        // Tooltip follows the crosshair with no transition.
                        Positioned(
                          top: tipTop,
                          left: tipX,
                          child: FractionalTranslation(
                            translation: const Offset(-0.5, 0),
                            child: ExcludeSemantics(
                              child: MediaQuery.withClampedTextScaling(
                                maxScaleFactor: 1.4,
                                child: _Tooltip(
                                  date: _short(cycleDayDate(model, day)),
                                  day: day,
                                ),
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
        );
      },
    );
  }

  Widget _rangeControl() => SegmentedTabs<HormoneChartRange>(
    key: const ValueKey('hormone-range'),
    semanticLabel: 'Chart time range',
    segments: const [
      SegmentOption(value: HormoneChartRange.cycle, label: 'Full cycle'),
      SegmentOption(value: HormoneChartRange.phase, label: 'This phase'),
    ],
    value: _range,
    onChanged: (value) => setState(() => _range = value),
  );

  Widget _readouts(
    BuildContext context,
    HormoneIllustration ill,
    int day,
    PhaseColors colors,
  ) {
    Widget cell(HormoneKind k) => _Readout(
      key: ValueKey('hormone-readout-${k.name}'),
      kind: k,
      trend: ill.trendAt(k, day),
      selected: _focus == k,
      focusNode: _readoutNodes[k]!,
      dot: hormoneColor(colors, k),
      text: hormoneTextColor(colors, k),
      onTap: () => setState(() => _focus = _focus == k ? null : k),
    );
    final single = MediaQuery.textScalerOf(context).scale(14) > 18;
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = AppSpacing.sm;
        final width = single
            ? constraints.maxWidth
            : (constraints.maxWidth - gap) / 2;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final kind in HormoneKind.values)
              SizedBox(width: width, child: cell(kind)),
          ],
        );
      },
    );
  }
}

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String _short(DateTime d) => '${_months[d.month - 1]} ${d.day}';

/// Paints bands, grid, curves, focused area, crosshair and axis labels in a
/// 336-unit-wide viewBox. Text is drawn at logical size so it never shrinks
/// below the 11 px caption floor.
class HormoneChartPainter extends CustomPainter {
  HormoneChartPainter({
    required this.illustration,
    required this.from,
    required this.to,
    required this.day,
    required this.bottom,
    required this.focus,
    required this.phaseBands,
    required this.curveColors,
    required this.dateLabels,
    required this.line,
    required this.muted,
    required this.paper,
    required this.cursor,
    required this.textScale,
  });

  static const double viewWidth = 336;
  static const double left = 35;
  static const double plotWidth = 280;
  static const double top = 30;

  final HormoneIllustration illustration;
  final int from;
  final int to;
  final int day;
  final double bottom;
  final HormoneKind? focus;
  final List<(int, int, Color)> phaseBands;
  final Map<HormoneKind, Color> curveColors;
  final Map<int, String> dateLabels;
  final Color line;
  final Color muted;
  final Color paper;
  final Color cursor;
  final double textScale;

  /// True when [kind] is drawn faded because another hormone is focused.
  bool isMuted(HormoneKind kind) => focus != null && focus != kind;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / viewWidth;
    final span = math.max(1, to - from).toDouble();
    final range = bottom - 35;
    double x(double d) => s * (left + (d - from) / span * plotWidth);
    double y(double v) => s * (bottom - v * range);
    final plotLeft = x(from.toDouble());
    final plotRight = x(to.toDouble());

    // Phase bands.
    for (final (a, b, color) in phaseBands) {
      final lo = math.max(from.toDouble(), a - 0.5);
      final hi = math.min(to.toDouble(), b + 0.5);
      if (hi <= lo) continue;
      canvas.drawRect(
        Rect.fromLTRB(x(lo), s * top, x(hi), s * bottom),
        Paint()..color = color.withValues(alpha: 0.055),
      );
    }

    // Grid with Low / Mid / High.
    final grid = Paint()
      ..color = line
      ..strokeWidth = 0.8;
    for (final (v, label) in const [
      (0.0, 'Low'),
      (0.5, 'Mid'),
      (1.0, 'High'),
    ]) {
      final gy = y(v);
      for (var gx = plotLeft; gx < plotRight; gx += 6) {
        canvas.drawLine(
          Offset(gx, gy),
          Offset(math.min(gx + 2, plotRight), gy),
          grid,
        );
      }
      _text(
        canvas,
        label,
        Offset(plotLeft - 4, gy),
        _Anchor.rightMiddle,
        fontSize: 11,
        color: muted,
      );
    }

    // Curves.
    Path curve(HormoneKind k) {
      final p = Path();
      const steps = 140;
      for (var i = 0; i <= steps; i++) {
        final d = from + span * i / steps;
        final pt = Offset(x(d), y(illustration.valueAt(k, d)));
        if (i == 0) {
          p.moveTo(pt.dx, pt.dy);
        } else {
          p.lineTo(pt.dx, pt.dy);
        }
      }
      return p;
    }

    if (focus != null) {
      final area = curve(focus!)
        ..lineTo(plotRight, s * bottom)
        ..lineTo(plotLeft, s * bottom)
        ..close();
      final c = curveColors[focus]!;
      canvas.drawPath(
        area,
        Paint()
          ..shader =
              LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [c.withValues(alpha: 0.21), c.withValues(alpha: 0.01)],
              ).createShader(
                Rect.fromLTRB(plotLeft, s * top, plotRight, s * bottom),
              ),
      );
    }
    // Muted curves first so the focused one sits on top.
    final order = [
      ...HormoneKind.values.where(isMuted),
      ...HormoneKind.values.where((k) => !isMuted(k)),
    ];
    for (final k in order) {
      final c = curveColors[k]!;
      canvas.drawPath(
        curve(k),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.1 * s
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = isMuted(k) ? c.withValues(alpha: 0.14) : c,
      );
    }

    // Curve name tags at each visible peak, so colour is never the only key.
    for (final k in HormoneKind.values) {
      if (isMuted(k)) continue;
      var peakDay = from.toDouble();
      var peak = -1.0;
      for (var d = from.toDouble(); d <= to; d += 0.1) {
        final v = illustration.valueAt(k, d);
        if (v > peak) {
          peak = v;
          peakDay = d;
        }
      }
      final anchor = switch (k) {
        HormoneKind.estrogen => _Anchor.bottomRight,
        HormoneKind.lh => _Anchor.bottomLeft,
        _ => _Anchor.bottomCenter,
      };
      final dx = switch (k) {
        HormoneKind.estrogen => -3.0,
        HormoneKind.lh => 3.0,
        _ => 0.0,
      };
      final pos = Offset(
        (x(peakDay) + dx).clamp(plotLeft + 12, plotRight - 12),
        y(peak) - 3,
      );
      _text(
        canvas,
        k.label,
        pos,
        anchor,
        // The tiles under the chart say them at the person's own size; larger
        // here they run into each other.
        fontSize: 11 / textScale,
        color: curveColors[k]!,
        weight: FontWeight.w600,
        within: (plotLeft, plotRight),
      );
    }

    // Crosshair and per-curve dots.
    final cx = x(day.toDouble());
    final dash = Paint()
      ..color = cursor.withValues(alpha: 0.6)
      ..strokeWidth = 1;
    for (var dy = s * (top - 5); dy < s * bottom; dy += 5 * s) {
      canvas.drawLine(
        Offset(cx, dy),
        Offset(cx, math.min(dy + 2 * s, s * bottom)),
        dash,
      );
    }
    for (final k in order) {
      final c = curveColors[k]!;
      final p = Offset(cx, y(illustration.valueAt(k, day.toDouble())));
      final mutedDot = isMuted(k);
      canvas.drawCircle(
        p,
        3.7 * s + 1.7 * s / 2,
        Paint()..color = mutedDot ? paper.withValues(alpha: 0.14) : paper,
      );
      canvas.drawCircle(
        p,
        3.7 * s,
        Paint()..color = mutedDot ? c.withValues(alpha: 0.14) : c,
      );
    }

    // Day and date ticks.
    final ticks = <int>{};
    if (from == 1 && to == illustration.cycleLength) {
      ticks.add(1);
      for (var d = 7; d < to - 2; d += 7) {
        ticks.add(d);
      }
      ticks.add(to);
    } else {
      ticks.addAll({from, ((from + to) / 2).round(), to});
    }
    for (final d in ticks) {
      final tx = x(d.toDouble());
      final anchorTop = s * (bottom + 6);
      final h = _text(
        canvas,
        '$d',
        Offset(tx, anchorTop),
        _Anchor.topCenter,
        fontSize: 11,
        color: muted,
        weight: FontWeight.w600,
      );
      _text(
        canvas,
        dateLabels[d] ?? '',
        Offset(tx, anchorTop + h + 1),
        _Anchor.topCenter,
        fontSize: 11,
        color: muted,
      );
    }
  }

  double _text(
    Canvas canvas,
    String text,
    Offset at,
    _Anchor anchor, {
    required double fontSize,
    required Color color,
    FontWeight weight = FontWeight.w400,
    (double, double)? within,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: AppTextStyles.body(
          fontSize: fontSize * textScale,
          height: 1.1,
          fontWeight: weight,
        ).copyWith(color: color),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    var o = switch (anchor) {
      _Anchor.rightMiddle => at - Offset(tp.width, tp.height / 2),
      _Anchor.topCenter => at - Offset(tp.width / 2, 0),
      _Anchor.bottomCenter => at - Offset(tp.width / 2, tp.height),
      _Anchor.bottomLeft => at - Offset(0, tp.height),
      _Anchor.bottomRight => at - Offset(tp.width, tp.height),
    };
    if (within case (final from, final to)) {
      o = Offset(o.dx.clamp(from, math.max(from, to - tp.width)), o.dy);
    }
    tp.paint(canvas, o);
    return tp.height;
  }

  @override
  bool shouldRepaint(HormoneChartPainter old) =>
      old.day != day ||
      old.from != from ||
      old.to != to ||
      old.bottom != bottom ||
      old.focus != focus ||
      old.line != line ||
      old.paper != paper ||
      old.cursor != cursor ||
      old.textScale != textScale ||
      old.illustration.cycleLength != illustration.cycleLength ||
      old.illustration.ovulationDay != illustration.ovulationDay;
}

enum _Anchor { rightMiddle, topCenter, bottomCenter, bottomLeft, bottomRight }

class _Tooltip extends StatelessWidget {
  const _Tooltip({required this.date, required this.day});

  final String date;
  final int day;

  @override
  Widget build(BuildContext context) {
    final ink = context.inkColor;
    final paper = context.cardColor;
    return Container(
      key: const ValueKey('hormone-tooltip'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: ink,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            date,
            style: AppTextStyles.body(
              fontSize: 11,
              height: 1.2,
            ).copyWith(color: paper),
          ),
          const SizedBox(width: 6),
          Text(
            'Day $day',
            style: AppTextStyles.body(
              fontSize: 11,
              height: 1.2,
              fontWeight: FontWeight.w600,
            ).copyWith(color: paper),
          ),
        ],
      ),
    );
  }
}

class _Readout extends StatelessWidget {
  const _Readout({
    super.key,
    required this.kind,
    required this.trend,
    required this.selected,
    required this.focusNode,
    required this.dot,
    required this.text,
    required this.onTap,
  });

  final HormoneKind kind;
  final HormoneTrend trend;
  final bool selected;
  final FocusNode focusNode;
  final Color dot;
  final Color text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: '${kind.label}, ${trend.direction.label}, ${trend.levelText}',
    hint: selected ? 'Tap to show all hormones' : 'Tap to focus this hormone',
    excludeSemantics: true,
    child: InkWell(
      focusNode: focusNode,
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadii.field),
      child: AnimatedContainer(
        duration: Motion.of(context)(AppDurations.micro),
        constraints: const BoxConstraints(minHeight: AppLayout.minTouchTarget),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: selected
              ? dot.withValues(alpha: 0.12)
              : GlassTokens.well(Theme.of(context).brightness),
          borderRadius: BorderRadius.circular(AppRadii.field),
          border: Border.all(
            color: selected ? dot : Colors.transparent,
            width: AppStrokes.selected,
          ),
        ),
        child: Row(
          children: [
            DecoratedBox(
              decoration: BoxDecoration(shape: BoxShape.circle, color: dot),
              child: const SizedBox.square(dimension: 8),
            ),
            const SizedBox(width: 7),
            Expanded(
              // One word: a little smaller on a narrow phone, never broken.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  kind.label,
                  style: AppTextStyles.body(
                    fontSize: 14,
                    height: 1.25,
                    fontWeight: FontWeight.w600,
                  ).copyWith(color: context.inkColor),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Transform.rotate(
              angle: switch (trend.direction) {
                HormoneDirection.rising => -math.pi / 4,
                HormoneDirection.falling => math.pi / 4,
                HormoneDirection.steady => 0.0,
              },
              child: Icon(AppIcons.arrowForward, size: 16, color: text),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Always in sight: this is a drawing. Opens where the pattern comes from.
class _Note extends StatelessWidget {
  const _Note();

  Future<void> _open(BuildContext context) async {
    final ok = await launchUrl(
      Uri.parse(hormoneIllustrationSourceUrl),
      mode: LaunchMode.externalApplication,
    ).catchError((_) => false);
    if (!ok && context.mounted) {
      showAppToast(
        context,
        message: 'Could not open the link. Check you are online.',
        kind: ToastKind.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: AppSpacing.md,
    children: [
      Text(
        'A general picture, not your levels',
        key: const ValueKey('hormone-footnote'),
        style: AppTextStyles.footnote.copyWith(color: context.mutedColor),
      ),
      Semantics(
        link: true,
        label: 'About these patterns, opens UCSF in your browser',
        excludeSemantics: true,
        child: InkWell(
          key: const ValueKey('hormone-source-link'),
          onTap: () => _open(context),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppLayout.minTouchTarget,
              minWidth: AppLayout.minTouchTarget,
            ),
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              widthFactor: 1,
              child: Text(
                'Source',
                style: AppTextStyles.footnote.copyWith(
                  color: context.accent.text,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    ],
  );
}
