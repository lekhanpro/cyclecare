import 'package:cyclecare/features/health/domain/bleeding_summary.dart';
import 'package:cyclecare/features/health/domain/pain_entry.dart';
import 'package:cyclecare/features/health/domain/pain_history.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:flutter_test/flutter_test.dart';

PainEntry entry(
  int day,
  int severity, {
  List<String> locations = const [],
  List<ReliefUse> relief = const [],
  String? interference,
}) => PainEntry(
  id: '$day-$severity',
  date: DateTime(2026, 9, day, 14, 30),
  severity: severity,
  locations: locations,
  relief: relief,
  painInterference: interference,
);

void main() {
  test('the diary and the log on one day count once, at the higher level', () {
    final history = buildPainHistory(
      [
        entry(1, 6, locations: ['Lower abdomen']),
        entry(1, 4),
      ],
      [
        DailyLog(
          date: DateTime(2026, 9, 1),
          painLevel: 8,
          painLocations: const ['Lower belly'],
        ),
        DailyLog(date: DateTime(2026, 9, 2), painLevel: 0),
        DailyLog(date: DateTime(2026, 9, 3), waterMl: 500),
      ],
    );
    expect(history, hasLength(2));
    final first = history.last;
    expect(first.level, 8);
    expect(first.sourceLabel, 'Daily log and pain diary');
    // The diary's older name for the same place is not a second place.
    expect(first.locations, ['Lower belly']);

    final summary = PainSummary(history);
    expect(summary.painDays, 1);
    expect(summary.assessedDays, 2);
    expect(summary.average, 8);
  });

  test('the worst activity answer wins and not sure never counts as none', () {
    final day = buildPainHistory(
      [entry(1, 5, interference: 'Unable to do usual activities')],
      [DailyLog(date: DateTime(2026, 9, 1), painInterference: 'Not sure')],
    ).single;
    expect(day.interference, 'Unable to do usual activities');
    expect(
      buildPainHistory([], [
        DailyLog(date: DateTime(2026, 9, 1), painInterference: 'Not sure'),
      ]).single.interference,
      'Not sure',
    );
  });

  test('pain by cycle day averages records and skips unrecorded days', () {
    final periods = [
      CycleEvent(id: 'a', startDate: DateTime(2026, 9, 1)),
      CycleEvent(id: 'b', startDate: DateTime(2026, 9, 29)),
    ];
    final days = painByCycleDay(
      buildPainHistory(
        [entry(1, 6)],
        [
          DailyLog(date: DateTime(2026, 9, 29), painLevel: 2),
          DailyLog(date: DateTime(2026, 9, 3), painLevel: 0),
          // Before any period: no cycle day to give it.
          DailyLog(date: DateTime(2026, 8, 20), painLevel: 9),
        ],
      ),
      periods,
    );
    expect(days.map((d) => d.cycleDay), [1, 3]);
    expect(days.first.levels..sort(), [2, 6]);
    expect(days.first.average, 4);
    expect(days.last.average, 0);
  });

  test('relief is a count of lower ratings, never a verdict', () {
    ReliefUse heat(int before, int? after) =>
        ReliefUse(remedy: 'Heat', before: before, after: after);
    final summary = summariseRelief([
      for (final (day, after) in const [
        (1, 3),
        (2, 3),
        (3, 2),
        (4, 4),
        (5, 0),
        (6, 6),
        (7, null),
      ])
        entry(day, 6, relief: [heat(6, after)]),
    ]).single;
    expect(summary.sentence, 'Heat: lower pain after 5 of 6 uses');
    expect(summary.unrated, 1);
    expect(
      const ReliefSummary('Rest', 0, 0, 2).sentence,
      'Rest: no ratings after use yet',
    );
  });

  test('entries from before relief and context still read', () {
    final old = PainEntry.fromJson({
      'id': 'x',
      'date': '2026-01-02T10:00:00.000',
      'severity': 5,
    });
    expect(old.relief, isEmpty);
    expect(old.contexts, isEmpty);
    expect(old.isValid, isTrue);
    expect(PainEntry.fromJson(old.toJson()).toJson(), old.toJson());
    // A row without a date must not be placed on today.
    expect(
      () => PainEntry.fromJson({'id': 'x', 'severity': 5}),
      throwsFormatException,
    );
  });

  test('bleeding summary names signs and coverage, and gives no score', () {
    DailyLog day(int d, {String? rate, bool? clots, bool? missed}) => DailyLog(
      date: DateTime(2026, 9, d),
      flow: FlowIntensity.heavy,
      changeRate: rate,
      largeClots: clots,
      bleedingMissed: missed,
    );
    final summary = HeavyBleedingSummary([
      day(1, rate: 'Every 1 to 2 hours', clots: true),
      day(2, rate: 'Every 1 to 2 hours', missed: true),
      day(3, missed: true),
      day(4, clots: false),
      day(5, rate: 'Every 3 hours or longer'),
      day(6),
    ]);
    expect(summary.bleedingDays, 6);
    expect(
      summary.sentence,
      'Heavy-bleeding signs on 3 of 5 days with bleeding detail: changed at '
      'least every 1 to 2 hours (2), clot larger than 2.5 cm (1), missed '
      'something planned (2).',
    );
    // Nothing recorded is silence, not "no signs".
    expect(HeavyBleedingSummary([day(6)]).sentence, isNull);
  });
}
