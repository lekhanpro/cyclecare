import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/services/haptics.dart';
import '../core/theme/app_accents.dart';
import '../core/theme/app_springs.dart';
import '../core/theme/app_text_styles.dart';
import '../core/theme/app_tokens.dart';
import '../core/theme/phase_colors.dart';
import '../core/utils/date_helpers.dart';
import '../features/tracking/domain/cycle_models.dart';
import 'cycle_calendar.dart' show DayMarks, cycleDateSemanticLabel;
import 'motion.dart';

/// Seven days with today in the middle, and more on either side of a swipe.
///
/// The marks are the calendar's own, so what is learned in one place reads the
/// same in the other.
class WeekStrip extends StatefulWidget {
  const WeekStrip({
    super.key,
    required this.today,
    required this.statusFor,
    required this.onSelected,
    this.hasLogFor,
    this.likelihoodFor,
  });

  final DateTime today;
  final DayStatus Function(DateTime day) statusFor;
  final ValueChanged<DateTime> onSelected;
  final bool Function(DateTime day)? hasLogFor;
  final double? Function(DateTime day)? likelihoodFor;

  @override
  State<WeekStrip> createState() => _WeekStripState();
}

class _WeekStripState extends State<WeekStrip> {
  /// Four years either way. Further back is the calendar's job.
  static const _origin = 208;
  final PageController _pages = PageController(initialPage: _origin);

  @override
  void didUpdateWidget(WeekStrip old) {
    super.didUpdateWidget(old);
    // Midnight: bring the new today back to the middle.
    if (old.today != widget.today && _pages.hasClients) {
      _pages.jumpToPage(_origin);
    }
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
    return SizedBox(
      height: letter + AppSpacing.xs + math.max(48, scaler.scale(16) * 1.3 + 18),
      child: PageView.builder(
        controller: _pages,
        physics: const SpringPagePhysics(),
        itemCount: _origin * 2 + 1,
        itemBuilder: (context, page) {
          final first = addCalendarDays(
            widget.today,
            (page - _origin) * 7 - 3,
          );
          final days = [for (var i = 0; i < 7; i++) addCalendarDays(first, i)];
          final statuses = [for (final day in days) widget.statusFor(day)];
          final chances = [
            for (final day in days) widget.likelihoodFor?.call(day),
          ];
          return Row(
            children: [
              for (final (i, day) in days.indexed)
                Expanded(
                  child: _StripDay(
                    day: day,
                    status: statuses[i],
                    today: isSameDate(day, widget.today),
                    hasLog: widget.hasLogFor?.call(day) ?? false,
                    likelihood: chances[i],
                    before: i > 0 ? chances[i - 1] : null,
                    after: i < 6 ? chances[i + 1] : null,
                    letterHeight: letter,
                    left: i > 0 && DayMarks.connects(statuses[i - 1], statuses[i]),
                    right:
                        i < 6 && DayMarks.connects(statuses[i], statuses[i + 1]),
                    onTap: () {
                      Haptics.selection();
                      widget.onSelected(day);
                    },
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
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
    required this.hasLog,
    required this.likelihood,
    required this.before,
    required this.after,
    required this.letterHeight,
    required this.left,
    required this.right,
    required this.onTap,
  });

  final DateTime day;
  final DayStatus status;
  final bool today;
  final bool hasLog;
  final double? likelihood;
  final double? before;
  final double? after;
  final double letterHeight;
  final bool left;
  final bool right;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = PhaseColors.of(context);
    final accent = context.accent;
    final ink = today && status != DayStatus.period
        ? accent.text
        : DayMarks.ink(status, colors, context.inkColor);
    return Pressable(
      onTap: onTap,
      haptic: false,
      scale: 0.94,
      semanticLabel: cycleDateSemanticLabel(
        day: day,
        status: status,
        selected: false,
        today: today,
        hasLog: hasLog,
        likelihood: likelihood,
      ),
      semanticHint: 'Opens this day',
      excludeChildSemantics: true,
      child: Column(
        children: [
          SizedBox(
            height: letterHeight,
            child: Text(
              DateFormat.E().format(day)[0],
              style: AppTextStyles.body(
                fontSize: 12,
                height: 1.3,
                fontWeight: today ? FontWeight.w800 : FontWeight.w500,
              ).copyWith(color: today ? accent.text : context.mutedColor),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Expanded(
            child: CustomPaint(
              painter: _StripPainter(
                status: status,
                likelihood: likelihood,
                before: before,
                after: after,
                colors: colors,
                left: left,
                right: right,
                ring: today ? ink : null,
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
                        fontWeight: today ? FontWeight.w800 : FontWeight.w500,
                      ).copyWith(color: ink),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StripPainter extends CustomPainter {
  const _StripPainter({
    required this.status,
    required this.likelihood,
    required this.before,
    required this.after,
    required this.colors,
    required this.left,
    required this.right,
    required this.ring,
    required this.dot,
  });

  final DayStatus status;
  final double? likelihood;
  final double? before;
  final double? after;
  final PhaseColors colors;
  final bool left;
  final bool right;
  final Color? ring;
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
      before: before,
      after: after,
      left: left,
      right: right,
    );
    if (ring != null) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          cell.deflate(4.5),
          const Radius.circular(AppRadii.compact + 1),
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = ring!,
      );
    }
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
      old.before != before ||
      old.after != after ||
      old.left != left ||
      old.right != right ||
      old.ring != ring ||
      old.dot != dot ||
      old.colors.brightness != colors.brightness;
}
