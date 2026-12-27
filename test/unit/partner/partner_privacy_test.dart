// The checks of partner-safety.md, section 7. Every message is built by the one
// builder that the preview, a one-off code and a live update share.

import 'dart:convert';

import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/partner/application/partner_closed.dart';
import 'package:cyclecare/features/partner/application/partner_sharing_controller.dart';
import 'package:cyclecare/features/partner/domain/partner_day.dart';
import 'package:cyclecare/features/partner/domain/partner_share_code.dart';
import 'package:cyclecare/features/partner/domain/partner_share_settings.dart';
import 'package:cyclecare/features/partner/domain/partner_snapshot_builder.dart';
import 'package:cyclecare/features/partner/partner_kit.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/cycle_prediction_service.dart';
import 'package:cyclecare/features/tracking/domain/life_stage.dart';
import 'package:cyclecare/features/tracking/domain/tracking_options.dart';
import 'package:flutter_test/flutter_test.dart';

final _start = DateTime(2026, 10, 1);
final _periods = [
  for (var i = 0; i < 7; i++)
    CycleEvent(
      id: 'p$i',
      startDate: addCalendarDays(_start, -28 * i),
      endDate: addCalendarDays(_start, -28 * i + 4),
    ),
];

EstimatePolicy _policy({
  bool pregnant = false,
  bool afterwards = false,
  bool hormonal = false,
  bool predictions = true,
  bool firstPeriods = false,
}) => resolveEstimatePolicy(
  goal: TrackingGoal.trackPeriods,
  pregnancyActive: pregnant,
  postpartum: afterwards,
  hormonalContraception: hormonal,
  predictPeriods: predictions,
  firstPeriods: firstPeriods,
  recordedPeriodStarts: _periods.length,
);

PartnerShareSettings _settings(
  Set<PartnerCategory> categories, {
  EstimatePolicy? agreedIn,
}) => PartnerShareSettings(
  categories: categories,
  consentedAt: _start,
  consentedStage: PartnerShareSettings.stageOf(agreedIn ?? _policy()),
  hormonal: PartnerShareSettings.hormonalOf(agreedIn ?? _policy()),
);

final _allButFertility = {
  for (final c in PartnerCategory.values)
    if (!c.isFertility) c,
};

/// What leaves the phone on cycle day [day], through the wire and back.
Map<String, dynamic> _message(
  int day, {
  Set<PartnerCategory>? share,
  EstimatePolicy? policy,
  DailyLog? log,
  List<CycleEvent>? periods,
}) {
  final now = addCalendarDays(_start, day - 1).add(const Duration(hours: 2));
  final settings = _settings(share ?? _allButFertility);
  final snapshot = buildPartnerSnapshot(
    prediction: const CyclePredictionService().buildPrediction(
      periods: periods ?? _periods,
      preferences: const CyclePreferences(),
      referenceDate: now,
    ),
    todayLog: log,
    options: PartnerSharingOptions.fromSettings(settings),
    ownerName: 'Asha',
    now: now,
    policy: policy ?? _policy(),
    periods: periods ?? _periods,
    historyWindow: settings.historyWindow,
  );
  // The one-off code carries exactly this.
  final code = encodeShareCode(snapshot);
  final decoded = decodeShareCode(code, now: now);
  expect(jsonEncode(decoded.toJson()), jsonEncode(snapshot.toJson()));
  return snapshot.toJson().cast<String, dynamic>();
}

/// The same, without the days it was made and runs out on.
Map<String, dynamic> _undated(Map<String, dynamic> message) =>
    {...message}..removeWhere((k, _) => const {'c', 'x', 'd'}.contains(k));

/// Every line about the cycle that a partner reads from [message] on [today].
List<String?> _screen(Map<String, dynamic> message, DateTime today) {
  final s = PartnerSnapshot.fromJson(message);
  final day = PartnerDay.of(s, today);
  final outlook = PartnerPeriodOutlook.of(s, today);
  return [
    day.title,
    '${day.cycleDay}',
    day.meaning,
    for (final tip in day.tips) tip.text,
    outlook?.headline,
    outlook?.dates,
  ];
}

