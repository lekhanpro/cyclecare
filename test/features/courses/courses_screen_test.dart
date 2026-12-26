import 'dart:convert';

import 'package:cyclecare/core/providers/today_provider.dart';
import 'package:cyclecare/features/courses/application/courses_controller.dart';
import 'package:cyclecare/features/courses/domain/course.dart';
import 'package:cyclecare/features/courses/domain/course_catalog.dart';
import 'package:cyclecare/features/courses/domain/course_rules.dart';
import 'package:cyclecare/features/courses/domain/fact_or_myth.dart';
import 'package:cyclecare/features/courses/presentation/course_day_screen.dart';
import 'package:cyclecare/features/courses/presentation/course_screen.dart';
import 'package:cyclecare/features/courses/presentation/courses_screen.dart';
import 'package:cyclecare/features/courses/presentation/fact_or_myth_card.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/life_stage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../shots/shot_harness.dart';

void main() {
  setUpAll(loadShotFonts);

  final clock = clockProvider.overrideWithValue(
    () => DateTime(2026, 12, 26, 9),
  );

  Future<Map<String, dynamic>> saved() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('cc.courses.progress.v1');
    return raw == null ? {} : jsonDecode(raw) as Map<String, dynamic>;
  }

  testWidgets('lists the courses and today’s fact or myth', (tester) async {
    await pumpShotScreen(
      tester,
      const CoursesScreen(),
      height: 2000,
      overrides: [clock],
    );
    for (final course in kCourses.take(2)) {
      expect(find.byKey(ValueKey('course-${course.id.key}')), findsOneWidget);
    }
    expect(find.text('Fact or myth'), findsWidgets);
    expect(find.text('All 40 cards'), findsOneWidget);
    expect(find.byType(FactOrMythCard), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'an answer shows a kind explanation and its source, and is not kept',
    (tester) async {
      final card = kFactsOrMyths.firstWhere((c) => c.id == 'cycle-28');
      await pumpShotScreen(
        tester,
        Scaffold(
          body: ListView(children: [FactOrMythCard(card: card)]),
        ),
      );
      expect(find.byKey(const ValueKey('fact-verdict')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('fact-answer-Fact')));
      await tester.pumpAndSettle();
      expect(
        find.text('Many people think so, but it is a myth.'),
        findsOneWidget,
      );
      expect(find.text(card.why), findsOneWidget);
      expect(find.textContaining('NHS: Periods and fertility'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('fact-answer-Myth')));
      await tester.pumpAndSettle();
      expect(find.text('Yes, a myth.'), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getKeys().where((k) => k.contains('fact')), isEmpty);
    },
  );

  testWidgets('a day swipes page by page, ticks, and remembers the place', (
    tester,
  ) async {
    await pumpShotScreen(
      tester,
      const CourseDayScreen(course: easierPeriods, day: 1),
      height: 1600,
    );
    final day = easierPeriods.days[1];
    expect(find.text(day.pages.first.text), findsOneWidget);

    await tester.fling(
      find.text(day.pages.first.text),
      const Offset(-300, 0),
      1200,
    );
    await tester.pumpAndSettle();
    expect(find.text(day.pages[1].text), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('day-next')));
    await tester.pumpAndSettle();
    expect(find.text(day.activity), findsOneWidget);
    expect(find.text('Next day'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('day-tick')));
    await tester.pumpAndSettle();
    expect(find.text('Done'), findsOneWidget);

    final progress = (await saved())['easier-periods'] as Map<String, dynamic>;
    expect(progress['day'], 1);
    expect(progress['page'], day.pages.length);
    expect(progress['ticked'], [1]);
    expect(find.textContaining('NHS: Period pain'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a course starts, stops with its place kept, and carries on', (
    tester,
  ) async {
    await pumpShotScreen(
      tester,
      const CourseScreen(course: sleepBeforePeriod),
      height: 1800,
    );
    expect(find.text('Start day 1'), findsOneWidget);
    for (final day in sleepBeforePeriod.days) {
      expect(find.text(day.title), findsOneWidget);
    }
    await tester.tap(find.byKey(const ValueKey('course-day-2')));
    await tester.pumpAndSettle();
    expect(find.text(sleepBeforePeriod.days[2].title), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Carry on with day 3'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('course-stop')));
    await tester.pumpAndSettle();
    final progress =
        (await saved())['sleep-before-period'] as Map<String, dynamic>;
    expect(progress['following'], isFalse);
    expect(progress['day'], 2);
    expect(find.text('Carry on with day 3'), findsOneWidget);
    await tester.pump(const Duration(seconds: 8));
    await tester.pumpAndSettle();
  });

  testWidgets('in pregnancy the courses rest and only general cards show', (
    tester,
  ) async {
    await pumpShotScreen(
      tester,
      const CoursesScreen(),
      height: 1600,
      overrides: [
        clock,
        courseAudienceProvider.overrideWithValue(
          const CourseAudience(
            goal: TrackingGoal.pregnancy,
            stage: LifeStage.pregnant,
            afterLoss: false,
          ),
        ),
      ],
    );
    expect(find.text('Courses are resting'), findsOneWidget);
    for (final Course course in kCourses) {
      expect(find.byKey(ValueKey('course-${course.id.key}')), findsNothing);
    }
    final card = tester.widget<FactOrMythCard>(find.byType(FactOrMythCard));
    expect(card.card, isNull);
    final shown = kFactsOrMyths.where(
      (c) => find.text(c.statement).evaluate().isNotEmpty,
    );
    expect(shown, hasLength(1));
    expect(shown.single.cyclic, isFalse);
  });
}
