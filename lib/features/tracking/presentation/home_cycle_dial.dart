import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show OrdinalSortKey;
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../../core/services/haptics.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../widgets/phase_bar.dart';
import '../../../widgets/widgets.dart';
import '../domain/cycle_models.dart';
import '../domain/cycle_phase_model.dart';
import 'home_day.dart' show DayWords;
import 'home_status.dart';

// ─────────────────────────────────────────────────────────────────────────────
// The cycle ring
//
// The one thing Home is opened for: a sentence, with the cycle drawn around it.
//
//   solid      days that have passed
//   pale       days still to come, which are all estimates
//   outlined   the days the next period may start on
//   thin line  days that could be fertile, around the six most likely ones
//   the knob   today, or the day being looked at
//
// The knob is a handle. A touch on it belongs to the ring at once, and it
// follows the finger exactly. Everywhere else a vertical drag still scrolls the
// page, which a ring that listened to every drag used to get in the way of.
// ─────────────────────────────────────────────────────────────────────────────

/// The date of cycle day [day] in [model].
DateTime cycleDayDate(CyclePhaseModel model, int day) =>
    addCalendarDays(model.cycleStart, day - 1);

/// "Day 14, Oct 30, luteal phase": shared by the ring and the chart.
String cycleDayValueText(CyclePhaseModel model, int day) {
  final phase = model.segmentOnDay(day).phase.label.toLowerCase();
  return 'Day $day, ${shortDate(cycleDayDate(model, day))}, $phase phase';
}

/// Which cycle the ring shows. A past one is drawn solid, a coming one pale:
/// every part of it is an estimate.
enum DialCycle { past, current, coming }

class CycleDial extends StatefulWidget {
  const CycleDial({
    super.key,
    required this.status,
    this.model,
    this.selectedDay,
    this.onDayChanged,
    this.showPhases = true,
    this.onExplain,
    this.cycle = DialCycle.current,
    this.words,
    this.saved = 0,
  });

  final HomeStatus status;
  final DialCycle cycle;

  /// What to say about the day being looked at. Null works it out from
  /// [model].
  final DayWords? words;

  /// Goes up when a period start was saved: the ring draws a tick, then shows
  /// the new estimate.
  final int saved;

  /// The cycle to draw. Null draws a quiet empty ring: there is nothing to
  /// place on it.
  final CyclePhaseModel? model;

  /// The day being looked at. Null follows today.
  final int? selectedDay;
  final ValueChanged<int?>? onDayChanged;

  /// Phase names and colours only make sense where ovulation is expected.
  final bool showPhases;

  /// Opens the explanation of the estimate.
  final VoidCallback? onExplain;

  @override
  State<CycleDial> createState() => _CycleDialState();
}

class _CycleDialState extends State<CycleDial> with TickerProviderStateMixin {
  /// Where the knob is, in radians clockwise from 12 o'clock. Not wrapped, so
  /// it can take the short way round.
  late final SpringValue _angle = SpringValue(
    vsync: this,
    initial: _angleOf(_day),
    tolerance: 0.002,
  );
  late final SpringValue _lift = SpringValue(vsync: this);

