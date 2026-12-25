import 'package:cyclecare/core/services/ai_service.dart';
import 'package:cyclecare/features/ai/ai_connection.dart';
import 'package:cyclecare/features/ai/assistant_controller.dart';
import 'package:cyclecare/features/ai/assistant_markdown.dart';
import 'package:cyclecare/features/ai/assistant_report.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Model implements AIClient {
  final requests = <List<Map<String, String>>>[];

  @override
  Future<String> sendMessage({
    required String systemPrompt,
    required List<Map<String, String>> messages,
  }) async {
    requests.add(messages);
    return 'Answer ${requests.length}';
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  ProviderContainer container([AIClient? model]) {
    final container = ProviderContainer(
      overrides: [assistantClientProvider.overrideWithValue(model)],
    );
    addTearDown(container.dispose);
    return container;
  }

  test('urgent questions get fixed advice and never reach the model', () async {
    final model = _Model();
    final c = container(model);
    await c
        .read(assistantProvider.notifier)
        .ask('I am pregnant and bleeding with shoulder pain');
    final answer = c.read(assistantProvider).messages.last;
    expect(answer.kind, MessageKind.urgent);
    expect(answer.plainText, contains('emergency services'));
    expect(model.requests, isEmpty);
  });

  test('without a model the library answers, or says it cannot', () async {
    final c = container();
    final assistant = c.read(assistantProvider.notifier);
    await assistant.ask('morning after pill');
    var answer = c.read(assistantProvider).messages.last;
    expect(answer.kind, MessageKind.library);
    expect(answer.hits.first.article.id, 'emergency-contraception');
    expect(answer.plainText, contains('https://'));
    await assistant.ask('How do I fix the brakes on the car');
    answer = c.read(assistantProvider).messages.last;
    expect(answer.hits, isEmpty);
    expect(answer.text, contains('nothing on that'));
  });

  test(
    'follow-ups carry the conversation, minus urgent and reported turns',
    () async {
      final model = _Model();
      final c = container(model);
      final assistant = c.read(assistantProvider.notifier);
      await assistant.ask('What is LH?');
      await assistant.ask('I want to die');
      await assistant.ask('And how long does it last?');
      expect(model.requests.last.map((m) => m['content']), [
        'What is LH?',
        'Answer 1',
        'And how long does it last?',
      ]);
      assistant.report(
        c
            .read(assistantProvider)
            .messages
            .firstWhere((m) => m.text == 'Answer 1'),
      );
      await assistant.ask('Thanks. Anything else?');
      expect(
        model.requests.last.map((m) => m['content']),
        isNot(contains('Answer 1')),
      );
      assistant.clear();
      await assistant.ask('New topic');
      expect(model.requests.last, hasLength(1));
    },
  );

  test('history is bounded and opens with the person', () async {
    final model = _Model();
    await AIService(client: model).ask(
      question: 'now',
      allowPersonalData: false,
      trackingMode: 'x',
      periods: const [],
      recentLogs: const [],
      prediction: null,
      history: [
        for (var i = 0; i < 30; i++)
          {'role': i.isEven ? 'user' : 'assistant', 'content': '$i' * 1500},
      ],
    );
    final sent = model.requests.single;
    expect(sent.first['role'], 'user');
    expect(
      sent.fold<int>(0, (n, m) => n + m['content']!.length),
      lessThanOrEqualTo(AIService.maxHistoryCharacters + 3),
    );
  });

  group('connection gate', () {
    const old = {
      'provider': 'gemini',
      'key': 'dummy',
      'endpoint': '',
      'model': 'gemini-3.8-flash',
    };

    test('a connection saved before the terms question is kept but unused', () {
      final connection = AIConnection.fromJson(old);
      expect(connection.key, 'dummy');
      expect(connection.ready, isFalse);
      expect(connection.mayShareRecords, isFalse);
      expect(connection.validate, throwsFormatException);
    });

    test('Gemini shares records only on a confirmed paid tier', () {
      expect(
        AIConnection.fromJson({...old, 'termsAccepted': true}).mayShareRecords,
        isFalse,
      );
      expect(
        AIConnection.fromJson({
          ...old,
          'termsAccepted': true,
          'paidTier': true,
        }).mayShareRecords,
        isTrue,
      );
    });
  });

  group('markdown', () {
    test('headings, lists and emphasis', () {
      final doc = parseMarkdown(
        '## Causes\n\n- **Stress** and *travel*\n1. First\nPlain 5 * 3 snake_case',
      );
      expect(doc.blocks.map((b) => b.kind), [
        MarkdownKind.heading,
        MarkdownKind.bullet,
        MarkdownKind.numbered,
        MarkdownKind.paragraph,
      ]);
      expect(doc.blocks[1].spans, const [
        MarkdownSpan('Stress', bold: true),
        MarkdownSpan(' and '),
        MarkdownSpan('travel', italic: true),
      ]);
      expect(doc.blocks.last.plainText, 'Plain 5 * 3 snake_case');
    });

    test('only https links become tappable', () {
      final doc = parseMarkdown(
        'See [NHS](https://www.nhs.uk/a) and https://who.int/b. Not '
        '[this](http://x.example) or javascript:alert(1).',
      );
      expect(doc.links.map((l) => '$l'), [
        'https://www.nhs.uk/a',
        'https://who.int/b',
      ]);
      expect(doc.blocks.single.plainText, startsWith('See NHS and'));
    });
  });

  test('a report leaves the answer out unless it was included', () {
    final without = buildAnswerReport(
      reason: ReportReason.wrong,
      source: 'offline library',
    );
    expect(without.scheme, 'mailto');
    expect(without.path, supportEmail);
    expect(without.toString(), isNot(contains('+')));
    expect(without.queryParameters['body'], isNot(contains('Answer:')));
    final body = buildAnswerReport(
      reason: ReportReason.unsafe,
      source: 'model',
      answer: 'a' * 9000,
    ).queryParameters['body']!;
    expect(body, contains('Answer:'));
    expect(body.length, lessThan(3200));
  });
}
