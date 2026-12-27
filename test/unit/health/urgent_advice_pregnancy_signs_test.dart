import 'package:cyclecare/features/health/domain/may_be_pregnant.dart';
import 'package:cyclecare/features/health/domain/urgent_advice.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:flutter_test/flutter_test.dart';

// Review 3.1, findings 1 and 2.
void main() {
  final day = DateTime(2026, 9, 1);

  group('symptoms and their strength (finding 1)', () {
    test(
      'the bleeding symptoms count as bleeding when they may be pregnant',
      () {
        for (final symptom in ['Bleeding', 'Spotting']) {
          expect(
            urgentAdviceFor(
              DailyLog(date: day, symptoms: [symptom]),
              pregnant: true,
            )?.reason,
            UrgentReason.pregnancy,
            reason: symptom,
          );
        }
      },
    );

    test('strong pain symptoms count as strong pain in pregnancy', () {
      for (final symptom in [
        'Cramps',
        'Stomach pain',
        'Pelvic discomfort',
        'Back pain',
        'Headache',
      ]) {
        final strong = DailyLog(
          date: day,
          symptoms: [symptom],
          symptomLevels: {symptom: 3},
        );
        expect(
          urgentAdviceFor(strong, pregnant: true)?.reason,
          UrgentReason.pregnancy,
          reason: symptom,
        );
        // Light or medium is not strong.
        expect(
          urgentAdviceFor(
            DailyLog(
              date: day,
              symptoms: [symptom],
              symptomLevels: {symptom: 2},
            ),
            pregnant: true,
          ),
          isNull,
          reason: symptom,
        );
      }
    });

    test('shoulder pain in pregnancy counts at any strength', () {
      expect(
        urgentAdviceFor(
          DailyLog(date: day, symptoms: const ['Shoulder pain']),
          pregnant: true,
        )?.reason,
        UrgentReason.pregnancy,
      );
    });

    test('outside pregnancy a strong symptom alone is not read as severe', () {
      expect(
        urgentAdviceFor(
          DailyLog(
            date: day,
            symptoms: const ['Stomach pain', 'Bleeding'],
            symptomLevels: const {'Stomach pain': 3},
          ),
        ),
        isNull,
      );
    });

    test('the log knows which part raised the pregnancy advice', () {
      final log = DailyLog(
        date: day,
        symptoms: const ['Cramps'],
        symptomLevels: const {'Cramps': 3},
      );
      expect(
        urgentSections(
          log,
          urgentAdvice(UrgentReason.pregnancy),
          mayBePregnant: true,
        ),
        ['symptoms'],
      );
      expect(
        urgentPregnancySections(
          DailyLog(date: day, flow: FlowIntensity.light, painLevel: 8),
          mayBePregnant: true,
        ),
        ['flow', 'pain'],
      );
    });
  });

  group('a positive test on an earlier day (finding 2)', () {
    final monday = DateTime(2026, 9, 7);
    final wednesday = DateTime(2026, 9, 9);

    test('counts for the days after it, and not before', () {
      expect(
        mayBePregnantOn(wednesday, pregnant: false, positiveTests: [monday]),
        isTrue,
      );
      expect(
        mayBePregnantOn(
          DateTime(2026, 9, 6),
          pregnant: false,
          positiveTests: [monday],
        ),
        isFalse,
      );
      expect(
        mayBePregnantOn(
          monday.add(const Duration(days: positiveTestCountsDays + 1)),
          pregnant: false,
          positiveTests: [monday],
        ),
        isFalse,
      );
    });

    test('stops once the pregnancy is recorded as ended', () {
      expect(
        mayBePregnantOn(
          DateTime(2026, 9, 20),
          pregnant: false,
          positiveTests: [monday],
          endedOn: DateTime(2026, 9, 15),
        ),
        isFalse,
      );
      // An end recorded before the test is an earlier pregnancy.
      expect(
        mayBePregnantOn(
          wednesday,
          pregnant: false,
          positiveTests: [monday],
          endedOn: DateTime(2026, 8, 1),
        ),
        isTrue,
      );
    });

    test('light bleeding two days later gets the pregnancy advice', () {
      final logs = [
        DailyLog(date: monday, pregnancyTest: 'Positive'),
        DailyLog(date: wednesday, flow: FlowIntensity.light),
      ];
      final pregnant = mayBePregnantOn(
        wednesday,
        pregnant: false,
        positiveTests: positiveTestDays(logs),
      );
      expect(
        urgentAdviceFor(logs.last, pregnant: pregnant)?.reason,
        UrgentReason.pregnancy,
      );
    });
  });
}
