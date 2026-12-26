// Run under several zones: TZ=America/New_York, Europe/London, Asia/Kolkata.
import 'package:cyclecare/features/health_connect/domain/phone_days.dart';
import 'package:cyclecare/features/health_connect/domain/phone_record.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:flutter_test/flutter_test.dart';

/// A moment on a clock [offsetHours] from UTC.
int at(int month, int day, int hour, {int minute = 0, num offsetHours = 0}) =>
    DateTime.utc(2026, month, day, hour, minute).millisecondsSinceEpoch -
    (offsetHours * 3600000).round();

PhoneRecord night(
  String id,
  int start,
  int end, {
  num from = 0,
  num? to,
  double? asleepHours,
  String app = 'Watch',
}) => PhoneRecord(
  id: id,
  kind: PhoneKind.sleep,
  start: start,
  end: end,
  startOffset: (from * 3600).round(),
  endOffset: ((to ?? from) * 3600).round(),
  value: asleepHours == null
      ? (end - start).toDouble()
      : asleepHours * 3600000,
  app: app,
);

PhoneRecord moment(
  String id,
  PhoneKind kind,
  int start,
  double value, {
  num offset = 0,
  String app = 'Watch',
}) => PhoneRecord(
  id: id,
  kind: kind,
  start: start,
  startOffset: (offset * 3600).round(),
  value: value,
  app: app,
);

Object? field(List<PhoneRecord> records, String day, String name) =>
    PhoneDays.of(records).fields[day]?[name]?.value;

