import 'package:cyclecare/features/education/domain/article_block.dart';
import 'package:cyclecare/features/education/domain/article_library.dart';
import 'package:cyclecare/features/education/domain/article_picks.dart';
import 'package:cyclecare/features/stories/domain/story.dart';
import 'package:cyclecare/features/stories/domain/story_rules.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/life_stage.dart';
import 'package:cyclecare/features/tracking/domain/symptom_outlook.dart';
import 'package:cyclecare/features/tracking/domain/tracking_options.dart';
import 'package:flutter_test/flutter_test.dart';

final _today = DateTime(2026, 6, 20);

EstimatePolicy _policy({
  TrackingGoal goal = TrackingGoal.trackPeriods,
  bool pregnant = false,
  bool postpartum = false,
  bool hormonal = false,
}) => resolveEstimatePolicy(
  goal: goal,
  pregnancyActive: pregnant,
  postpartum: postpartum,
  hormonalContraception: hormonal,
  predictPeriods: true,
);

List<Story> _cycling({
  CyclePhase? phase = CyclePhase.luteal,
  DailyLog? today,
  DailyLog? yesterday,
  bool late = false,
  List<SymptomOutlook> outlook = const [],
  List<ArticlePick> picks = const [],
  DateTime? on,
}) => storiesFor(
  StoryFacts(
    today: on ?? _today,
    policy: _policy(),
    phase: phase,
    cycleDay: 23,
    late: late,
    todayLog: today,
    yesterdayLog: yesterday,
    outlook: outlook,
    picks: picks,
  ),
);

String _said(Iterable<Story> stories) => [
  for (final story in stories) ...[
    story.title,
    story.eyebrow,
    ?story.context,
    for (final page in story.pages) ...[page.title, ...page.lines],
  ],
].join('\n');

