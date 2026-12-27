import 'dart:convert';

import 'package:cyclecare/core/services/ai_service.dart';
import 'package:cyclecare/features/partner/application/partner_sharing_controller.dart';
import 'package:cyclecare/features/partner/domain/partner_share_code.dart';
import 'package:cyclecare/features/partner/domain/partner_snapshot_builder.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/cycle_prediction_service.dart';
import 'package:cyclecare/features/tracking/domain/logging_catalog.dart';
import 'package:cyclecare/features/tracking/domain/never_shared.dart';
import 'package:flutter_test/flutter_test.dart';

// Intimacy, protection, libido and test results are private observations.
// They must never reach the partner share code (or its preview, which is
// built by the same function) or any AI request, whatever the switches say.

const _privateFieldIds = {
  'intimacy',
  'protection',
  'libido',
  'pregnancyTest',
  'ovulationTest',
  'testNote',
};

const _noteMarker = 'zq-private-test-note';

/// Distinctive values for every private field, and the field-name words a
/// leak would most likely carry.
const _privateValues = [
  'Partnered',
  'Condom',
  'Not sure',
  'Positive',
  'Unclear',
  _noteMarker,
  'During or after sex',
  'zq-private-day-note',
  'zq-own-tag',
  'zq-imported-mood',
  'Head',
  'Egg-white',
  'Partially open',
];

/// Moods and symptoms kept back everywhere. Not looked for in the fixed words
/// of the system prompt, which speak of bleeding.
const _keptBack = [...neverSharedMoods, ...neverSharedSymptoms];
const _privateWords = [
  'intimacy',
  'protection',
  'libido',
  'pregnancy test',
  'pregnancytest',
  'ovulation test',
  'ovulationtest',
  'test note',
  'testnote',
  'pain place',
  'discharge',
  'mucus',
  'cervical',
];

class _CapturingClient implements AIClient {
  String? systemPrompt;
  List<Map<String, String>> messages = const [];

  @override
  Future<String> sendMessage({
    required String systemPrompt,
    required List<Map<String, String>> messages,
  }) async {
    this.systemPrompt = systemPrompt;
    this.messages = messages;
    return 'ok';
  }
}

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
    flow: FlowIntensity.light,
    moods: const ['Calm', ...neverSharedMoods, 'zq-imported-mood'],
    symptoms: const ['Cramps', ...neverSharedSymptoms, 'zq-own-tag'],
    symptomLevels: const {'Cramps': 3},
    painLevel: 4,
    sleepHours: 7,
    intimacy: 'Partnered',
    protection: 'Condom',
    libido: 'Not sure',
    pregnancyTest: 'Positive',
    ovulationTest: 'Unclear',
    testNote: _noteMarker,
    painContexts: const ['During or after sex'],
    painLocations: const ['Head'],
    discharge: 'Egg-white',
    cervicalMucus: 'Egg-white',
    cervicalOpening: 'Partially open',
    notes: 'zq-private-day-note',
  );

  void expectNoPrivateData(
    String text, {
    required String where,
    List<String> keptBack = _keptBack,
  }) {
    final lower = text.toLowerCase();
    for (final value in [..._privateValues, ...keptBack]) {
      expect(
        RegExp('\\b${RegExp.escape(value.toLowerCase())}\\b').hasMatch(lower),
        isFalse,
        reason: '"$value" leaked into $where',
      );
    }
    for (final word in _privateWords) {
      expect(lower.contains(word), isFalse, reason: '"$word" in $where');
    }
  }

  test('the test log sets every private catalogue field', () {
    expect(
      LoggingCatalog.fields.where((f) => f.private).map((f) => f.id).toSet(),
      _privateFieldIds,
    );
    for (final id in _privateFieldIds) {
      expect(LoggingCatalog.field(id)!.binding.isLogged(log), isTrue,
          reason: id);
    }
  });

  test('partner snapshot and share code never carry private fields', () {
    const everythingOn = PartnerSharingOptions(
      sharePhase: true,
      shareNextPeriod: true,
      shareMood: true,
      shareSymptoms: true,
      shareFertileWindow: true,
      shareSupportTip: true,
      shareOvulation: true,
      sharePms: true,
      sharePain: true,
    );
    final snapshot = buildPartnerSnapshot(
      prediction: prediction,
      todayLog: log,
      options: everythingOn,
      ownerName: 'Ava',
      now: now,
    );

    // What is shared still arrives, so the check below is not vacuous.
    expect(snapshot.mood, 'Calm');
    expect(snapshot.symptoms, ['Cramps']);
    expect(snapshot.painLevel, 4);

    // How strong a symptom was is for the person alone.
    final sent = jsonEncode(snapshot.toJson()).toLowerCase();
    expect(sent, isNot(contains('level":3')));
    expect(sent, isNot(contains('symptomlevel')));
    expect(sent, isNot(contains('strong')));

    final payload = jsonEncode(snapshot.toJson());
    expectNoPrivateData(payload, where: 'the share code payload');

    final decoded = decodeShareCode(encodeShareCode(snapshot), now: now);
    expectNoPrivateData(jsonEncode(decoded.toJson()),
        where: 'the decoded share code');
  });

  test('AI requests never carry private fields, even with sharing on',
      () async {
    final client = _CapturingClient();
    final service = AIService(
      client: client,
    );

    await service.ask(
      question: 'What should I expect this week?',
      allowPersonalData: true,
      trackingMode: 'Track periods',
      periods: periods,
      recentLogs: [log],
      prediction: prediction,
    );

    final context = client.messages.map((m) => m['content']).join('\n');
    // The non-private parts of the log are sent, so the check is real.
    expect(context, contains('mood: Calm, symptoms: Cramps, pain level'));
    expect(context, contains('pain level: 4/10'));

    expectNoPrivateData(context, where: 'the AI messages');
    expectNoPrivateData(client.systemPrompt!,
        where: 'the AI system prompt', keptBack: const []);
  });

  test('the context builder alone never carries private fields', () {
    final messages = const AIContextBuilder().buildUserContext(
      periods: periods,
      recentLogs: [log],
      prediction: prediction,
    );
    expectNoPrivateData(messages.map((m) => m['content']).join('\n'),
        where: 'the AI user context');
  });
}
