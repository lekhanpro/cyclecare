import '../../../core/utils/calendar_day.dart';
import '../../tracking/domain/cycle_models.dart';
import '../../tracking/domain/cycle_story.dart';
import 'pattern_items.dart' show isCatalogueSymptom;

// ─────────────────────────────────────────────────────────────────────────────
// "Your year": the pages of a short story about twelve months of records
//
// Pure Dart. The counts come from buildCycleStory; this file only decides
// which pages there are and what each says. No grades, no comparison with
// anybody else, no streaks. In pregnancy and after a pregnancy ends nothing
// about cycles or periods is said, and after a loss nothing is cheerful.
// With "Hide private" on, tags the person wrote are left out; notes never
// appear at all.
// ─────────────────────────────────────────────────────────────────────────────

enum YearPageKind { cover, days, cycles, length, mood, symptom, garden, close }

/// One page: a heading, a line or two, and what its picture is drawn from.
class YearPage {
  const YearPage({
    required this.kind,
    required this.title,
    required this.body,
    this.labels = const [],
  });

  final YearPageKind kind;
  final String title;
  final String body;

  /// Moods or symptoms with their day counts, for the mood and symptom
  /// pages. Empty elsewhere.
  final List<({String label, int count})> labels;

  /// True when the picture itself shows something recorded (which moods,
  /// which symptoms), so sharing leaves it out unless the person adds it.
  bool get pictureShowsRecords =>
      kind == YearPageKind.mood || kind == YearPageKind.symptom;
}

/// One day of the year, for the garden and the dots.
class YearDay {
  const YearDay({
    required this.date,
    required this.logged,
    this.period = false,
    this.mood = false,
    this.symptom = false,
  });

  final DateTime date;
  final bool logged;
  final bool period;
  final bool mood;
  final bool symptom;
}

class YearStory {
  const YearStory({
    required this.story,
    required this.pages,
    required this.days,
    required this.monthDays,
    required this.cycleLengths,
  });

  final CycleStory story;
  final List<YearPage> pages;

  /// Every day of the window, first to last.
  final List<YearDay> days;

  /// Logged days in each calendar month the window touches, oldest first.
  final List<int> monthDays;

  /// Lengths of the finished cycles counted in the story, oldest first.
  /// Empty when cycles are quiet.
  final List<int> cycleLengths;

  bool get hasData => story.hasData;
}

String _plural(int n, String one, [String? many]) =>
    '$n ${n == 1 ? one : (many ?? '${one}s')}';

String _lower(String s) => s.isEmpty ? s : s[0].toLowerCase() + s.substring(1);