void main() {
  group('sleep', () {
    test('a night belongs to the day somebody woke up', () {
      final records = [night('a', at(5, 3, 23), at(5, 4, 7))];
      expect(field(records, '2026-05-04', 'sleepHours'), 8);
      expect(field(records, '2026-05-03', 'sleepHours'), isNull);
    });

    test('a night that starts after midnight, and one that ends at it', () {
      expect(
        field([night('a', at(5, 4, 0, minute: 30), at(5, 4, 7))], '2026-05-04',
            'sleepHours'),
        6.5,
      );
      expect(
        field([night('a', at(5, 3, 20), at(5, 4, 0))], '2026-05-04',
            'sleepHours'),
        4,
      );
    });

    test('time awake is not sleep', () {
      final records = [
        night('a', at(5, 3, 23), at(5, 4, 7), asleepHours: 7.25),
      ];
      expect(field(records, '2026-05-04', 'sleepHours'), 7.25);
    });

    test('two apps with the same night count once, a nap is added', () {
      final records = [
        night('a', at(5, 3, 23), at(5, 4, 7), app: 'Watch'),
        night('b', at(5, 3, 23, minute: 20), at(5, 4, 6), app: 'Ring'),
        night('c', at(5, 4, 14), at(5, 4, 15), app: 'Ring'),
      ];
      final said = PhoneDays.of(records).fields['2026-05-04']!['sleepHours']!;
      expect(said.value, 9);
      expect(said.source, 'Watch, Ring');
    });

    test('the clocks going forward or back do not change its length', () {
      // New York, 8 March 2026: two o'clock becomes three.
      final spring = [
        night('a', at(3, 7, 23, offsetHours: -5), at(3, 8, 7, offsetHours: -4),
            from: -5, to: -4),
      ];
      expect(field(spring, '2026-03-08', 'sleepHours'), 7);
      // 1 November 2026: two o'clock becomes one.
      final autumn = [
        night('a', at(10, 31, 23, offsetHours: -4),
            at(11, 1, 7, offsetHours: -5),
            from: -4, to: -5),
      ];
      expect(field(autumn, '2026-11-01', 'sleepHours'), 9);
    });

    test('a night in a plane ends where somebody woke up', () {
      final records = [
        night('a', at(5, 3, 23, offsetHours: 5.5),
            at(5, 4, 6, offsetHours: 1), from: 5.5, to: 1),
      ];
      expect(field(records, '2026-05-04', 'sleepHours'), 11.5);
    });

    test('something longer than a day is not a night', () {
      expect(
        field([night('a', at(5, 3, 0), at(5, 5, 0))], '2026-05-05',
            'sleepHours'),
        isNull,
      );
    });
  });

  test('a moment falls on the day it was where the person was', () {
    // Half past midnight in Kolkata is still the day before in London.
    final record = moment(
      'a',
      PhoneKind.basalTemperature,
      at(5, 4, 0, minute: 30, offsetHours: 5.5),
      36.41,
      offset: 5.5,
    );
    expect(field([record], '2026-05-04', 'temperatureCelsius'), 36.41);
  });

  test('a moment without an offset is read by this phone', () {
    final record = PhoneRecord(
      id: 'a',
      kind: PhoneKind.weight,
      start: DateTime(2026, 5, 4, 0, 30).millisecondsSinceEpoch,
      value: 61.26,
    );
    expect(field([record], '2026-05-04', 'weightKg'), 61.3);
  });

  group('temperature', () {
    test('the first basal reading of the day is the one', () {
      final records = [
        moment('b', PhoneKind.basalTemperature, at(5, 4, 9), 36.7),
        moment('a', PhoneKind.basalTemperature, at(5, 4, 6), 36.4),
      ];
      expect(field(records, '2026-05-04', 'temperatureCelsius'), 36.4);
    });

    test('body temperature never becomes a basal one', () {
      final days = PhoneDays.of([
        moment('a', PhoneKind.bodyTemperature, at(5, 4, 6), 36.9),
      ]);
      expect(days.fields, isEmpty);
      expect(days.bodyTemperature['2026-05-04']!.value, 36.9);
    });

    test('an impossible reading is left out', () {
      expect(
        field([moment('a', PhoneKind.basalTemperature, at(5, 4, 6), 3.6)],
            '2026-05-04', 'temperatureCelsius'),
        isNull,
      );
    });
  });

  group('water and movement', () {
    test('glasses are added, one passed on by a second app is not', () {
      final records = [
        moment('a', PhoneKind.hydration, at(5, 4, 9), 250),
        moment('b', PhoneKind.hydration, at(5, 4, 12), 330),
        moment('c', PhoneKind.hydration, at(5, 4, 12), 330, app: 'Other'),
      ];
      expect(field(records, '2026-05-04', 'waterMl'), 580);
    });

    test('a walk seen by two apps is one walk', () {
      PhoneRecord walk(String id, int from, int to, double type) => PhoneRecord(
        id: id,
        kind: PhoneKind.exercise,
        start: at(5, 4, 9, minute: from),
        end: at(5, 4, 9, minute: to),
        startOffset: 0,
        value: type,
      );
      expect(
        field([walk('a', 0, 40, 79), walk('b', 5, 38, 79), walk('c', 45, 60, 83)],
            '2026-05-04', 'exercise'),
        {
          'exerciseType': ['Walking', 'Yoga'],
          'exerciseMinutes': 55,
        },
      );
    });
  });

  group('signs without a word for them', () {
    test('a high ovulation test is not a positive one', () {
      Object? test(double value) => field(
        [moment('a', PhoneKind.ovulationTest, at(5, 4, 9), value)],
        '2026-05-04',
        'ovulationTest',
      );
      expect(test(0), 'Unclear');
      expect(test(1), 'Positive');
      expect(test(2), isNull);
      expect(test(3), 'Negative');
    });

    test('unusual mucus is not guessed, the most fertile of a day is kept', () {
      final records = [
        moment('a', PhoneKind.cervicalMucus, at(5, 4, 9), 5),
        moment('b', PhoneKind.cervicalMucus, at(5, 4, 12), 3),
        moment('c', PhoneKind.cervicalMucus, at(5, 4, 14), 6),
      ];
      expect(field(records, '2026-05-04', 'cervicalMucus'), 'Egg-white');
      expect(field([records.last], '2026-05-04', 'cervicalMucus'), isNull);
    });

    test('sexual activity is told, and never filled into the log', () {
      final days = PhoneDays.of([
        moment('a', PhoneKind.sexualActivity, at(5, 4, 22), 1),
      ]);
      expect(days.fields, isEmpty);
      expect(days.sexualActivity['2026-05-04']!.value, 'Protected');
    });
  });

  group('bleeding', () {
    test('a period that ends at midnight ended the day before', () {
      final days = PhoneDays.of([
        PhoneRecord(
          id: 'p',
          kind: PhoneKind.period,
          start: at(5, 4, 0),
          end: at(5, 9, 0),
          startOffset: 0,
        ),
      ]);
      final run = days.periods().single;
      expect(run.first, DateTime(2026, 5, 4));
      expect(run.last, DateTime(2026, 5, 8));
      expect(run.stated, isTrue);
    });

    test('flow of days close together is one bleed with its heaviest day', () {
      final days = PhoneDays.of([
        moment('a', PhoneKind.flow, at(5, 4, 9), 1),
        moment('b', PhoneKind.flow, at(5, 5, 9), 3),
        moment('c', PhoneKind.flow, at(5, 7, 9), 0),
        moment('d', PhoneKind.flow, at(5, 20, 9), 1),
      ]);
      final runs = days.periods();
      expect(runs, hasLength(2));
      expect(runs.first.last, DateTime(2026, 5, 7));
      expect(runs.first.flow, FlowIntensity.heavy);
      // Bleeding of an unknown amount is not called light.
      expect(days.fields['2026-05-07'], isNull);
    });

    test('nothing is read into days that have not come', () {
      final days = PhoneDays.of([
        moment('a', PhoneKind.flow, at(5, 6, 9), 1),
      ], today: DateTime(2026, 5, 5));
      expect(days.periods(), isEmpty);
      expect(days.fields, isEmpty);
    });
  });

  test('records survive being stored', () {
    final record = night('a', at(5, 3, 23), at(5, 4, 7), from: 1, to: 2);
    final back = PhoneRecord.fromJson('a', record.toJson())!;
    expect(back.toJson(), record.toJson());
    expect(back.day, record.day);
    expect(PhoneRecord.fromJson('a', ['heartRate', 1, 2]), isNull);
    expect(PhoneRecord.fromBridge({'kind': 'heartRate', 'id': 'x'}), isNull);
  });
}
