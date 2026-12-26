import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/services/haptics.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';
import '../education/domain/article_search.dart';
import '../education/education_screen.dart';
import '../health/presentation/get_help_sheet.dart';
import '../health/presentation/health_widgets.dart';
import '../health/presentation/urgent_advice_card.dart';
import 'ai_connection.dart';
import 'assistant_controller.dart';
import 'assistant_markdown.dart';
import 'assistant_report.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Assistant
//
// Out of the box this searches the library on the phone and shows the article
// it found. With the person's own key it can ask a model instead. Urgent
// questions get fixed advice first, and never leave the phone.
// ─────────────────────────────────────────────────────────────────────────────

/// Every field a shared question carries. Kept beside the switch and in step
/// with `AIContextBuilder.buildUserContext`.
const _sharedFields =
    'Your last three period dates, your current estimates, up to seven recent '
    'days of flow, mood, symptoms, pain level and sleep, and what you use '
    'CycleCare for. Never notes, sex, contraception or tests.';

class AIChatScreen extends ConsumerStatefulWidget {
  const AIChatScreen({super.key});

  @override
  ConsumerState<AIChatScreen> createState() => _AIChatScreenState();
}

class _AIChatScreenState extends ConsumerState<AIChatScreen> {
  final _ctrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  /// Off on every visit: consent to share a health record is asked again.
  bool _shareRecords = false;

  /// The input bar's measured height, so the last answer clears it.
  double _barHeight = AppLayout.minTouchTarget + AppSpacing.lg;

  static const _suggestions = <(IconData, String)>[
    (AppIcons.cycle, 'What are the phases of a cycle?'),
    (AppIcons.pain, 'What helps with cramps?'),
    (AppIcons.fertile, 'How does the fertile window work?'),
    (AppIcons.moodAnxious, 'Can stress change my cycle?'),
  ];

  @override
  void dispose() {
    _ctrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _send(String text) async {
    if (text.trim().isEmpty || ref.read(assistantProvider).busy) return;
    _ctrl.clear();
    Haptics.tap();
    await ref
        .read(assistantProvider.notifier)
        .ask(text, shareRecords: _shareRecords);
  }

  void _scrollToEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted || !_scrollCtrl.hasClients) return;
    _scrollCtrl.animateTo(
      _scrollCtrl.position.maxScrollExtent,
      duration: Motion.of(context)(AppDurations.normal),
      curve: AppCurves.out,
    );
  });

  @override
  Widget build(BuildContext context) {
    ref.listen(assistantProvider, (before, after) {
      if (before?.messages.length != after.messages.length) _scrollToEnd();
    });
    final chat = ref.watch(assistantProvider);
    final offline = ref.watch(assistantClientProvider) == null;
    final mayShare =
        !offline &&
        (ref.watch(aiConnectionProvider).valueOrNull?.mayShareRecords ?? false);
    final header = _Header(
      offline: offline,
      sharing: _shareRecords && mayShare,
      onSharingChanged: mayShare
          ? (value) => setState(() => _shareRecords = value)
          : null,
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: GlassAppBar(
        title: Text(offline ? 'Learning helper' : 'Assistant'),
        actions: [
          IconButton(
            tooltip: 'Get help',
            onPressed: () => showGetHelpSheet(context),
            icon: const Icon(AppIcons.help),
          ),
          if (chat.messages.isNotEmpty)
            IconButton(
              tooltip: 'Clear conversation',
              onPressed: ref.read(assistantProvider.notifier).clear,
              icon: const Icon(AppIcons.trash),
            ),
          IconButton(
            tooltip: 'Assistant settings',
            onPressed: () => context.push('/ai-connection'),
            icon: const Icon(AppIcons.settings),
          ),
        ],
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final gutter = AppLayout.pageGutterFor(constraints.maxWidth);
                final messages = chat.messages;
                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: AppLayout.maxContentWidth,
                    ),
                    child: ListView(
                      controller: _scrollCtrl,
                      padding: EdgeInsets.fromLTRB(
                        gutter,
                        AppSpacing.md,
                        gutter,
                        _barHeight + AppSpacing.lg,
                      ),
                      children: [
                        header,
                        const SizedBox(height: AppSpacing.lg),
                        for (final message in messages)
                          Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.md,
                            ),
                            child: message.isUser
                                ? _Question(text: message.text)
                                : _Answer(message: message),
                          ),
                        if (chat.busy)
                          const _Typing()
                        else
                          // They stay after the first answer, for the next one.
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.sm,
                            children: [
                              for (final (icon, question) in _suggestions)
                                if (!messages.any((m) => m.text == question))
                                  ItemPill(
                                    icon: icon,
                                    label: question,
                                    tone: AppTone.violet,
                                    onTap: () => _send(question),
                                  ),
                            ],
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: _InputBar(
              controller: _ctrl,
              loading: chat.busy,
              onSend: _send,
              onHeightChanged: (height) {
                if (height != _barHeight) setState(() => _barHeight = height);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.offline,
    required this.sharing,
    required this.onSharingChanged,
  });

  final bool offline;
  final bool sharing;

  /// Null when this connection may not receive records at all.
  final ValueChanged<bool>? onSharingChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        offline ? 'Find it in the library' : 'Ask a question',
        style: AppTextStyles.heading(fontSize: 28),
      ),
      const SizedBox(height: AppSpacing.xs),
      Text(
        offline
            ? 'Searches the articles on this phone. Not generative AI. '
                  'Nothing you type is sent.'
            : 'Your question goes to the provider you connected. Answers can '
                  'be wrong. They are not medical advice.',
        style: healthBody(context, muted: true),
      ),
      if (!offline) ...[
        const SizedBox(height: AppSpacing.md),
        if (onSharingChanged == null)
          Text(
            'Your records are not sent. This connection is not confirmed as a '
            'paid tier.',
            style: healthNote(context),
          )
        else
          SwitchRow(
            title: 'Share my records with each question',
            description: _sharedFields,
            value: sharing,
            showDivider: false,
            onChanged: onSharingChanged,
          ),
      ],
    ],
  );
}

