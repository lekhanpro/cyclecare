import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';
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
  String? _status;
  AIConnection get _connection => AIConnection(
    provider: _provider,
    key: _key.text.trim(),
    endpoint: _endpoint.text.trim(),
    model: _model.text.trim(),
  );
  @override
  void dispose() {
    _key.dispose();
    _endpoint.dispose();
    _model.dispose();
    super.dispose();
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
      } else if (test) {
        _connection.validate();
        await ConnectedAIClient(_connection).sendMessage(
          systemPrompt:
              'Reply with a short greeting. No health data is attached.',
          messages: [
            {'role': 'user', 'content': 'Hello'},
          ],
        );
      } else {
        await ref.read(aiConnectionProvider.notifier).save(_connection);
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
              : 'Could not complete this action. Check your connection settings and try again.',
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final saved = ref.watch(aiConnectionProvider);
    final value = saved.valueOrNull;
    if (!_seeded && value != null) {
      _seeded = true;
      _provider = value.provider;
      _key.text = value.key;
      _endpoint.text = value.endpoint;
      _model.text = value.model;
    }
    final muted = AppTextStyles.body(
      fontSize: 13,
      height: 1.45,
    ).copyWith(color: context.mutedColor);
    return GlassPageScaffold(
      title: 'Assistant connection',
      children: [
        Text('Choose how to learn', style: AppTextStyles.heading(fontSize: 30)),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'The offline helper searches sourced articles. Connected models '
          'generate answers and can make mistakes; they do not diagnose or '
          'prescribe.',
          style: AppTextStyles.body(
            fontSize: 15,
            height: 1.45,
          ).copyWith(color: context.mutedColor),
        ),
        const SectionGap(),
        GlassGroup(
          title: 'Provider',
          children: [
            for (final option in const [
              (
                AssistantProvider.library,
                AppIcons.library,
                'Offline article helper',
                'Searches the sourced library on this phone',
              ),
              (
                AssistantProvider.gemini,
                AppIcons.sparkle,
                'Gemini · your API key',
                'Google’s model, with a key you provide',
              ),
              (
                AssistantProvider.compatible,
                AppIcons.hub,
                'Hosted open model · your server',
                'Any OpenAI-compatible HTTPS server',
              ),
            ])
              ListRow(
                key: ValueKey('provider-${option.$1.name}'),
                icon: option.$2,
                title: option.$3,
                subtitle: option.$4,
                showDivider: false,
                semanticValue: _provider == option.$1
                    ? 'Selected'
                    : 'Not selected',
                trailing: _provider == option.$1
                    ? Icon(AppIcons.check, color: context.accent.text)
                    : const SizedBox.shrink(),
                onTap: _busy
                    ? null
                    : () => setState(() {
                        final p = option.$1;
                        if (_provider != p) _key.clear();
                        _provider = p;
                        _status = null;
                        if (p == AssistantProvider.gemini) {
                          _model.text = 'gemini-3.8-flash';
                        }
                      }),
              ),
          ],
        ),
        if (_provider != AssistantProvider.library) ...[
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
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'A model on GitHub or Hugging Face is not a running API. '
                    'Your hosted model needs a server. MenstLLaMA is a '
                    'menstrual-education research candidate; hosting and '
                    'validation are still required.',
                    style: muted,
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
                  'Stored in device secure storage, excluded from tracking '
                  'backups. Questions go to this provider only when you send '
                  'them. Personal-record sharing starts off on every chat '
                  'visit. Provider retention and billing terms apply.',
                  style: muted,
                ),
                const SizedBox(height: AppSpacing.md),
                PrimaryButton(
                  label: 'Test with a generic greeting',
                  icon: AppIcons.chat,
                  outlined: true,
                  onPressed: _busy ? null : () => _apply(test: true),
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
          label: _busy ? 'Working…' : 'Save connection',
          loading: _busy,
          onPressed: _busy ? null : () => _apply(),
        ),
        const SizedBox(height: AppSpacing.sm),
        PrimaryButton(
          label: 'Remove connection & key',
          icon: AppIcons.trash,
          outlined: true,
          destructive: true,
          onPressed: _busy ? null : () => _apply(clear: true),
        ),
      ],
    );
  }
}
