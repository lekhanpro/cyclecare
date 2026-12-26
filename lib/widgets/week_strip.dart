import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/services/haptics.dart';
import '../core/theme/app_accents.dart';
import '../core/theme/app_motion.dart';
import '../core/theme/app_springs.dart';
import '../core/theme/app_text_styles.dart';
import '../core/theme/app_tokens.dart';
import '../core/theme/phase_colors.dart';
import '../core/utils/date_helpers.dart';
import '../features/tracking/domain/cycle_models.dart';
import 'cycle_calendar.dart' show DayMarks, cycleDateSemanticLabel;
import 'motion.dart';

/// One continuous line of days with the chosen one in the middle.
///
/// Drag it as far as a flick goes; it settles on a day. Whatever is under the
/// halo is the chosen day, and tapping another brings it there. The marks are
/// the calendar's own, so what is learned in one place reads the same in the
/// other.
class WeekStrip extends StatefulWidget {
  const WeekStrip({
    super.key,
    required this.today,
    required this.selected,
    required this.statusFor,
    required this.onSelected,
    this.hasLogFor,
    this.likelihoodFor,
    this.bleed = 0,
    this.tapsOnly = false,
  });

  final DateTime today;

  /// The day under the halo. Changing it from outside moves the strip.
  final DateTime selected;
  final DayStatus Function(DateTime day) statusFor;

  /// Called for each day that passes the middle while a finger moves the strip,
  /// and for a tapped day.
  final ValueChanged<DateTime> onSelected;
  final bool Function(DateTime day)? hasLogFor;
  final double? Function(DateTime day)? likelihoodFor;

  /// The page margin the strip runs through on both sides.
  final double bleed;

  /// Moving the strip only looks. [onSelected] is for a tapped day, because it
  /// leads somewhere else.
  final bool tapsOnly;

  @override
  State<WeekStrip> createState() => _WeekStripState();
}

class _WeekStripState extends State<WeekStrip> {
  /// Four years back and one ahead. Further is the calendar's job.
  static const _back = 1461;
  static const _ahead = 366;
  static const _across = 7;

  /// Room above the letters, inside the halo.
  static const double _top = 7;

  late final PageController _pages = PageController(
    initialPage: _pageOf(widget.selected),
    viewportFraction: 1 / _across,
  );

  /// True while a finger, or the flick it gave, moves the strip. Movement the
  /// strip makes by itself must not choose days on the way.
  bool _byHand = false;

  /// The last day this strip chose itself. A selected day that differs from it
  /// came from elsewhere, even in the middle of a glide.
  DateTime? _reported;

  /// Days passed under the halo this frame, told once the frame is built. A
  /// day chosen elsewhere in that frame comes first and cancels them: the
  /// glide's ticks run before the build that brings the outside choice in.
  final _passing = <DateTime>[];

  int _pageOf(DateTime day) =>
      (calendarDaysBetween(widget.today, day) + _back).clamp(0, _back + _ahead);

  @override
  void didUpdateWidget(WeekStrip old) {
    super.didUpdateWidget(old);
    if (!_pages.hasClients) return;
    if (old.today != widget.today) {
      // Midnight: every day moved one place along.
      _pages.jumpToPage(_pageOf(widget.selected));
    } else if (old.selected != widget.selected &&
        (!_byHand || !isSameDate(widget.selected, _reported ?? old.selected))) {
      // Chosen elsewhere: it wins over a glide still under way.
      _byHand = false;
      _passing.clear();
      _bring(widget.selected);
    }
  }

  void _bring(DateTime day) {
    final page = _pageOf(day);
    final far = ((_pages.page ?? page.toDouble()) - page).abs();
    if (Motion.of(context).reduced || far > 40) {
      _pages.jumpToPage(page);
    } else {
      _pages.animateToPage(
        page,
        duration: far > 4 ? AppDurations.push : AppDurations.modal,
        curve: AppCurves.out,
      );
    }
  }

