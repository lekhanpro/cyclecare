// Found while sweeping after review 3.1: the person's own tags belong to the
// private "Notes and tags" section, like notes. They must not leave the phone
// with the symptoms shared with a partner or sent to the assistant.

import 'dart:convert';

import 'package:cyclecare/core/services/ai_service.dart';
import 'package:cyclecare/features/partner/application/partner_sharing_controller.dart';
import 'package:cyclecare/features/partner/domain/partner_snapshot_builder.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/cycle_prediction_service.dart';
import 'package:flutter_test/flutter_test.dart';

const _tag = 'Zq own tag';

void main() {
  final now = DateTime(2026, 10, 3, 9);
  final lastStart = DateTime(2026, 10, 1);
  final periods = [
    for (var i = 0; i < 4; i++)
      CycleEvent(
        id: 'p$i',
        startDate: lastStart.subtract(Duration(days: 28 * i)),
        endDate: lastStart.subtract(Duration(days: 28 * i - 4)),
      ),
  ];
  final prediction = const CyclePredictionService().buildPrediction(
    periods: periods,
    preferences: const CyclePreferences(),
    referenceDate: now,
  )!;
  final log = DailyLog(
    date: DateTime(2026, 10, 3),
    symptoms: const ['Cramps', _tag],
    symptomLevels: const {'Cramps': 2, _tag: 3},
  );

  test('a partner gets the symptoms, not the person\'s own tags', () {
    final snapshot = buildPartnerSnapshot(
      prediction: prediction,
      todayLog: log,
      options: const PartnerSharingOptions(shareSymptoms: true),
      ownerName: 'Ava',
      now: now,
    );
    expect(snapshot.symptoms, ['Cramps']);
    expect(jsonEncode(snapshot.toJson()), isNot(contains(_tag)));
  });

  test('only tags logged: no symptoms are shared at all', () {
    final snapshot = buildPartnerSnapshot(
      prediction: prediction,
      todayLog: DailyLog(date: DateTime(2026, 10, 3), symptoms: const [_tag]),
      options: const PartnerSharingOptions(shareSymptoms: true),
      ownerName: 'Ava',
      now: now,
    );
    expect(snapshot.symptoms, isNull);
  });

  test('the assistant gets the symptoms, not the person\'s own tags', () {
    final text = const AIContextBuilder()
        .buildUserContext(
          periods: periods,
          recentLogs: [log],
          prediction: prediction,
        )
        .map((m) => m['content'])
        .join('\n');
    expect(text, contains('Cramps'));
    expect(text, isNot(contains(_tag)));
  });
}
