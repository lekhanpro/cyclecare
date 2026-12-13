import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/cycle_story.dart';
import 'package:flutter_test/flutter_test.dart';

// Fixed reference well before the test machine's clock, so analytics that
// look at "now" see every record.
final _reference = DateTime(2026, 6, 30);

CycleEvent _period(
  String id,
  DateTime start, {
  DateTime? end,
  bool excluded = false,
}) => CycleEvent(
  id: id,
  startDate: start,
  endDate: end,
  excludeFromPredictions: excluded,
);

final _periods = [
  // Starts before the window: its cycle is not part of this year.
  _period('p0', DateTime(2025, 5, 1), end: DateTime(2025, 5, 5)),
  _period('p1', DateTime(2025, 7, 5), end: DateTime(2025, 7, 9)), // 28
  _period('p2', DateTime(2025, 8, 2), end: DateTime(2025, 8, 6)), // 28
  _period('p3', DateTime(2025, 8, 30), end: DateTime(2025, 9, 2)), // 30
  _period(
    'p4',
    DateTime(2025, 9, 29),
    end: DateTime(2025, 10, 5),
    excluded: true,
  ), // 28, excluded by the person
  _period('p5', DateTime(2025, 10, 27), end: DateTime(2025, 10, 31)), // 30
  _period('p6', DateTime(2025, 11, 26)), // still in progress
  // After the reference date: ignored.
  _period('p7', DateTime(2026, 7, 10), end: DateTime(2026, 7, 14)),
];

final _logs = [
  // The day before the window opens: ignored.
  DailyLog(
    date: DateTime(2025, 6, 30),
    symptoms: const ['Acne', 'Nausea'],
    moods: const ['Sad'],
  ),
  DailyLog(
    date: DateTime(2025, 7, 5),
    flow: FlowIntensity.heavy,
    symptoms: const ['Cramps', 'Headache'],
    moods: const ['Calm', 'Tired'],
  ),
  DailyLog(
    date: DateTime(2025, 7, 6),
    flow: FlowIntensity.heavy,
    symptoms: const ['Cramps', 'Headache'],
    moods: const ['Tired'],
  ),
  DailyLog(
    date: DateTime(2025, 7, 7),
    flow: FlowIntensity.medium,
    symptoms: const ['Cramps', 'Bloating'],
    mood: 'Calm',
  ),
  DailyLog(
    date: DateTime(2025, 7, 8),
    flow: FlowIntensity.light,
    symptoms: const ['Cramps'],
  ),
  // An entry with nothing recorded does not extend a streak.
  DailyLog(date: DateTime(2025, 7, 9)),
  DailyLog(
    date: DateTime(2025, 8, 1),
    flow: FlowIntensity.none,
    symptoms: const ['Headache', 'Bloating'],
  ),
  DailyLog(
    date: DateTime(2025, 8, 2),
    flow: FlowIntensity.heavy,
    moods: const ['Calm', 'Happy'],
  ),
  DailyLog(date: DateTime(2025, 8, 3), notes: 'ok'),
  DailyLog(date: DateTime(2026, 6, 28), symptoms: const ['Acne']),
  DailyLog(date: DateTime(2026, 6, 29), painLevel: 0),
  DailyLog(date: DateTime(2026, 6, 30), waterMl: 1500),
  // After the reference date: ignored.
  DailyLog(
    date: DateTime(2026, 7, 1),
    flow: FlowIntensity.spotting,
    symptoms: const ['Acne'],
    mood: 'Happy',
  ),
];

CycleStory _story({
  List<CycleEvent>? periods,
  List<DailyLog>? logs,
  DateTime? reference,
  int months = 12,
}) => buildCycleStory(
  periods: periods ?? _periods,
  logs: logs ?? _logs,
  reference: reference ?? _reference,
  months: months,
);

