import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/providers/app_settings_provider.dart' show WeekStart;
import '../../core/services/haptics.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../core/utils/calendar_day.dart';
import '../../widgets/widgets.dart';
import '../tracking/domain/cycle_models.dart' show DayStatus;
import 'domain/partner_day.dart';
import 'domain/partner_share_code.dart';
import 'partner_kit.dart';
import 'room/room_light.dart';
import 'room/room_parts.dart';

/// One shared date or range on the partner's calendar.
class SharedPartnerEvent {
  const SharedPartnerEvent(
    this.title,
    this.start,
    this.end, {
    this.estimated = true,
    this.kind = SharedEventKind.period,
  });
  final String title;
  final DateTime start, end;

  /// False only for periods the owner recorded and chose to share.
  final bool estimated;
  final SharedEventKind kind;

  bool on(DateTime date) =>
      calendarDaysBetween(start, date) >= 0 &&
      calendarDaysBetween(date, end) >= 0;
}

enum SharedEventKind { period, fertile, ovulation, pms }

/// Every dated item in [snapshot], which should be [PartnerSnapshot.asOf] today
/// so that estimates that are over are gone. Recorded periods first, then estimates.
List<SharedPartnerEvent> partnerEvents(PartnerSnapshot snapshot) => [
  for (final p in snapshot.periods ?? const <SharedPeriod>[])
    SharedPartnerEvent(
      p.end == null ? 'Period started' : 'Recorded period',
      p.start,
      p.end ?? p.start,
      estimated: false,
    ),
  if (snapshot.nextPeriod != null)
    SharedPartnerEvent(
      'Period estimate',
      snapshot.nextPeriodEarliest ?? snapshot.nextPeriod!,
      snapshot.nextPeriodLatest ?? snapshot.nextPeriod!,
    ),
  for (final f in snapshot.forecasts ?? const <SharedPeriod>[])
    SharedPartnerEvent('Period estimate', f.start, f.end ?? f.start),
  if (snapshot.fertileStart != null && snapshot.fertileEnd != null)
    SharedPartnerEvent(
      'Fertile-window estimate',
      snapshot.fertileStart!,
      snapshot.fertileEnd!,
      kind: SharedEventKind.fertile,
    ),
  if (snapshot.ovulation != null)
    SharedPartnerEvent(
      'Ovulation estimate',
      snapshot.ovulation!,
      snapshot.ovulation!,
      kind: SharedEventKind.ovulation,
    ),
  if (snapshot.pmsStart != null && snapshot.pmsEnd != null)
    SharedPartnerEvent(
      'PMS-window estimate',
      snapshot.pmsStart!,
      snapshot.pmsEnd!,
      kind: SharedEventKind.pms,
    ),
];

/// The mark a day gets, in the same language as the owner's calendar. A recorded
/// period wins over an estimate.
DayStatus partnerDayStatus(List<SharedPartnerEvent> events, DateTime date) {
  final on = events.where((e) => e.on(date));
  if (on.any((e) => !e.estimated)) return DayStatus.period;
  bool has(SharedEventKind kind) => on.any((e) => e.kind == kind);
  if (has(SharedEventKind.period)) return DayStatus.predictedPeriod;
  if (has(SharedEventKind.ovulation)) return DayStatus.ovulation;
  if (has(SharedEventKind.fertile)) return DayStatus.fertile;
  if (has(SharedEventKind.pms)) return DayStatus.pms;
  return DayStatus.normal;
}

/// The calendar on the wall of the room: a month of what was shared. It never fills
/// in dates by itself, and without any it is a plain month.
class PartnerCalendar extends StatefulWidget {
  const PartnerCalendar({
    super.key,
    required this.snapshot,
    required this.today,
    this.weekStart = WeekStart.monday,
    this.day,
    this.without = 'No update right now',
  });

  /// Null where there is no update to show.
  final PartnerSnapshot? snapshot;

  /// The day to open on. Null is today.
  final DateTime? day;
  final DateTime today;
  final WeekStart weekStart;

  /// What the pane says while there is no [snapshot].
  final String without;
  @override
  State<PartnerCalendar> createState() => _PartnerCalendarState();
}

