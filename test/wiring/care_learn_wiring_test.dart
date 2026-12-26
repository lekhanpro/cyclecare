import 'dart:convert';

import 'package:cyclecare/core/router/app_router.dart';
import 'package:cyclecare/features/app/cyclecare_app.dart';
import 'package:cyclecare/features/courses/domain/course.dart';
import 'package:cyclecare/features/courses/domain/course_catalog.dart';
import 'package:cyclecare/features/courses/domain/fact_or_myth.dart';
import 'package:cyclecare/features/courses/presentation/course_screen.dart';
import 'package:cyclecare/features/courses/presentation/courses_screen.dart';
import 'package:cyclecare/features/courses/presentation/fact_or_myth_card.dart';
import 'package:cyclecare/features/education/education_screen.dart';
import 'package:cyclecare/features/education/presentation/course_shelf.dart';
import 'package:cyclecare/features/pet/pet_models.dart';
import 'package:cyclecare/features/pet/pet_screen.dart';
import 'package:cyclecare/features/relax/presentation/relax_screen.dart';
import 'package:cyclecare/features/self_care/presentation/comfort_cards.dart';
import 'package:cyclecare/features/self_care/presentation/movement_screen.dart';
import 'package:cyclecare/features/self_care/presentation/self_care_screen.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shots/shot_harness.dart';
import '../support/home_seeds.dart';
import '../support/seeded_container.dart';

final _ago = ShotSeed.today.subtract(const Duration(days: 9));

Map<String, Object> _ended({required bool birth}) => {
  ...ShotSeed.empty(),
  'cc.life.postpartum_since': _ago.toIso8601String(),
  'cc.life.postpartum_birth': birth,
};

final _pregnant = homeSeed(
  cycleDay: 80,
  goal: TrackingGoal.pregnancy,
  extra: {
    'cc.preg.active': true,
    'cc.preg.dueDate': ShotSeed.today
        .add(const Duration(days: 150))
        .toIso8601String(),
  },
);

final _firstPeriods = {
  ...ShotSeed.empty(),
  'cc.stages.first_period.v1': jsonEncode({'version': 1, 'on': true}),
};

const _underWay = {
  'cc.courses.progress.v1':
      '{"easier-periods":{"day":2,"page":0,"ticked":[0,1],"following":true}}',
};