class _Question extends StatelessWidget {
  const _Question({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerEnd,
    child: Semantics(
      label: 'You asked',
      child: Container(
        margin: const EdgeInsetsDirectional.only(start: AppSpacing.xxxl),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        decoration: BoxDecoration(
          color: context.accent.fill,
          borderRadius: BorderRadius.circular(AppRadii.card),
        ),
        child: Text(
          text,
          style: healthBody(context).copyWith(color: context.accent.onFill),
        ),
      ),
    ),
  );
}

class _Answer extends ConsumerWidget {
  const _Answer({required this.message});
  final ChatMessage message;

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: message.plainText));
    if (context.mounted) showAppToast(context, message: 'Answer copied');
  }

  Future<void> _report(BuildContext context, WidgetRef ref) async {
    final reported = await showAppSheet<bool>(
      context: context,
      title: 'Report this answer',
      child: _ReportSheet(
        message: message,
        source: message.kind == MessageKind.model
            ? ref.read(aiConnectionProvider).valueOrNull?.model ?? 'model'
            : 'offline library',
      ),
    );
    if (reported == true) {
      ref.read(assistantProvider.notifier).report(message);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (message.reported) {
      return Text(
        'You reported this answer, so it is hidden.',
        style: healthNote(context),
      );
    }
    if (message.kind == MessageKind.error) {
      return InfoBanner(
        icon: AppIcons.error,
        tone: AppColors.warning,
        title: 'No answer',
        message: message.text,
      );
    }
    return Semantics(
      container: true,
      explicitChildNodes: true,
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (message.advice != null) UrgentAdviceCard(advice: message.advice!),
          if (message.text.isNotEmpty)
            AppCard(child: _Markdown(source: message.text)),
          for (final hit in message.hits)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: _HitCard(hit: hit),
            ),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.xs,
            children: [
              TextButton.icon(
                onPressed: () => _copy(context),
                icon: const Icon(AppIcons.copy, size: 18),
                label: const Text('Copy'),
              ),
              TextButton.icon(
                onPressed: () => _report(context, ref),
                icon: const Icon(AppIcons.flag, size: 18),
                label: const Text('Report'),
              ),
              Text(
                message.kind == MessageKind.model
                    ? 'Generated by a model. It can be wrong.'
                    : 'From the library on this phone.',
                style: healthNote(context),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// An article that answers the question, with the part that matched.
class _HitCard extends StatelessWidget {
  const _HitCard({required this.hit});
  final ArticleHit hit;

  @override
  Widget build(BuildContext context) => AppCard(
    onTap: () => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ArticleReaderScreen(article: hit.article),
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                hit.article.title,
                style: healthBody(
                  context,
                ).copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            Icon(AppIcons.forward, size: 16, color: context.mutedColor),
          ],
        ),
        if (hit.heading != null) Text(hit.heading!, style: healthNote(context)),
        const SizedBox(height: AppSpacing.sm),
        _Markdown(source: hit.passage),
        for (final caution in hit.cautions) ...[
          const SizedBox(height: AppSpacing.sm),
          InfoBanner(
            icon: AppIcons.warning,
            tone: AppColors.warning,
            message: caution,
          ),
        ],
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Sources: '
          '${hit.article.sources.map((s) => s.publisher).toSet().join(', ')}. '
          'Tap to read it all.',
          style: healthNote(context),
        ),
      ],
    ),
  );
}

