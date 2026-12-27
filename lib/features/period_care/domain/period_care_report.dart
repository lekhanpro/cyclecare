import '../../../core/utils/calendar_day.dart';
import '../../tracking/domain/cycle_models.dart';
import '../../tracking/domain/cycle_report.dart';
import 'heaviness.dart';
import 'pain_map.dart';
import 'product_wear.dart';

/// What period care adds to a doctor's report: a short table of how heavy each
/// period was, and one picture of where it hurt. Empty where nothing was kept.
List<ReportSection> periodCareSections({
  required DateTime start,
  required DateTime end,
  required DateTime today,
  Iterable<CycleEvent> periods = const [],
  Iterable<ProductWear> wears = const [],
  Iterable<PainMapDay> painDays = const [],
}) {
  bool inRange(DateTime day) {
    final d = calendarDay(day);
    return !d.isBefore(calendarDay(start)) && !d.isAfter(calendarDay(end));
  }

  final finished = [
    for (final entry in finishedPeriods(periods, wears, today: today))
      if (inRange(entry.period.startDate)) entry,
  ];
  final hurt = PainMapSummary.of(painDays.where((d) => inRange(d.day)));
  String days(int n) => '$n ${n == 1 ? 'day' : 'days'}';
  return [
    if (finished.isNotEmpty)
      ReportSection('Period products', [
        ReportTable(
          const [
            'Started',
            'Changes',
            'Soaked',
            'Leaks',
            'Large clots',
            'Chart',
          ],
          [
            for (final (:period, :heaviness) in finished)
              [
                reportDay(period.startDate),
                '${heaviness.changes}',
                // Not said is left empty. It is never a nought.
                heaviness.judged == 0
                    ? ''
                    : '${heaviness.soaked}'
                          '${heaviness.quickly > 0 ? ' (${heaviness.quickly} within 2 hours)' : ''}',
                heaviness.leaks == 0 ? '' : '${heaviness.leaks}',
                heaviness.largeClots == 0 ? '' : '${heaviness.largeClots}',
                [
                  if (heaviness.points != null) '${heaviness.points}',
                  if (heaviness.ml > 0) '${heaviness.ml} ml',
                ].join(', '),
              ],
          ],
        ),
        const ReportLines([
          'Chart: pictorial blood loss assessment chart (Higham 1990), pads and '
              'tampons only, judged by eye. 100 or more went with over 80 ml in '
              'that study; later studies put the line between 50 and 185. '
              'Changes without a fullness are not counted.',
        ]),
      ]),
    if (hurt.days > 0)
      ReportSection('Where it hurt', [
        ReportBodyMap(hurt.levels),
        ReportLines([
          'Marked on ${days(hurt.days)}. More rings mean more of those days.',
          [
            for (final entry in hurt.places.take(6))
              '${entry.place.label}: ${days(entry.days)}, '
                  '${painStrengthLabel(entry.strength.round()).toLowerCase()} on '
                  'average',
          ].join('. '),
          if (hurt.kinds.isNotEmpty)
            'Kind of pain: ${[for (final e in hurt.kinds.entries) '${e.key.label.toLowerCase()} (${days(e.value)})'].join(', ')}.',
        ]),
      ]),
  ];
}