void main() {
  setUpAll(loadShotFonts);

  Future<void> open(
    WidgetTester tester,
    String route,
    Map<String, Object> prefs, {
    double height = 4600,
  }) => pumpShotApp(tester, route: route, prefs: prefs, height: height);

  Future<void> tap(WidgetTester tester, Finder from) async {
    await tester.ensureVisible(from);
    await tester.pump();
    await tester.tap(from);
    await settleShot(tester);
  }

  Future<void> back(WidgetTester tester, Type page) async {
    Navigator.of(tester.element(find.byType(page))).pop();
    await settleShot(tester);
    expect(find.byType(page), findsNothing);
  }

  Future<void> end(WidgetTester tester) async {
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 8));
  }

  final sounds = find.byKey(const ValueKey('comfort-sounds'));
  final careCourses = find.byKey(const ValueKey('care-courses'));

  String words(WidgetTester tester, Finder under) => tester
      .widgetList<Text>(
        find.descendant(of: under, matching: find.byType(Text)),
      )
      .map((t) => (t.data ?? '').toLowerCase())
      .join(' ');

  testWidgets('Care opens Relax and the short courses', (tester) async {
    await open(tester, '/pet', ShotSeed.typical());
    await tap(tester, sounds);
    expect(find.byType(RelaxScreen), findsOneWidget);
    await back(tester, RelaxScreen);

    expect(find.text('Small days, about two minutes each'), findsOneWidget);
    await tap(tester, careCourses);
    expect(find.byType(CoursesScreen), findsOneWidget);
    await back(tester, CoursesScreen);
    expect(find.byType(PetScreen), findsOneWidget);
    await end(tester);
  });

  testWidgets('Care says a course can be carried on, with no name or score', (
    tester,
  ) async {
    await open(tester, '/pet', {...ShotSeed.typical(), ..._underWay});
    expect(find.text('Carry on where you left off'), findsOneWidget);
    expect(find.text('Easier periods'), findsNothing);
    expect(
      words(tester, find.byType(PetScreen)),
      isNot(matches(RegExp(r'day 3 of|2 of 6|streak|%'))),
    );
    await tap(tester, careCourses);
    expect(
      find.byKey(const ValueKey('carry-on-easier-periods')),
      findsOneWidget,
    );
    await end(tester);
  });

  testWidgets('without a companion both are still there', (tester) async {
    await open(tester, '/pet', {
      ...ShotSeed.typical(),
      'cc.companion.v2': jsonEncode(
        const CompanionState(visibility: CompanionVisibility.hide).toJson(),
      ),
    });
    await tap(tester, sounds);
    expect(find.byType(RelaxScreen), findsOneWidget);
    await back(tester, RelaxScreen);
    expect(careCourses, findsOneWidget);
    await end(tester);
  });

  for (final (name, prefs) in [
    ('after a loss', _ended(birth: false)),
    ('after a birth', _ended(birth: true)),
    ('in pregnancy', _pregnant),
  ]) {
    testWidgets('$name Care has sounds, and no courses', (tester) async {
      await open(tester, '/pet', {...prefs, ..._underWay});
      expect(sounds, findsOneWidget);
      expect(careCourses, findsNothing);
      expect(find.textContaining('Carry on'), findsNothing);
      // The positions for cramps stay away, by way of Relax as well.
      await tap(tester, sounds);
      expect(find.byType(RelaxScreen), findsOneWidget);
      expect(find.text('Gentle movement'), findsNothing);
      await tap(
        tester,
        find.descendant(
          of: find.byType(RelaxScreen),
          matching: find.text('Move a little'),
        ),
      );
      expect(find.byType(MovementScreen), findsNothing);
      expect(find.byType(ComfortIdeaScreen), findsOneWidget);
      await end(tester);
    });

    testWidgets('$name the Library has no courses', (tester) async {
      await open(tester, '/education', {...prefs, ..._underWay});
      expect(find.byType(EducationScreen), findsOneWidget);
      expect(find.byType(CourseShelf), findsNothing);
      if (name == 'after a loss') {
        expect(find.byType(FactOrMythCard), findsNothing);
      } else {
        final card = tester.widget<FactOrMythCard>(find.byType(FactOrMythCard));
        expect(card.card!.cyclic, isFalse);
      }
      await end(tester);
    });
  }

  testWidgets('self care offers the sounds under breathing', (tester) async {
    await open(tester, '/self-care', _ended(birth: false), height: 1600);
    expect(find.byType(SelfCareScreen), findsOneWidget);
    await tap(tester, sounds);
    expect(find.byType(RelaxScreen), findsOneWidget);
    await end(tester);
  });

  testWidgets('the Library opens a course, all of them, and one daily card', (
    tester,
  ) async {
    await open(tester, '/education', {...ShotSeed.typical(), ..._underWay});
    expect(find.byType(FactOrMythCard), findsOneWidget);
    // The one under way is first, with its place.
    final first = tester.getTopLeft(
      find.byKey(const ValueKey('library-course-easier-periods')),
    );
    final next = tester.getTopLeft(
      find.byKey(const ValueKey('library-course-understand-cycle')),
    );
    expect(first.dx, lessThan(next.dx));
    expect(find.text('Carry on, day 3'), findsOneWidget);
    await tap(
      tester,
      find.byKey(const ValueKey('library-course-easier-periods')),
    );
    expect(find.byType(CourseScreen), findsOneWidget);
    expect(find.text('Carry on with day 3'), findsOneWidget);
    await back(tester, CourseScreen);
    await tap(
      tester,
      find.descendant(
        of: find.byType(CourseShelf),
        matching: find.text('See all'),
      ),
    );
    expect(find.byType(CoursesScreen), findsOneWidget);
    await end(tester);
  });

  testWidgets('the courses open over a Library that Care opened', (
    tester,
  ) async {
    await open(tester, '/pet', ShotSeed.typical());
    EducationScreen.open(tester.element(find.byType(PetScreen))).ignore();
    await settleShot(tester);
    await tap(
      tester,
      find.descendant(
        of: find.byType(CourseShelf),
        matching: find.text('See all'),
      ),
    );
    expect(find.byType(CoursesScreen), findsOneWidget);
    expect(find.byType(EducationScreen), findsNothing);
    await back(tester, CoursesScreen);
    expect(find.byType(EducationScreen), findsOneWidget);
    await end(tester);
  });

  testWidgets('a subject or a search shows articles only', (tester) async {
    await open(tester, '/education', ShotSeed.typical());
    await tap(tester, find.byKey(const ValueKey('subject-symptoms')));
    expect(find.byType(FactOrMythCard), findsNothing);
    expect(find.byType(CourseShelf), findsNothing);
    await end(tester);
  });

  testWidgets('first period mode leaves out sex, fertility and the full list', (
    tester,
  ) async {
    await open(tester, '/education', _firstPeriods);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(CycleCareApp)),
    );
    final ids = container.read(libraryCoursesProvider).map((c) => c.id);
    expect(ids, contains(CourseId.easierPeriods));
    for (final id in kNotInFirstPeriodMode) {
      expect(ids, isNot(contains(id)));
    }
    expect(
      find.descendant(
        of: find.byType(CourseShelf),
        matching: find.text('See all'),
      ),
      findsNothing,
    );
    final card = tester.widget<FactOrMythCard>(find.byType(FactOrMythCard));
    expect(kFactsNotInFirstPeriodMode, isNot(contains(card.card!.id)));
    container.read(appRouterProvider).go('/pet');
    await settleShot(tester);
    expect(sounds, findsOneWidget);
    expect(careCourses, findsNothing);
    await end(tester);
  });

  test('nothing left for first period mode speaks of sex or fertility', () {
    final adult = RegExp(
      r'\bsex\b|ovulat|pregnan|fertil|contracep',
      caseSensitive: false,
    );
    for (final course in kCourses) {
      if (kNotInFirstPeriodMode.contains(course.id)) continue;
      final text = [
        course.title,
        course.summary,
        for (final day in course.days) ...[
          day.title,
          day.activity,
          for (final page in day.pages) page.text,
        ],
      ].join(' ');
      expect(text, isNot(matches(adult)), reason: course.id.key);
    }
    for (final card in kFactsOrMyths) {
      if (kFactsNotInFirstPeriodMode.contains(card.id)) continue;
      expect(
        '${card.statement} ${card.why}',
        isNot(matches(adult)),
        reason: card.id,
      );
    }
  });

  testWidgets('courses follow the goal, and a finished one is not under way', (
    tester,
  ) async {
    var container = await seededContainer(
      tester,
      homeSeed(cycleDay: 9, goal: TrackingGoal.perimenopause),
    );
    expect(
      container.read(libraryCoursesProvider).map((c) => c.id),
      isNot(contains(CourseId.understandCycle)),
    );
    container = await seededContainer(
      tester,
      homeSeed(cycleDay: 9, goal: TrackingGoal.tryingToConceive),
    );
    expect(container.read(libraryCoursesProvider), hasLength(kCourses.length));

    container = await seededContainer(tester, {
      ...ShotSeed.typical(),
      'cc.courses.progress.v1': jsonEncode({
        'easier-periods': {
          'day': 5,
          'ticked': [0, 1, 2, 3, 4, 5],
          'following': true,
        },
        'eating-and-iron': {'day': 1, 'following': false},
      }),
    });
    await tester.runAsync(() async {
      container.read(coursesUnderWayProvider);
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
    expect(container.read(coursesUnderWayProvider), isEmpty);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('nothing is offered while the stage is still being read', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(libraryCoursesProvider), isEmpty);
    expect(container.read(libraryFactProvider), isNull);
    await tester.pump(const Duration(seconds: 1));
  });
}