void main() {
  group('1. nothing about sex, ovulation, bleeding or weight', () {
    // A day holds up to eight moods, so they go one catalogue entry at a time.
    test('every mood and symptom of the catalogue, and their aliases', () {
      final sent = <String>{};
      for (final mood in [
        ...catalogueMoodOptions,
        ...catalogueAliases['mood']!.keys,
        'horny',
        'High sex drive',
      ]) {
        final m = _message(
          3,
          log: DailyLog(date: _start, mood: mood),
        );
        if (m['m'] case final String shared) sent.add(shared);
      }
      expect(
        {...catalogueMoodOptions}.difference(sent),
        {'Sexy', 'Horny'},
        reason: 'only these two are held back',
      );
      expect(sent, isNot(contains('horny')));
      expect(sent, isNot(contains('High sex drive')));

      final all = _message(
        3,
        log: DailyLog(
          date: _start,
          moods: const ['Sexy', 'Calm', 'Horny'],
          symptoms: [
            ...catalogueSymptomOptions,
            ...catalogueAliases['symptoms']!.keys,
          ],
        ),
      );
      expect(all['m'], 'Calm');
      expect({...catalogueSymptomOptions}.difference({...all['s'] as List}), {
        'Vaginal dryness',
        'Vaginal irritation',
        'Ovulation pain',
        'Breast texture changes',
        'Bleeding',
        'Spotting',
        'Weight gain',
      });
      expect(
        jsonEncode(all),
        isNot(
          matches(RegExp('sex|horny|vagin|ovul|texture', caseSensitive: false)),
        ),
      );
    });

    test('held back alone, they leave no empty field that tells of them', () {
      final quiet = _message(3, log: DailyLog(date: _start));
      final logged = _message(
        3,
        log: DailyLog(
          date: _start,
          mood: 'Horny',
          symptoms: const ['Ovulation pain'],
        ),
      );
      expect(logged, quiet);
    });
  });

  group('2. no fertility switch, no ovulation', () {
    final words = RegExp(
      'ovul|follic|luteal|fertil|"(ph|pb|fs|fe|ov)":(?!"Menstrual")',
      caseSensitive: false,
    );

    test('no word, phase or date on any day of the cycle', () {
      for (var day = 1; day <= 60; day++) {
        final today = addCalendarDays(_start, day - 1);
        final message = _message(day);
        expect(jsonEncode(message), isNot(matches(words)), reason: 'day $day');
        // Nor in what the other phone works out from it on later days.
        for (var later = 0; later < 35; later++) {
          expect(
            _screen(message, addCalendarDays(today, later)).join(' '),
            isNot(
              matches(
                RegExp('ovul|follic|luteal|fertil', caseSensitive: false),
              ),
            ),
          );
        }
      }
    });

    test('only three parts, whose dates come from the period estimate', () {
      final seen = <int, Object?>{
        for (var day = 1; day <= 26; day++) day: _message(day)['cp'],
      };
      expect(seen.values.toSet(), {'period', 'between', 'before'});
      expect(seen[5], 'period');
      expect(seen[6], 'between');
      // Around the estimated ovulation nothing changes at all.
      expect({for (var d = 6; d <= 22; d++) seen[d]}, {'between'});
      final starts = _message(3)['cb'] as List;
      expect(starts, [
        'period/2026-10-03',
        'between/2026-10-06',
        'before/2026-10-24',
      ]);
    });

    test('an older version still reads a period, and a day otherwise', () {
      expect(_message(3)['ph'], 'Menstrual');
      expect(_message(14).containsKey('ph'), isFalse);
      expect(_message(14)['cd'], 14);
    });

    test('with a fertility switch on the phase names stay', () {
      final message = _message(
        3,
        share: {PartnerCategory.phase, PartnerCategory.fertileWindow},
      );
      expect(message['ph'], 'Menstrual');
      expect(message.containsKey('cp'), isFalse);
      expect(jsonEncode(message['pb']), contains('Follicular'));
      final later = _message(
        14,
        share: {PartnerCategory.phase, PartnerCategory.ovulation},
      );
      expect(later['ph'], anyOf('Follicular', 'Ovulation', 'Luteal'));
    });
  });

  group('3. before and after a change', () {
    final everything = PartnerCategory.values.toSet();

    test('hormonal contraception starts: the same message, byte for byte', () {
      for (var day = 1; day <= 40; day++) {
        expect(
          jsonEncode(_message(day, policy: _policy(hormonal: true))),
          jsonEncode(_message(day)),
          reason: 'day $day',
        );
      }
      expect(
        _settings(_allButFertility).heldFor(_policy(hormonal: true)),
        isFalse,
        reason: 'a pause would be the only sign of it',
      );
    });

    test('with a fertility estimate shared it waits for the owner', () {
      for (final fertility in [
        PartnerCategory.fertileWindow,
        PartnerCategory.ovulation,
      ]) {
        final before = _settings({PartnerCategory.phase, fertility});
        expect(before.heldFor(_policy()), isFalse);
        expect(before.heldFor(_policy(hormonal: true)), isTrue);
        // Stopping it is news as well.
        final using = _settings({fertility}, agreedIn: _policy(hormonal: true));
        expect(using.heldFor(_policy(hormonal: true)), isFalse);
        expect(using.heldFor(_policy()), isTrue);
      }
      // Predictions off is a switch the owner just moved, not a stage.
      expect(
        _settings(everything).heldFor(_policy(predictions: false)),
        isFalse,
      );
      // A record from before 3.2 does not know, and is not held for it.
      final old = PartnerShareSettings.fromJson({
        'categories': ['fertile'],
        'consented_at': '2026-10-01T00:00:00Z',
      });
      expect(old.heldFor(_policy(hormonal: true)), isFalse);
    });

    test('a late period: the message of cycles that vary too much', () {
      for (final share in [_allButFertility, everything]) {
        final late = _message(38, share: share);
        expect(late['q'], 1);
        for (final key in [
          'cd',
          'cs',
          'dl',
          'ph',
          'cp',
          'np',
          'nl',
          'fc',
          'ps',
        ]) {
          expect(late.containsKey(key), isFalse, reason: key);
        }
        final unknown = _message(75, share: share);
        // The recorded periods slide out of the window with time.
        expect(_undated(late)..remove('hp'), _undated(unknown)..remove('hp'));
        final today = addCalendarDays(_start, 37);
        final screen = _screen(late, today);
        expect(screen.first, 'No estimate right now');
        expect(
          screen.join(' ').toLowerCase(),
          isNot(matches('late|past|day \\d|waiting')),
        );
      }
    });

    test('and an update from before the period was due ends up the same', () {
      // The other phone was offline since day 20.
      final stale = _message(20);
      final fresh = _message(38);
      final today = addCalendarDays(_start, 37);
      expect(_screen(stale, today), _screen(fresh, today));
    });

    test('cycle day or phase alone does not count on either', () {
      final late = _message(38, share: {PartnerCategory.phase});
      expect(_undated(late), {'n': 'Asha', 'q': 1});
    });

    test('days late from an older version are not read', () {
      final message = _message(20);
      final snapshot = PartnerSnapshot.fromJson({...message, 'dl': 9});
      expect(snapshot.toJson(), message);
    });

    test('a pregnancy, a loss and first period mode wait for the owner', () {
      final agreed = _settings(_allButFertility);
      expect(agreed.heldFor(_policy()), isFalse);
      for (final change in [
        _policy(pregnant: true),
        _policy(afterwards: true),
        _policy(firstPeriods: true),
      ]) {
        expect(agreed.heldFor(change), isTrue);
      }
      // And back again.
      for (final from in [
        _policy(pregnant: true),
        _policy(afterwards: true),
        _policy(firstPeriods: true),
      ]) {
        final there = _settings(_allButFertility, agreedIn: from);
        expect(there.heldFor(from), isFalse);
        expect(there.heldFor(_policy()), isTrue);
      }
    });

    test('and if the owner continues, the message names none of them', () {
      final late = _undated(_message(38))..remove('hp');
      for (final change in [
        _policy(pregnant: true),
        _policy(afterwards: true),
      ]) {
        final message = _message(38, policy: change);
        expect(_undated(message)..remove('hp'), late);
      }
    });
  });

  group('5. never a clock time', () {
    test('today, yesterday or a date', () {
      final now = DateTime(2026, 12, 26, 14, 20);
      String at(DateTime when) => partnerWhen(when, now);
      expect(at(DateTime(2026, 12, 26, 2, 4)), 'today');
      expect(at(DateTime(2026, 12, 27, 1)), 'today', reason: 'another zone');
      expect(at(DateTime(2026, 12, 25, 23, 59)), 'yesterday');
      expect(at(DateTime(2026, 12, 12, 9)), '12 Dec');
    });

    test('nor inside the message', () {
      final a = _message(3);
      final now = DateTime.fromMillisecondsSinceEpoch(a['c'] as int);
      expect((now.hour, now.minute), (12, 0), reason: 'made at 02:00');
    });
  });

  test('no partner features in first period mode or under 18', () {
    PartnerClosed? closed({bool first = false, int? born}) => partnerClosedFor(
      firstPeriods: first,
      birthYear: born,
      today: DateTime(2026, 12, 26),
    );
    expect(closed(), isNull);
    expect(closed(born: 2000), isNull);
    expect(closed(born: 2009), PartnerClosed.under18);
    expect(closed(first: true, born: 1990), PartnerClosed.firstPeriods);
  });

  test('"Still right?" after a week, then every 90 days', () {
    PartnerShareSettings s({DateTime? reviewed, bool paused = false}) =>
        PartnerShareSettings(
          categories: const {PartnerCategory.mood},
          consentedAt: _start,
          reviewedAt: reviewed,
          paused: paused,
        );
    DateTime day(int n) => addCalendarDays(_start, n);
    expect(s().reviewDueAt(day(6)), isFalse);
    expect(s().reviewDueAt(day(7)), isTrue);
    expect(s(paused: true).reviewDueAt(day(7)), isFalse);
    final reviewed = s(reviewed: day(8));
    expect(reviewed.reviewDueAt(day(97)), isFalse);
    expect(reviewed.reviewDueAt(day(99)), isTrue);
    // Something more was shared after that: a new agreement, a new week.
    final more = reviewed.copyWith(consentedAt: day(20));
    expect(more.reviewDueAt(day(26)), isFalse);
    expect(more.reviewDueAt(day(27)), isTrue);
    expect(PartnerShareSettings.decode(reviewed.encode())!.reviewedAt, day(8));
  });
}