void main() {
  test('four to six cards, two to four pages each, whatever the day', () {
    for (final phase in [null, ...CyclePhase.values]) {
      for (var day = 0; day < 14; day++) {
        for (final late in [false, true]) {
          final stories = _cycling(
            phase: late ? null : phase,
            late: late,
            on: DateTime(2026, 6, 1 + day),
            today: DailyLog(date: _today, symptoms: const ['Cramps']),
          );
          expect(stories.length, inInclusiveRange(4, 6));
          expect({for (final s in stories) s.id}, hasLength(stories.length));
          for (final story in stories) {
            expect(
              story.pages.length,
              inInclusiveRange(2, 4),
              reason: story.id,
            );
            expect(story.pages.every((p) => p.lines.isNotEmpty), isTrue);
          }
        }
      }
    }
  });

  test('every symptom that can be logged gives cards that build', () {
    for (final symptom in catalogueSymptomOptions) {
      for (final goal in [
        TrackingGoal.trackPeriods,
        TrackingGoal.perimenopause,
      ]) {
        final stories = storiesFor(
          StoryFacts(
            today: _today,
            policy: _policy(goal: goal),
            todayLog: DailyLog(date: _today, symptoms: [symptom]),
          ),
        );
        expect(stories.length, inInclusiveRange(4, 6));
      }
    }
  });

  test('every article makes a story of its own words, warnings whole', () {
    for (final article in kArticles) {
      final story = articleStory(article, eyebrow: 'Good to know');
      expect(story.pages.length, inInclusiveRange(2, 4), reason: article.id);
      final text = article.blocks
          .map((b) => b.plainText.replaceAll('**', ''))
          .followedBy([article.standfirst])
          .join('\n');
      for (final line in story.pages.expand((p) => p.lines)) {
        expect(text, contains(line), reason: article.id);
      }
      final warnings = article.blocks.whereType<ArticleCallout>().where(
        (b) => b.kind == ArticleCalloutKind.caution,
      );
      for (final warning in warnings) {
        expect(_said([story]), contains(warning.text), reason: article.id);
      }
    }
  });

  test(
    'today’s symptom comes before yesterday’s, and says why it is there',
    () {
      final stories = _cycling(
        today: DailyLog(date: _today, symptoms: const ['Headache']),
        yesterday: DailyLog(date: _today, symptoms: const ['Cramps']),
      );
      expect(stories[1].id, 'headache');
      expect(stories[1].eyebrow, 'You logged headache');
      expect(
        _cycling(
          yesterday: DailyLog(date: _today, symptoms: const ['Cramps']),
        )[1].id,
        'cramps',
      );
    },
  );

  test('sex, tests, medicine and notes never choose a card', () {
    final plain = _cycling().map((s) => s.id).toList();
    final private = _cycling(
      today: DailyLog(
        date: _today,
        intimacy: 'Protected sex',
        libido: 'High',
        pregnancyTest: 'Positive',
        medicineTaken: true,
        notes: 'cramps',
      ),
    ).map((s) => s.id).toList();
    expect(private, plain);
  });

  test('late leads with what can cause it, and names no phase', () {
    final stories = _cycling(phase: null, late: true);
    expect(stories.first.id, 'late');
    expect(stories.map((s) => s.id), isNot(contains('day')));
  });

  test('what comes next is only there with records behind it', () {
    expect(_cycling().map((s) => s.id), isNot(contains('next')));
    final next = _cycling(
      outlook: const [
        SymptomOutlook(symptom: 'Cramps', cycles: 4, outOf: 5, inDays: 3),
      ],
    ).firstWhere((s) => s.id == 'next');
    expect(_said([next]), contains('4 of the 5 past cycles'));
  });

  test('after a loss nothing is about cycles, fertility or babies', () {
    final stories = storiesFor(
      StoryFacts(
        today: _today,
        policy: _policy(postpartum: true),
        afterLoss: true,
        todayLog: DailyLog(date: _today, symptoms: const ['Cramps']),
        phase: CyclePhase.luteal,
        picks: [ArticlePick(kArticles.first, 'You logged cramps')],
      ),
    );
    expect(stories, hasLength(4));
    expect(stories.every((s) => s.articleId == null), isTrue);
    expect(
      _said(stories),
      isNot(
        matches(
          RegExp(
            'cycle|period|fertil|ovulat|pregnan|baby|birth|womb|miscarr',
            caseSensitive: false,
          ),
        ),
      ),
    );
  });

  test('not knowing how a pregnancy ended is treated as a loss', () {
    final stories = storiesFor(
      StoryFacts(today: _today, policy: _policy(postpartum: true)),
    );
    expect(stories.first.id, 'quiet-rest');
  });

  test('pregnancy, after birth and perimenopause have their own cards', () {
    for (var week = 0; week <= 43; week++) {
      final stories = storiesFor(
        StoryFacts(
          today: _today,
          policy: _policy(pregnant: true),
          pregnancyWeek: week,
        ),
      );
      expect(stories.length, inInclusiveRange(4, 6));
      expect(_said(stories), isNot(contains('luteal')));
    }
    final birth = storiesFor(
      StoryFacts(
        today: _today,
        policy: _policy(postpartum: true),
        afterBirth: true,
      ),
    );
    expect(birth, hasLength(4));
    expect(_said(birth), contains('Get medical help straight away'));
    final peri = storiesFor(
      StoryFacts(
        today: _today,
        policy: _policy(goal: TrackingGoal.perimenopause),
        phase: CyclePhase.luteal,
        cycleDay: 40,
      ),
    );
    expect(peri.map((s) => s.id), containsAll(['peri-cycles', 'flushes']));
    expect(peri.map((s) => s.id), isNot(contains('day')));
  });

  test('on hormones no card explains ovulation or a phase', () {
    for (var day = 1; day < 12; day++) {
      final stories = storiesFor(
        StoryFacts(
          today: DateTime(2026, 6, day),
          policy: _policy(hormonal: true),
          hormonal: true,
          cycleDay: 12,
        ),
      );
      expect(stories.length, greaterThanOrEqualTo(4));
      final titles = stories.map((s) => s.title.toLowerCase()).join();
      expect(titles, isNot(contains('ertile')));
      expect(stories.map((s) => s.id), isNot(contains('day')));
    }
  });

  test('a link leads to an article that exists', () {
    for (final phase in CyclePhase.values) {
      for (final story in [..._cycling(phase: phase), phaseStory(phase)]) {
        if (story.articleId case final id?) {
          expect(articleById(id), isNotNull);
        } else {
          expect(story.route, isNotNull, reason: story.id);
        }
      }
    }
  });
}
