import 'package:intl/intl.dart';

import '../../../core/utils/calendar_day.dart';
import '../../pregnancy/domain/pregnancy_lists.dart';
import '../../tracking/domain/cycle_analytics.dart';
import '../../tracking/domain/cycle_models.dart';
import '../../tracking/domain/ovulation_signals.dart';

// Trying to conceive: what to show today, worked out from records only.
//
// Sources, read December 2026:
//  - NHS, planning your pregnancy; pregnancy vitamins and supplements
//  - NHS, doing a pregnancy test
//  - NHS, infertility (a year, sooner from 36); AAFP 2023 (6 months from 35)
//  - NHS, fertility in the menstrual cycle

const List<(String, String)> conceiveSources = [
  (
    'Planning your pregnancy (NHS)',
    'https://www.nhs.uk/pregnancy/trying-for-a-baby/planning-your-pregnancy/',
  ),
  (
    'Doing a pregnancy test (NHS)',
    'https://www.nhs.uk/pregnancy/trying-for-a-baby/doing-a-pregnancy-test/',
  ),
  ('Infertility (NHS)', 'https://www.nhs.uk/conditions/infertility/'),
];

const List<ListSuggestion> preconceptionChecklist = [
  ListSuggestion(
    'pre.folic',
    'Take folic acid',
    detail:
        'Usually 400 micrograms a day, ideally from 3 months before. Ask if '
        'you need a higher dose.',
  ),
  ListSuggestion('pre.vitaminD', 'Ask about vitamin D'),
  ListSuggestion(
    'pre.medicines',
    'Go over your medicines with a doctor',
    detail: 'Do not stop a prescribed medicine before you have asked.',
  ),
  ListSuggestion(
    'pre.conditions',
    'Talk about any health condition',
    detail: 'Such as diabetes, epilepsy, thyroid or blood pressure problems.',
  ),
  ListSuggestion(
    'pre.mmr',
    'Check your MMR vaccine is up to date',
    detail: 'It is given before pregnancy, not during.',
  ),
  ListSuggestion('pre.screening', 'Check if cervical screening is due'),
  ListSuggestion('pre.sti', 'Get tested for STIs if there is any chance'),
  ListSuggestion(
    'pre.smoking',
    'Get support to stop smoking',
    detail: 'For you and anyone you live with.',
  ),
  ListSuggestion('pre.alcohol', 'Avoid alcohol and recreational drugs'),
];

typedef FertileDays = ({DateTime start, DateTime end, DateTime ovulation});

/// The fertile window today is in, or the next one ahead. None while the
/// period is late (ovulation came later than estimated, or not at all) or
/// when no date can be estimated, as on Home's ring.
FertileDays? fertileDaysFrom(CyclePrediction? prediction, DateTime today) {
  if (prediction == null ||
      prediction.isTimingUnknown ||
      prediction.isLate) {
    return null;
  }
  if (!prediction.fertileWindowEnd.isBefore(today)) {
    return (
      start: prediction.fertileWindowStart,
      end: prediction.fertileWindowEnd,
      ovulation: prediction.ovulationDate,
    );
  }
  for (final cycle in prediction.upcomingCycles) {
    if (cycle.fertileWindowEnd.isBefore(today)) continue;
    return (
      start: cycle.fertileWindowStart,
      end: cycle.fertileWindowEnd,
      ovulation: cycle.ovulationDate,
    );
  }
  return null;
}

/// The six most likely days inside [days].
({DateTime start, DateTime end}) mostLikelyFertile(
  CyclePrediction prediction,
  FertileDays days,
) {
  final start = prediction.likelyFertileStart;
  final end = prediction.likelyFertileEnd;
  return days.start == prediction.fertileWindowStart &&
          start != null &&
          end != null
      ? (start: start, end: end)
      : (start: addCalendarDays(days.ovulation, -5), end: days.ovulation);
}

String _day(DateTime d) => DateFormat.MMMd().format(d);

String dayRange(DateTime a, DateTime b) => '${_day(a)} to ${_day(b)}';