  /// The tick after a period was saved, 0 to 1. At rest it is done.
  late final AnimationController _tick = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    value: 1,
  );
  late final Animation<double> _reveal = CurvedAnimation(
    parent: _tick,
    curve: const Interval(0.68, 1, curve: AppCurves.out),
  );
  final FocusNode _focus = FocusNode(debugLabel: 'cycle-dial');
  double _size = 300;

  CyclePhaseModel? get _model => widget.model;

  /// Days drawn. A cycle that has run past its estimate keeps counting.
  int get _days => _model == null
      ? 28
      : _now
      ? math.max(_model!.cycleLength, _model!.dayToday)
      : _model!.cycleLength;
  bool get _now => widget.cycle == DialCycle.current;

  /// Null while another cycle is on the ring.
  int? get _today => _now ? _model?.dayToday ?? 1 : null;
  int get _day => (widget.selectedDay ?? _today ?? 1).clamp(1, _days);
  bool get _exploring =>
      widget.words != null || (widget.selectedDay != null && _day != _today);

  double _angleOf(int day) => (day - 0.5) / _days * 2 * math.pi;

  @override
  void didUpdateWidget(CycleDial old) {
    super.didUpdateWidget(old);
    if (_lift.target != 1) _settle();
    if (old.saved != widget.saved && !Motion.of(context).reduced) {
      _tick.forward(from: 0);
    }
  }

  void _settle() {
    final from = _angle.value;
    var by = (_angleOf(_day) - from) % (2 * math.pi);
    if (by > math.pi) by -= 2 * math.pi;
    if (by.abs() < 1e-6 && !_angle.isAnimating) return;
    if (Motion.of(context).reduced) {
      _angle.jumpTo(from + by);
    } else {
      _angle.animateTo(from + by, AppSprings.snap);
    }
  }

  @override
  void dispose() {
    _angle.dispose();
    _lift.dispose();
    _tick.dispose();
    _focus.dispose();
    super.dispose();
  }

  // ── Touch ─────────────────────────────────────────────────────────────────

  Offset _fromCentre(Offset local) => local - Offset(_size / 2, _size / 2);

  double _angleAt(Offset local) {
    final v = _fromCentre(local);
    return (math.atan2(v.dy, v.dx) + math.pi / 2) % (2 * math.pi);
  }

  bool _onRing(Offset local) {
    final distance = _fromCentre(local).distance;
    final ring = CycleDialPainter.radius * _size / CycleDialPainter.box;
    return (distance - ring).abs() < 30;
  }

  bool _onKnob(Offset local) {
    final a = _angle.value - math.pi / 2;
    final ring = CycleDialPainter.radius * _size / CycleDialPainter.box;
    final knob = Offset(math.cos(a), math.sin(a)) * ring;
    return (_fromCentre(local) - knob).distance < 34;
  }

  void _look(int day) {
    final next = day.clamp(1, _days);
    if (next == _day) return;
    widget.onDayChanged?.call(next == _today ? null : next);
  }

  void _grab(Offset local) {
    _tick.value = 1;
    _focus.requestFocus();
    if (Motion.of(context).reduced) {
      _lift.jumpTo(1);
    } else {
      _lift.animateTo(1, AppSprings.press);
    }
    _follow(local);
  }

  void _follow(Offset local) {
    final angle = _angleAt(local);
    var by = (angle - _angle.value) % (2 * math.pi);
    if (by > math.pi) by -= 2 * math.pi;
    _angle.jumpTo(_angle.value + by);
    final before = _day;
    _look((angle / (2 * math.pi) * _days).floor() + 1);
    if (_day != before) Haptics.scrub();
  }

  void _release() {
    if (Motion.of(context).reduced) {
      _lift.jumpTo(0);
    } else {
      _lift.animateTo(0, AppSprings.release);
    }
    _settle();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final to = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowRight || LogicalKeyboardKey.arrowUp => _day + 1,
      LogicalKeyboardKey.arrowLeft || LogicalKeyboardKey.arrowDown => _day - 1,
      LogicalKeyboardKey.home => 1,
      LogicalKeyboardKey.end => _days,
      _ => null,
    };
    if (to == null) return KeyEventResult.ignored;
    _look(to);
    return KeyEventResult.handled;
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    // Past this the sentence no longer fits inside the ring at the size the
    // person asked for, so it goes above and the ring keeps only the day.
    final large = MediaQuery.textScalerOf(context).scale(10) > 13.5;
    final centre = _Centre(
      status: widget.status,
      model: _model,
      words: !_exploring ? null : widget.words ?? _wordsFor(_day),
      showPhases: widget.showPhases,
      onExplain: widget.onExplain,
      onToday: () {
        Haptics.selection();
        widget.onDayChanged?.call(null);
      },
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        _size = math.min(large ? 230 : 286, constraints.maxWidth);
        final ring = _ring(
          context,
          large
              ? null
              : SizedBox(
                  width: _size * 0.74,
                  child: FadeTransition(
                    opacity: _reveal,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SizedBox(width: 232, child: centre),
                    ),
                  ),
                ),
        );
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (large) ...[centre, const SizedBox(height: AppSpacing.lg)],
            ring,
          ],
        );
      },
    );
  }

  DayWords? _wordsFor(int day) {
    final model = _model;
    if (model == null) return null;
    final segment = model.segmentOnDay(day);
    return DayWords(
      big: 'Day $day',
      line: DateFormat.MMMEd().format(cycleDayDate(model, day)),
      phase: !widget.showPhases
          ? null
          // With ovulation hidden its day belongs to the days before it.
          : segment.phase == CyclePhase.ovulation && !model.showsOvulation
          ? CyclePhase.follicular
          : segment.phase,
    );
  }

  Widget _ring(BuildContext context, Widget? centre) {
    final model = _model;
    final colors = PhaseColors.of(context);
    final paint = RepaintBoundary(
      child: CustomPaint(
        key: const ValueKey('cycle-dial-paint'),
        size: Size.square(_size),
        painter: CycleDialPainter(
          angle: _angle,
          lift: _lift,
          tick: _tick,
          days: _days,
          today: _today,
          passed: switch (widget.cycle) {
            DialCycle.past => _days.toDouble(),
            DialCycle.current => (_today ?? 1) - 0.5,
            DialCycle.coming => 0,
          },
          selected: _day,
          arcs: model == null ? const [] : _arcs(model, colors),
          expected:
              model == null ||
                  !_now ||
                  !model.hasStartRange ||
                  _days > model.cycleLength
              ? null
              : calendarDaysBetween(
                      model.cycleStart,
                      model.nextPeriodEarliest!,
                    ) +
                    1,
          possible: model?.fertile == null || !widget.showPhases
              ? null
              : (model!.fertile!.startDay, model.fertile!.endDay),
          ovulation: model != null && widget.showPhases && model.showsOvulation
              ? model.segmentOf(CyclePhase.ovulation).startDay
              : null,
          colors: colors,
          base: context.lineColor,
          paper: context.isDark ? context.elevatedCardColor : Colors.white,
          accent: context.accent.fill,
          ink: context.inkColor,
          knob: model != null,
        ),
      ),
    );
    if (model == null) {
      return SizedBox.square(
        dimension: _size,
        child: Stack(alignment: Alignment.center, children: [paint, ?centre]),
      );
    }
    String value(int day) => widget.showPhases
        ? cycleDayValueText(model, day)
        : 'Day $day, ${shortDate(cycleDayDate(model, day))}';
    return SizedBox.square(
      dimension: _size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Semantics(
            slider: true,
            focusable: true,
            sortKey: const OrdinalSortKey(1),
            label: 'Look at another cycle day',
            value: value(_day),
            increasedValue: _day < _days ? value(_day + 1) : null,
            decreasedValue: _day > 1 ? value(_day - 1) : null,
            onIncrease: _day < _days ? () => _look(_day + 1) : null,
            onDecrease: _day > 1 ? () => _look(_day - 1) : null,
            child: Focus(
              focusNode: _focus,
              onKeyEvent: _onKey,
              child: RawGestureDetector(
                key: const ValueKey('cycle-dial-ring'),
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                gestures: {
                  _KnobRecognizer:
                      GestureRecognizerFactoryWithHandlers<_KnobRecognizer>(
                        _KnobRecognizer.new,
                        (r) => r
                          ..onKnob = _onKnob
                          ..onGrab = _grab
                          ..onFollow = _follow
                          ..onRelease = _release,
                      ),
                  TapGestureRecognizer:
                      GestureRecognizerFactoryWithHandlers<
                        TapGestureRecognizer
                      >(TapGestureRecognizer.new, (r) {
                        r.onTapUp = (d) {
                          if (!_onRing(d.localPosition)) return;
                          Haptics.selection();
                          _look(
                            (_angleAt(d.localPosition) / (2 * math.pi) * _days)
                                    .floor() +
                                1,
                          );
                        };
                      }),
                },
                child: paint,
              ),
            ),
          ),
          if (centre != null)
            Semantics(sortKey: const OrdinalSortKey(0), child: centre),
        ],
      ),
    );
  }

  /// The parts of the ring, first day to last. Without phases only the period
  /// is marked.
  List<DialArc> _arcs(CyclePhaseModel model, PhaseColors colors) {
    final period = model.segmentOf(CyclePhase.menstrual);
    if (!widget.showPhases) {
      return [
        DialArc(1, period.endDay, colors.period.fill),
        DialArc(period.endDay + 1, _days, context.mutedColor, quiet: true),
      ];
    }
    final ovulation = model.segmentOf(CyclePhase.ovulation);
    final fertile = model.likelyFertile ?? model.fertile;
    final luteal = colors.luteal();
    final cut = fertile == null
        ? null
        : (
            math.max(fertile.startDay, period.endDay + 1),
            math.max(fertile.endDay, ovulation.endDay),
          );
    return [
      DialArc(1, period.endDay, colors.period.fill),
      if (cut == null) ...[
        DialArc(period.endDay + 1, ovulation.endDay, colors.follicular.band),
        DialArc(ovulation.endDay + 1, model.cycleLength, luteal.band),
      ] else ...[
        if (cut.$1 > period.endDay + 1)
          DialArc(period.endDay + 1, cut.$1 - 1, colors.follicular.band),
        // Between the soft and the full green: the full one outweighed the
        // period itself.
        DialArc(
          cut.$1,
          cut.$2,
          Color.lerp(colors.follicular.band, colors.fertile.fill, 0.5)!,
        ),
        if (cut.$2 < model.cycleLength)
          DialArc(cut.$2 + 1, model.cycleLength, luteal.band),
      ],
      if (_days > model.cycleLength)
        DialArc(model.cycleLength + 1, _days, context.mutedColor, quiet: true),
    ];
  }
}

