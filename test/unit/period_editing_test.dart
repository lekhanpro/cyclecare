import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/period_editing.dart';
import 'package:flutter_test/flutter_test.dart';

final today = DateTime(2026, 6, 20);
DateTime ago(int days) => addCalendarDays(today, -days);

var _ids = 0;
PeriodBook book(List<CycleEvent> periods, {DateTime? on}) =>
    PeriodBook(periods, today: on ?? today, newId: () => 'new${_ids++}');

CycleEvent period(String id, int startAgo, {int? endAgo, int? through}) =>
    CycleEvent(
      id: id,
      startDate: ago(startAgo),
      endDate: endAgo == null ? null : ago(endAgo),
      confirmedThrough: through == null ? null : ago(through),
    );

void main() {
  group('starting', () {
    test('a first period is recorded with an unknown end', () {
      final edit = book([]).start(today);
      expect(edit.change.outcome, PeriodOutcome.started);
      expect(edit.periods.single.startDate, today);
      expect(edit.periods.single.endDate, isNull);
    });

    test('tapping again on day two continues the period', () {
      final edit = book([period('a', 1)]).start(today);
      expect(edit.change.outcome, PeriodOutcome.continued);
      final only = edit.periods.single;
      expect(only.id, 'a');
      expect(only.startDate, ago(1));
      expect(only.endDate, isNull, reason: 'still going, no end was given');
      expect(only.lastRecordedDay, today);
    });

    test('a day already inside a period changes nothing', () {
      final edit = book([period('a', 3, endAgo: 0)]).start(ago(1));
      expect(edit.change.outcome, PeriodOutcome.unchanged);
      expect(edit.change.changed, isFalse);
    });

    test('bleeding soon after a finished period asks instead of guessing', () {
      final periods = [period('a', 9, endAgo: 5)];
      final asked = book(periods).start(today);
      expect(asked.change.outcome, PeriodOutcome.needsDecision);
      expect(asked.change.nearby!.id, 'a');
      expect(asked.periods.length, 1);

      final same = book(periods).start(
        today,
        decision: PeriodDecision.samePeriod,
      );
      expect(same.periods.single.lastRecordedDay, today);
      final fresh = book(periods).start(
        today,
        decision: PeriodDecision.newPeriod,
      );
      expect(fresh.periods.map((p) => p.startDate), [today, ago(9)]);
    });

    test('a start a few days before a recorded one moves it', () {
      final edit = book([period('a', 0)]).start(ago(2));
      expect(edit.change.outcome, PeriodOutcome.movedEarlier);
      expect(edit.periods.single.id, 'a');
      expect(edit.periods.single.startDate, ago(2));
    });

    test('the future cannot be recorded', () {
      final edit = book([]).start(addCalendarDays(today, 1));
      expect(edit.change.outcome, PeriodOutcome.inFuture);
      expect(edit.periods, isEmpty);
    });

    test('a normal next cycle is a new period', () {
      final edit = book([period('a', 28, endAgo: 24)]).start(today);
      expect(edit.change.outcome, PeriodOutcome.started);
      expect(edit.periods.length, 2);
    });
  });

  group('ending', () {
    test('today or an earlier day closes the current period', () {
      expect(book([period('a', 4)]).end(today).periods.single.endDate, today);
      final edit = book([period('a', 4, through: 0)]).end(ago(1));
      expect(edit.periods.single.endDate, ago(1));
      expect(edit.periods.single.lastRecordedDay, ago(1));
    });

    test('nothing recent to end is reported, not invented', () {
      final edit = book([period('a', 40)]).end(today);
      expect(edit.change.outcome, PeriodOutcome.noPeriodToEnd);
    });
  });

  group('single days', () {
    test('removing the first, last or only day', () {
      final five = [period('a', 5, endAgo: 1)];
      expect(book(five).setDay(ago(5), false).periods.single.startDate, ago(4));
      expect(book(five).setDay(ago(1), false).periods.single.endDate, ago(2));
      expect(book([period('a', 5)]).setDay(ago(5), false).periods, isEmpty);
    });

    test('removing a middle day ends the period before it', () {
      final edit = book([period('a', 5, endAgo: 1)]).setDay(ago(3), false);
      expect(edit.periods.single.startDate, ago(5));
      expect(edit.periods.single.endDate, ago(4));
    });
  });

  group('painting', () {
    Set<DateTime> days(int from, int to) =>
        calendarDayRange(ago(from), ago(to)).toSet();

    test('runs of days become periods with ends', () {
      final edit = book([]).replaceDays({...days(60, 56), ...days(32, 29)});
      expect(
        edit.periods.map((p) => (p.startDate, p.endDate)),
        [(ago(32), ago(29)), (ago(60), ago(56))],
      );
    });

    test('a run reaching today stays open; one past day has no end', () {
      final edit = book([]).replaceDays({...days(2, 0), ago(40)});
      expect(edit.periods.first.endDate, isNull);
      expect(edit.periods.first.lastRecordedDay, today);
      expect(edit.periods.last.endDate, isNull);
    });

    test('untouched periods keep everything, even an unknown end', () {
      final noted = period('a', 60).copyWith(notes: 'Kept', flow: FlowIntensity.heavy);
      final edit = book([noted]).replaceDays({ago(60), ...days(30, 27)});
      expect(edit.periods.last.toJson(), noted.toJson());
      expect(edit.periods.length, 2);
    });

    test('growing a period keeps its id, notes and exclusion', () {
      final noted = period('a', 30, endAgo: 28).copyWith(
        notes: 'Kept',
        excludeFromPredictions: true,
        predictionExclusionReason: 'Travel',
      );
      final only = book([noted]).replaceDays(days(31, 26)).periods.single;
      expect(only.id, 'a');
      expect(only.notes, 'Kept');
      expect(only.predictionExclusionReason, 'Travel');
      expect((only.startDate, only.endDate), (ago(31), ago(26)));
    });

    test('history outside the painted range is left alone', () {
      final edit = book([period('old', 90, endAgo: 86), period('a', 30, endAgo: 26)])
          .replaceDays({}, from: ago(40), to: today);
      expect(edit.periods.single.id, 'old');
    });

    test('two runs too close to be two cycles ask first', () {
      final painted = {...days(30, 28), ...days(24, 23)};
      final edit = book([]).replaceDays(painted);
      expect(edit.change.outcome, PeriodOutcome.needsDecision);
      expect(edit.periods, isEmpty);
      final joined = book([]).replaceDays(
        painted,
        decision: PeriodDecision.samePeriod,
      );
      expect(joined.periods.single.endDate, ago(23));
    });
  });

  group('undo', () {
    final start = [period('a', 30, endAgo: 26), period('b', 1)];
    String text(List<CycleEvent> periods) =>
        periods.map((p) => p.toJson()).toString();

    test('restores exactly what was there', () {
      final before = text(book(start).remove('none').periods);
      for (final edit in [
        book(start).start(today),
        book(start).end(today),
        book(start).setDay(ago(28), false),
        book(start).remove('a'),
        book(start).replaceDays({ago(29), ago(28)}),
      ]) {
        expect(edit.change.changed, isTrue);
        final undone = book(edit.periods).undo(edit.change)!;
        expect(text(undone.periods), before);
      }
    });

    test('never discards a newer edit', () {
      final first = book(start).start(today);
      final second = book(first.periods).end(today);
      expect(book(second.periods).undo(first.change), isNull);
    });
  });

  group('editor', () {
    test('an edit overlapping another period joins it', () {
      final edit = book([period('a', 30, endAgo: 26), period('b', 25, endAgo: 24)])
          .put(period('a', 30, endAgo: 25));
      expect(edit.periods.single.id, 'a');
      expect(edit.periods.single.endDate, ago(24));
    });

    test('marking day three of an open period does not open a second', () {
      final edit = book([period('a', 2)]).put(period('x', 0));
      expect(edit.periods.single.startDate, ago(2));
    });

    test('an already stored future end survives an unrelated edit', () {
      final future = CycleEvent(
        id: 'a',
        startDate: today,
        endDate: addCalendarDays(today, 2),
      );
      final edit = book([future]).put(future.copyWith(notes: 'n'));
      expect(edit.periods.single.endDate, addCalendarDays(today, 2));
      expect(
        book([]).put(future).change.outcome,
        PeriodOutcome.inFuture,
      );
    });
  });

  group('bleeding from the daily log', () {
    test('starts, extends, asks or does nothing', () {
      expect(
        book([]).linkBleeding(today, FlowIntensity.light, hadBleeding: false)
            .edit!.change.outcome,
        PeriodOutcome.started,
      );
      expect(
        book([period('a', 1)])
            .linkBleeding(today, FlowIntensity.heavy, hadBleeding: false)
            .edit!.change.outcome,
        PeriodOutcome.continued,
      );
      final midCycle = book([period('a', 14, endAgo: 10)])
          .linkBleeding(today, FlowIntensity.medium, hadBleeding: false);
      expect(midCycle.edit, isNull);
      expect(midCycle.offer!.kind, PeriodOfferKind.start);
      final spotting = book([])
          .linkBleeding(today, FlowIntensity.spotting, hadBleeding: false);
      expect((spotting.edit, spotting.offer), (null, null));
      final none = book([period('a', 2, endAgo: 0)])
          .linkBleeding(today, FlowIntensity.none, hadBleeding: false);
      expect(none.offer!.kind, PeriodOfferKind.removeDay);
    });
  });

  group('repeated starts from earlier versions', () {
    test('daily repeats become one period and list the originals', () {
      final result = book([
        period('a', 40),
        period('b', 39),
        period('c', 38, endAgo: 36),
        period('d', 12),
      ]).mergeRepeats();
      expect(result.periods.map((p) => p.id), ['d', 'a']);
      expect(result.periods.last.endDate, ago(36));
      expect(result.merges.single.originals.map((p) => p.id), ['a', 'b', 'c']);
      final copy = PeriodMerge.fromJson(result.merges.single.toJson());
      expect(copy.toJson(), result.merges.single.toJson());
    });

    test('the exclusion that described a real cycle is the one kept', () {
      final merged = book([
        period('a', 40).copyWith(excludeFromPredictions: true),
        period('b', 39),
      ]).mergeRepeats().periods.single;
      expect(merged.excludeFromPredictions, isFalse);
    });

    test('separate bleeds and kept-apart ids are left alone', () {
      final apart = [period('a', 40, endAgo: 36), period('b', 34)];
      expect(book(apart).mergeRepeats().merges, isEmpty);
      final repeats = [period('a', 40), period('b', 39)];
      expect(book(repeats).mergeRepeats(keepApart: {'b'}).merges, isEmpty);
    });
  });

  group('active period', () {
    ActivePeriod? active(CycleEvent event) =>
        ActivePeriod.of([event], today: today, usualLength: 5);

    test('day two is known, the rest is expected and never recorded', () {
      final now = active(period('a', 1))!;
      expect(now.day, 2);
      expect(now.recordedToday, isFalse);
      expect(now.expectedDays, [
        today,
        for (var i = 1; i <= 3; i++) addCalendarDays(today, i),
      ].take(4));
      expect(now.askIfEnded, isFalse);
    });

    test('asks once it passes the usual length, then fades', () {
      expect(active(period('a', 5))!.askIfEnded, isTrue);
      expect(active(period('a', 9)), isNull);
      expect(active(period('a', 9, through: 0))!.day, 10);
    });

    test('ended today still counts, ended yesterday does not', () {
      expect(active(period('a', 3, endAgo: 0))!.endRecorded, isTrue);
      expect(active(period('a', 3, endAgo: 1)), isNull);
    });
  });
}
