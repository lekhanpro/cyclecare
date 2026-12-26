import 'dart:convert';

import 'package:cyclecare/core/storage/storage_registry.dart';
import 'package:cyclecare/features/courses/domain/course.dart';
import 'package:cyclecare/features/courses/domain/course_catalog.dart';
import 'package:cyclecare/features/courses/domain/course_progress.dart';
import 'package:cyclecare/features/courses/domain/course_rules.dart';
import 'package:cyclecare/features/courses/domain/course_sources.dart';
import 'package:cyclecare/features/courses/domain/fact_or_myth.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/life_stage.dart';
import 'package:cyclecare/widgets/app_symbol.dart';
import 'package:flutter_test/flutter_test.dart';

/// Reading at about 200 words a minute, plus the time to do something small.
const _wordsInTwoMinutes = 110;

/// Words that have no place here: diets, weight loss, seed cycling as advice,
/// contraception advice, certainty about the body.
final _banned = RegExp(
  r'\b(diet|dieting|calorie|calories|lose weight|weight loss|slim|detox|'
  r'safe days?|abnormal|guarantee|cure|streak|seed cycling)\b',
  caseSensitive: false,
);

Iterable<String> _texts(Course course) sync* {
  yield course.title;
  yield course.summary;
  for (final day in course.days) {
    yield day.title;
    yield day.activity;
    for (final page in day.pages) {
      yield page.text;
    }
  }
}

