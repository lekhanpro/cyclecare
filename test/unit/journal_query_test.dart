import 'package:cyclecare/features/journal/domain/journal_query.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  DateTime d(int m, int day) => DateTime(2026, m, day);

  final logs = [
    DailyLog(date: d(3, 2), notes: 'Went to the café after work'),
    DailyLog(
      date: d(3, 10),
      symptoms: const ['Cramps', 'Desk Day'],
      mood: 'Anxious',
      medicineName: 'Ibuprofen',
    ),
    DailyLog(
      date: d(4, 1, ),
      flow: FlowIntensity.light,
      intimacy: 'Protected sex',
      testNote: 'faint line',
    ),
    DailyLog(date: d(4, 20), moods: const ['Calm', 'Hopeful']),
    DailyLog(date: d(2, 14, ), flow: FlowIntensity.none, energy: 'High'),
  ];
  final periods = [
    CycleEvent(
      id: 'p1',
      startDate: d(3, 28),
      endDate: d(4, 2),
      symptoms: const ['Back pain'],
      notes: 'Started at night',
    ),
  ];
  final index = JournalIndex.build(
    logs: logs,
    periods: periods,
    customTags: const ['desk day'],
  );

  List<DateTime> dates(List<JournalMatch> matches) =>
      [for (final m in matches) m.entry.date];

  test('timeline is newest first with one entry per log or period start', () {
    expect(dates(index.query(const JournalFilter())), [
      d(4, 20),
      d(4, 1),
      d(3, 28),
      d(3, 10),
      d(3, 2),
      d(2, 14),
    ]);
  });

  test('search is case- and diacritic-insensitive', () {
    expect(dates(index.query(const JournalFilter(text: 'CAFE'))), [d(3, 2)]);
    expect(dates(index.query(const JournalFilter(text: 'Café'))), [d(3, 2)]);
    expect(foldForSearch('Crème Brûlée Ñ'), 'creme brulee n');
    // Decomposed form: e + combining acute.
    expect(foldForSearch('café'), 'cafe');
  });

  test('search covers symptoms, custom tags, mood, medicine and periods', () {
    final cramps = index.query(const JournalFilter(text: 'cramps'));
    expect(dates(cramps), [d(3, 10)]);
    expect(cramps.single.matchedFields, {JournalField.symptoms});

    final tag = index.query(const JournalFilter(text: 'desk'));
    expect(tag.single.matchedFields, {JournalField.customTags});
    expect(tag.single.entry.customTags, ['Desk Day']);
    expect(tag.single.entry.symptoms, ['Cramps']);

    expect(dates(index.query(const JournalFilter(text: 'anxious'))), [d(3, 10)]);
    expect(dates(index.query(const JournalFilter(text: 'ibuprofen'))), [d(3, 10)]);
    expect(dates(index.query(const JournalFilter(text: 'hopeful'))), [d(4, 20)]);
    expect(
      index.query(const JournalFilter(text: 'night')).single.matchedFields,
      {JournalField.periodNotes},
    );
    expect(dates(index.query(const JournalFilter(text: 'back pain'))), [d(3, 28)]);
  });

  test('every term must match', () {
    expect(dates(index.query(const JournalFilter(text: 'cramps anxious'))),
        [d(3, 10)]);
    expect(index.query(const JournalFilter(text: 'cramps cafe')), isEmpty);
  });

  test('private fields are not searchable unless opted in', () {
    expect(index.query(const JournalFilter(text: 'protected')), isEmpty);
    expect(index.query(const JournalFilter(text: 'faint')), isEmpty);
    final opted = index.query(
      const JournalFilter(text: 'faint', includePrivate: true),
    );
    expect(dates(opted), [d(4, 1)]);
    expect(opted.single.matchedFields, {JournalField.privateObservations});
  });

  test('filters: notes, period days, symptoms and date range', () {
    expect(
      dates(index.query(const JournalFilter(hasNotes: true))),
      [d(3, 28), d(3, 2)],
    );
    expect(
      dates(index.query(const JournalFilter(periodDays: true))),
      [d(4, 1), d(3, 28)],
      reason: 'explicit "no flow" is not a period day',
    );
    expect(
      dates(index.query(const JournalFilter(withSymptoms: true))),
      [d(3, 28), d(3, 10)],
    );
    expect(
      dates(index.query(JournalFilter(from: d(3, 1), to: DateTime(2026, 3, 31, 18)))),
      [d(3, 28), d(3, 10), d(3, 2)],
    );
  });

  test('a day inside a recorded period is a period day', () {
    final entry = index.entries.firstWhere((e) => e.date == d(4, 1));
    expect(entry.period?.id, 'p1');
    expect(entry.isPeriodStart, isFalse);
    expect(entry.isPeriodDay, isTrue);
  });

  test('groups by month, newest month first', () {
    final months = groupJournalByMonth(index.query(const JournalFilter()));
    expect([for (final m in months) m.month], [d(4, 1), d(3, 1), d(2, 1)]);
    expect(months.first.matches, hasLength(2));
    expect(months[1].matches, hasLength(3));
  });

  test('legacy single mood is searchable and listed', () {
    final entry = index.entries.firstWhere((e) => e.date == d(3, 10));
    expect(entry.moods, ['Anxious']);
    expect(journalMoodLabels(DailyLog(date: d(1, 1))), isEmpty);
  });

  test('copyWith can clear date bounds', () {
    final filter = JournalFilter(from: d(1, 1), to: d(2, 1));
    final cleared = filter.copyWith(from: null);
    expect(cleared.from, isNull);
    expect(cleared.to, d(2, 1));
    expect(const JournalFilter().isEmpty, isTrue);
    expect(const JournalFilter(includePrivate: true).isEmpty, isTrue);
  });
}
