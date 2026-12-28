import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../core/platform/web_frame.dart';
import '../../core/platform/platform_parts.dart';
import '../../core/services/ai_service.dart';
import '../../widgets/widgets.dart';
import '../health/presentation/get_help_sheet.dart';
import 'ai_connection.dart';

class AIConnectionScreen extends ConsumerStatefulWidget {
  const AIConnectionScreen({super.key});
  @override
  ConsumerState<AIConnectionScreen> createState() => _AIConnectionScreenState();
}

class _AIConnectionScreenState extends ConsumerState<AIConnectionScreen> {
  final _key = TextEditingController(),
      _endpoint = TextEditingController(),
      _model = TextEditingController();
  AssistantProvider _provider = AssistantProvider.library;
  bool _seeded = false, _busy = false;
  bool _terms = false, _paid = false;
  String? _status;
  AIConnection get _connection => AIConnection(
    provider: _provider,
    key: _key.text.trim(),
    endpoint: _endpoint.text.trim(),
    model: _model.text.trim(),
    termsAccepted: _terms,
    paidTier: _paid,
  );
  @override
  void dispose() {
    _key.dispose();
    _endpoint.dispose();
    _model.dispose();
    super.dispose();
  }

  /// The web version is closed to every other website from its first moment, so
  /// a new address counts from the next start.
  Future<void> _startAgain(String host) async {
    if (!mounted) return;
    if (await confirmAction(
      context,
      title: 'Start CycleCare again?',
      message:
          'This page can only talk to our own website. $host is added when '
          'CycleCare starts again. Your records stay as they are.',
      confirmLabel: 'Start again',
      cancelLabel: 'Later',
      destructive: false,
    )) {
      restartWebPage();
    }
  }