/// Simple Markdown, with every link listed under the text as its own row.
class _Markdown extends ConsumerWidget {
  const _Markdown({required this.source});
  final String source;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final document = parseMarkdown(source);
    final base = healthBody(context);
    Widget rich(MarkdownBlock block) => Text.rich(
      TextSpan(
        children: [
          for (final span in block.spans)
            TextSpan(
              text: span.text,
              style: TextStyle(
                fontWeight: span.bold || block.kind == MarkdownKind.heading
                    ? FontWeight.w700
                    : null,
                fontStyle: span.italic ? FontStyle.italic : null,
              ),
            ),
        ],
      ),
      style: base,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, block) in document.blocks.indexed)
          Padding(
            padding: EdgeInsets.only(top: index == 0 ? 0 : AppSpacing.sm),
            child: switch (block.kind) {
              MarkdownKind.heading => Semantics(
                header: true,
                child: rich(block),
              ),
              MarkdownKind.paragraph => rich(block),
              MarkdownKind.bullet || MarkdownKind.numbered => Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                      end: AppSpacing.sm,
                    ),
                    child: Text(
                      block.kind == MarkdownKind.bullet ? '•' : block.marker,
                      style: base,
                    ),
                  ),
                  Expanded(child: rich(block)),
                ],
              ),
            },
          ),
        for (final link in document.links)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => ref.read(helpLauncherProvider)(link),
              icon: const Icon(AppIcons.external, size: 16),
              label: Text('${link.host}${link.path == '/' ? '' : link.path}'),
            ),
          ),
      ],
    );
  }
}

class _ReportSheet extends ConsumerStatefulWidget {
  const _ReportSheet({required this.message, required this.source});
  final ChatMessage message;
  final String source;

  @override
  ConsumerState<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends ConsumerState<_ReportSheet> {
  ReportReason? _reason;
  bool _includeAnswer = false;
  bool _failed = false;

  Future<void> _send() async {
    var ok = false;
    try {
      ok = await ref.read(helpLauncherProvider)(
        buildAnswerReport(
          reason: _reason!,
          source: widget.source,
          answer: _includeAnswer ? widget.message.plainText : null,
        ),
      );
    } catch (_) {
      // Shown below: the answer can still be hidden.
    }
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      const HealthHeading('What is wrong with it?'),
      ChoiceChips<ReportReason>(
        options: {for (final r in ReportReason.values) r: r.label},
        value: _reason,
        onChanged: (value) => setState(() => _reason = value),
      ),
      const SizedBox(height: AppSpacing.lg),
      SwitchRow(
        title: 'Include the answer',
        description: 'Check it for anything personal first.',
        value: _includeAnswer,
        showDivider: false,
        onChanged: (value) => setState(() => _includeAnswer = value),
      ),
      const SizedBox(height: AppSpacing.md),
      Text(
        'Opens an email you can read before you send it. Your question and '
        'records are never included.',
        style: healthNote(context),
      ),
      if (_failed) ...[
        const SizedBox(height: AppSpacing.md),
        const InfoBanner(
          icon: AppIcons.error,
          tone: AppColors.error,
          message:
              'No email app answered. You can write to $supportEmail, or hide '
              'the answer here.',
        ),
      ],
      const SizedBox(height: AppSpacing.lg),
      PrimaryButton(
        label: 'Write the email',
        icon: AppIcons.external,
        onPressed: _reason == null ? null : _send,
      ),
      const SizedBox(height: AppSpacing.sm),
      PrimaryButton(
        label: 'Only hide it here',
        outlined: true,
        onPressed: () => Navigator.of(context).pop(true),
      ),
    ],
  );
}

