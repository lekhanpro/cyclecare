import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../core/platform/web_frame.dart';
import '../../core/providers/today_provider.dart';
import '../../core/services/ai_service.dart';
import '../../core/storage/device_secrets.dart';
import '../education/domain/article_library.dart';
import '../education/domain/article_search.dart';
import '../tracking/application/cycle_tracker_controller.dart';

enum AssistantProvider { library, gemini, compatible }

class AIConnection {
  const AIConnection({
    this.provider = AssistantProvider.library,
    this.key = '',
    this.endpoint = '',
    this.model = defaultGeminiModel,
    this.termsAccepted = false,
    this.paidTier = false,
  });

  static const defaultGeminiModel = 'gemini-3.8-flash';

  final AssistantProvider provider;
  final String key, endpoint, model;

  /// The person confirmed they are 18 or over and accept their provider's
  /// terms. Google's Gemini API terms require both.
  final bool termsAccepted;

  /// The person confirmed their Gemini key is on a paid tier. Google's terms
  /// say not to send personal information to the unpaid one.
  final bool paidTier;

  /// The one address questions go to, or null when nothing leaves the phone.
  String? get host => switch (provider) {
    AssistantProvider.library => null,
    AssistantProvider.gemini => _geminiHost,
    AssistantProvider.compatible => Uri.tryParse(endpoint.trim())?.authority,
  };

  static const _geminiHost = 'generativelanguage.googleapis.com';

  bool get isRemote => provider != AssistantProvider.library;

  /// Nothing is sent to a model until this is true.
  bool get ready => !isRemote || termsAccepted;

  /// Whether records may be offered for sharing at all.
  bool get mayShareRecords =>
      isRemote &&
      ready &&
      (provider == AssistantProvider.compatible || paidTier);

  void validate() {
    if (!isRemote) return;
    if (model.trim().isEmpty || model.length > 160) {
      throw const FormatException('Enter a model name.');
    }
    if (provider == AssistantProvider.gemini && key.trim().isEmpty) {
      throw const FormatException('Enter your Gemini API key.');
    }
    if (provider == AssistantProvider.compatible) {
      final uri = Uri.tryParse(endpoint.trim());
      if (uri == null ||
          uri.scheme != 'https' ||
          uri.host.isEmpty ||
          uri.userInfo.isNotEmpty ||
          uri.hasQuery ||
          uri.hasFragment) {
        throw const FormatException(
          'Use an HTTPS server URL without credentials or query parameters.',
        );
      }
    }
    if (!termsAccepted) {
      throw const FormatException(
        'Confirm your age and the provider terms first.',
      );
    }
  }

  Map<String, dynamic> toJson() => {
    'provider': provider.name,
    'key': key,
    'endpoint': endpoint,
    'model': model,
    'termsAccepted': termsAccepted,
    'paidTier': paidTier,
  };

  /// A connection saved before the age and terms question reads as not
  /// accepted, so it stays saved but unused until it is answered.
  factory AIConnection.fromJson(Map<String, dynamic> json) => AIConnection(
    provider: AssistantProvider.values.firstWhere(
      (p) => p.name == json['provider'],
      orElse: () => AssistantProvider.library,
    ),
    key: json['key'] as String? ?? '',
    endpoint: json['endpoint'] as String? ?? '',
    model: json['model'] as String? ?? defaultGeminiModel,
    termsAccepted: json['termsAccepted'] as bool? ?? false,
    paidTier: json['paidTier'] as bool? ?? false,
  );
}

final aiSecureStorageProvider = Provider((ref) => deviceSecrets);

final aiConnectionProvider =
    AsyncNotifierProvider<AIConnectionNotifier, AIConnection>(
      AIConnectionNotifier.new,
    );

class AIConnectionNotifier extends AsyncNotifier<AIConnection> {
  static const storageKey = 'cc.assistant.connection.v1';

  @override
  Future<AIConnection> build() async {
    final raw = await ref.read(aiSecureStorageProvider).read(key: storageKey);
    final connection = raw == null
        ? const AIConnection()
        : AIConnection.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    allowWebHosts([?connection.host]);
    return connection;
  }

  Future<void> save(AIConnection connection) async {
    connection.validate();
    await ref
        .read(aiSecureStorageProvider)
        .write(key: storageKey, value: jsonEncode(connection.toJson()));
    allowWebHosts([?connection.host]);
    state = AsyncData(connection);
  }

  Future<void> clear() async {
    await ref.read(aiSecureStorageProvider).delete(key: storageKey);
    allowWebHosts(const []);
    state = const AsyncData(AIConnection());
  }
}

/// True when the birth year in the profile says under 18. Connecting a model
/// is not offered then, whatever is confirmed.
final assistantMinorProvider = Provider<bool>((ref) {
  final born = ref
      .watch(cycleTrackerControllerProvider)
      .valueOrNull
      ?.preferences
      .profileBirthYear;
  return born != null && ref.watch(todayProvider).year - born < 18;
});

