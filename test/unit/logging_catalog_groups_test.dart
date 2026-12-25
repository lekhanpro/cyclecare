import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/logging_catalog.dart';
import 'package:cyclecare/features/tracking/domain/logging_catalog_groups.dart';
import 'package:flutter_test/flutter_test.dart';

final _day = DateTime(2026, 3, 20);
DateTime _ago(int days) => DateTime(2026, 3, 20 - days);

void main() {
  test('every mood and symptom is in exactly one family', () {
    List<String> labels(List<LogFamily> families) => [
      for (final family in families)
        for (final pick in family.picks) pick.option.label,
    ];
    final moods = labels(moodFamilies);
    expect(moods.toSet(), hasLength(moods.length));
    expect(moods.toSet(), {
      for (final option in LoggingCatalog.field('mood')!.options) option.label,
    });
    // Small enough to look through.
    expect(moodFamilies.every((f) => f.picks.length <= 14), isTrue);
    expect(labels(symptomFamilies), hasLength(53));
  });

  test('the goal and conditions decide which groups come first', () {
    List<String> order(TrackingGoal goal, [Set<String> fields = const {}]) => [
      for (final group in suggestedLogGroups(
        goal: goal,
        conditionFields: fields,
      ))
        group.id,
    ];
    expect(order(TrackingGoal.trackPeriods).take(4), [
      'flow',
      'mood',
      'symptoms',
      'pain',
    ]);
    expect(order(TrackingGoal.tryingToConceive).take(2), ['flow', 'tests']);
    expect(order(TrackingGoal.pregnancy).first, 'symptoms');
    expect(order(TrackingGoal.trackPeriods, {'painLevel'}).take(2), [
      'flow',
      'pain',
    ]);
    for (final goal in TrackingGoal.values) {
      expect(order(goal).toSet(), hasLength(LoggingCatalog.groups.length));
    }
  });

  test('usual picks rank by days, know old names and skip the day itself', () {
    final logs = [
      DailyLog(date: _day, moods: const ['Sad']),
      DailyLog(date: _ago(1), moods: const ['Calm', 'Tired']),
      DailyLog(date: _ago(2), moods: const ['Tired']),
      DailyLog(date: _ago(3), moods: const ['Tired', 'Calm']),
      DailyLog(date: _ago(200), moods: const ['Proud']),
      DailyLog(date: _ago(201), moods: const ['Proud']),
    ];
    expect(
      [
        for (final pick in usualPicks(
          logs,
          day: _day,
          fields: [LoggingCatalog.field('mood')!],
        ))
          pick.option.label,
      ],
      ['Tired', 'Calm'],
    );
    final first = firstMoods(logs, _day);
    expect(first, hasLength(8));
    expect(first.first.option.label, 'Tired');
  });

  test('conditions bring their symptoms into the first tiles', () {
    final labels = [
      for (final pick in firstSymptoms(
        const [],
        _day,
        suggested: {'Hot flashes', 'Night sweats'},
      ))
        pick.option.label,
    ];
    expect(labels.take(2), ['Hot flashes', 'Night sweats']);
    expect(labels, contains('Cramps'));
  });

  test('same as yesterday fills gaps and never copies measurements', () {
    final yesterday = DailyLog(
      date: _ago(1),
      flow: FlowIntensity.light,
      moods: const ['Calm'],
      symptoms: const ['Cramps', 'My tag'],
      temperatureCelsius: 36.6,
      pregnancyTest: 'Negative',
      notes: 'private',
      discharge: 'Creamy',
    );
    final today = DailyLog(date: _day, moods: const ['Sad']);
    Set<String> ids(Map<LogField, Object> same) => {
      for (final field in same.keys) field.id,
    };
    expect(ids(sameAsYesterday(yesterday, today)), {
      'flow',
      'symptomsBody',
      'discharge',
    });
    expect(ids(sameAsYesterday(yesterday, today, includePrivate: false)), {
      'flow',
      'symptomsBody',
    });
    expect(
      sameAsYesterday(
        DailyLog(date: _ago(1), flow: FlowIntensity.none),
        DailyLog(date: _day),
      ),
      isEmpty,
    );
  });

  test('search finds names, everyday words and fields', () {
    List<String> found(String query) => [
      for (final hit in searchLogCatalogue(query))
        hit.option?.label ?? hit.field.label,
    ];
    expect(found('head').first, 'Headache');
    expect(found('tired'), containsAll(['Tired', 'Fatigue']));
    expect(found('bbt'), isNotEmpty);
    expect(found('sex'), isNotEmpty);
    // The catalogue calls it "A little note".
    expect(found('notes'), isNotEmpty);
    expect(found('zzz'), isEmpty);
    expect(found(' '), isEmpty);
    expect(
      searchLogCatalogue(
        'sex',
        withoutGroups: privateLogGroups,
      ).where((hit) => hit.group.id == 'intimacy'),
      isEmpty,
    );
  });

  test('a pick survives being stored', () {
    final pick = LogPick.of('energy', 'Low')!;
    expect(LogPick.tryParse(pick.id), pick);
    expect(LogPick.tryParse('energy|Gone'), isNull);
    expect(LogPick.tryParse('nonsense'), isNull);
  });
}