/// Where today sits against the most [likely] days and the wider window.
String fertileStatus(
  FertileDays days,
  DateTime today, {
  ({DateTime start, DateTime end})? likely,
}) {
  if (likely != null && !today.isBefore(days.start)) {
    if (today.isBefore(likely.start) || today.isAfter(likely.end)) {
      return 'You could be fertile today too.';
    }
  }
  final until = calendarDaysBetween(today, likely?.start ?? days.start);
  if (until > 1) return 'They start in $until days.';
  if (until == 1) return 'They start tomorrow.';
  return 'Today is one of them.';
}

/// When ovulation tests become worth starting: a few days before the surge.
DateTime lhTestingStart(FertileDays days) =>
    addCalendarDays(days.ovulation, -5);

/// Latest period start on or before [today].
DateTime? currentCycleStart(List<CycleEvent> periods, DateTime today) {
  DateTime? latest;
  for (final p in periods) {
    final start = calendarDay(p.startDate);
    if (start.isAfter(today)) continue;
    if (latest == null || start.isAfter(latest)) latest = start;
  }
  return latest;
}

/// The day of a positive pregnancy test logged in this cycle, if any.
DateTime? positiveTestDay({
  required List<CycleEvent> periods,
  required List<DailyLog> logs,
  required DateTime today,
}) {
  final start = currentCycleStart(periods, today);
  DateTime? found;
  for (final log in logs) {
    final day = calendarDay(log.date);
    if (log.pregnancyTest != 'Positive' || day.isAfter(today)) continue;
    if (calendarDaysBetween(day, today) > 60) continue;
    if (start != null && !day.isAfter(start)) continue;
    if (found == null || day.isAfter(found)) found = day;
  }
  return found;
}

/// The positive test of this cycle that still leads Home, the dashboard and
/// the stories: [positiveTestDay], unless that same test was put away with
/// "Not now" ([dismissed]). An older test put away does not hide a new one.
DateTime? openPositiveTest({
  required List<CycleEvent> periods,
  required List<DailyLog> logs,
  required DateTime today,
  DateTime? dismissed,
}) {
  final positive = positiveTestDay(periods: periods, logs: logs, today: today);
  if (positive == null) return null;
  if (dismissed != null && calendarDaysBetween(dismissed, positive) == 0) {
    return null;
  }
  return positive;
}

/// When a pregnancy test tells you something, one idea per line.
List<String> pregnancyTestAdvice({
  required CyclePrediction? prediction,
  required List<DailyLog> logs,
  required DateTime today,
}) {
  const unsure =
      'If you are not sure when your period is due, test at least 21 days '
      'after sex without contraception.';
  if (prediction == null) return const [unsure];
  final due = calendarDay(prediction.nextPeriodStart);
  if (today.isBefore(due)) {
    return [
      'Most pregnancy tests are reliable from the first day of a missed '
          'period, around '
          '${_day(due)}.',
      if (prediction.periodRangeDays >= 4 || prediction.isIrregular) unsure,
    ];
  }
  final negatives = logs
      .where(
        (l) =>
            l.pregnancyTest == 'Negative' &&
            !calendarDay(l.date).isBefore(due) &&
            !calendarDay(l.date).isAfter(today),
      )
      .length;
  return [
    'Your period was estimated for ${_day(due)}. A pregnancy test '
        'can tell you something now.',
    if (negatives == 0)
      'A negative can still change. If your period does not come, test again '
          'in a few days.'
    else if (negatives == 1)
      'You logged a negative test. If your period still has not come in a few '
          'days, test again.'
    else
      'You logged more than one negative test. If your period still does not '
          'come, talk to a doctor.',
  ];
}

class SeekHelpAdvice {
  const SeekHelpAdvice({required this.lines, required this.isTime});
  final List<String> lines;

  /// The usual time to ask for help has passed.
  final bool isTime;
}