/// The sentence, or the day being looked at.
class _Centre extends StatelessWidget {
  const _Centre({
    required this.status,
    required this.model,
    required this.words,
    required this.showPhases,
    required this.onExplain,
    required this.onToday,
  });

  final HomeStatus status;
  final CyclePhaseModel? model;

  /// Null for today, which [status] speaks for.
  final DayWords? words;
  final bool showPhases;
  final VoidCallback? onExplain;
  final VoidCallback onToday;

  @override
  Widget build(BuildContext context) {
    final muted = AppTextStyles.body(
      fontSize: 14,
      height: 1.35,
    ).copyWith(color: context.mutedColor);
    final ink = AppTextStyles.body(
      fontSize: 17,
      height: 1.3,
      fontWeight: FontWeight.w600,
    ).copyWith(color: context.inkColor);
    TextStyle big(double size) => AppTextStyles.heading(
      fontSize: size,
      height: 1.16,
    ).copyWith(color: context.inkColor);

    if (words case final words?) {
      return Column(
        key: const ValueKey('cycle-dial-centre'),
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            liveRegion: true,
            container: true,
            label: [
              words.big,
              if (words.line.isNotEmpty) words.line,
              if (words.phase case final phase?)
                '${phase.label} phase, estimated',
            ].join('. '),
            excludeSemantics: true,
            child: Column(
              children: [
                if (words.phase case final phase?) ...[
                  _PhaseLine(phase: phase, text: '${phase.label}, estimated'),
                  const SizedBox(height: AppSpacing.xs),
                ],
                Text(words.big, style: big(40), textAlign: TextAlign.center),
                if (words.line.isNotEmpty)
                  Text(words.line, style: ink, textAlign: TextAlign.center),
              ],
            ),
          ),
          TextButton(
            key: const ValueKey('cycle-dial-today'),
            onPressed: onToday,
            child: const Text('Back to today'),
          ),
        ],
      );
    }

    final empty = status.moment == HomeMoment.empty;
    final long = status.big.length > 9;
    final showDay =
        status.cycleDay != null &&
        status.moment != HomeMoment.period &&
        status.moment != HomeMoment.countOnly;
    final content = Column(
      key: const ValueKey('cycle-dial-centre'),
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showDay) ...[
          if (showPhases && model != null && status.moment == HomeMoment.ahead)
            _todayLine(model!)
          else
            Text('Cycle day ${status.cycleDay}', style: muted),
          const SizedBox(height: AppSpacing.sm),
        ],
        if (status.before != null)
          Text(status.before!, style: ink, textAlign: TextAlign.center),
        Text(
          status.big,
          key: const ValueKey('home-sentence'),
          textAlign: TextAlign.center,
          style: big(empty ? 24 : (long ? 32 : 44)),
        ),
        if (status.after != null)
          Text(status.after!, style: ink, textAlign: TextAlign.center),
        if (status.detail != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text.rich(
            TextSpan(
              text: status.detail,
              children: [
                if (status.canExplain && onExplain != null)
                  WidgetSpan(
                    alignment: PlaceholderAlignment.middle,
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(start: 5),
                      child: Icon(
                        AppIcons.info,
                        size: 15,
                        color: context.accent.text,
                      ),
                    ),
                  ),
              ],
            ),
            textAlign: TextAlign.center,
            style: muted,
          ),
        ],
      ],
    );
    final spoken = [
      status.sentence,
      if (status.detail != null) status.detail!,
      if (showDay) 'Cycle day ${status.cycleDay}',
    ].join('. ');
    if (!status.canExplain || onExplain == null) {
      return Semantics(
        header: true,
        label: spoken,
        excludeSemantics: true,
        child: content,
      );
    }
    return Pressable(
      key: const ValueKey('cycle-dial-explain'),
      onTap: onExplain,
      scale: 0.98,
      semanticLabel: spoken,
      semanticHint: 'Explains this estimate',
      excludeChildSemantics: true,
      borderRadius: BorderRadius.circular(AppRadii.card),
      child: content,
    );
  }
}