  Future<void> _apply({bool test = false, bool clear = false}) async {
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      if (clear) {
        await ref.read(aiConnectionProvider.notifier).clear();
        _key.clear();
        _provider = AssistantProvider.library;
        _terms = _paid = false;
      } else if (test) {
        _connection.validate();
        if (_connection.host case final host? when !webMayReach(host)) {
          throw AIException(
            'Save first. CycleCare then starts again, because until now this '
            'page may not talk to $host.',
          );
        }
        await ConnectedAIClient(_connection).sendMessage(
          systemPrompt:
              'Reply with a short greeting. No health data is attached.',
          messages: [
            {'role': 'user', 'content': 'Hello'},
          ],
        );
      } else {
        await ref.read(aiConnectionProvider.notifier).save(_connection);
        if (_connection.host case final host? when !webMayReach(host)) {
          await _startAgain(host);
        }
      }
      if (mounted)
        setState(
          () => _status = test
              ? 'Provider responded. No health records were sent.'
              : clear
              ? 'Connection removed. Offline learning is available.'
              : 'Saved on this device.',
        );
    } catch (e) {
      if (mounted)
        setState(
          () => _status = e is FormatException
              ? e.message
              : e is AIException
              ? e.message
              : 'That did not work. Check the settings and try again.',
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final saved = ref.watch(aiConnectionProvider);
    final minor = ref.watch(assistantMinorProvider);
    final value = saved.valueOrNull;
    if (!_seeded && value != null) {
      _seeded = true;
      _provider = value.provider;
      _key.text = value.key;
      _endpoint.text = value.endpoint;
      _model.text = value.model;
      _terms = value.termsAccepted;
      _paid = value.paidTier;
    }
    final muted = AppTextStyles.body(
      fontSize: 13,
      height: 1.45,
    ).copyWith(color: context.mutedColor);
    return GlassPageScaffold(
      title: 'Assistant connection',
      children: [
        Text(
          minor
              ? 'The library on your phone answers questions. Connecting a '
                    'model is for people aged 18 and over.'
              : 'The library on your phone works without setup. You can '
                    'connect a model with your own key instead.',
          style: AppTextStyles.body(
            fontSize: 15,
            height: 1.45,
          ).copyWith(color: context.mutedColor),
        ),
        const SectionGap(),
        GlassGroup(
          padding: EdgeInsets.zero,
          dividerInset: 72,
          children: [
            for (final option in [
              const (
                AssistantProvider.library,
                'library',
                'Library on this phone',
                'Offline. Nothing is sent',
              ),
              if (!minor) ...const [
                (
                  AssistantProvider.gemini,
                  'assistant',
                  'Gemini, with your API key',
                  'Google’s model, with a key you provide',
                ),
                (
                  AssistantProvider.compatible,
                  null,
                  'Your own server',
                  'Any OpenAI-compatible HTTPS server',
                ),
              ],
            ])
              ListRow(
                key: ValueKey('provider-${option.$1.name}'),
                symbol: option.$2,
                icon: AppIcons.hub,
                title: option.$3,
                subtitle: option.$4,
                showDivider: false,
                selected: _provider == option.$1,
                onTap: _busy
                    ? null
                    : () => setState(() {
                        final p = option.$1;
                        if (_provider != p) _key.clear();
                        _provider = p;
                        _status = null;
                        _paid = false;
                        _terms = false;
                        if (p == AssistantProvider.gemini) {
                          _model.text = AIConnection.defaultGeminiModel;
                        }
                      }),
              ),
          ],
        ),
        if (_provider != AssistantProvider.library && !minor) ...[
          const SectionGap(),
          Semantics(
            header: true,
            child: const SectionHeader(title: 'Connection details'),
          ),
          AppCard(
            emphasis: CardEmphasis.outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _model,
                  decoration: const InputDecoration(labelText: 'Model ID'),
                  autocorrect: false,
                ),
                if (_provider == AssistantProvider.compatible) ...[
                  const SizedBox(height: AppSpacing.lg),
                  TextField(
                    controller: _endpoint,
                    keyboardType: TextInputType.url,
                    autocorrect: false,
                    decoration: const InputDecoration(
                      labelText: 'HTTPS server URL',
                      helperText: 'OpenAI-compatible server, with optional /v1',
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                TextField(
                  controller: _key,
                  obscureText: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    labelText: _provider == AssistantProvider.gemini
                        ? 'Your Gemini API key'
                        : 'Server key (if required)',
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  '${isWebApp ? 'Your key stays in this browser, encrypted, and is not ' : 'Your key stays in this phone\'s secure storage and is not '}'
                  'in backups. Each question you send goes to the provider, '
                  'which may keep it under its own terms. It is not medical '
                  'advice.',
                  style: muted,
                ),
                const SizedBox(height: AppSpacing.md),
                SwitchRow(
                  key: const ValueKey('assistant-terms'),
                  title: 'I am 18 or over and accept the provider’s terms',
                  description: _provider == AssistantProvider.gemini
                      ? 'Google requires both for the Gemini API. In the EEA, '
                            'UK and Switzerland it also requires a paid tier.'
                      : null,
                  value: _terms,
                  showDivider: false,
                  onChanged: (value) => setState(() => _terms = value),
                ),
                if (_provider == AssistantProvider.gemini) ...[
                  SwitchRow(
                    title: 'My key is on a paid tier',
                    description:
                        'Needed before you can share records. On the unpaid '
                        'tier Google may use and read what you send.',
                    value: _paid,
                    showDivider: false,
                    onChanged: (value) => setState(() => _paid = value),
                  ),
                  TextButton.icon(
                    onPressed: () => ref.read(helpLauncherProvider)(
                      Uri.parse('https://aistudio.google.com/docs/terms'),
                    ),
                    icon: const Icon(AppIcons.external, size: 16),
                    label: const Text('Read the Gemini API terms'),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                PrimaryButton(
                  label: 'Test with a generic greeting',
                  icon: AppIcons.chat,
                  outlined: true,
                  onPressed: _busy || !_terms ? null : () => _apply(test: true),
                ),
              ],
            ),
          ),
        ],
        if (saved.hasError) ...[
          const SizedBox(height: AppSpacing.lg),
          InfoBanner(
            icon: AppIcons.warning,
            tone: AppColors.warning,
            message:
                'Saved connection could not be read. Retry or save new '
                'settings.',
            actionLabel: 'Retry reading connection',
            onAction: () => ref.invalidate(aiConnectionProvider),
          ),
        ],
        if (_status != null) ...[
          const SizedBox(height: AppSpacing.lg),
          Semantics(
            liveRegion: true,
            child: InfoBanner(icon: AppIcons.info, message: _status!),
          ),
        ],
        const SectionGap(),
        PrimaryButton(
          label: 'Save',
          loading: _busy,
          onPressed: _busy || (_connection.isRemote && !_terms)
              ? null
              : () => _apply(),
        ),
        // Nothing to remove while the library answers.
        if ((value?.isRemote ?? false) || saved.hasError) ...[
          const SizedBox(height: AppSpacing.sm),
          PrimaryButton(
            label: 'Remove connection and key',
            icon: AppIcons.trash,
            outlined: true,
            destructive: true,
            onPressed: _busy ? null : () => _apply(clear: true),
          ),
        ],
      ],
    );
  }
}