class _Typing extends StatelessWidget {
  const _Typing();

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    liveRegion: true,
    label: 'Waiting for an answer',
    child: const Align(
      alignment: AlignmentDirectional.centerStart,
      child: Padding(
        padding: EdgeInsets.all(AppSpacing.lg),
        child: _TypingDots(),
      ),
    ),
  );
}

/// Three dots pulsing out of phase.
///
/// One controller drives all three rather than three staggered controllers —
/// cheaper, and it guarantees the dots stay in lockstep instead of drifting
/// apart over a long wait. Under reduced motion the loop never starts and the
/// dots render at a fixed opacity, which still reads as "working".
class _TypingDots extends StatefulWidget {
  const _TypingDots();

  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots>
    with SingleTickerProviderStateMixin {
  /// A breathing loop, not a response to a tap, so it sits outside the
  /// [AppDurations] scale on purpose. It only ever runs when the platform
  /// allows animation.
  static const Duration _pulse = Duration(milliseconds: 1100);

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _pulse,
  );
  bool _started = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = Motion.of(context).reduced;
    final tone = context.mutedColor;

    // MediaQuery isn't available in initState, so the looping decision is made
    // here — once, and only if the platform allows animation.
    if (!reduced && !_started) {
      _started = true;
      _controller.repeat();
    }

    if (reduced) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++) ...[
            if (i > 0) const SizedBox(width: AppSpacing.xs),
            _Dot(color: tone, opacity: 0.4 + i * 0.2),
          ],
        ],
      );
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++) ...[
              if (i > 0) const SizedBox(width: AppSpacing.xs),
              _Dot(
                color: tone,
                // A third of a cycle between dots gives the wave its direction.
                opacity: _wave((_controller.value + i / 3) % 1),
              ),
            ],
          ],
        );
      },
    );
  }

  /// Triangle wave between 0.3 and 1 — a sine would spend most of its time at
  /// the extremes, which reads as blinking rather than breathing.
  double _wave(double t) => 0.3 + 0.7 * (t < 0.5 ? t * 2 : (1 - t) * 2);
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color, required this.opacity});

  final Color color;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: AppSpacing.sm,
      height: AppSpacing.sm,
      decoration: BoxDecoration(
        color: color.withOpacity(opacity.clamp(0.0, 1.0)),
        shape: BoxShape.circle,
      ),
    );
  }
}

/// Grows with the text up to five lines, then scrolls internally.
///
/// A single-line field turns a three-sentence question into a keyhole; an
/// unbounded one lets a long paste eat the whole conversation. Five is the
/// point where both problems are small.
///
/// Floating glass chrome: the conversation scrolls beneath it.
class _InputBar extends StatefulWidget {
  const _InputBar({
    required this.controller,
    required this.loading,
    required this.onSend,
    required this.onHeightChanged,
  });

  final TextEditingController controller;
  final bool loading;
  final ValueChanged<String> onSend;

  /// Reports the bar's rendered height so the conversation can reserve exactly
  /// that much bottom padding.
  final ValueChanged<double> onHeightChanged;

  @override
  State<_InputBar> createState() => _InputBarState();
}

