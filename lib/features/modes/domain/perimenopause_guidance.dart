import '../../../core/utils/calendar_day.dart';
import '../../tracking/domain/cycle_models.dart';
import '../../tracking/domain/cycle_samples.dart';

// Perimenopause observations, in plain words and from records only.
//
// The 7-day difference and 60-day gap follow the STRAW+10 paper
// (https://pmc.ncbi.nlm.nih.gov/articles/PMC3340903/). No stage is named and
// no symptom scale is used. Bleeding after 12 months, and menopause before
// 45: NHS menopause, post-menopausal bleeding and early menopause pages, read
// December 2026.

const List<(String, String)> perimenopauseSources = [
  (
    'Menopause symptoms (NHS)',
    'https://www.nhs.uk/conditions/menopause/symptoms/',
  ),
  (
    'Bleeding after menopause (NHS)',
    'https://www.nhs.uk/conditions/post-menopausal-bleeding/',
  ),
  (
    'Early menopause (NHS)',
    'https://www.nhs.uk/conditions/early-menopause/',
  ),
];

/// Whole months from [from] to [to].
int wholeMonthsBetween(DateTime from, DateTime to) {
  final months = (to.year - from.year) * 12 + to.month - from.month;
  final lastDay = DateTime(to.year, to.month + 1, 0).day;
  // The 31st has "come round" on the last day of a shorter month.
  final reached = to.day >= from.day || to.day == lastDay;
  return reached ? months : months - 1;
}

/// Every recorded bleeding day up to [today], oldest first.
List<DateTime> bleedingDays({
  required List<CycleEvent> periods,
  required List<DailyLog> logs,
  required DateTime today,
}) {
  final days = <DateTime>{
    for (final p in periods) ...[
      calendarDay(p.startDate),
      if (p.endDate != null) calendarDay(p.endDate!),
    ],
    for (final l in logs)
      if (l.flow != null && l.flow != FlowIntensity.none) calendarDay(l.date),
  }.where((d) => !d.isAfter(today)).toList()..sort();
  return days;
}

/// Months since the last recorded bleeding; null with no record.
int? monthsSinceBleeding(List<DateTime> bleeding, DateTime today) =>
    bleeding.isEmpty ? null : wholeMonthsBetween(bleeding.last, today);

/// The first bleeding day after a gap of 12 months or more, within the last
/// year. Any such bleeding needs checking.
DateTime? bleedingAfterTwelveMonths(List<DateTime> bleeding, DateTime today) {
  for (var i = bleeding.length - 1; i > 0; i--) {
    if (wholeMonthsBetween(bleeding[i], today) >= 12) break;
    if (wholeMonthsBetween(bleeding[i - 1], bleeding[i]) >= 12) {
      return bleeding[i];
    }
  }
  return null;
}

/// What the last cycles show, or nothing worth saying.
List<String> cycleChangeObservations({
  required List<CycleEvent> periods,
  required DateTime today,
}) {
  final samples = CycleSamples(periods, through: today);
  final recent = samples.completed
      .where((c) => !c.event.excludeFromPredictions)
      .take(10)
      .toList();
  final out = <String>[];
  if (recent.length >= 3) {
    var differences = 0;
    for (var i = 0; i + 1 < recent.length; i++) {
      // Only cycles that really followed each other can be compared.
      if (recent[i + 1].nextEvent.id != recent[i].event.id) continue;
      if ((recent[i].length - recent[i + 1].length).abs() >= 7) differences++;
    }
    if (differences >= 2) {
      out.add(
        'Cycles next to each other differed by 7 days or more $differences '
        'times in your last ${recent.length}.',
      );
    }
    final long = recent.where((c) => c.length >= 60).length;
    if (long > 0) {
      out.add(
        long == 1
            ? 'One of your last ${recent.length} cycles was 60 days or longer.'
            : '$long of your last ${recent.length} cycles were 60 days or '
                  'longer.',
      );
    }
    if (out.isEmpty) {
      out.add(
        'Your last ${recent.length} cycles were between '
        '${recent.map((c) => c.length).reduce((a, b) => a < b ? a : b)} and '
        '${recent.map((c) => c.length).reduce((a, b) => a > b ? a : b)} days.',
      );
    }
  }
  return out;
}

/// Changes before 45 deserve a conversation, because early menopause can need
/// treatment.
String? earlyChangeNote(int? birthYear, DateTime today) {
  if (birthYear == null) return null;
  final age = today.year - birthYear;
  if (age < 40) {
    return 'If your periods have stopped for 4 months or more before 40, see '
        'a doctor. Early menopause can need treatment.';
  }
  if (age < 45) {
    return 'Menopause before 45 is early. A doctor can check and talk through '
        'treatment.';
  }
  return null;
}