/// The model answers go to, or null when the offline library answers.
final assistantClientProvider = Provider<AIClient?>((ref) {
  final connection = ref.watch(aiConnectionProvider).valueOrNull;
  if (connection == null ||
      !connection.isRemote ||
      !connection.ready ||
      ref.watch(assistantMinorProvider)) {
    return null;
  }
  return ConnectedAIClient(connection);
});

/// Talks to the provider with the person's own key. No key ships in the app.
class ConnectedAIClient implements AIClient {
  ConnectedAIClient(this.connection, {http.Client? client}) : _client = client;

  final AIConnection connection;
  final http.Client? _client;

  static const _timeout = Duration(seconds: 35);

  @override
  Future<String> sendMessage({
    required String systemPrompt,
    required List<Map<String, String>> messages,
  }) async {
    connection.validate();
    final grounding = [
      for (final hit in searchArticles(
        messages.last['content'] ?? '',
        kArticles,
      ))
        [
          hit.article.title,
          hit.article.summary,
          hit.passage,
          ...hit.cautions,
          ...hit.article.sources.map((s) => s.url),
        ].join('\n'),
    ].join('\n\n');
    final prompt = grounding.isEmpty
        ? systemPrompt
        : '$systemPrompt\n\nBundled educational reference excerpts. Say so if '
              'they do not answer the question:\n$grounding';

    final gemini = connection.provider == AssistantProvider.gemini;
    final base = connection.endpoint.trim().replaceAll(RegExp(r'/+$'), '');
    final uri = gemini
        ? Uri.https(AIConnection._geminiHost, '/v1beta/interactions')
        : Uri.parse(
            '$base${base.endsWith('/v1') ? '' : '/v1'}/chat/completions',
          );
    final body = gemini
        ? {
            'model': connection.model,
            'store': false,
            'system_instruction': prompt,
            'input': _transcript(messages),
            'generation_config': {'max_output_tokens': 1200},
          }
        : {
            'model': connection.model,
            'messages': [
              {'role': 'system', 'content': prompt},
              ...messages,
            ],
            'max_tokens': 1200,
          };

    final client = _client ?? http.Client();
    try {
      final request = http.Request('POST', uri)
        ..followRedirects = false
        ..headers.addAll({
          'Content-Type': 'application/json',
          if (gemini) 'x-goog-api-key': connection.key,
          if (gemini) 'Api-Revision': '2026-05-20',
          if (!gemini && connection.key.isNotEmpty)
            'Authorization': 'Bearer ${connection.key}',
        })
        ..body = jsonEncode(body);
      final response = await http.Response.fromStream(
        await client.send(request).timeout(_timeout),
      ).timeout(_timeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw AIException(switch (response.statusCode) {
          401 || 403 =>
            'The provider refused the key (${response.statusCode}). Check it '
                'in the assistant settings.',
          404 =>
            'The provider does not have that model (404). Check the model '
                'name.',
          429 => 'The provider says you are over its limit (429). Try later.',
          _ => 'The provider could not answer (${response.statusCode}).',
        });
      }
      final json = jsonDecode(utf8.decode(response.bodyBytes)) as Map;
      final text = gemini ? _geminiText(json) : _compatibleText(json);
      if (text == null || text.trim().isEmpty) {
        throw AIException('The provider returned no text. Try asking again.');
      }
      return text;
    } on AIException {
      rethrow;
    } catch (_) {
      throw AIException(
        'Could not reach the provider. Check your connection and try again.',
      );
    } finally {
      if (_client == null) client.close();
    }
  }

  /// One question goes as it is. A conversation goes as a labelled transcript,
  /// because nothing is stored with the provider between questions.
  static String _transcript(List<Map<String, String>> messages) =>
      messages.length == 1
      ? messages.single['content'] ?? ''
      : messages
            .map(
              (m) =>
                  '${m['role'] == 'assistant' ? 'Assistant' : 'User'}: '
                  '${m['content'] ?? ''}',
            )
            .join('\n\n');

  static String _geminiText(Map<dynamic, dynamic> json) => [
    for (final step in (json['steps'] as List? ?? const []).whereType<Map>())
      if (step['type'] == 'model_output')
        for (final part
            in (step['content'] as List? ?? const []).whereType<Map>())
          if (part['type'] == 'text' && part['text'] is String)
            part['text'] as String,
  ].join('\n');

  static String? _compatibleText(Map<dynamic, dynamic> json) {
    final choice = (json['choices'] as List?)?.firstOrNull;
    final message = choice is Map ? choice['message'] : null;
    return message is Map ? message['content'] as String? : null;
  }
}