void main() {
  group('window', () {
    test('covers the 12 months ending on the reference date', () {
      final story = _story();
      expect(story.from, DateTime(2025, 7, 1));
      expect(story.to, DateTime(2026, 6, 30));
      expect(story.months, 12);
    });

    test('clamps to the shorter month', () {
      final leap = _story(reference: DateTime(2028, 2, 29));
      expect(leap.from, DateTime(2027, 3, 1));
      final march = _story(reference: DateTime(2026, 3, 31), months: 1);
      expect(march.from, DateTime(2026, 3, 1));
    });

    test('a zero-month window is an error', () {
      expect(() => _story(months: 0), throwsArgumentError);
    });
  });

  group('cycles', () {
    test('counts completed cycles that began in the window', () {
      final story = _story();
      // p1, p2, p3 and p5 count; p4 is excluded; p6 is still in progress.
      expect(story.cyclesRecorded, 4);
      expect(story.cyclesExcluded, 1);
      expect(story.periodsStarted, 6);
    });

    test('averages honour prediction exclusions', () {
      final story = _story();
      expect(story.averageCycleLength, closeTo(29.0, 1e-9));
      // 5, 5, 4 and 5 days; the excluded period and the open one are left out.
      expect(story.periodLengthSamples, 4);
      expect(story.averagePeriodLength, closeTo(4.75, 1e-9));
    });

    test('averages are null with too few samples', () {
      final story = _story(
        periods: [
          _period('a', DateTime(2026, 3, 1), end: DateTime(2026, 3, 5)),
          _period('b', DateTime(2026, 3, 29), end: DateTime(2026, 4, 2)),
          _period('c', DateTime(2026, 4, 26)),
        ],
      );
      expect(story.cyclesRecorded, 2);
      expect(CycleStory.minSamples, greaterThan(2));
      expect(story.averageCycleLength, isNull);
      expect(story.periodLengthSamples, 2);
      expect(story.averagePeriodLength, isNull);
    });

    test('a duplicated start date counts as one period', () {
      final story = _story(
        periods: [
          ..._periods,
          _period('dup', DateTime(2025, 7, 5), end: DateTime(2025, 7, 9)),
        ],
      );
      expect(story.periodsStarted, 6);
      expect(story.periodLengthSamples, 4);
    });
  });

  group('daily logs', () {
    test('top three symptoms by days logged', () {
      final story = _story();
      expect(story.topSymptoms, [
        (symptom: 'Cramps', count: 4),
        (symptom: 'Headache', count: 3),
        (symptom: 'Bloating', count: 2),
      ]);
      expect(story.symptomDays, 6);
    });

    test('top moods count every mood of a multi-mood day', () {
      final story = _story();
      expect(story.topMoods, [
        (mood: 'Calm', count: 3),
        (mood: 'Tired', count: 2),
        (mood: 'Happy', count: 1),
      ]);
      expect(story.moodDays, 4);
    });

    test('logged days and the longest streak', () {
      final story = _story();
      expect(story.loggedDays, 10);
      expect(story.longestStreak, 4);
      expect(story.longestStreakStart, DateTime(2025, 7, 5));
    });

    test('most common flow ignores explicit none', () {
      final story = _story();
      expect(story.mostCommonFlow, FlowIntensity.heavy);
      expect(story.mostCommonFlowDays, 3);
      expect(story.flowDays, 5);
    });

    test('a flow tie picks the lighter flow', () {
      final story = _story(
        logs: [
          DailyLog(date: DateTime(2026, 6, 1), flow: FlowIntensity.heavy),
          DailyLog(date: DateTime(2026, 6, 2), flow: FlowIntensity.light),
        ],
      );
      expect(story.mostCommonFlow, FlowIntensity.light);
      expect(story.mostCommonFlowDays, 1);
    });

    test('the last log of a date wins', () {
      final story = _story(
        periods: const [],
        logs: [
          DailyLog(date: DateTime(2026, 6, 1), moods: const ['Sad']),
          DailyLog(date: DateTime(2026, 6, 1, 18), moods: const ['Calm']),
        ],
      );
      expect(story.topMoods, [(mood: 'Calm', count: 1)]);
      expect(story.loggedDays, 1);
    });

    test('a legacy single mood counts', () {
      final legacy = DailyLog.fromJson({
        'date': '2026-06-01T00:00:00.000',
        'mood': 'Tense',
      });
      final story = _story(periods: const [], logs: [legacy]);
      expect(story.topMoods, [(mood: 'Tense', count: 1)]);
    });
  });

  test('no records is an empty story', () {
    final story = _story(periods: const [], logs: const []);
    expect(story.hasData, isFalse);
    expect(story.periodsStarted, 0);
    expect(story.cyclesRecorded, 0);
    expect(story.averageCycleLength, isNull);
    expect(story.averagePeriodLength, isNull);
    expect(story.topSymptoms, isEmpty);
    expect(story.topMoods, isEmpty);
    expect(story.loggedDays, 0);
    expect(story.longestStreak, 0);
    expect(story.longestStreakStart, isNull);
    expect(story.mostCommonFlow, isNull);
    expect(story.flowDays, 0);
  });

  test('the full record set has data', () {
    expect(_story().hasData, isTrue);
  });
}