  bool _onScroll(ScrollNotification notice) {
    if (notice is ScrollStartNotification) {
      _byHand = notice.dragDetails != null;
    } else if (notice is ScrollEndNotification) {
      _byHand = false;
      // Whatever happened on the way, a strip that chooses rests on the day
      // that is chosen.
      // Checked a frame on, once the days told on the way are built in.
      if (!widget.tapsOnly) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          WidgetsBinding.instance.addPostFrameCallback((_) => _settle());
          WidgetsBinding.instance.ensureVisualUpdate();
        });
      }
    }
    return true;
  }

  void _settle() {
    if (!mounted || !_pages.hasClients || _byHand || _passing.isNotEmpty) {
      return;
    }
    final position = _pages.position;
    if (position.isScrollingNotifier.value) return;
    if (_pages.page?.round() != _pageOf(widget.selected)) {
      _bring(widget.selected);
    }
  }

  void _pass(DateTime day) {
    if (_passing.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final days = [..._passing];
        _passing.clear();
        if (!mounted || days.isEmpty) return;
        for (final day in days) {
          Haptics.scrub();
          _reported = day;
          widget.onSelected(day);
        }
      });
      WidgetsBinding.instance.ensureVisualUpdate();
    }
    _passing.add(day);
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final letter = scaler.scale(12) * 1.3;
    final cell = math.max(48.0, scaler.scale(16) * 1.3 + 18);
    return SizedBox(
      height: _top + letter + AppSpacing.xxs + cell + AppSpacing.xs,
      child: LayoutBuilder(
        builder: (context, constraints) => OverflowBox(
          maxWidth: constraints.maxWidth + widget.bleed * 2,
          child: Stack(
            alignment: Alignment.bottomCenter,
            children: [
              Positioned(
                top: 0,
                bottom: 0,
                width: (constraints.maxWidth + widget.bleed * 2) / _across,
                child: const _Halo(),
              ),
              NotificationListener<ScrollNotification>(
                onNotification: _onScroll,
                child: PageView.builder(
                  controller: _pages,
                  physics: const DaySnapPhysics(1 / _across),
                  pageSnapping: false,
                  itemCount: _back + _ahead + 1,
                  onPageChanged: (page) {
                    if (!_byHand || widget.tapsOnly) return;
                    _pass(addCalendarDays(widget.today, page - _back));
                  },
                  itemBuilder: (context, page) => _day(page, letter),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _day(int page, double letter) {
    final day = addCalendarDays(widget.today, page - _back);
    return _StripDay(
      day: day,
      status: widget.statusFor(day),
      today: isSameDate(day, widget.today),
      selected: isSameDate(day, widget.selected),
      hasLog: widget.hasLogFor?.call(day) ?? false,
      likelihood: widget.likelihoodFor?.call(day),
      letterHeight: letter,
      onTap: () {
        Haptics.selection();
        _reported = day;
        widget.onSelected(day);
        if (!widget.tapsOnly) _bring(day);
      },
    );
  }
}

/// The still place in the middle that days pass under.
class _Halo extends StatelessWidget {
  const _Halo();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 1),
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: context.isDark
            ? Colors.white.withValues(alpha: 0.13)
            : Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(AppRadii.control + 2),
        boxShadow: AppElevation.low(context.isDark),
      ),
    ),
  );
}

/// Glides as far as the flick was hard and stops exactly on a day.
class DaySnapPhysics extends ScrollPhysics {
  const DaySnapPhysics(this.fraction, {super.parent});

  /// Share of the viewport one day takes.
  final double fraction;

  /// The furthest one flick goes, in days.
  static const _furthest = 21;

  @override
  DaySnapPhysics applyTo(ScrollPhysics? ancestor) =>
      DaySnapPhysics(fraction, parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    if (position.outOfRange) {
      return super.createBallisticSimulation(position, velocity);
    }
    final day = position.viewportDimension * fraction;
    final glide = (velocity * 0.28).clamp(-_furthest * day, _furthest * day);
    final target = (((position.pixels + glide) / day).round() * day).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    final tolerance = toleranceFor(position);
    if ((target - position.pixels).abs() < tolerance.distance) return null;
    return ScrollSpringSimulation(
      glide.abs() > day * 2 ? AppSprings.value : AppSprings.snap,
      position.pixels,
      target,
      velocity,
      tolerance: tolerance,
    );
  }

  @override
  bool get allowImplicitScrolling => false;
}

/// A page turn that settles on a spring at the speed of the flick.
class SpringPagePhysics extends PageScrollPhysics {
  const SpringPagePhysics({super.parent});

  @override
  SpringPagePhysics applyTo(ScrollPhysics? ancestor) =>
      SpringPagePhysics(parent: buildParent(ancestor));

  @override
  SpringDescription get spring => AppSprings.snap;
}

class _StripDay extends StatelessWidget {
  const _StripDay({
    required this.day,
    required this.status,
    required this.today,
    required this.selected,
    required this.hasLog,
    required this.likelihood,
    required this.letterHeight,
    required this.onTap,
  });

  final DateTime day;
  final DayStatus status;
  final bool today;
  final bool selected;
  final bool hasLog;
  final double? likelihood;
  final double letterHeight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = PhaseColors.of(context);
    final accent = context.accent;
    final ink = today && status != DayStatus.period
        ? accent.text
        : DayMarks.ink(status, colors, context.inkColor);
    final strong = today || selected;
    return Pressable(
      key: ValueKey('strip-${DateFormat('yyyy-MM-dd').format(day)}'),
      onTap: onTap,
      haptic: false,
      scale: 0.94,
      semanticLabel: cycleDateSemanticLabel(
        day: day,
        status: status,
        selected: selected,
        today: today,
        hasLog: hasLog,
        likelihood: likelihood,
      ),
      semanticHint: 'Shows this day',
      excludeChildSemantics: true,
      child: Column(
        children: [
          const SizedBox(height: _WeekStripState._top),
          SizedBox(
            height: letterHeight,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                today ? 'Today' : DateFormat.E().format(day)[0],
                style:
                    AppTextStyles.body(
                      fontSize: 12,
                      height: 1.3,
                      fontWeight: strong ? FontWeight.w700 : FontWeight.w500,
                    ).copyWith(
                      color: today
                          ? accent.text
                          : selected
                          ? context.inkColor
                          : context.mutedColor,
                    ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Expanded(
            child: CustomPaint(
              painter: _StripPainter(
                status: status,
                likelihood: likelihood,
                colors: colors,
                dot: hasLog ? ink : null,
              ),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 7),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${day.day}',
                      style: AppTextStyles.body(
                        fontSize: 16,
                        height: 1.1,
                        fontWeight: strong ? FontWeight.w800 : FontWeight.w500,
                      ).copyWith(color: ink),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
        ],
      ),
    );
  }
}

class _StripPainter extends CustomPainter {
  const _StripPainter({
    required this.status,
    required this.likelihood,
    required this.colors,
    required this.dot,
  });

  final DayStatus status;
  final double? likelihood;
  final PhaseColors colors;
  final Color? dot;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = Offset.zero & size;
    DayMarks.paint(
      canvas,
      cell,
      status,
      colors,
      likelihood: likelihood,
    );
    if (dot != null) {
      canvas.drawCircle(
        Offset(cell.center.dx, cell.bottom - cell.height * 0.2),
        2.2,
        Paint()..color = dot!,
      );
    }
  }

  @override
  bool shouldRepaint(_StripPainter old) =>
      old.status != status ||
      old.likelihood != likelihood ||
      old.dot != dot ||
      old.colors.brightness != colors.brightness;
}
