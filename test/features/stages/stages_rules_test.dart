import 'package:cyclecare/core/storage/storage_registry.dart';
import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/stages/domain/after_birth.dart';
import 'package:cyclecare/features/stages/domain/antenatal_schedules.dart';
import 'package:cyclecare/features/stages/domain/fertility_chart.dart';
import 'package:cyclecare/features/stages/domain/first_period.dart';
import 'package:cyclecare/features/stages/domain/movement_diary.dart';
import 'package:cyclecare/features/stages/domain/pregnancy_foods.dart';
import 'package:cyclecare/features/stages/domain/two_week_wait.dart';
import 'package:cyclecare/features/stages/application/first_period_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/life_stage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final today = DateTime(2026, 12, 26);

  group('baby movements', () {
    MovementSession s(
      String id,
      DateTime at,
      MovementFeel feel, [
      Set<MovementKind> kinds = const {},
    ]) => MovementSession(id: id, at: at, feel: feel, kinds: kinds);

    test('a pattern is words, never a count or a target', () {
      final sessions = [
        s('a', DateTime(2026, 12, 25, 20), MovementFeel.usual, {
          MovementKind.kicks,
        }),
        s('b', DateTime(2026, 12, 24, 21), MovementFeel.usual, {
          MovementKind.kicks,
          MovementKind.rolls,
        }),
        s('c', DateTime(2026, 12, 23, 9), MovementFeel.usual, {
          MovementKind.rolls,
        }),
        s('d', DateTime(2026, 12, 22, 20), MovementFeel.less),
        // Outside the 14 days.
        s('e', DateTime(2026, 11, 1, 3), MovementFeel.usual),
      ];
      final pattern = MovementRules.pattern(sessions, today);
      expect(pattern.usualSessions, 3);
      expect(pattern.dayParts.first, DayPart.evening);
      expect(pattern.whenLine, 'Often noticed: evening and morning.');
      expect(pattern.kindLine, 'Often felt as: kicks and rolls.');
      expect(pattern.whenLine, isNot(matches(RegExp(r'\d'))));
    });

    test('anything not usual in the last day asks for a call now', () {
      final now = DateTime(2026, 12, 26, 10);
      for (final feel in MovementFeel.values) {
        final sessions = [s('a', now.subtract(const Duration(hours: 2)), feel)];
        expect(
          MovementRules.callNowFor(sessions, now),
          feel != MovementFeel.usual,
        );
      }
      expect(
        MovementRules.callNowFor([
          s('a', now.subtract(const Duration(days: 2)), MovementFeel.less),
        ], now),
        isFalse,
      );
    });

    test('an earlier pregnancy is kept but never shown', () {
      final all = [
        s('old', DateTime(2025, 3, 1), MovementFeel.usual),
        s('new', DateTime(2026, 12, 1), MovementFeel.usual),
      ];
      expect(
        MovementRules.current(all, DateTime(2026, 6, 1)).map((x) => x.id),
        ['new'],
      );
    });

    test('an unreadable feeling reads as unsure, never usual', () {
      final read = MovementSession.fromJson({
        'id': 'x',
        'at': today.toIso8601String(),
        'feel': 'something new',
      });
      expect(read!.feel, MovementFeel.unsure);
      final round = MovementSession.fromJson(
        s('y', today, MovementFeel.usual, {MovementKind.hiccups}).toJson(),
      );
      expect(round!.kinds, {MovementKind.hiccups});
    });

    test('the advice says to call now and not to use a doppler', () {
      expect(MovementRules.callAdvice, contains('straight away'));
      expect(MovementRules.noWait, contains('Do not wait until tomorrow'));
      expect(MovementRules.noDoppler, contains('doppler'));
    });
  });

  group('antenatal schedules', () {
    test('every id is unique and every schedule is sourced', () {
      final ids = [
        for (final r in AntenatalRegion.values) ...[
          for (final c in AntenatalSchedule.of(r).contacts) c.id,
          for (final i in AntenatalSchedule.of(r).allItems) i.id,
          for (final i in packingExtras[r]!) i.id,
        ],
      ];
      expect(ids.toSet(), hasLength(ids.length));
      for (final r in AntenatalRegion.values) {
        final schedule = AntenatalSchedule.of(r);
        expect(schedule.sources, isNotEmpty);
        for (final c in schedule.contacts) {
          expect(c.fromWeek, lessThanOrEqualTo(c.toWeek));
        }
      }
    });

    test('the current or next contact follows the week', () {
      final uk = AntenatalSchedule.uk;
      expect(uk.nowOrNext(10)!.id, 'uk.booking');
      expect(uk.nowOrNext(17)!.id, 'uk.anomaly');
      expect(uk.nowOrNext(42), isNull);
      expect(AntenatalSchedule.india.nowOrNext(27)!.id, 'in.gdm');
      expect(AntenatalSchedule.india.nowOrNext(30)!.id, 'in.third');
      expect(AntenatalSchedule.us.nowOrNext(37)!.id, 'us.gbs');
    });
  });

  group('foods', () {
    test('search finds a food by another name', () {
      expect(
        searchFoods('brie').single.name,
        'Soft mould-ripened and soft blue cheese',
      );
      expect(searchFoods('COFFEE').single.name, 'Caffeine');
      expect(searchFoods(''), hasLength(pregnancyFoods.length));
      expect(searchFoods('zzzz'), isEmpty);
    });

    test('every food names its source', () {
      for (final f in pregnancyFoods) {
        expect(f.sources, isNotEmpty, reason: f.name);
      }
    });
  });

  group('fertility chart', () {
    DailyLog t(
      DateTime d,
      double c, {
      String? lh,
      bool usual = true,
      String? intimacy,
    }) => DailyLog(
      date: d,
      temperatureCelsius: c,
      temperatureContext: usual ? const ['Usual conditions'] : const [],
      ovulationTest: lh,
      intimacy: intimacy,
    );

    test('cover line and shift follow the rule in ovulation_signals', () {
      final start = DateTime(2026, 11, 1);
      final logs = [
        for (var d = 0; d < 20; d++)
          t(
            addCalendarDays(start, d),
            d < 12 ? 36.3 + (d % 3) * 0.05 : 36.75,
            lh: d == 10 ? 'Positive' : null,
            intimacy: d == 9 ? 'Partnered' : null,
          ),
      ];
      final cycles = buildFertilityCycles(
        periods: [
          CycleEvent(id: 'a', startDate: start),
          CycleEvent(id: 'b', startDate: addCalendarDays(start, 28)),
        ],
        logs: logs,
        today: DateTime(2026, 12, 3),
      );
      expect(cycles, hasLength(2));
      final first = cycles.first;
      expect(first.complete, isTrue);
      expect(first.length, 28);
      expect(first.shiftStart, 13);
      expect(first.shiftDays, {13, 14, 15});
      expect(first.lastLowDay, 12);
      expect(first.coverline, closeTo(36.4, 1e-9));
      expect(first.days.firstWhere((d) => d.cycleDay == 11).lhPositive, isTrue);
      expect(first.days.firstWhere((d) => d.cycleDay == 10).intimacy, isTrue);
      expect(cycles.last.complete, isFalse);
      expect(cycles.last.length, 5);
      expect(chartReading(first).first, contains('does not confirm'));
    });

    test('disturbed readings never make a shift', () {
      final start = DateTime(2026, 11, 1);
      final cycles = buildFertilityCycles(
        periods: [CycleEvent(id: 'a', startDate: start)],
        logs: [
          for (var d = 0; d < 15; d++)
            t(addCalendarDays(start, d), d < 8 ? 36.3 : 36.8, usual: false),
        ],
        today: DateTime(2026, 11, 20),
      );
      expect(cycles.single.hasShift, isFalse);
      expect(cycles.single.coverline, isNull);
    });
  });

  group('two week wait', () {
    CyclePrediction prediction({DateTime? evidence}) => CyclePrediction(
      nextPeriodStart: DateTime(2027, 1, 5),
      nextPeriodEnd: DateTime(2027, 1, 9),
      ovulationDate: DateTime(2026, 12, 22),
      fertileWindowStart: DateTime(2026, 12, 17),
      fertileWindowEnd: DateTime(2026, 12, 23),
      averageCycleLength: 28,
      averagePeriodLength: 5,
      confidence: 0.7,
      isIrregular: false,
      cycleDay: 21,
      daysUntilPeriod: 10,
      phase: 'Luteal',
      isLate: false,
      daysLate: 0,
      periodRangeDays: 2,
      ovulationEvidenceDate: evidence,
    );

    test('after ovulation it counts to a reliable test day', () {
      final wait = TwoWeekWait.from(
        prediction: prediction(),
        today: today,
        fertilityAllowed: true,
      )!;
      expect(wait.daysSince(today), 4);
      expect(wait.daysToTest(today), 10);
      expect(wait.testReliableOn(DateTime(2027, 1, 5)), isTrue);
      expect(wait.fromSignal, isFalse);
    });

    test('nothing before ovulation, or when fertility is not allowed', () {
      expect(
        TwoWeekWait.from(
          prediction: prediction(),
          today: DateTime(2026, 12, 20),
          fertilityAllowed: true,
        ),
        isNull,
      );
      expect(
        TwoWeekWait.from(
          prediction: prediction(),
          today: today,
          fertilityAllowed: false,
        ),
        isNull,
      );
    });

    test('the known facts never read symptoms as signs', () {
      expect(twoWeekWaitKnown.join(' '), contains('does not read them'));
      expect(twoWeekWaitSources.map((s) => s.$1).join(), contains('NHS'));
    });
  });

  group('first period mode', () {
    EstimatePolicy policy({
      int starts = 0,
      TrackingGoal goal = TrackingGoal.trackPeriods,
      bool pregnant = false,
      bool predict = true,
    }) => resolveEstimatePolicy(
      goal: goal,
      pregnancyActive: pregnant,
      postpartum: false,
      hormonalContraception: false,
      predictPeriods: predict,
      firstPeriods: true,
      recordedPeriodStarts: starts,
    );

    test('no fertility, nothing late, no phases, whatever the goal', () {
      for (final goal in [
        TrackingGoal.trackPeriods,
        TrackingGoal.tryingToConceive,
        TrackingGoal.perimenopause,
      ]) {
        final p = policy(goal: goal, starts: 10);
        expect(p.fertility, isFalse);
        expect(p.late, isFalse);
        expect(p.phases, isFalse);
        expect(p.stage, LifeStage.cycling);
        expect(p.firstPeriods, isTrue);
      }
    });

    test('no period estimate before enough periods are recorded', () {
      expect(policy(starts: 0).period, isFalse);
      expect(policy(starts: 3).period, isFalse);
      expect(policy(starts: 3).explanation, contains('a few periods'));
      expect(policy(starts: 4).period, isTrue);
      expect(policy(starts: 4).explanation, isNull);
      expect(policy(starts: 6, predict: false).period, isFalse);
      expect(policy(starts: 6, predict: false).pause, EstimatePause.turnedOff);
    });

    test('a pregnancy still wins', () {
      expect(policy(pregnant: true).stage, LifeStage.pregnant);
    });

    test('without the mode nothing changes', () {
      final p = resolveEstimatePolicy(
        goal: TrackingGoal.tryingToConceive,
        pregnancyActive: false,
        postpartum: false,
        hormonalContraception: false,
        predictPeriods: true,
      );
      expect(p.fertility, isTrue);
      expect(p.firstPeriods, isFalse);
    });

    test('the mode is stored additively and reads back', () {
      final mode = FirstPeriodMode.fromJson(
        FirstPeriodMode(on: true, firstPeriod: DateTime(2025, 1, 4)).toJson(),
      );
      expect(mode.on, isTrue);
      expect(mode.stageWith(recordedPeriods: 0), FirstPeriodStage.firstYears);
      expect(
        const FirstPeriodMode(on: true).stageWith(recordedPeriods: 0),
        FirstPeriodStage.notYet,
      );
      expect(mode.pastFirstYears(DateTime(2027, 1, 4)), isTrue);
      expect(mode.pastFirstYears(DateTime(2027, 1, 3)), isFalse);
      expect(FirstPeriodMode.fromJson(const {}).on, isFalse);
    });

    test('the guide says nothing about fertility, sex or pregnancy', () {
      final words = [
        ...FirstPeriodGuide.signs,
        ...FirstPeriodGuide.pack,
        for (final t in FirstPeriodGuide.products) ...t.lines,
        ...FirstPeriodGuide.tellSomeone,
        ...FirstPeriodGuide.varies,
        ...FirstPeriodGuide.seeDoctor,
      ].join(' ').toLowerCase();
      for (final banned in ['fertil', 'ovulat', 'sex', 'pregnan', 'conceiv']) {
        expect(words, isNot(contains(banned)), reason: banned);
      }
    });
  });

  group('after birth', () {
    test('a forgotten timer closes without a time', () {
      final now = DateTime(2026, 12, 26, 12);
      final feeds = AfterBirthRules.closeForgotten([
        FeedRecord(
          id: 'a',
          start: DateTime(2026, 12, 26, 8),
          way: FeedWay.left,
        ),
        FeedRecord(
          id: 'b',
          start: DateTime(2026, 12, 26, 11, 30),
          way: FeedWay.right,
        ),
      ], now);
      expect(feeds[0].running, isFalse);
      expect(feeds[0].minutes, isNull);
      expect(feeds[1].running, isTrue);
      expect(AfterBirthRules.running(feeds)!.id, 'b');
    });

    test('nappies are counted as facts for one day', () {
      final day = AfterBirthRules.nappiesOn([
        NappyRecord(
          id: '1',
          at: DateTime(2026, 12, 26, 1),
          kind: NappyKind.wet,
        ),
        NappyRecord(
          id: '2',
          at: DateTime(2026, 12, 26, 5),
          kind: NappyKind.both,
        ),
        NappyRecord(
          id: '3',
          at: DateTime(2026, 12, 25, 5),
          kind: NappyKind.dirty,
        ),
      ], today);
      expect(day, (wet: 2, dirty: 1));
    });

    test('an area marked worse brings its warning signs', () {
      final check = RecoveryCheck.fromJson(
        RecoveryCheck(
          id: 'r',
          at: today,
          answers: const {
            RecoveryArea.legs: RecoveryAnswer.worse,
            RecoveryArea.mood: RecoveryAnswer.settling,
          },
        ).toJson(),
      )!;
      expect(check.worse, [RecoveryArea.legs]);
      final signs = AfterBirthRules.signsFor(check.worse);
      expect(signs.single.now, isTrue);
      expect(signs.single.sign, contains('one leg'));
      for (final area in RecoveryArea.values) {
        expect(AfterBirthRules.signsFor([area]), isNotEmpty, reason: '$area');
      }
    });

    test('mood is signposting, not the copyrighted questionnaire', () {
      final words = AfterBirthRules.moodSignpost.join(' ').toLowerCase();
      expect(words, contains('health visitor'));
      expect(words, isNot(contains('in the past 7 days')));
    });
  });

  test('every stage key is in the registry and the backup', () {
    for (final key in [
      'cc.stages.movements.v1',
      'cc.stages.antenatal.v1',
      'cc.stages.first_period.v1',
      'cc.stages.feeds.v1',
      'cc.stages.nappies.v1',
      'cc.stages.recovery.v1',
    ]) {
      expect(storageKeys[key]?.kind, StorageKind.backup, reason: key);
    }
  });
}
