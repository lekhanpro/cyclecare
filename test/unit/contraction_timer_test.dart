import 'dart:convert';

import 'package:cyclecare/features/pregnancy/application/contraction_controller.dart';
import 'package:cyclecare/features/pregnancy/domain/contraction.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final base = DateTime(2026, 9, 1, 10);

  group('stats', () {
    Contraction c(int startMin, int? lengthSec, [String? id]) {
      final start = base.add(Duration(minutes: startMin));
      return Contraction(
        id: id ?? 'c$startMin',
        start: start,
        end: lengthSec == null ? null : start.add(Duration(seconds: lengthSec)),
      );
    }

    test('count, average duration and start-to-start interval', () {
      final stats = ContractionStats.over(
        [c(0, 40), c(5, 60), c(10, 50), c(15, null)],
        now: base.add(const Duration(minutes: 16)),
      );
      expect(stats.count, 4);
      expect(stats.completedCount, 3);
      expect(stats.averageDuration, const Duration(seconds: 50));
      expect(stats.averageInterval, const Duration(minutes: 5));
      expect(stats.lastInterval, const Duration(minutes: 5));
    });

    test('only the last 60 minutes are used', () {
      final stats = ContractionStats.over(
        [c(0, 30), c(30, 60), c(70, 60), c(80, 60)],
        now: base.add(const Duration(minutes: 90)),
      );
      expect(stats.count, 3, reason: 'the one at minute 0 is outside');
      expect(stats.averageInterval, const Duration(minutes: 25));
      expect(stats.lastInterval, const Duration(minutes: 10));
    });

    test('empty and single-contraction windows have no averages to invent',
        () {
      final empty = ContractionStats.over(const [], now: base);
      expect(empty.count, 0);
      expect(empty.averageDuration, isNull);
      expect(empty.averageInterval, isNull);

      final one = ContractionStats.over([c(0, null)], now: base);
      expect(one.count, 1);
      expect(one.completedCount, 0);
      expect(one.averageDuration, isNull);
      expect(one.averageInterval, isNull);
    });

    test('formatting', () {
      expect(formatContractionDuration(const Duration(seconds: 45)), '45 s');
      expect(formatContractionDuration(const Duration(seconds: 65)), '1 min 05 s');
      expect(formatContractionDuration(const Duration(seconds: -2)), '0 s');
    });
  });

  group('json', () {
    test('round-trips, written in UTC and read back as local time', () {
      final contraction = Contraction(
        id: 'a',
        start: base,
        end: base.add(const Duration(seconds: 55)),
      );
      final json = contraction.toJson();
      expect(json['start'], endsWith('Z'));
      final read = Contraction.fromJson(jsonDecode(jsonEncode(json)))!;
      expect(read.start, base);
      expect(read.start.isUtc, isFalse);
      expect(read.duration, const Duration(seconds: 55));
    });

    test('older local-time rows still read', () {
      final read = Contraction.fromJson({
        'id': 'old',
        'start': base.toIso8601String(),
      })!;
      expect(read.start, base);
      expect(read.inProgress, isTrue);
    });

    test('unreadable rows are skipped, not the whole list', () {
      for (final bad in <Object?>[
        null,
        'x',
        {'id': '', 'start': base.toIso8601String()},
        {'id': 'a', 'start': 'not a date'},
        {'id': 'a', 'start': base.toIso8601String(), 'end': 5},
        {
          'id': 'a',
          'start': base.toIso8601String(),
          'end': base.subtract(const Duration(minutes: 1)).toIso8601String(),
        },
      ]) {
        expect(Contraction.fromJson(bad), isNull, reason: '$bad');
      }
      final state = ContractionController.decode(jsonEncode({
        'version': 1,
        'contractions': [
          {'id': 'good', 'start': base.toUtc().toIso8601String()},
          {'id': 'bad'},
        ],
      }));
      expect(state.contractions.map((c) => c.id), ['good']);
    });

    test('corrupt storage reads as empty; newer versions are protected', () {
      expect(ContractionController.decode('{not json').contractions, isEmpty);
      expect(ContractionController.decode(null).contractions, isEmpty);
      final newer = ContractionController.decode(
        jsonEncode({'version': 99, 'contractions': []}),
      );
      expect(newer.storedByNewerVersion, isTrue);
    });
  });

  group('controller', () {
    late DateTime now;
    ProviderContainer open() {
      final container = ProviderContainer(overrides: [
        contractionClockProvider.overrideWithValue(() => now),
      ]);
      addTearDown(container.dispose);
      return container;
    }

    setUp(() {
      now = base;
      SharedPreferences.setMockInitialValues(<String, Object>{});
    });

    test('start, stop, delete and reset persist', () async {
      final container = open();
      final timer = container.read(contractionControllerProvider.notifier);
      await container.read(contractionControllerProvider.future);

      await timer.start();
      now = now.add(const Duration(seconds: 45));
      await timer.stop();
      now = now.add(const Duration(minutes: 5));
      await timer.toggle(); // start
      now = now.add(const Duration(seconds: 60));
      await timer.toggle(); // stop

      var state = container.read(contractionControllerProvider).value!;
      expect(state.contractions, hasLength(2));
      expect(state.isTiming, isFalse);
      expect(state.contractions.first.duration, const Duration(seconds: 60));
      final stats = state.statsAt(now);
      expect(stats.averageDuration, const Duration(milliseconds: 52500));
      expect(stats.averageInterval, const Duration(seconds: 345));

      final prefs = await SharedPreferences.getInstance();
      final stored = jsonDecode(
        prefs.getString(ContractionController.storageKey)!,
      ) as Map<String, dynamic>;
      expect(stored['version'], ContractionController.storageVersion);
      expect(stored['contractions'], hasLength(2));

      await timer.delete(state.contractions.last.id);
      state = container.read(contractionControllerProvider).value!;
      expect(state.contractions, hasLength(1));

      await timer.reset();
      expect(
        container.read(contractionControllerProvider).value!.contractions,
        isEmpty,
      );
      final cleared = ContractionController.decode(
        prefs.getString(ContractionController.storageKey),
      );
      expect(cleared.contractions, isEmpty);
    });

    test('starting twice keeps one contraction in progress', () async {
      final container = open();
      final timer = container.read(contractionControllerProvider.notifier);
      await timer.start();
      now = now.add(const Duration(seconds: 3));
      await timer.start();
      final state = container.read(contractionControllerProvider).value!;
      expect(state.contractions, hasLength(1));
      await timer.stop();
      await timer.stop();
      expect(
        container.read(contractionControllerProvider).value!.contractions,
        hasLength(1),
      );
    });

    test('a contraction in progress survives a restart', () async {
      final first = open();
      await first.read(contractionControllerProvider.notifier).start();
      final startedAt = now;


      // A fresh container is a fresh launch; storage is not reset.
      now = now.add(const Duration(seconds: 40));
      final second = open();
      final restored = await second.read(contractionControllerProvider.future);
      expect(restored.isTiming, isTrue);
      expect(restored.active!.start, startedAt);

      await second.read(contractionControllerProvider.notifier).stop();
      final stopped = second.read(contractionControllerProvider).value!;
      expect(stopped.isTiming, isFalse);
      expect(stopped.contractions.single.duration, const Duration(seconds: 40));
    });

    test('a clock running backwards never stores a negative duration',
        () async {
      final container = open();
      final timer = container.read(contractionControllerProvider.notifier);
      await timer.start();
      now = now.subtract(const Duration(minutes: 1));
      await timer.stop();
      final state = container.read(contractionControllerProvider).value!;
      expect(state.contractions.single.duration, Duration.zero);
    });

    test('data from a newer version is never overwritten', () async {
      final raw = jsonEncode({'version': 99, 'contractions': [], 'extra': 1});
      SharedPreferences.setMockInitialValues(
        <String, Object>{ContractionController.storageKey: raw},
      );
      final container = open();
      await container.read(contractionControllerProvider.future);
      await expectLater(
        container.read(contractionControllerProvider.notifier).start(),
        throwsStateError,
      );
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(ContractionController.storageKey), raw);
    });
  });

  test('copy defers to the care team and makes no hospital rule', () {
    final copy = [
      ContractionCopy.intro,
      ContractionCopy.careTeam,
      ContractionCopy.disclaimer,
    ].join(' ');
    expect(copy, contains('midwife or maternity team'));
    expect(copy, contains('not medical advice'));
    for (final rule in ['5-1-1', '4-1-1', 'go to hospital when', 'every 5 minutes']) {
      expect(copy, isNot(contains(rule)));
    }
  });
}
