import 'package:cyclecare/core/utils/units.dart';
import 'package:cyclecare/features/pet/domain/companion_record.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/daily_log_validator.dart';
import 'package:cyclecare/features/tracking/domain/hydration.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final day = DateTime(2026, 5, 4);

  group('progress', () {
    test('no goal: no fraction, percentage, remaining or "reached" claim', () {
      final progress = hydrationProgress(
        DailyLog(date: day, waterMl: 3000),
      );
      expect(progress.hasGoal, isFalse);
      expect(progress.fraction, isNull);
      expect(progress.percent, isNull);
      expect(progress.remainingMl, isNull);
      expect(progress.goalReached, isFalse);
      expect(progress.summary, '3,000 ml logged');
      expect(progress.semanticsLabel, contains('No goal set'));
      expect(progress.semanticsLabel, isNot(contains('percent')));
    });

    test('a zero or negative goal is treated as no goal', () {
      for (final goal in [0, -100]) {
        final progress = HydrationProgress(loggedMl: 500, goalMl: goal);
        expect(progress.hasGoal, isFalse);
        expect(progress.fraction, isNull);
      }
    });

    test('with a goal: fraction capped at 1, percent uncapped', () {
      const half = HydrationProgress(loggedMl: 1000, goalMl: 2000);
      expect(half.fraction, 0.5);
      expect(half.percent, 50);
      expect(half.remainingMl, 1000);
      expect(half.goalReached, isFalse);
      expect(half.summary, '1,000 ml of 2,000 ml');

      const over = HydrationProgress(loggedMl: 2500, goalMl: 2000);
      expect(over.fraction, 1.0);
      expect(over.percent, 125);
      expect(over.remainingMl, 0);
      expect(over.goalReached, isTrue);
      expect(over.semanticsLabel, contains('Goal reached'));
    });

    test('not logged is different from an explicit 0', () {
      final none = hydrationProgress(null, goalMl: 2000);
      expect(none.isLogged, isFalse);
      expect(none.totalMl, 0);
      expect(hydrationProgress(null).summary, 'No water logged yet');

      final zero = hydrationProgress(DailyLog(date: day, waterMl: 0));
      expect(zero.isLogged, isTrue);
      expect(zero.summary, '0 ml logged');
    });

    test('formatWaterMl groups thousands', () {
      expect(formatWaterMl(0), '0 ml');
      expect(formatWaterMl(250), '250 ml');
      expect(formatWaterMl(1250), '1,250 ml');
      expect(formatWaterMl(10000), '10,000 ml');
    });
  });

  group('addWater', () {
    test('creates a log for a day with none', () {
      final log = addWater(null, DateTime(2026, 5, 4, 15, 30), 250);
      expect(log.date, day);
      expect(log.waterMl, 250);
      expect(log.observationCount, 1);
    });

    test('preserves every other field of an existing log', () {
      final existing = DailyLog(
        date: day,
        flow: FlowIntensity.heavy,
        mood: 'Calm',
        symptoms: const ['Cramps', 'My tag'],
        painLevel: 6,
        intimacy: 'Protected',
        pregnancyTest: 'Negative',
        medicineName: 'Something',
        notes: 'Long day',
        waterMl: 500,
      );
      final updated = addWater(existing, day, 250);
      expect(updated.waterMl, 750);
      final before = existing.toJson()..remove('waterMl');
      final after = updated.toJson()..remove('waterMl');
      expect(after, before);
    });

    test('total is clamped to 0..maxDailyWaterMl and always validates', () {
      final nearMax = DailyLog(date: day, waterMl: maxDailyWaterMl - 100);
      final edit = WaterEdit.add(nearMax, day, 500);
      expect(edit.log.waterMl, maxDailyWaterMl);
      expect(edit.appliedMl, 100);
      expect(DailyLogValidator.isValid(edit.log), isTrue);

      final removing = WaterEdit.add(DailyLog(date: day, waterMl: 200), day, -500);
      expect(removing.log.waterMl, 0, reason: 'an explicit zero, not unlogged');
      expect(removing.appliedMl, -200);
    });

    test('maxDailyWaterMl matches what the log validator accepts', () {
      expect(
        DailyLogValidator.isValid(DailyLog(date: day, waterMl: maxDailyWaterMl)),
        isTrue,
      );
      expect(
        DailyLogValidator.isValid(
          DailyLog(date: day, waterMl: maxDailyWaterMl + 1),
        ),
        isFalse,
      );
    });

    test('a stored total above the cap is never lowered by adding', () {
      final legacy = DailyLog(date: day, waterMl: maxDailyWaterMl + 500);
      final edit = WaterEdit.add(legacy, day, 250);
      expect(edit.log.waterMl, maxDailyWaterMl + 500);
      expect(edit.isNoOp, isTrue);
    });

    test('removing from an unlogged day does not invent a zero', () {
      final existing = DailyLog(date: day, energy: 'Low');
      final edit = WaterEdit.add(existing, day, -250);
      expect(edit.log.waterMl, isNull);
      expect(edit.isNoOp, isTrue);

      final fresh = WaterEdit.add(null, day, 0);
      expect(fresh.isNoOp, isTrue);
      expect(fresh.log.hasObservations, isFalse);
    });

    test('a log for a different day is refused', () {
      expect(
        () => addWater(DailyLog(date: day), DateTime(2026, 5, 5), 250),
        throwsArgumentError,
      );
    });
  });

  group('undo', () {
    test('restores the previous total exactly', () {
      final existing = DailyLog(date: day, waterMl: 500, notes: 'a');
      final edit = WaterEdit.add(existing, day, 250);
      expect(edit.undo().waterMl, 500);
      expect(edit.undo().notes, 'a');
      expect(edit.undoLeavesEmptyLog(), isFalse);
    });

    test('restores "not logged" rather than 0', () {
      final existing = DailyLog(date: day, energy: 'High');
      final edit = WaterEdit.add(existing, day, 250);
      final undone = edit.undo();
      expect(undone.waterMl, isNull);
      expect(undone.energy, 'High');
      expect(undoWater(edit.log, previousMl: null).waterMl, isNull);
    });

    test('keeps fields edited after the change', () {
      final edit = WaterEdit.add(null, day, 250);
      expect(edit.createdLog, isTrue);
      final editedSince = edit.log.copyWith(painLevel: 3);
      final undone = edit.undo(editedSince);
      expect(undone.waterMl, isNull);
      expect(undone.painLevel, 3);
      expect(edit.undoLeavesEmptyLog(editedSince), isFalse);
      expect(edit.undoLeavesEmptyLog(), isTrue,
          reason: 'a log created only for water should be deleted on undo');
    });
  });

  test('amounts follow the chosen volume unit', () {
    final log = DailyLog(date: day, waterMl: 473);
    final oz = hydrationProgress(
      log,
      goalMl: VolumeUnit.ounces.toMillilitres(64),
      unit: VolumeUnit.ounces,
    );
    expect(oz.summary, '16 oz of 64 oz');
    expect(oz.semanticsLabel, contains('16 of 64 fluid ounces'));
    expect(hydrationProgress(log).summary, '473 ml logged');
    final record = CompanionRecord.from(log)!;
    expect(record.describe(volume: VolumeUnit.ounces), contains('16 oz of water'));
    expect(record.summary, contains('473 ml of water'));
  });
}
