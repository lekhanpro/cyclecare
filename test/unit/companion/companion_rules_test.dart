import 'dart:math';

import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/pet/domain/check_in.dart';
import 'package:cyclecare/features/pet/domain/companion_day.dart';
import 'package:cyclecare/features/pet/domain/companion_notes.dart';
import 'package:cyclecare/features/pet/domain/companion_record.dart';
import 'package:cyclecare/features/pet/domain/found_things.dart';
import 'package:cyclecare/features/pet/domain/garden.dart';
import 'package:cyclecare/features/pet/domain/moments.dart';
import 'package:cyclecare/features/pet/domain/temper.dart';
import 'package:cyclecare/features/pet/pet_models.dart';
import 'package:cyclecare/features/pet/rig/pet_rig_engine.dart' show PetMood;
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/life_stage.dart';
import 'package:cyclecare/features/tracking/domain/tracking_options.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

const _pet = CompanionState(type: PetType.cat, name: 'Miso');

/// A log with every private field filled in and nothing else.
DailyLog _private(DateTime date, [int seed = 0]) => DailyLog(
  date: date,
  intimacy: 'Partnered',
  protection: 'Condom',
  libido: 'High',
  pregnancyTest: 'Positive',
  testNote: 'secret test note $seed',
  medicineTaken: true,
  medicineName: 'Ibuprofen',
  medicineDose: '200 mg',
  weightKg: 61.5,
  heightCm: 170,
  notes: 'secret diary $seed',
);