SeekHelpAdvice seekHelpAdvice({
  required int? birthYear,
  required DateTime? tryingSince,
  required DateTime today,
}) {
  final age = birthYear == null ? null : today.year - birthYear;
  final older = age != null && age >= 35;
  final months = tryingSince == null
      ? null
      : (today.year - tryingSince.year) * 12 +
            today.month -
            tryingSince.month -
            (today.day < tryingSince.day ? 1 : 0);
  final isTime = months != null && months >= (older ? 6 : 12);
  return SeekHelpAdvice(
    isTime: isTime,
    lines: [
      if (isTime)
        'You have been trying for about $months months. This is a good time '
            'to talk to a doctor.'
      else if (older)
        'From age 35, US advice is to ask for help after 6 months of trying. '
            'The NHS says to go sooner than a year from 36.'
      else if (age == null)
        'It is usual to see a doctor after a year of trying, or after 6 '
            'months if you are 35 or over.'
      else
        'It is usual to see a doctor after a year of trying.',
      'Go sooner if your periods are irregular or absent, or if you or your '
          'partner have a condition that affects fertility.',
    ],
  );
}

/// One cycle day of the combined chart.
class ConceiveChartDay {
  const ConceiveChartDay({
    required this.cycleDay,
    required this.date,
    this.celsius,
    this.usualConditions = false,
    this.lh,
    this.mucus,
    this.sex = false,
  });

  final int cycleDay;
  final DateTime date;
  final double? celsius;

  /// False for a reading with a disturbance, or none noted: drawn hollow.
  final bool usualConditions;
  final String? lh;
  final String? mucus;
  final bool sex;

  bool get isEmpty => celsius == null && lh == null && mucus == null && !sex;

  String get summary => [
    if (celsius != null) '${celsius!.toStringAsFixed(2)} °C',
    if (lh != null) 'LH ${lh!.toLowerCase()}',
    if (mucus != null) '${mucus!.toLowerCase()} mucus',
    if (sex) 'sex',
  ].join(', ');
}

/// Temperature, LH, mucus and sex for the cycle in progress.
class ConceiveChart {
  const ConceiveChart({
    required this.start,
    required this.length,
    required this.days,
    this.coverline,
    this.fertile,
  });

  final DateTime start;
  final int length;

  /// Days with something recorded, oldest first.
  final List<ConceiveChartDay> days;

  /// From the app's existing temperature analysis; null until a rise shows.
  final double? coverline;

  /// Estimated fertile cycle days, first and last.
  final (int, int)? fertile;

  bool get isEmpty => days.isEmpty;

  static ConceiveChart? from({
    required CycleAnalytics analytics,
    required CyclePrediction? prediction,
    required bool showFertility,
    required DateTime today,
  }) {
    final start = currentCycleStart(analytics.periods, today);
    if (start == null) return null;
    int cycleDay(DateTime d) => calendarDaysBetween(start, d) + 1;
    final days = <ConceiveChartDay>[];
    for (final log in analytics.logs) {
      final date = calendarDay(log.date);
      if (date.isBefore(start) || date.isAfter(today)) continue;
      final day = ConceiveChartDay(
        cycleDay: cycleDay(date),
        date: date,
        celsius: log.temperatureCelsius,
        usualConditions: isUndisturbedReading(log),
        lh: log.ovulationTest == 'Not taken' ? null : log.ovulationTest,
        mucus: log.cervicalMucus,
        sex: log.intimacy == 'Partnered',
      );
      if (!day.isEmpty) days.add(day);
    }
    days.sort((a, b) => a.cycleDay.compareTo(b.cycleDay));
    final todayDay = cycleDay(today);
    final expected = prediction?.expectedCurrentCycleLength ?? 28;
    final length = todayDay > expected ? todayDay : expected;
    (int, int)? fertile;
    if (showFertility &&
        prediction != null &&
        !prediction.isTimingUnknown &&
        !prediction.isLate) {
      final first = cycleDay(prediction.fertileWindowStart);
      final last = cycleDay(prediction.fertileWindowEnd);
      if (last >= 1 && first <= length) {
        fertile = (first < 1 ? 1 : first, last > length ? length : last);
      }
    }
    return ConceiveChart(
      start: start,
      length: length,
      days: days,
      coverline: analytics.temperatureAnalysis(reference: today).coverline,
      fertile: fertile,
    );
  }
}
