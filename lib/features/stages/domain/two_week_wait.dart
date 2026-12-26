import '../../../core/utils/calendar_day.dart';
import '../../tracking/domain/cycle_models.dart';

// The days between ovulation and a period, when trying to conceive.
//
// What is known, in our own words:
//  - A fertilised egg implants about 6 to 12 days after ovulation, most often
//    8 to 10 (Wilcox, Baird and Weinberg, NEJM 1999;340:1796-9). Before that
//    no test can show a pregnancy.
//  - Most tests are reliable from the first day of a missed period, or from
//    21 days after sex without contraception when that day is not known. A
//    negative early on can still change (NHS, Doing a pregnancy test).
//  - Early pregnancy and a period on its way can feel the same (NHS, Signs
//    and symptoms of pregnancy), so this page never reads symptoms.
//  - Pain low on one side, unusual bleeding or feeling faint need help at
//    once (NHS, Ectopic pregnancy).
//  - Keep taking folic acid while trying (NHS, Planning your pregnancy).

const List<(String, String)> twoWeekWaitSources = [
  (
    'Doing a pregnancy test (NHS)',
    'https://www.nhs.uk/pregnancy/trying-for-a-baby/doing-a-pregnancy-test/',
  ),
  (
    'Signs and symptoms of pregnancy (NHS)',
    'https://www.nhs.uk/pregnancy/trying-for-a-baby/signs-and-symptoms-of-pregnancy/',
  ),
  (
    'Planning your pregnancy (NHS)',
    'https://www.nhs.uk/pregnancy/trying-for-a-baby/planning-your-pregnancy/',
  ),
  (
    'Ectopic pregnancy (NHS)',
    'https://www.nhs.uk/conditions/ectopic-pregnancy/',
  ),
  (
    'Timing of implantation (Wilcox et al., NEJM 1999)',
    'https://www.nejm.org/doi/full/10.1056/NEJM199906103402304',
  ),
];

const List<String> twoWeekWaitKnown = [
  'If an egg was fertilised, it settles into the womb about 6 to 12 days '
      'after ovulation. Before that, no test can show anything.',
  'Sore breasts, tiredness, cramps and moods come before a period too. They '
      'cannot tell you either way, so CycleCare does not read them.',
  'Keep taking folic acid. Everything else can carry on as usual.',
];

/// Where someone is in the wait. Every date is an estimate.
class TwoWeekWait {
  const TwoWeekWait({
    required this.ovulation,
    required this.periodDue,
    required this.fromSignal,
    this.rangeDays = 0,
  });

  /// Estimated ovulation.
  final DateTime ovulation;

  /// Estimated first day of the next period: the day a test becomes reliable.
  final DateTime periodDue;

  /// Dated from a logged test or temperature rise, not the calendar.
  final bool fromSignal;

  /// Give or take, in days, around [periodDue].
  final int rangeDays;

  /// Days since the estimated ovulation, from 1.
  int daysSince(DateTime today) => calendarDaysBetween(ovulation, today);

  /// Days until a test is reliable; 0 from that day on.
  int daysToTest(DateTime today) {
    final d = calendarDaysBetween(today, periodDue);
    return d < 0 ? 0 : d;
  }

  bool testReliableOn(DateTime today) => daysToTest(today) == 0;

  /// The wait, from the [prediction] the estimate policy allowed. Null when
  /// today is not after an estimated ovulation in this cycle, when timing is
  /// unknown, or when fertility estimates are not shown.
  static TwoWeekWait? from({
    required CyclePrediction? prediction,
    required DateTime today,
    required bool fertilityAllowed,
  }) {
    if (!fertilityAllowed || prediction == null || prediction.isTimingUnknown) {
      return null;
    }
    final day = calendarDay(today);
    final ovulation = calendarDay(prediction.ovulationDate);
    final due = calendarDay(prediction.nextPeriodStart);
    if (!day.isAfter(ovulation)) return null;
    // Two weeks past the due day, the wait is over either way.
    if (calendarDaysBetween(due, day) > 14) return null;
    return TwoWeekWait(
      ovulation: ovulation,
      periodDue: due,
      fromSignal: prediction.ovulationEvidenceDate != null,
      rangeDays: prediction.periodRangeDays,
    );
  }
}