_PhaseLine _todayLine(CyclePhaseModel model) {
  final day = model.dayToday;
  final segment = model.segmentOnDay(day);
  // With ovulation hidden its day belongs to the days before it.
  final phase = segment.phase == CyclePhase.ovulation && !model.showsOvulation
      ? CyclePhase.follicular
      : segment.phase;
  return _PhaseLine(
    phase: phase,
    text: 'Day $day, ${phase.label.toLowerCase()}',
  );
}

class _PhaseLine extends StatelessWidget {
  const _PhaseLine({required this.phase, required this.text});

  final CyclePhase phase;
  final String text;

  @override
  Widget build(BuildContext context) {
    final swatch = PhaseColors.of(context).phase(phase);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(phaseIcon(phase), size: 15, color: swatch.text),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            text,
            style: AppTextStyles.body(
              fontSize: 13,
              height: 1.3,
              fontWeight: FontWeight.w600,
            ).copyWith(color: swatch.text),
          ),
        ),
      ],
    );
  }
}

/// Takes a touch that lands on the knob straight away, so the page underneath
/// never starts to scroll, and leaves every other touch alone.
class _KnobRecognizer extends OneSequenceGestureRecognizer {
  bool Function(Offset local)? onKnob;
  ValueChanged<Offset>? onGrab;
  ValueChanged<Offset>? onFollow;
  VoidCallback? onRelease;

  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      (onKnob?.call(event.localPosition) ?? false) &&
      super.isPointerAllowed(event);

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
    onGrab?.call(event.localPosition);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent) onFollow?.call(event.localPosition);
    if (event is PointerUpEvent || event is PointerCancelEvent) {
      onRelease?.call();
      stopTrackingPointer(event.pointer);
    }
  }

  @override
  void didStopTrackingLastPointer(int pointer) {}

  @override
  String get debugDescription => 'cycle ring knob';
}

