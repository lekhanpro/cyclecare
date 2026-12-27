import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/ai_service.dart';
import '../education/domain/article_library.dart';
import '../education/domain/article_search.dart';
import '../health/domain/urgent_advice.dart';
import '../tracking/application/cycle_tracker_controller.dart';
import '../tracking/application/life_stage_provider.dart';
import 'ai_connection.dart';

enum MessageKind { question, library, model, urgent, error }

@immutable
class ChatMessage {
  const ChatMessage({
    required this.kind,
    this.text = '',
    this.hits = const [],
    this.advice,
    this.reported = false,
  });

  final MessageKind kind;
  final String text;

  /// Articles that answer the question, for library and urgent answers.
  final List<ArticleHit> hits;
  final UrgentAdvice? advice;

  /// The person flagged this answer. It is hidden from then on and no longer
  /// sent back to the model.
  final bool reported;

  bool get isUser => kind == MessageKind.question;

  /// Everything the answer says, for Copy.
  String get plainText => switch (kind) {
    MessageKind.urgent => [
      advice!.title,
      ...advice!.body,
      ...hits.map(_hitText),
    ].join('\n\n'),
    MessageKind.library when hits.isNotEmpty => hits.map(_hitText).join('\n\n'),
    _ => text,
  };

  static String _hitText(ArticleHit hit) => [
    hit.article.title,
    hit.passage.replaceAll('**', ''),
    ...hit.cautions.map((c) => c.replaceAll('**', '')),
    'Sources: ${hit.article.sources.map((s) => s.url).join(', ')}',
  ].join('\n');
}

@immutable
class AssistantState {
  const AssistantState({this.messages = const [], this.busy = false});
  final List<ChatMessage> messages;
  final bool busy;
}

/// The conversation, in memory only. It is gone when the app closes or when
/// the person clears it, and is never written to storage.
final assistantProvider = NotifierProvider<AssistantController, AssistantState>(
  AssistantController.new,
);

class AssistantController extends Notifier<AssistantState> {
  /// Bumped by [clear], so an answer that arrives late is dropped.
  int _conversation = 0;

  @override
  AssistantState build() => const AssistantState();

  void clear() {
    _conversation++;
    state = const AssistantState();
  }

  void report(ChatMessage message) => state = AssistantState(
    busy: state.busy,
    messages: [
      for (final m in state.messages)
        identical(m, message)
            ? ChatMessage(
                kind: m.kind,
                text: m.text,
                hits: m.hits,
                advice: m.advice,
                reported: true,
              )
            : m,
    ],
  );

  void _add(ChatMessage message, {bool busy = false}) => state = AssistantState(
    messages: [...state.messages, message],
    busy: busy,
  );

  /// Answers [input]. Urgent questions get fixed advice and are never sent
  /// anywhere; the rest go to the connected model, or to the library.
  Future<void> ask(String input, {bool shareRecords = false}) async {
    final question = input.trim();
    if (question.isEmpty || state.busy) return;
    final history = _history();
    _add(ChatMessage(kind: MessageKind.question, text: question));

    final advice = urgentAdviceForText(question);
    if (advice != null) {
      final article = advice.articleId == null
          ? null
          : articleById(advice.articleId!);
      _add(
        ChatMessage(
          kind: MessageKind.urgent,
          advice: advice,
          hits: [
            if (article != null)
              ArticleHit(article, 0, article.standfirst, null),
          ],
        ),
      );
      return;
    }

    final client = ref.read(assistantClientProvider);
    if (client == null) {
      final hits = searchArticles(question, kArticles);
      _add(
        ChatMessage(
          kind: MessageKind.library,
          hits: hits,
          text: hits.isEmpty
              ? 'The library has nothing on that. Try a topic such as cramps, '
                    'sleep or missed periods. For something about your own '
                    'health, ask a doctor or pharmacist.'
              : '',
        ),
      );
      return;
    }

    state = AssistantState(messages: state.messages, busy: true);
    final conversation = _conversation;
    ChatMessage answer;
    try {
      final tracker = ref.read(cycleTrackerControllerProvider).valueOrNull;
      // Records are withheld here, before the service, unless the person
      // switched sharing on for this visit and the connection allows it.
      final sharing =
          shareRecords &&
          (ref.read(aiConnectionProvider).valueOrNull?.mayShareRecords ??
              false);
      answer = ChatMessage(
        kind: MessageKind.model,
        text: await AIService(client: client).ask(
          question: question,
          allowPersonalData: sharing,
          trackingMode: sharing
              ? (tracker?.preferences.goal.label ?? 'general education')
              : 'general education',
          periods: sharing ? tracker?.periods ?? const [] : const [],
          recentLogs: sharing ? tracker?.logs ?? const [] : const [],
          prediction: sharing ? tracker?.prediction : null,
          policy: ref.read(estimatePolicyProvider),
          history: history,
        ),
      );
    } on AIException catch (error) {
      answer = ChatMessage(kind: MessageKind.error, text: error.message);
    } catch (_) {
      answer = const ChatMessage(
        kind: MessageKind.error,
        text: 'Something went wrong. Please try again.',
      );
    }
    if (conversation == _conversation) _add(answer);
  }

  /// Questions the model answered, with their answers. Urgent and library
  /// turns stay on the phone.
  List<Map<String, String>> _history() {
    final turns = <Map<String, String>>[];
    for (var i = 1; i < state.messages.length; i++) {
      final question = state.messages[i - 1], answer = state.messages[i];
      if (!question.isUser ||
          answer.kind != MessageKind.model ||
          answer.reported) {
        continue;
      }
      turns
        ..add({'role': 'user', 'content': question.text})
        ..add({'role': 'assistant', 'content': answer.text});
    }
    return turns;
  }
}
