// Review 3.1, finding 15: while "Hide private" is on, the person's own tags
// (the private "Notes and tags" section) and the positive-test story are not
// shown by name anywhere that gathers symptoms from many days.

import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/stories/application/stories_provider.dart';
import 'package:cyclecare/features/tracking/application/cycle_review_providers.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/application/insights_controller.dart';
import 'package:cyclecare/features/tracking/application/log_preferences_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/logging_catalog.dart';
import 'package:cyclecare/features/tracking/domain/logging_catalog_groups.dart';
import 'package:cyclecare/features/tracking/presentation/home_logged.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/pregnancy/fakes.dart';

const _tag = 'Therapy';

void main() {
  final today = calendarDay(DateTime.now());
  late TestWorld world;
  setUp(() => world = TestWorld(today.add(const Duration(hours: 10))));

  // Six 28-day cycles; the tag and Cramps on days 1 to 3 and the same day
  // ahead of today in every past cycle.
  final starts = [
    for (var i = 0; i < 6; i++) addCalendarDays(today, -10 - 28 * i),
  ];
  final periods = [for (final s in starts) period(s)];
  final logs = [
    // Past cycles only: what is logged today is never "coming next".
    for (final s in starts.skip(1))
      for (var d = 0; d < 14; d++)
          DailyLog(
            date: addCalendarDays(s, d),
            symptoms: const [_tag, 'Cramps'],
            symptomLevels: const {_tag: 2, 'Cramps': 2},
          ),
  ];

  Future<ProviderContainer> load({
    required bool hidden,
    TrackingGoal goal = TrackingGoal.trackPeriods,
    List<DailyLog>? withLogs,
  }) async {
    seed(
      goal: goal,
      periods: periods,
      logs: withLogs ?? logs,
      extra: {LogPreferenceKeys.hidePrivate: hidden},
    );
    final container = world.container();
    await container.read(cycleTrackerControllerProvider.future);
    container.read(logPrivacyProvider);
    await Future<void>.delayed(Duration.zero);
    expect(container.read(logPrivacyProvider), hidden);
    return container;
  }

  test('the helper drops only the person\'s own tags', () {
    expect(isCustomTag(_tag), isTrue);
    expect(isCustomTag('Cramps'), isFalse);
    expect(isCustomTag('None'), isFalse);
    final log = logs.first;
    expect(visibleLog(log, hidePrivate: false).symptoms, contains(_tag));
    final shown = visibleLog(log, hidePrivate: true);
    expect(shown.symptoms, ['Cramps']);
    expect(shown.symptomLevels.keys, ['Cramps']);
  });

  test('Today\'s quick picks leave a private tag out', () {
    expect(QuickChoices.of(logs, today).symptoms, contains(_tag));
    expect(
      QuickChoices.of(logs, today, hidePrivate: true).symptoms,
      isNot(contains(_tag)),
    );
  });

  for (final hidden in [false, true]) {
    final shows = hidden ? isNot(contains(_tag)) : contains(_tag);

    test('"What usually comes next", hidden: $hidden', () async {
      final container = await load(hidden: hidden);
      final names = [
        for (final o in container.read(symptomOutlookProvider)) o.symptom,
      ];
      if (!hidden) expect(names, isNotEmpty);
      expect(names, shows);
      if (hidden) expect(names, contains('Cramps'));
    });

    test(
      'Insights lanes, timing rows and cycle details, hidden: $hidden',
      () async {
        final container = await load(hidden: hidden);
        container.listen(insightsProvider, (_, __) {});
        final summary = await container.read(insightsProvider.future);
        final lanes = {
          for (final c in summary.cycles) ...[
            for (final (name, _) in c.symptoms) name,
            ...c.symptomDays.keys,
          ],
        };
        expect(lanes, shows);
        expect(lanes, contains('Cramps'));
        expect([for (final row in summary.symptoms) row.label], shows);
        if (hidden) {
          expect(summary.finding.about, isNot(_tag));
          expect(summary.finding.text, isNot(contains(_tag)));
        }
      },
    );

    test('the cycle review, hidden: $hidden', () async {
      final container = await load(hidden: hidden);
      final story = container.read(cycleStoryProvider)!;
      expect([for (final s in story.topSymptoms) s.symptom], shows);
    });
  }

  test('the positive-test story is skipped while hidden', () async {
    final positive = [
      DailyLog(date: addCalendarDays(today, -1), pregnancyTest: 'Positive'),
    ];
    for (final hidden in [false, true]) {
      final container = await load(
        hidden: hidden,
        goal: TrackingGoal.tryingToConceive,
        withLogs: positive,
      );
      final eyebrows = [
        for (final s in container.read(storiesProvider)) s.eyebrow,
      ];
      expect(
        eyebrows,
        hidden
            ? isNot(contains('After a positive test'))
            : contains('After a positive test'),
      );
    }
  });
}