void main() {
  group('moments and found things', () {
    test('164 moments give all 24, at the promised points', () {
      expect(foundThings, hasLength(24));
      expect(foundThings.map((t) => t.id).toSet(), hasLength(24));
      const points = [1, 3, 6, 10, 15, 21, 28, 36, 44];
      for (var i = 0; i < points.length; i++) {
        expect(thingsForMoments(points[i] - 1), i);
        expect(thingsForMoments(points[i]), i + 1);
      }
      expect(thingsForMoments(163), 23);
      expect(thingsForMoments(164), 24);
      expect(thingsForMoments(5000), 24);
    });

    test('a day is worth three at most, however much is recorded', () {
      final day = companionDay(
        logs: [
          DailyLog(
            date: today,
            moods: const ['Calm', 'Happy'],
            symptoms: const ['Cramps', 'Headache'],
            sleepHours: 8,
            waterMl: 900,
          ),
        ],
      );
      final state = _pet.copyWith(
        bonus: {
          dayKey(today):
              CompanionState.breathBit | CompanionState.smallThingBit,
        },
      );
      expect(totalMoments(state, day.records.values), 3);
    });

    test('a day written down later counts the same', () {
      final day = companionDay(
        logs: [
          for (var i = 0; i < 6; i++) DailyLog(date: ago(i), mood: 'Calm'),
        ],
      );
      expect(totalMoments(_pet, day.records.values), 6);
      // Days before the companion came are in the imported number.
      expect(
        totalMoments(
          _pet.copyWith(since: ago(2), importedMoments: 3),
          day.records.values,
        ),
        6,
      );
    });

    test('one thing at a time, and what was found stays found', () {
      final records = companionDay(
        logs: [
          for (var i = 0; i < 12; i++) DailyLog(date: ago(i), mood: 'Calm'),
        ],
      ).records.values;
      expect(dueFind(_pet, records)!.id, 'pebble');
      final kept = _pet.copyWith(found: ['pebble', 'acorn', 'button']);
      expect(dueFind(kept, records)!.id, 'feather');
      // Fewer records than before: nothing is due, and nothing is taken.
      expect(dueFind(kept, const []), isNull);
      expect(kept.found, hasLength(3));
    });
  });

  group('garden', () {
    test('each kind of record has its plant', () {
      PlantKind of(DailyLog log) => plantFor(CompanionRecord.from(log)!);
      final d = today;
      expect(
        of(DailyLog(date: d, flow: FlowIntensity.light, painLevel: 9)),
        PlantKind.shrub,
      );
      expect(of(DailyLog(date: d, painLevel: 7)), PlantKind.fern);
      expect(
        of(DailyLog(date: d, symptoms: const ['Cramps'], energy: 'High')),
        PlantKind.fern,
      );
      expect(of(DailyLog(date: d, energy: 'High')), PlantKind.plume);
      expect(
        of(DailyLog(date: d, exerciseTypes: const ['Yoga'])),
        PlantKind.plume,
      );
      expect(of(DailyLog(date: d, mood: 'Happy')), PlantKind.daisy);
      expect(of(DailyLog(date: d, sleepHours: 7)), PlantKind.bell);
      expect(of(DailyLog(date: d, energy: 'Low')), PlantKind.bell);
      expect(of(DailyLog(date: d, painLevel: 0)), PlantKind.clover);
      expect(
        of(DailyLog(date: d, flow: FlowIntensity.none, waterMl: 0)),
        PlantKind.clover,
      );
    });

    test('one bed for each cycle, newest first, and it follows the logs', () {
      final p = periods(cycleDay: 10);
      final logs = [
        DailyLog(date: today, mood: 'Calm'),
        DailyLog(date: ago(12), mood: 'Calm'),
        DailyLog(date: ago(40), mood: 'Calm'),
      ];
      final beds = buildGarden(companionDay(periods: p, logs: logs));
      expect(beds, hasLength(3));
      expect(beds.first.isCurrent, isTrue);
      expect(beds.first.plants.single.day, 10);
      expect(beds[1].title, '28-day cycle');
      // The log is deleted: so is its plant, and its empty old bed.
      final fewer = buildGarden(
        companionDay(periods: p, logs: logs.take(1).toList()),
      );
      expect(fewer, hasLength(1));
      expect(
        buildGarden(companionDay(periods: p)).single.plants,
        isEmpty,
        reason: 'the bed going on is there before anything grows in it',
      );
    });

    test('pregnancy, birth and loss are laid out by month', () {
      for (final policy in [pregnant, postpartum]) {
        final beds = buildGarden(
          companionDay(
            periods: periods(cycleDay: 90),
            logs: [
              DailyLog(date: today, mood: 'Calm'),
              DailyLog(date: ago(40), mood: 'Calm'),
            ],
            policy: policy,
          ),
        );
        expect(beds.any((b) => b.isCycle), isFalse);
        expect(beds.map((b) => b.title), ['December 2026', 'November 2026']);
        expect(
          beds.expand((b) => b.plants).every((p) => p.phase == null),
          isTrue,
        );
      }
    });

    test('a gap too long to be one cycle becomes months', () {
      final beds = buildGarden(
        companionDay(
          periods: periods(cycleDay: 200, cycles: 1),
          logs: [DailyLog(date: ago(100), mood: 'Calm')],
        ),
      );
      expect(beds.every((b) => !b.isCycle), isTrue);
    });

    test('a plant looks the same every time, within its limits', () {
      for (var i = 0; i < 400; i++) {
        GardenPlant plant() => GardenPlant(
          record: CompanionRecord(date: ago(i)),
          day: 1,
          kind: PlantKind.daisy,
        );
        final a = plant(), b = plant();
        expect((a.scale, a.lean, a.nudge), (b.scale, b.lean, b.nudge));
        expect(a.scale, inInclusiveRange(.88, 1.12));
        expect(a.lean, inInclusiveRange(-6, 6));
      }
    });

    test('the fact above the garden needs enough cycles and enough days', () {
      List<DailyLog> logs(int perCycle) => [
        for (var c = 1; c <= 4; c++)
          for (var d = 0; d < perCycle; d++)
            DailyLog(
              date: ago(9 + c * 28 - 18 - d),
              mood: 'Calm',
              symptoms: d == 0 && c != 2 ? const ['Fatigue'] : const [],
            ),
      ];
      expect(
        gardenFact(companionDay(periods: periods(), logs: logs(5))),
        'You noted fatigue on day 19 in 3 of 4 cycles.',
      );
      expect(
        gardenFact(companionDay(periods: periods(), logs: logs(4))),
        isNull,
      );
      expect(
        gardenFact(companionDay(periods: periods(cycles: 1), logs: logs(5))),
        isNull,
      );
    });
  });

  group('notes', () {
    CompanionNote? note(CompanionDay day, [CompanionState state = _pet]) =>
        buildNote(day, state);

    test('a hard day comes first, and before a note already shown', () {
      final day = companionDay(
        periods: periods(cycleDay: 2),
        logs: [DailyLog(date: today, painLevel: 8)],
      );
      final shown = _pet.copyWith(
        noteHistory: {NoteRule.periodDay.name: dayKey(today)},
      );
      expect(note(day, shown)!.rule, NoteRule.hardDay);
    });

    test('a symptom is quoted with how many cycles it was in', () {
      final day = companionDay(
        periods: periods(),
        logs: [
          DailyLog(date: ago(28), symptoms: const ['Headache']),
          DailyLog(date: ago(57), symptoms: const ['Headache']),
          DailyLog(date: ago(3), mood: 'Calm'),
        ],
      );
      expect(
        note(day)!.text,
        'You noted headache around now in 2 of your last 3 cycles.',
      );
      // Once in three cycles is not a pattern.
      final once = companionDay(
        periods: periods(),
        logs: [
          DailyLog(date: ago(28), symptoms: const ['Headache']),
        ],
      );
      expect(note(once)!.rule, isNot(NoteRule.symptomPattern));
    });

    test('a period day is counted from what was recorded', () {
      final day = companionDay(
        periods: periods(cycleDay: 2),
        logs: [DailyLog(date: today, flow: FlowIntensity.medium)],
      );
      expect(note(day)!.text, 'Day 2 of your period. Slow is allowed.');
    });

    test('sleep needs five of seven nights', () {
      List<DailyLog> nights(int n) => [
        for (var i = 0; i < n; i++)
          DailyLog(date: ago(i), sleepHours: i.isEven ? 7 : 8),
      ];
      expect(
        note(companionDay(logs: nights(5)))!.text,
        'You slept about 7.5 hours a night across 5 recorded nights.',
      );
      expect(note(companionDay(logs: nights(4)))!.rule, isNot(NoteRule.sleep));
    });

    test('the next period is a range, and only where one may be shown', () {
      final p = periods(cycleDay: 27);
      final logs = [DailyLog(date: ago(8), mood: 'Calm')];
      final day = companionDay(periods: p, logs: logs);
      expect(note(day)!.rule, NoteRule.nextPeriod);
      expect(note(day)!.text, contains('estimated'));
      for (final policy in [hormonal, pregnant, postpartum]) {
        expect(
          note(companionDay(periods: p, logs: logs, policy: policy))!.rule,
          isNot(NoteRule.nextPeriod),
        );
      }
      // One complete cycle is not a history.
      expect(
        note(
          companionDay(periods: periods(cycleDay: 27, cycles: 1), logs: logs),
        )!.rule,
        isNot(NoteRule.nextPeriod),
      );
    });

    test('a reason rests for a week and a note lasts its day', () {
      final day = companionDay(
        periods: periods(cycleDay: 2),
        logs: [DailyLog(date: today, flow: FlowIntensity.medium)],
      );
      CompanionState shown(int daysAgo) => _pet.copyWith(
        noteHistory: {NoteRule.periodDay.name: dayKey(ago(daysAgo))},
      );
      expect(note(day, shown(0))!.rule, NoteRule.periodDay);
      expect(note(day, shown(1))!.rule, isNot(NoteRule.periodDay));
      expect(note(day, shown(6))!.rule, isNot(NoteRule.periodDay));
      expect(note(day, shown(7))!.rule, NoteRule.periodDay);
    });

    test('coming back is greeted once and never counted', () {
      final day = companionDay(
        logs: [DailyLog(date: ago(60), mood: 'Sad')],
      );
      final away = _pet.copyWith(lastVisit: dayKey(ago(40)));
      expect(
        note(day, away)!.text,
        'Good to see you. Nothing here needed looking after.',
      );
      expect(
        note(day, _pet.copyWith(lastVisit: dayKey(ago(3))))!.rule,
        isNot(NoteRule.welcomeBack),
      );
    });

    test('privacy mode, quiet and off', () {
      final day = companionDay(
        periods: periods(cycleDay: 2),
        logs: [DailyLog(date: today, flow: FlowIntensity.medium)],
        privacyMode: true,
      );
      expect(note(day)!.rule, NoteRule.idle);
      expect(note(day, _pet.copyWith(notesEnabled: false)), isNull);
      for (final v in [CompanionVisibility.quiet, CompanionVisibility.hide]) {
        expect(note(day, _pet.copyWith(visibility: v)), isNull);
      }
    });

    test('after a loss nothing is quoted, suggested or brought up', () {
      final day = companionDay(
        periods: periods(cycleDay: 70),
        logs: [
          for (var i = 0; i < 7; i++)
            DailyLog(date: ago(i), sleepHours: 6, painLevel: 8),
        ],
        policy: postpartum,
        loss: true,
      );
      expect(note(day)!.text, 'Miso is here with you.');
      expect(smallThingsFor(day), isEmpty);
      expect(day.label, isNull);
      expect(restingMood(day, DateTime(2026, 12, 26, 12)), PetMood.calm);
    });
  });

  test('no phase, period or cycle is named where it may not be', () {
    final logs = [DailyLog(date: today, flow: FlowIntensity.light)];
    for (final policy in [pregnant, postpartum]) {
      final day = companionDay(
        periods: periods(cycleDay: 3),
        logs: logs,
        policy: policy,
      );
      expect(day.label, isNull);
      expect(day.phase, isNull);
      expect(day.gentle, isFalse);
      final said = [
        buildNote(day, _pet)!.text,
        for (final bed in buildGarden(day)) ...[bed.title, bed.dates],
        for (final thing in smallThingsFor(day)) thing.text,
      ].join(' ').toLowerCase();
      for (final word in ['period', 'phase', 'cycle', 'ovulation', 'fertile']) {
        expect(said, isNot(contains(word)), reason: '${policy.stage}');
      }
    }
    // Later than estimated: the day is a fact, the phase would be a guess.
    final late = companionDay(periods: periods(cycleDay: 36));
    expect(late.phase, isNull);
    expect(late.label, 'Day 36');
    expect(companionDay(periods: periods(), policy: hormonal).label, 'Day 10');
    expect(companionDay().label, isNull);
  });

  test('small things fit the day, swap three times and leave on request', () {
    var day = companionDay(
      periods: periods(cycleDay: 2),
      logs: [DailyLog(date: today, flow: FlowIntensity.medium)],
    );
    expect(smallThingsFor(day).map((t) => t.id), contains('feet_up'));
    expect(
      smallThingsFor(companionDay(logs: [DailyLog(date: today, painLevel: 7)])),
      isEmpty,
    );
    day = companionDay(periods: periods());
    var state = _pet;
    final seen = <String>{smallThingToday(day, state)!.id};
    var swaps = 0;
    while (nextSmallThing(day, state) != null) {
      final next = nextSmallThing(day, state)!;
      state = state.copyWith(
        questDay: dayKey(today),
        questShown: [
          if (state.questShown.isEmpty) smallThingToday(day, state)!.id,
          ...state.questShown,
          next.id,
        ],
      );
      expect(seen.add(next.id), isTrue, reason: 'never the same one again');
      expect(smallThingToday(day, state)!.id, next.id);
      swaps++;
    }
    expect(swaps, smallThingSwaps);
    expect(smallThingToday(day, state.copyWith(questDone: true)), isNull);
    // Offered this week already: something else today.
    final id = smallThingToday(day, _pet)!.id;
    expect(
      smallThingToday(
        day,
        _pet.copyWith(questHistory: {id: dayKey(ago(3))}),
      )!.id,
      isNot(id),
    );
  });

  test('private fields never influence anything that can be seen', () {
    final random = Random(3);
    List<T> some<T>(List<T> from) => [
      for (final item in from)
        if (random.nextInt(from.length) == 0) item,
    ];
    T? maybe<T>(T value) => random.nextBool() ? value : null;
    for (var round = 0; round < 60; round++) {
      final p = random.nextInt(4) == 0
          ? const <CycleEvent>[]
          : periods(cycleDay: 1 + random.nextInt(40));
      final open = <DailyLog>[], both = <DailyLog>[];
      for (var i = 0; i < 90; i++) {
        final date = ago(i);
        final hidden = _private(date, round);
        if (random.nextInt(3) == 0) {
          both.add(hidden); // A day with nothing but private fields.
          continue;
        }
        final log = DailyLog(
          date: date,
          moods: some(moodOptions),
          symptoms: some(catalogueSymptomOptions),
          painLevel: maybe(random.nextInt(11)),
          energy: maybe(energyOptions[random.nextInt(3)]),
          sleepHours: maybe(4.0 + random.nextInt(6)),
          careActions: some(careActionOptions),
        );
        open.add(log);
        both.add(
          log.copyWith(
            intimacy: hidden.intimacy,
            protection: hidden.protection,
            libido: hidden.libido,
            pregnancyTest: hidden.pregnancyTest,
            testNote: hidden.testNote,
            medicineTaken: hidden.medicineTaken,
            medicineName: hidden.medicineName,
            medicineDose: hidden.medicineDose,
            weightKg: hidden.weightKg,
            heightCm: hidden.heightCm,
            notes: hidden.notes,
          ),
        );
      }
      String all(List<DailyLog> logs) {
        final day = companionDay(periods: p, logs: logs);
        final note = buildNote(day, _pet);
        return [
          day.label,
          day.isNew,
          day.loggedToday,
          note?.rule,
          note?.text,
          smallThingToday(day, _pet)?.id,
          totalMoments(_pet, day.records.values),
          gardenFact(day),
          for (final bed in buildGarden(day)) ...[
            bed.title,
            for (final plant in bed.plants)
              '${plant.date} ${plant.kind} ${plant.record.summary}',
          ],
        ].join('\n');
      }

      // An ovulation test is private too, but it is allowed to move the app's
      // one shared estimate, which the companion repeats as Home shows it.
      // Nothing worked out here may change with it.
      final tested = companionDay(
        periods: p,
        logs: [
          for (final log in both) log.copyWith(ovulationTest: 'Positive'),
        ],
      );
      final plain = companionDay(periods: p, logs: both);
      expect(tested.records.keys, plain.records.keys);
      expect(
        tested.records.values.map((r) => r.signature),
        plain.records.values.map((r) => r.signature),
      );
      expect(gardenFact(tested), gardenFact(plain));

      final seen = all(both);
      expect(seen, all(open));
      for (final secret in [
        'secret',
        'Ibuprofen',
        'Condom',
        'Partnered',
        '61.5',
      ]) {
        expect(seen, isNot(contains(secret)));
      }
    }
  });

  test('a tag someone wrote is not repeated back', () {
    final record = CompanionRecord.from(
      DailyLog(date: today, symptoms: const ['my own words', 'Cramps']),
    )!;
    expect(record.symptoms, ['Cramps']);
    // It is a recorded day all the same.
    final only = CompanionRecord.from(
      DailyLog(date: today, symptoms: const ['my own words']),
    )!;
    expect(only.summary, 'A day you recorded');
    expect(plantFor(only), PlantKind.clover);
    expect(CompanionRecord.from(_private(today)), isNull);
  });

  test('the check-in writes what was touched and nothing else', () {
    final stored = _private(today).copyWith(
      moods: ['Grumpy', 'Calm'],
      symptoms: ['Acne', 'Cramps', 'my own words'],
      energy: 'Low',
      painLevel: 3,
      flow: FlowIntensity.light,
    );
    final before = CheckIn.of(stored, offered: moodOptions);
    expect(before.moods, {'Calm'});
    expect(before.symptoms, {'Cramps'});
    // Nothing was changed: nothing is written.
    expect(before.applyTo(stored, before: before).toJson(), stored.toJson());
    // Meanwhile water was added on Home. It stays.
    final latest = stored.copyWith(waterMl: 500);
    final after = before.copyWith(
      moods: {'Happy'},
      symptoms: {'Fatigue'},
      energy: 'High',
    );
    expect(
      after.applyTo(latest, before: before).toJson(),
      latest
          .copyWith(
            moods: ['Grumpy', 'Happy'],
            symptoms: ['Acne', 'my own words', 'Fatigue'],
            energy: 'High',
          )
          .toJson(),
    );
    // Skipping every question leaves a blank day blank.
    const empty = CheckIn();
    expect(
      empty.applyTo(DailyLog(date: today), before: empty).hasObservations,
      isFalse,
    );
  });

  test('it sleeps at night, and is soft on a hard day or a period', () {
    DateTime at(int hour) => DateTime(2026, 12, 26, hour);
    final plain = companionDay(logs: [DailyLog(date: today, painLevel: 0)]);
    expect(restingMood(plain, at(12)), PetMood.calm);
    expect(restingMood(plain, at(21)), PetMood.sleepy);
    expect(restingMood(plain, at(23)), PetMood.asleep);
    expect(restingMood(plain, at(4)), PetMood.asleep);
    final hurting = companionDay(logs: [DailyLog(date: today, painLevel: 8)]);
    expect(restingMood(hurting, at(12)), PetMood.tender);
    final period = companionDay(periods: periods(cycleDay: 2));
    expect(restingMood(period, at(12)), PetMood.tender);
    expect(
      restingMood(
        companionDay(
          logs: [DailyLog(date: today, energy: 'Low')],
        ),
        at(12),
      ),
      PetMood.sleepy,
    );
  });

  test('beds cross the clock change without losing a day', () {
    final day = companionDay(
      periods: [CycleEvent(id: 'a', startDate: ago(30))],
      logs: [
        for (var i = 0; i <= 30; i++) DailyLog(date: ago(i), mood: 'Calm'),
      ],
    );
    final bed = buildGarden(day).single;
    expect(bed.length, 31);
    expect(bed.plants.map((p) => p.day), List.generate(31, (i) => i + 1));
    expect(calendarDaysBetween(bed.start, bed.end), 30);
    expect(day.policy.stage, LifeStage.cycling);
  });
}
