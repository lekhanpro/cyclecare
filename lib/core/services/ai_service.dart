import '../../features/tracking/domain/cycle_models.dart';
import '../../features/tracking/domain/life_stage.dart';
import '../../features/tracking/domain/logging_catalog.dart';

/// Sends a conversation to a model the person connected themselves.
abstract class AIClient {
  Future<String> sendMessage({
    required String systemPrompt,
    required List<Map<String, String>> messages,
  });
}

class AIException implements Exception {
  AIException(this.message);
  final String message;
  @override
  String toString() => 'AIException: $message';
}

class AIContextBuilder {
  const AIContextBuilder();

  String buildSystemPrompt({
    required bool allowPersonalData,
    required String trackingMode,
  }) => [
    'You explain menstrual health in plain, short language inside the '
        'CycleCare app. You are not a doctor.',
    'Never diagnose, prescribe, give doses, confirm ovulation or say that a '
        'day is safe for sex without contraception.',
    'If the question describes severe pain, very heavy bleeding, bleeding or '
        'pain in pregnancy, fainting, fever or thoughts of self-harm, say '
        'first that they should get medical help now.',
    'Use "they" for partners and "people" rather than assuming gender. Do '
        'not claim that mood, focus or energy follow cycle phases.',
    'Say when you do not know. Do not invent sources.',
    if (allowPersonalData)
      'The person chose to share a summary of their own records. Call them '
          'recorded or estimated, never certain.'
    else
      'You have none of the person\'s records. Do not guess them.',
    'They use CycleCare for: $trackingMode.',
  ].join('\n');

  /// The records that go with a question, only when the person switched
  /// sharing on. [policy] keeps paused estimates out, for example a fertile
  /// window during pregnancy.
  List<Map<String, String>> buildUserContext({
    required List<CycleEvent> periods,
    required List<DailyLog> recentLogs,
    required CyclePrediction? prediction,
    EstimatePolicy policy = const EstimatePolicy(stage: LifeStage.cycling),
  }) {
    String day(DateTime d) => d.toIso8601String().split('T').first;
    final lines = <String>[];

    if (periods.isNotEmpty) {
      final sorted = [...periods]
        ..sort((a, b) => b.startDate.compareTo(a.startDate));
      lines.add('Recent recorded period starts:');
      lines.addAll(sorted.take(3).map((p) => '- ${day(p.startDate)}'));
    }
    if (prediction != null && policy.period) {
      lines
        ..add('Estimates:')
        ..add('- Cycle day: ${prediction.cycleDay}');
      // What the person's own screens say, no more: no date when the cycles
      // vary too much, and no fertile window once the period is late.
      if (prediction.isTimingUnknown) {
        lines.add('- Next period: no date can be estimated from the records');
      } else if (prediction.isLate && policy.late) {
        lines.add('- Next period: later than estimated');
      } else {
        lines.add('- Days until next period: ${prediction.daysUntilPeriod}');
      }
      if (policy.fertility &&
          !prediction.isTimingUnknown &&
          !prediction.isLate) {
        lines.add(
          '- Fertile window: ${day(prediction.fertileWindowStart)} to '
          '${day(prediction.fertileWindowEnd)}',
        );
      }
    }
    if (recentLogs.isNotEmpty) {
      final sorted = [...recentLogs]..sort((a, b) => b.date.compareTo(a.date));
      lines.add('Recent daily logs:');
      for (final log in sorted.take(7)) {
        // The person's own tags are in the private notes section: never sent.
        final symptoms = [
          for (final symptom in log.symptoms)
            if (!isCustomTag(symptom)) symptom,
        ];
        final parts = <String>[
          if (log.flow != null && log.flow != FlowIntensity.none)
            'flow: ${log.flow!.name}',
          if (log.moods.isNotEmpty) 'mood: ${log.moods.join(", ")}',
          if (symptoms.isNotEmpty) 'symptoms: ${symptoms.join(", ")}',
          if ((log.painLevel ?? 0) > 0) 'pain level: ${log.painLevel}/10',
          // Never sent, whatever is switched on: intimacy, protection,
          // libido, tests, test notes, pain context, free-text notes and the
          // person's own tags.
          // test/unit/private_fields_test.dart checks this.
          if (log.sleepHours != null)
            'sleep: ${log.sleepHours!.toStringAsFixed(1)} hours',
        ];
        if (parts.isNotEmpty) {
          lines.add('- ${day(log.date)}: ${parts.join(", ")}');
        }
      }
    }
    if (lines.isEmpty) return const [];
    return [
      {'role': 'user', 'content': 'My records:\n${lines.join('\n')}'},
      {'role': 'assistant', 'content': 'Thank you. I have your summary.'},
    ];
  }
}

class AIService {
  const AIService({
    required this.client,
    this.contextBuilder = const AIContextBuilder(),
  });

  final AIClient client;
  final AIContextBuilder contextBuilder;

  /// Earlier turns sent with a question, so follow-ups make sense. Bounded:
  /// a long chat must not grow the request, or the bill, without limit.
  static const maxHistoryTurns = 8;
  static const maxHistoryCharacters = 8000;

  Future<String> ask({
    required String question,
    required bool allowPersonalData,
    required String trackingMode,
    required List<CycleEvent> periods,
    required List<DailyLog> recentLogs,
    required CyclePrediction? prediction,
    EstimatePolicy policy = const EstimatePolicy(stage: LifeStage.cycling),
    List<Map<String, String>> history = const [],
  }) => client.sendMessage(
    systemPrompt: contextBuilder.buildSystemPrompt(
      allowPersonalData: allowPersonalData,
      trackingMode: trackingMode,
    ),
    messages: [
      if (allowPersonalData)
        ...contextBuilder.buildUserContext(
          periods: periods,
          recentLogs: recentLogs,
          prediction: prediction,
          policy: policy,
        ),
      ..._recent(history),
      {'role': 'user', 'content': question},
    ],
  );

  static List<Map<String, String>> _recent(List<Map<String, String>> history) {
    final kept = <Map<String, String>>[];
    var characters = 0;
    for (final turn in history.reversed.take(maxHistoryTurns)) {
      characters += turn['content']?.length ?? 0;
      if (characters > maxHistoryCharacters) break;
      kept.insert(0, turn);
    }
    // Providers expect a conversation to open with the person.
    while (kept.isNotEmpty && kept.first['role'] != 'user') {
      kept.removeAt(0);
    }
    return kept;
  }
}