class _InputBarState extends State<_InputBar> {
  final _barKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    // Drives the send button between its idle and active states as the user
    // types, without rebuilding the message list.
    widget.controller.addListener(_onTextChanged);
    _reportHeight();
  }

  /// Measures after layout and hands the height up.
  ///
  /// Post-frame rather than during build: the bar's height depends on how many
  /// lines the field has grown to, which is not known until it has been laid
  /// out. Reporting it from here means the parent reserves the real height
  /// instead of a guess that goes stale the moment the question runs long.
  void _reportHeight() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final box = _barKey.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) return;
      widget.onHeightChanged(box.size.height);
    });
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTextChanged);
    super.dispose();
  }

  void _onTextChanged() {
    setState(() {});
    // The field grows as the question runs past one line, which changes the
    // bar's height and therefore the clearance the conversation needs.
    _reportHeight();
  }

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    final text = Theme.of(context).textTheme;
    final accent = context.accentColor;
    final dark = context.isDark;
    final canSend = widget.controller.text.trim().isNotEmpty && !widget.loading;

    return GlassSurface(
      key: _barKey,
      tone: GlassTone.chrome,
      // Only the top corners round. The bar is attached to the bottom of the
      // window rather than floating in it, so rounding the bottom would leave
      // two slivers of page colour in the corners — the inverse of the reason
      // the hero rounds only its bottom edge.
      borderRadius: const BorderRadius.only(
        topLeft: Radius.circular(AppRadii.sheet),
        topRight: Radius.circular(AppRadii.sheet),
      ),
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md + MediaQuery.paddingOf(context).bottom,
      ),
      // The bar spans the window; what sits inside it is bound to the same
      // reading width as the conversation above.
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppLayout.maxContentWidth,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Container(
                  constraints: const BoxConstraints(
                    minHeight: AppLayout.minTouchTarget,
                  ),
                  decoration: BoxDecoration(
                    // Opaque, not another translucent layer. The field sits on
                    // glass, and glass on glass doubles the veil and turns the
                    // one surface the user types into the muddiest thing on the
                    // screen. A solid well inside a translucent bar is also how
                    // iOS builds this.
                    color: context.cardColor,
                    borderRadius: BorderRadius.circular(AppRadii.card),
                    border: Border.all(
                      color: context.lineColor,
                      width: AppStrokes.hairline,
                    ),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                  ),
                  alignment: Alignment.center,
                  child: TextField(
                    controller: widget.controller,
                    minLines: 1,
                    maxLines: 5,
                    textCapitalization: TextCapitalization.sentences,
                    keyboardType: TextInputType.multiline,
                    textInputAction: TextInputAction.newline,
                    style: text.bodyMedium?.copyWith(color: context.inkColor),
                    decoration: InputDecoration(
                      isDense: true,
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      disabledBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.md,
                      ),
                      hintText: 'Ask a question',
                      // Secondary rather than tertiary ink. The hint is the
                      // only label this control has, and subtleColor is the
                      // disabled tier — too faint to read as an invitation.
                      hintStyle: text.bodyMedium?.copyWith(
                        color: context.mutedColor,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Pressable(
                onTap: canSend
                    ? () => widget.onSend(widget.controller.text)
                    : null,
                enabled: canSend,
                scale: 0.9,
                semanticLabel: 'Send',
                semanticHint: widget.loading
                    ? 'Waiting for an answer'
                    : canSend
                    ? null
                    : 'Type a question first',
                excludeChildSemantics: true,
                borderRadius: BorderRadius.circular(AppRadii.pill),
                child: AnimatedContainer(
                  duration: motion(AppDurations.fast),
                  curve: AppCurves.out,
                  width: AppLayout.minTouchTarget,
                  height: AppLayout.minTouchTarget,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: canSend
                        ? accent
                        : context.lineColor.withOpacity(dark ? 0.46 : 0.60),
                    shape: BoxShape.circle,
                    // Lit only when it will do something, so the live state is
                    // the one that stands off the glass.
                    boxShadow: canSend ? AppElevation.glow(accent, dark) : null,
                  ),
                  child: Icon(
                    AppIcons.arrowUp,
                    size: AppSpacing.xl,
                    // The disabled fill used to be the accent at 24% with
                    // onPrimary ink on top — a near-white arrow on a pale
                    // tint, which fails contrast at exactly the moment the
                    // control most needs to be readable as "off". Disabled now
                    // drops to a neutral well with muted ink, which carries
                    // both the state and the arrow.
                    color: canSend
                        ? Theme.of(context).colorScheme.onPrimary
                        : context.mutedColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
