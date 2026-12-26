import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/stories/application/stories_provider.dart';
import 'package:cyclecare/features/stories/domain/story.dart';
import 'package:cyclecare/features/stories/domain/story_rules.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/life_stage.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../shots/shot_harness.dart';
import '../../support/home_seeds.dart';
import '../../support/seeded_container.dart';

// Review 3.1, finding 7: no week is made up.
void main() {
  final pregnant = resolveEstimatePolicy(
    goal: TrackingGoal.pregnancy,
    pregnancyActive: false,
    postpartum: false,
    hormonalContraception: false,
    predictPeriods: true,
  );
  final today = DateTime(2026, 6, 20);

  String said(List<Story> stories) => [
    for (final s in stories) ...[
      s.title,
      s.eyebrow,
      ?s.context,
      for (final page in s.pages) ...[page.title, ...page.lines],
    ],
  ].join('\n');

  test('without dates, no week and no trimester is called current', () {
    final stories = storiesFor(StoryFacts(today: today, policy: pregnant));
    expect(said(stories), isNot(contains('Week ')));
    expect(stories.map((s) => s.id), isNot(contains('week-baby')));
    expect(stories.map((s) => s.eyebrow), isNot(contains('First trimester')));
    expect(
      stories.map((s) => s.id),
      containsAll(['when-to-call', 'add-dates']),
    );
    expect(stories.length, inInclusiveRange(kFewestStories, kMostStories));
  });

  test('before week 4 no card says week 4', () {
    for (var week = 0; week < 4; week++) {
      final stories = storiesFor(
        StoryFacts(today: today, policy: pregnant, pregnancyWeek: week),
      );
      expect(stories.map((s) => s.eyebrow), isNot(contains('Week 4')));
      expect(stories.map((s) => s.id), isNot(contains('add-dates')));
    }
  });

  test('with dates the week is named', () {
    final stories = storiesFor(
      StoryFacts(today: today, policy: pregnant, pregnancyWeek: 20),
    );
    expect(stories.first.eyebrow, 'Week 20');
  });

  testWidgets('the goal pregnancy without dates gives no week', (tester) async {
    final container = await seededContainer(
      tester,
      homeSeed(cycleDay: 140, goal: TrackingGoal.pregnancy),
    );
    final stories = container.read(storiesProvider);
    expect(said(stories), isNot(contains('Week ')));
  });

  testWidgets('a followed pregnancy with a due date gives its week', (
    tester,
  ) async {
    final now = ShotSeed.today;
    final container = await seededContainer(
      tester,
      homeSeed(
        cycleDay: 140,
        goal: TrackingGoal.pregnancy,
        extra: {
          'cc.preg.active': true,
          'cc.preg.dueDate': addCalendarDays(now, 280 - 140).toIso8601String(),
          'cc.preg.dating': 'lastPeriod',
          'cc.preg.datingDate': addCalendarDays(now, -140).toIso8601String(),
        },
      ),
    );
    expect(container.read(storiesProvider).first.eyebrow, 'Week 20');
  });
}