/// A run of days in one colour. [quiet] runs carry no meaning of their own.
@immutable
class DialArc {
  const DialArc(this.from, this.to, this.color, {this.quiet = false});
  final int from;
  final int to;
  final Color color;
  final bool quiet;

  @override
  bool operator ==(Object other) =>
      other is DialArc &&
      other.from == from &&
      other.to == to &&
      other.color == color &&
      other.quiet == quiet;

  @override
  int get hashCode => Object.hash(from, to, color, quiet);
}

class CycleDialPainter extends CustomPainter {
  CycleDialPainter({
    required this.angle,
    required this.lift,
    required this.tick,
    required this.days,
    required this.today,
    required this.passed,
    required this.selected,
    required this.arcs,
    required this.expected,
    required this.possible,
    required this.ovulation,
    required this.colors,
    required this.base,
    required this.paper,
    required this.accent,
    required this.ink,
    required this.knob,
  }) : super(repaint: Listenable.merge([angle, lift, tick]));

  /// Drawn on a square of this many units, scaled to the widget.
  static const double box = 320;
  static const double radius = 137;
  static const double _stroke = 17;
  static const double _gap = 2.4;

  final SpringValue angle;
  final SpringValue lift;
  final Animation<double> tick;
  final int days;

  /// Null while the ring shows another cycle.
  final int? today;