/// Builds the story for the twelve months ending on [today].
///
/// [quiet] is true in pregnancy and after a pregnancy ends, until periods
/// return: no cycle pages and no period days in the pictures. [afterLoss]
/// keeps every word plain, with nothing to celebrate.
YearStory buildYearStory({
  required List<CycleEvent> periods,
  required List<DailyLog> logs,
  required CyclePreferences preferences,
  required DateTime today,
  bool hidePrivate = true,
  bool quiet = false,
  bool afterLoss = false,
}) {
  final shown = [
    for (final log in logs)
      hidePrivate
          ? log.copyWith(
              symptoms: [
                for (final s in log.symptoms)
                  if (isCatalogueSymptom(s)) s,
              ],
            )
          : log,
  ];
  final story = buildCycleStory(
    periods: periods,
    logs: shown,
    preferences: preferences,
    reference: today,
  );

  // ── Days ──────────────────────────────────────────────────────────────────
  final byDay = <DateTime, DailyLog>{
    for (final log in shown) calendarDay(log.date): log,
  };
  final periodDays = <DateTime>{};
  if (!quiet) {
    for (final p in periods) {
      final start = calendarDay(p.startDate);
      final end = p.endDate == null ? start : calendarDay(p.endDate!);
      final span = calendarDaysBetween(start, end).clamp(0, 13);
      for (var i = 0; i <= span; i++) {
        periodDays.add(addCalendarDays(start, i));
      }
    }
  }
  final days = <YearDay>[];
  // Twelve months from a mid-month day touch thirteen calendar months.
  final monthDays = List<int>.filled(
    (story.to.year - story.from.year) * 12 +
        story.to.month -
        story.from.month +
        1,
    0,
  );
  for (final date in calendarDayRange(story.from, story.to)) {
    final log = byDay[date];
    final logged = log?.hasObservations ?? false;
    final flow = log?.flow;
    final bled =
        !quiet &&
        (periodDays.contains(date) ||
            (flow != null && flow != FlowIntensity.none));
    days.add(
      YearDay(
        date: date,
        logged: logged,
        period: bled,
        mood: logged && log!.moods.isNotEmpty,
        symptom: logged && log!.symptoms.any((s) => s != 'None'),
      ),
    );
    if (logged) {
      final month =
          (date.year - story.from.year) * 12 + date.month - story.from.month;
      if (month >= 0 && month < monthDays.length) monthDays[month]++;
    }
  }

  // ── Cycle lengths, for the drawing ────────────────────────────────────────
  final starts = [
    for (final p in periods)
      if (!p.excludeFromPredictions) calendarDay(p.startDate),
  ]..sort();
  final lengths = <int>[];
  if (!quiet) {
    for (var i = 0; i + 1 < starts.length; i++) {
      if (starts[i].isBefore(story.from) || starts[i].isAfter(story.to)) {
        continue;
      }
      final length = calendarDaysBetween(starts[i], starts[i + 1]);
      if (length >= 15 && length <= 90) lengths.add(length);
    }
  }

  // ── Pages ─────────────────────────────────────────────────────────────────
  final pages = <YearPage>[
    YearPage(
      kind: YearPageKind.cover,
      title: 'Your year',
      body: afterLoss
          ? 'A quiet look back at what you recorded over twelve months.'
          : 'Twelve months of what you recorded, drawn as a sky.',
    ),
    YearPage(
      kind: YearPageKind.days,
      title: '${_plural(story.loggedDays, 'day')} logged',
      body: story.loggedDays == 0
          ? 'Nothing was logged in these twelve months, and that is fine.'
          : 'Each dot is a day you wrote something down, from '
                '${_monthName(story.from)} to ${_monthName(story.to)}.',
    ),
    if (!quiet && story.periodsStarted > 0)
      YearPage(
        kind: YearPageKind.cycles,
        title: story.cyclesRecorded > 0
            ? _plural(story.cyclesRecorded, 'cycle')
            : _plural(story.periodsStarted, 'period'),
        body: story.cyclesRecorded > 0
            ? '${_plural(story.periodsStarted, 'period')} began, and '
                  '${_plural(story.cyclesRecorded, 'cycle')} ran from one '
                  'to the next.'
            : '${_plural(story.periodsStarted, 'period')} began. A cycle '
                  'is counted once the next one begins.',
      ),
    if (!quiet)
      if (story.averageCycleLength case final average?)
        YearPage(
          kind: YearPageKind.length,
          title: 'Usually about ${average.round()} days',
          body:
              'From ${_plural(story.cyclesRecorded, 'finished cycle')}. Each '
              'line is one of them, from the first day of one period to the '
              'next.',
        ),
    YearPage(
      kind: YearPageKind.mood,
      title: story.topMoods.isEmpty
          ? 'Moods'
          : 'Most often ${_lower(story.topMoods.first.mood)}',
      body: story.topMoods.isEmpty
          ? 'No moods were logged this year.'
          : 'Your most logged moods, out of ${_plural(story.moodDays, 'day')} '
                'with a mood.',
      labels: [for (final m in story.topMoods) (label: m.mood, count: m.count)],
    ),
    YearPage(
      kind: YearPageKind.symptom,
      title: story.topSymptoms.isEmpty
          ? 'Symptoms'
          : 'Most often ${_lower(story.topSymptoms.first.symptom)}',
      body: story.topSymptoms.isEmpty
          ? 'No symptoms were logged this year.'
          : 'Your most logged symptoms, out of '
                '${_plural(story.symptomDays, 'day')} with a symptom.',
      labels: [
        for (final s in story.topSymptoms) (label: s.symptom, count: s.count),
      ],
    ),
    YearPage(
      kind: YearPageKind.garden,
      title: 'Your year as a garden',
      body: quiet
          ? 'A flower for every day you logged.'
          : 'A flower for every day you logged. Rose flowers are period '
                'days.',
    ),
    const YearPage(
      kind: YearPageKind.close,
      title: 'Yours alone',
      body:
          'Everything here was worked out on this phone, from your own '
          'records. Nothing was sent anywhere.',
    ),
  ];

  return YearStory(
    story: story,
    pages: pages,
    days: days,
    monthDays: monthDays,
    cycleLengths: lengths,
  );
}

const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

String _monthName(DateTime d) => '${_months[d.month - 1]} ${d.year}';