class _PartnerCalendarState extends State<PartnerCalendar> {
  late DateTime _selected = calendarDay(widget.day ?? widget.today);
  late DateTime _month = DateTime(_selected.year, _selected.month);

  @override
  void didUpdateWidget(PartnerCalendar old) {
    super.didUpdateWidget(old);
    final day = widget.day;
    if (day != null && day != old.day) {
      _selected = calendarDay(day);
      _month = DateTime(day.year, day.month);
      return;
    }
    // Follow midnight, unless another day is being looked at.
    if (old.today != widget.today && _selected == calendarDay(old.today)) {
      _selected = calendarDay(widget.today);
    }
  }

  void _turn(int months) {
    Haptics.selection();
    setState(() => _month = DateTime(_month.year, _month.month + months));
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.snapshot?.asOf(widget.today);
    final events = s == null ? const <SharedPartnerEvent>[] : partnerEvents(s);
    final colours = _MarkColours.of(context);
    final dark = context.isDark;
    final paper = dark ? const Color(0xFF3B2A33) : const Color(0xFFFFFCF6);
    final kinds = {for (final e in events) (e.kind, e.estimated)};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            // The leaf behind, a little askew.
            Positioned.fill(
              top: 14,
              child: Transform.rotate(
                angle: .016,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Color.lerp(paper, Colors.black, dark ? .18 : .07),
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            Container(
              margin: const EdgeInsets.only(top: 10),
              decoration: BoxDecoration(
                color: paper,
                borderRadius: BorderRadius.circular(12),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x40301810),
                    blurRadius: 18,
                    offset: Offset(2, 10),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(12),
                    ),
                    child: SizedBox(
                      height: 128,
                      // A picture for each month of the year, by its number.
                      child: RoomLake(
                        light: const [
                          RoomLight.golden,
                          RoomLight.day,
                          RoomLight.dusk,
                          RoomLight.night,
                        ][_month.month % 4],
                        level: .72,
                      ),
                    ),
                  ),
                  _header(context),
                  _weekdays(context),
                  for (final week in _weeks())
                    _week(context, week, events, colours),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
                    child: Wrap(
                      spacing: 16,
                      runSpacing: 8,
                      children: [
                        // Only what this calendar can show.
                        for (final (kind, estimated) in kinds)
                          _Legend(kind, estimated, colours),
                        const _Legend.today(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: 22,
              child: ExcludeSemantics(
                child: CustomPaint(painter: _Rings(dark: dark)),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xxl),
        _pane(context, s, events),
      ],
    );
  }

  Widget _header(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 10, 6, 0),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            liveRegion: true,
            child: Text(
              DateFormat(
                _month.year == widget.today.year ? 'MMMM' : 'MMMM yyyy',
              ).format(_month),
              textScaler: MediaQuery.textScalerOf(
                context,
              ).clamp(maxScaleFactor: 1.4),
              style: AppTextStyles.heading(
                fontSize: 24,
                height: 1.2,
              ).copyWith(color: context.inkColor),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Previous month',
          onPressed: () => _turn(-1),
          icon: const Icon(AppIcons.back, size: 20),
        ),
        IconButton(
          tooltip: 'Next month',
          onPressed: () => _turn(1),
          icon: const Icon(AppIcons.forward, size: 20),
        ),
      ],
    ),
  );

  Widget _weekdays(BuildContext context) => ExcludeSemantics(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 2),
      child: Row(
        children: [
          for (var i = 0; i < 7; i++)
            Expanded(
              child: Text(
                'MTWTFSS'[(widget.weekStart.weekday - 1 + i) % 7],
                textAlign: TextAlign.center,
                textScaler: MediaQuery.textScalerOf(
                  context,
                ).clamp(maxScaleFactor: 1.4),
                style: AppTextStyles.body(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ).copyWith(color: context.mutedColor),
              ),
            ),
        ],
      ),
    ),
  );

  /// The weeks of the month, whole, so that a run can go on into the next one.
  List<List<DateTime>> _weeks() {
    final first = DateTime(_month.year, _month.month);
    final before = (first.weekday - widget.weekStart.weekday) % 7;
    final count = DateUtils.getDaysInMonth(_month.year, _month.month);
    final rows = ((before + count) / 7).ceil();
    return [
      for (var r = 0; r < rows; r++)
        [
          for (var c = 0; c < 7; c++)
            DateTime(_month.year, _month.month, r * 7 + c - before + 1),
        ],
    ];
  }

  Widget _week(
    BuildContext context,
    List<DateTime> days,
    List<SharedPartnerEvent> events,
    _MarkColours colours,
  ) {
    final scale = MediaQuery.textScalerOf(context).scale(10) / 10;
    final height = 46.0 * scale.clamp(1.0, 1.35);
    bool recorded(DateTime d) => events.any(
      (e) => e.kind == SharedEventKind.period && !e.estimated && e.on(d),
    );
    bool estimated(DateTime d) =>
        !recorded(d) &&
        events.any(
          (e) => e.kind == SharedEventKind.period && e.estimated && e.on(d),
        );
    bool has(DateTime d, SharedEventKind kind) =>
        events.any((e) => e.kind == kind && e.on(d));
    return SizedBox(
      height: height,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          children: [
            for (final (i, day) in days.indexed)
              Expanded(
                child: _day(
                  context,
                  day,
                  colours,
                  height,
                  mark: recorded(day)
                      ? _Mark.recorded
                      : estimated(day)
                      ? _Mark.estimated
                      : _Mark.none,
                  // A run is round where it begins and ends, and goes off the
                  // page where it goes on in the next week.
                  opens: !(recorded(day)
                      ? recorded(addCalendarDays(day, -1))
                      : estimated(addCalendarDays(day, -1))),
                  closes: !(recorded(day)
                      ? recorded(addCalendarDays(day, 1))
                      : estimated(addCalendarDays(day, 1))),
                  first: i == 0,
                  last: i == 6,
                  pms: has(day, SharedEventKind.pms),
                  fertile: has(day, SharedEventKind.fertile),
                  ovulation: has(day, SharedEventKind.ovulation),
                  titles: [
                    for (final e in events)
                      if (e.on(day)) e.title,
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _day(
    BuildContext context,
    DateTime day,
    _MarkColours colours,
    double height, {
    required _Mark mark,
    required bool opens,
    required bool closes,
    required bool first,
    required bool last,
    required bool pms,
    required bool fertile,
    required bool ovulation,
    required List<String> titles,
  }) {
    final inMonth = day.month == _month.month;
    final isToday = DateUtils.isSameDay(day, widget.today);
    final selected = DateUtils.isSameDay(day, _selected);
    final ink = mark == _Mark.recorded
        ? Colors.white
        : inMonth
        ? context.inkColor
        : context.mutedColor.withValues(alpha: .75);
    return Pressable(
      onTap: () => setState(() => _selected = day),
      haptic: false,
      selected: selected,
      semanticLabel: [
        DateFormat('d MMMM').format(day),
        if (isToday) 'today',
        for (final title in titles) title.toLowerCase(),
      ].join(', '),
      excludeChildSemantics: true,
      minimumSize: Size.zero,
      child: CustomPaint(
        painter: _DayPainter(
          mark: mark,
          opens: opens,
          closes: closes,
          bleedLeft: first && !opens,
          bleedRight: last && !closes,
          today: isToday,
          selected: selected && !isToday,
          pms: pms && mark == _Mark.none,
          fertile: fertile && mark == _Mark.none,
          ovulation: ovulation && mark == _Mark.none,
          colours: colours,
        ),
        child: Center(
          child: Text(
            '${day.day}',
            textScaler: MediaQuery.textScalerOf(
              context,
            ).clamp(maxScaleFactor: 1.35),
            style: AppTextStyles.body(
              fontSize: 16.5,
              height: 1.1,
              fontWeight: mark == _Mark.recorded || isToday || selected
                  ? FontWeight.w700
                  : FontWeight.w500,
            ).copyWith(color: ink),
          ),
        ),
      ),
    );
  }

  /// What is known about the day that was tapped.
  Widget _pane(
    BuildContext context,
    PartnerSnapshot? s,
    List<SharedPartnerEvent> events,
  ) {
    final title = DateFormat('EEEE d MMMM').format(_selected);
    Widget big(String text) => Text(
      text,
      style: AppTextStyles.heading(
        fontSize: 26,
        height: 1.15,
      ).copyWith(color: context.inkColor),
    );
    final lines = <Widget>[];
    if (s == null) {
      lines.add(big(widget.without));
    } else {
      final day = PartnerDay.of(s, widget.today);
      final on = [
        for (final e in events)
          if (e.on(_selected)) e,
      ];
      final isToday = DateUtils.isSameDay(_selected, widget.today);
      final period = on
          .where((e) => e.kind == SharedEventKind.period && !e.estimated)
          .firstOrNull;
      if (period != null) {
        lines.add(
          big(
            'Period, day ${calendarDaysBetween(period.start, _selected) + 1}',
          ),
        );
      } else if (isToday && day.noEstimate) {
        lines.add(big(PartnerDay.noEstimateText));
      } else if (isToday && day.cycleDay != null) {
        lines.add(big('Day ${day.cycleDay}'));
      }
      for (final e in on) {
        if (!e.estimated) continue;
        lines
          ..add(PartnerText(e.title, size: 16, strong: true))
          ..add(
            PartnerText.muted(
              e.kind == SharedEventKind.fertile ||
                      e.kind == SharedEventKind.ovulation
                  ? 'An estimate. Not reliable for contraception.'
                  : 'An estimate from past cycles',
            ),
          );
      }
      if (isToday && on.isEmpty) {
        if (PartnerPeriodOutlook.of(s, widget.today) case final next?) {
          lines
            ..add(
              PartnerText('Next period ${next.dates}', size: 16, strong: true),
            )
            ..add(const PartnerText.muted('An estimate from past cycles'));
        }
      }
    }
    return Semantics(
      container: true,
      liveRegion: true,
      child: AppCard(
        key: const ValueKey('partner-calendar-day'),
        borderRadius: BorderRadius.circular(30),
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PartnerText.muted(title, size: 15),
            for (final line in lines) ...[const SizedBox(height: 3), line],
          ],
        ),
      ),
    );
  }
}

enum _Mark { none, recorded, estimated }

class _MarkColours {
  const _MarkColours({
    required this.recorded,
    required this.estimate,
    required this.edge,
    required this.today,
    required this.pms,
    required this.fertile,
  });

  static _MarkColours of(BuildContext context) => context.isDark
      ? const _MarkColours(
          recorded: Color(0xFFB84A68),
          estimate: Color(0xFF5C3A47),
          edge: Color(0xFFEE8BA0),
          today: Color(0xFFFFD3DD),
          pms: Color(0xFFBDA4E8),
          fertile: Color(0xFF9CC592),
        )
      : const _MarkColours(
          recorded: Color(0xFFB84A68),
          estimate: Color(0xFFFBE4E9),
          edge: Color(0xFFB84A68),
          today: Color(0xFF793F58),
          pms: Color(0xFF8765C4),
          fertile: Color(0xFF55804B),
        );

  final Color recorded, estimate, edge, today, pms, fertile;
}

/// One day on the paper: its stretch of a run, and small marks of its own.
class _DayPainter extends CustomPainter {
  const _DayPainter({
    required this.mark,
    required this.opens,
    required this.closes,
    required this.bleedLeft,
    required this.bleedRight,
    required this.today,
    required this.selected,
    required this.pms,
    required this.fertile,
    required this.ovulation,
    required this.colours,
  });
  final _Mark mark;
  final bool opens, closes, bleedLeft, bleedRight;
  final bool today, selected, pms, fertile, ovulation;
  final _MarkColours colours;

  @override
  void paint(Canvas canvas, Size size) {
    final h = math.min(size.height - 6, 40.0);
    final top = (size.height - h) / 2;
    final round = Radius.circular(h / 2);
    if (mark != _Mark.none) {
      final box = RRect.fromLTRBAndCorners(
        opens ? 2 : (bleedLeft ? -4 : -.5),
        top,
        size.width + (closes ? -2 : (bleedRight ? 4 : .5)),
        top + h,
        topLeft: opens ? round : Radius.zero,
        bottomLeft: opens ? round : Radius.zero,
        topRight: closes ? round : Radius.zero,
        bottomRight: closes ? round : Radius.zero,
      );
      canvas.drawRRect(
        box,
        Paint()
          ..color = mark == _Mark.recorded
              ? colours.recorded
              : colours.estimate,
      );
      if (mark == _Mark.estimated) {
        // Dotted, because nobody knows.
        final edge = Path()..addRRect(box.deflate(1));
        final dot = Paint()..color = colours.edge;
        for (final metric in edge.computeMetrics()) {
          for (var at = 0.0; at < metric.length; at += 5) {
            final p = metric.getTangentForOffset(at)!.position;
            final open =
                (!opens && p.dx < 2) || (!closes && p.dx > size.width - 2);
            if (!open) canvas.drawCircle(p, 1, dot);
          }
        }
      }
    }
    final middle = size.center(Offset.zero);
    if (today || selected || ovulation) {
      canvas.drawCircle(
        middle,
        h / 2 - 1.5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = today ? 2.4 : 1.4
          ..color = today
              ? (mark == _Mark.recorded ? Colors.white : colours.today)
              : ovulation
              ? colours.pms
              : (mark == _Mark.recorded ? Colors.white : colours.today)
                    .withValues(alpha: .7),
      );
    }
    if (pms) {
      canvas.drawCircle(
        Offset(middle.dx, top + h - 3),
        2.4,
        Paint()..color = colours.pms,
      );
    }
    if (fertile) {
      final dot = Paint()..color = colours.fertile;
      for (var x = 3.0; x < size.width - 2; x += 5) {
        canvas.drawCircle(Offset(x, top + h - 1), 1.2, dot);
      }
    }
  }

  @override
  bool shouldRepaint(_DayPainter old) => true;
}

/// The wire that holds the leaves.
class _Rings extends CustomPainter {
  const _Rings({required this.dark});
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    const count = 14;
    for (var i = 0; i < count; i++) {
      final x = 20 + (size.width - 40) * i / (count - 1);
      canvas
        ..drawCircle(
          Offset(x, 17),
          3.2,
          Paint()..color = const Color(0x55201010),
        )
        ..drawRRect(
          RRect.fromLTRBR(x - 1.8, 1, x + 1.8, 18, const Radius.circular(2)),
          Paint()
            ..shader = const LinearGradient(
              colors: [Color(0xFFE9C88F), Color(0xFFA9743F)],
            ).createShader(Rect.fromLTRB(x - 1.8, 0, x + 1.8, 18)),
        );
    }
  }

  @override
  bool shouldRepaint(_Rings old) => old.dark != dark;
}

class _Legend extends StatelessWidget {
  const _Legend(this.kind, this.estimated, this.colours);
  const _Legend.today() : kind = null, estimated = false, colours = null;
  final SharedEventKind? kind;
  final bool estimated;
  final _MarkColours? colours;

  @override
  Widget build(BuildContext context) {
    final c = colours ?? _MarkColours.of(context);
    final period = kind == SharedEventKind.period;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: period ? 32 : 22,
          height: 20,
          child: CustomPaint(
            painter: _DayPainter(
              mark: !period
                  ? _Mark.none
                  : estimated
                  ? _Mark.estimated
                  : _Mark.recorded,
              opens: true,
              closes: true,
              bleedLeft: false,
              bleedRight: false,
              today: kind == null,
              selected: false,
              pms: kind == SharedEventKind.pms,
              fertile: kind == SharedEventKind.fertile,
              ovulation: kind == SharedEventKind.ovulation,
              colours: c,
            ),
          ),
        ),
        const SizedBox(width: 7),
        Flexible(
          child: Text(
            switch (kind) {
              null => 'Today',
              SharedEventKind.period => estimated ? 'Estimated' : 'Recorded',
              SharedEventKind.fertile => 'Fertile days, estimated',
              SharedEventKind.ovulation => 'Ovulation, estimated',
              SharedEventKind.pms => 'Days before a period, estimated',
            },
            style: AppTextStyles.body(
              fontSize: 14,
              height: 1.3,
            ).copyWith(color: context.inkColor),
          ),
        ),
      ],
    );
  }
}