  /// Days gone by, which are drawn in full colour.
  final double passed;
  final int selected;
  final List<DialArc> arcs;

  /// First cycle day the next period may start on.
  final int? expected;

  /// First and last possibly fertile day, a thin line inside the ring.
  final (int, int)? possible;
  final int? ovulation;
  final PhaseColors colors;
  final Color base;
  final Color paper;
  final Color accent;
  final Color ink;
  final bool knob;

  static const _centre = Offset(box / 2, box / 2);
  static final _circle = Rect.fromCircle(center: _centre, radius: radius);

  double _turn(num day) => day / days * 2 * math.pi - math.pi / 2;

  Offset _at(double turn, [double r = radius]) =>
      _centre + Offset(math.cos(turn), math.sin(turn)) * r;

  void _arc(Canvas canvas, double from, double to, Color color) {
    // Round caps reach past the ends, so the run is drawn that much shorter.
    const cap = _stroke / 2 / radius;
    const space = _gap / 2 / radius;
    final a = from + cap + space;
    final b = to - cap - space;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.round;
    if (b <= a) {
      canvas.drawCircle(
        _at((from + to) / 2),
        math.min(_stroke / 2, (to - from) * radius / 2),
        Paint()..color = color,
      );
    } else {
      canvas.drawArc(_circle, a, b - a, false, paint);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final tick = this.tick.value;
    canvas
      ..save()
      ..scale(size.width / box);
    if (tick < 1) {
      _paintTick(canvas, tick);
      // The ring draws in a little and lets go again.
      final squeeze = 1 - 0.045 * math.sin(math.pi * tick);
      canvas
        ..translate(_centre.dx, _centre.dy)
        ..scale(squeeze)
        ..translate(-_centre.dx, -_centre.dy);
    }
    if (arcs.isEmpty) {
      canvas.drawCircle(
        _centre,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _stroke
          ..color = base,
      );
    }
    final now = _turn(passed);
    for (final arc in arcs) {
      final from = _turn(arc.from - 1);
      final to = _turn(arc.to);
      final alpha = arc.quiet ? 0.16 : 0.36;
      _arc(canvas, from, to, arc.color.withValues(alpha: arc.color.a * alpha));
      if (now <= from) continue;
      // The part that has passed, in full colour.
      canvas
        ..save()
        ..clipPath(
          Path()
            ..moveTo(_centre.dx, _centre.dy)
            ..arcTo(
              Rect.fromCircle(center: _centre, radius: box),
              from - 0.1,
              math.min(now, to + 0.1) - from + 0.1,
              false,
            )
            ..close(),
        );
      _arc(
        canvas,
        from,
        to,
        arc.quiet ? arc.color.withValues(alpha: 0.32) : arc.color,
      );
      canvas.restore();
    }
    if (expected != null && expected! <= days) _paintExpected(canvas);
    if (possible case (final first, final last)) {
      canvas.drawArc(
        Rect.fromCircle(center: _centre, radius: radius - _stroke / 2 - 6),
        _turn(first - 1) + 0.02,
        _turn(last) - _turn(first - 1) - 0.04,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round
          ..color = colors.fertile.fill.withValues(alpha: 0.5),
      );
    }
    if (ovulation != null) {
      final p = _at(_turn(ovulation! - 0.5));
      canvas
        ..drawCircle(p, 6.4, Paint()..color = paper)
        ..drawCircle(p, 4.2, Paint()..color = colors.ovulation.fill);
    }
    if (knob) _paintKnob(canvas);
    canvas.restore();
  }

  /// Saved: a tick that is drawn, held a moment, and makes room.
  void _paintTick(Canvas canvas, double t) {
    final drawn = AppCurves.out.transform((t / 0.42).clamp(0.0, 1.0));
    final gone = ((t - 0.58) / 0.16).clamp(0.0, 1.0);
    if (gone == 1) return;
    final colour = colors.period.fill.withValues(alpha: 1 - gone);
    canvas.drawCircle(
      _centre,
      46 * drawn,
      Paint()..color = colour.withValues(alpha: 0.14 * (1 - gone)),
    );
    final path = Path()
      ..moveTo(_centre.dx - 24, _centre.dy + 1)
      ..lineTo(_centre.dx - 7, _centre.dy + 18)
      ..lineTo(_centre.dx + 26, _centre.dy - 17);
    final metric = path.computeMetrics().first;
    canvas.drawPath(
      metric.extractPath(0, metric.length * drawn),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = colour,
    );
  }

  /// The days the next period may start on, outlined like every estimate.
  void _paintExpected(Canvas canvas) {
    final from = _turn(expected! - 1) + 0.02;
    final to = _turn(days) - 0.02;
    const half = _stroke / 2 - 0.8;
    const cap = half / radius;
    if (to - from <= cap * 2) return;
    Offset at(double turn, double r) => _at(turn, r);
    final path = Path()
      ..moveTo(
        at(from + cap, radius + half).dx,
        at(from + cap, radius + half).dy,
      )
      ..arcTo(
        Rect.fromCircle(center: _centre, radius: radius + half),
        from + cap,
        to - from - cap * 2,
        false,
      )
      ..arcToPoint(
        at(to - cap, radius - half),
        radius: const Radius.circular(half),
      )
      ..arcTo(
        Rect.fromCircle(center: _centre, radius: radius - half),
        to - cap,
        -(to - from - cap * 2),
        false,
      )
      ..arcToPoint(
        at(from + cap, radius + half),
        radius: const Radius.circular(half),
      );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = colors.period.fill,
    );
  }

