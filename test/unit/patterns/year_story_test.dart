import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/patterns/domain/year_story.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final today = DateTime(2026, 12, 26);
  DateTime ago(int d) => addCalendarDays(today, -d);

  final periods = [
    for (var i = 0; i < 8; i++)
      CycleEvent(
        id: 'p$i',
        startDate: ago(20 + i * 29),
        endDate: ago(16 + i * 29),
        flow: FlowIntensity.medium,
      ),
  ];
  final logs = [
    for (var d = 1; d < 200; d += 2)
      DailyLog(
        date: ago(d),
        moods: [d % 3 == 0 ? 'Calm' : 'Happy'],
        symptoms: [if (d % 4 == 1) 'Cramps', if (d % 5 == 0) 'Work trip'],
        notes: 'A private note',
      ),
  ];

  YearStory build({
    bool hidePrivate = true,
    bool quiet = false,
    bool afterLoss = false,
    List<DailyLog>? withLogs,
  }) => buildYearStory(
    periods: periods,
    logs: withLogs ?? logs,
    preferences: const CyclePreferences(),
    today: today,
    hidePrivate: hidePrivate,
    quiet: quiet,
    afterLoss: afterLoss,
  );

  String everything(YearStory y) => [
    for (final p in y.pages) ...[
      p.title,
      p.body,
      for (final l in p.labels) l.label,
    ],
  ].join(' ');

  test('six to eight pages, from the story counts', () {
    final year = build();
    expect(year.pages.length, inInclusiveRange(6, 8));
    expect(year.pages.length, 8);
    expect(year.pages.first.kind, YearPageKind.cover);
    expect(year.pages.last.kind, YearPageKind.close);
    expect(year.pages[1].title, '${year.story.loggedDays} days logged');
    expect(year.story.loggedDays, 100);
    final length = year.pages.firstWhere((p) => p.kind == YearPageKind.length);
    expect(length.title, 'Usually about 29 days');
    final mood = year.pages.firstWhere((p) => p.kind == YearPageKind.mood);
    expect(mood.labels.first.label, 'Happy');
    expect(year.days.length, greaterThanOrEqualTo(365));
    expect(year.monthDays.reduce((a, b) => a + b), 100);
    expect(year.cycleLengths, everyElement(29));
  });

  test('no grades, no comparison with others, no streaks', () {
    final text = everything(build()).toLowerCase();
    for (final word in [
      'normal',
      'average person',
      'most people',
      'streak',
      'great',
      'well done',
      'score',
      'better',
      'worse',
      'abnormal',
    ]) {
      expect(text, isNot(contains(word)), reason: word);
    }
  });

  test('private tags and notes stay out while Hide private is on', () {
    expect(everything(build()), isNot(contains('Work trip')));
    expect(everything(build()), isNot(contains('private note')));
    expect(everything(build(hidePrivate: false)), contains('Work trip'));
    expect(everything(build(hidePrivate: false)), isNot(contains('note')));
  });

  test('nothing about cycles in pregnancy or after a pregnancy ends', () {
    final year = build(quiet: true);
    final kinds = year.pages.map((p) => p.kind);
    expect(kinds, isNot(contains(YearPageKind.cycles)));
    expect(kinds, isNot(contains(YearPageKind.length)));
    expect(year.pages.length, 6);
    expect(year.days.where((d) => d.period), isEmpty);
    expect(year.cycleLengths, isEmpty);
    final text = everything(year).toLowerCase();
    expect(text, isNot(contains('period')));
    expect(text, isNot(contains('cycle')));
  });

  test('after a loss the words stay plain', () {
    final cover = build(quiet: true, afterLoss: true).pages.first;
    expect(cover.body, startsWith('A quiet look back'));
  });

  test('an empty year says so kindly', () {
    final year = build(withLogs: const [], quiet: true);
    expect(year.pages[1].body, contains('that is fine'));
  });

  test('which moods or symptoms is never in a shared picture by default', () {
    final pages = build().pages;
    expect(pages.where((p) => p.pictureShowsRecords).map((p) => p.kind), [
      YearPageKind.mood,
      YearPageKind.symptom,
    ]);
  });
}