void main() {
  group('the catalogue', () {
    test('six courses of 5 to 7 days', () {
      expect(kCourses, hasLength(6));
      expect({for (final c in kCourses) c.id}, CourseId.values.toSet());
      for (final course in kCourses) {
        expect(
          course.days.length,
          inInclusiveRange(5, 7),
          reason: course.title,
        );
      }
    });

    test('every day takes about two minutes', () {
      for (final course in kCourses) {
        for (final day in course.days) {
          expect(day.pages.length, inInclusiveRange(2, 3), reason: day.title);
          expect(
            day.words,
            lessThanOrEqualTo(_wordsInTwoMinutes),
            reason: day.title,
          );
          expect(day.activity, isNotEmpty);
        }
      }
    });

    test('every day names its sources', () {
      for (final course in kCourses) {
        for (final day in course.days) {
          expect(day.sources, isNotEmpty, reason: day.title);
          for (final source in day.sources) {
            expect(kCourseSources, contains(source));
          }
        }
      }
    });

    test('every source is named and has an address', () {
      for (final source in kCourseSources) {
        expect(source.publisher, isNotEmpty);
        expect(source.title, isNotEmpty);
        expect(
          Uri.parse(source.url).isScheme('https'),
          isTrue,
          reason: source.url,
        );
        expect(
          source.publisher,
          anyOf(
            startsWith('NHS'),
            startsWith('Cochrane'),
            'Sleep Medicine Clinics',
            'Cureus',
          ),
        );
      }
    });

    test('every picture exists', () {
      for (final course in kCourses) {
        for (final day in course.days) {
          for (final page in day.pages) {
            if (page.symbol != null) {
              expect(AppSymbol.has(page.symbol), isTrue, reason: page.symbol);
            }
          }
        }
      }
    });

    test('house style: no diets, no certainty, no em dashes', () {
      for (final course in kCourses) {
        for (final text in _texts(course)) {
          expect(_banned.hasMatch(text), isFalse, reason: text);
          expect(text, isNot(contains('—')), reason: text);
          expect(text, isNot(contains('!')), reason: text);
        }
      }
    });

    test('warning signs lead to help at once', () {
      final days = [for (final c in kCourses) ...c.days];
      final urgent = days.where(
        (d) => d.pages.any(
          (p) => p.text.contains('111') || p.text.contains('999'),
        ),
      );
      expect(urgent.length, greaterThanOrEqualTo(3));
    });
  });

  group('who is offered what', () {
    CourseAudience who(
      TrackingGoal goal, {
      LifeStage stage = LifeStage.cycling,
      bool afterLoss = false,
    }) => CourseAudience(goal: goal, stage: stage, afterLoss: afterLoss);

    test('all six while tracking periods', () {
      expect(coursesFor(who(TrackingGoal.trackPeriods)), hasLength(6));
      expect(coursesFor(who(TrackingGoal.trackPeriods)).first, understandCycle);
    });

    test('symptoms first for wellness', () {
      expect(
        coursesFor(who(TrackingGoal.symptomWellness)).first,
        easierPeriods,
      );
    });

    test('nothing cyclic in pregnancy, after a birth or after a loss', () {
      expect(coursesFor(who(TrackingGoal.pregnancy)), isEmpty);
      expect(
        coursesFor(who(TrackingGoal.trackPeriods, stage: LifeStage.pregnant)),
        isEmpty,
      );
      expect(
        coursesFor(who(TrackingGoal.trackPeriods, stage: LifeStage.postpartum)),
        isEmpty,
      );
      expect(
        coursesFor(who(TrackingGoal.trackPeriods, afterLoss: true)),
        isEmpty,
      );
    });

    test('no typical cycle lengths in perimenopause', () {
      final offered = coursesFor(
        who(TrackingGoal.perimenopause, stage: LifeStage.perimenopause),
      );
      expect(offered, isNot(contains(understandCycle)));
      expect(offered.first, sleepBeforePeriod);
    });

    test(
      'fact or myth keeps only cards about everyone when cycles are out',
      () {
        expect(kFactsOrMyths, hasLength(40));
        final everyone = factsFor(cyclic: false);
        expect(everyone, isNotEmpty);
        expect(everyone.every((c) => !c.cyclic), isTrue);
        expect(factsFor(cyclic: true), hasLength(40));
      },
    );
  });

  group('fact or myth', () {
    test('ids are unique and every card is sourced', () {
      expect({for (final c in kFactsOrMyths) c.id}, hasLength(40));
      for (final card in kFactsOrMyths) {
        expect(card.sources, isNotEmpty, reason: card.id);
        expect(card.why, isNotEmpty);
        expect(card.statement, isNot(contains('—')));
        expect(card.why, isNot(contains('—')));
      }
    });

    test('both kinds are there', () {
      final facts = kFactsOrMyths.where((c) => c.fact).length;
      expect(facts, inInclusiveRange(15, 25));
    });

    test('one a day, a different one tomorrow, round and round', () {
      final cards = factsFor(cyclic: true);
      expect(factOfTheDay(cards, 0), cards.first);
      expect(factOfTheDay(cards, 1), isNot(factOfTheDay(cards, 0)));
      expect(factOfTheDay(cards, 40), cards.first);
      expect(factOfTheDay(const [], 3), isNull);
    });
  });

  group('progress', () {
    test('round-trips through JSON', () {
      final book = const CourseProgressBook()
          .put(
            CourseId.easierPeriods,
            const CourseProgress(day: 3, page: 2, ticked: {0, 2}),
          )
          .put(
            CourseId.doctorAboutPain,
            const CourseProgress(following: false),
          );
      final back = CourseProgressBook.fromJson(
        jsonDecode(jsonEncode(book.toJson())),
      );
      final easier = back.of(CourseId.easierPeriods)!;
      expect(easier.day, 3);
      expect(easier.page, 2);
      expect(easier.ticked, {0, 2});
      expect(easier.following, isTrue);
      expect(back.of(CourseId.doctorAboutPain)!.following, isFalse);
    });

    test('a damaged value opens with what can be kept', () {
      final book = CourseProgressBook.fromJson({
        'easier-periods': {
          'day': 99,
          'page': -4,
          'ticked': [1, 'x', 50],
        },
        'unknown-course': {'day': 1},
        'eating-and-iron': 'broken',
      });
      final easier = book.of(CourseId.easierPeriods)!;
      expect(easier.day, easierPeriods.days.length - 1);
      expect(easier.page, 0);
      expect(easier.ticked, {1});
      expect(book.of(CourseId.eatingAndIron), isNull);
      expect(CourseProgressBook.fromJson(null).courses, isEmpty);
    });

    test('is in the backup, merged course by course', () {
      final key = storageKeys['cc.courses.progress.v1']!;
      expect(key.kind, StorageKind.backup);
      expect(key.merge, MergeRule.mapEntries);
      expect(key.json, isTrue);
    });
  });
}