  void _paintKnob(Canvas canvas) {
    if (today case final today? when selected != today) {
      final p = _at(_turn(today - 0.5));
      canvas
        ..drawCircle(p, 7.5, Paint()..color = paper)
        ..drawCircle(p, 5, Paint()..color = accent);
    }
    final p = _at(angle.value - math.pi / 2);
    final r = 18.0 + 4 * lift.value;
    canvas
      ..drawCircle(
        p + const Offset(0, 3),
        r,
        Paint()
          ..color = const Color(0x3346333B)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      )
      ..drawCircle(p, r, Paint()..color = paper)
      ..drawCircle(
        p,
        r - 1.2,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..color = accent,
      );
    final text = TextPainter(
      text: TextSpan(
        text: '$selected',
        style: AppTextStyles.body(
          fontSize: selected > 99 ? 12 : 15,
          height: 1.1,
          fontWeight: FontWeight.w700,
        ).copyWith(color: ink),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(canvas, p - Offset(text.width / 2, text.height / 2));
    text.dispose();
  }

  @override
  bool shouldRepaint(CycleDialPainter old) =>
      old.days != days ||
      old.today != today ||
      old.passed != passed ||
      old.selected != selected ||
      old.expected != expected ||
      old.possible != possible ||
      old.ovulation != ovulation ||
      old.knob != knob ||
      old.base != base ||
      old.paper != paper ||
      old.accent != accent ||
      old.ink != ink ||
      old.colors.brightness != colors.brightness ||
      !_same(old.arcs, arcs);

  static bool _same(List<DialArc> a, List<DialArc> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
