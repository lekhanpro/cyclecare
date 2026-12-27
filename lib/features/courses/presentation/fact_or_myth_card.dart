import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../education/article_sources.dart';
import '../../pregnancy/presentation/care_widgets.dart' show openExternal;
import '../application/courses_controller.dart';
import '../domain/fact_or_myth.dart';

/// Fact or myth, one card. Tap an answer to see a short explanation and its
/// source. Nothing is stored and nothing is scored.
///
/// Without [card] it shows today's, a different one each day. Place it
/// anywhere; it draws nothing when there is no card to show.
class FactOrMythCard extends ConsumerStatefulWidget {
  const FactOrMythCard({super.key, this.card});

  final FactOrMyth? card;

  @override
  ConsumerState<FactOrMythCard> createState() => _FactOrMythCardState();
}

class _FactOrMythCardState extends ConsumerState<FactOrMythCard> {
  bool? _answer;
  String? _cardId;

  @override
  Widget build(BuildContext context) {
    final card = widget.card ?? ref.watch(factOfTheDayProvider);
    if (card == null) return const SizedBox.shrink();
    // A new card starts unanswered.
    if (_cardId != card.id) {
      _cardId = card.id;
      _answer = null;
    }
    final answered = _answer != null;
    final right = _answer == card.fact;
    final tone = AppTone.teal.of(context);

    return AppCard(
      key: ValueKey('fact-${card.id}'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Fact or myth',
            style: AppTextStyles.body(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ).copyWith(color: tone.ink),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            card.statement,
            style: AppTextStyles.heading(
              fontSize: 20,
            ).copyWith(color: context.inkColor),
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              for (final (value, label) in const [
                (true, 'Fact'),
                (false, 'Myth'),
              ]) ...[
                if (!value) const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: _AnswerButton(
                    key: ValueKey('fact-answer-$label'),
                    label: label,
                    chosen: _answer == value,
                    correct: answered && card.fact == value,
                    onTap: () => setState(() => _answer = value),
                  ),
                ),
              ],
            ],
          ),
          AnimatedSize(
            duration: Motion.of(context)(AppDurations.normal),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: !answered
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.lg),
                    child: Semantics(
                      liveRegion: true,
                      container: true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            switch ((right, card.fact)) {
                              (true, true) => 'Yes, a fact.',
                              (true, false) => 'Yes, a myth.',
                              (false, true) => 'It is actually a fact.',
                              (false, false) =>
                                'Many people think so, but it is a myth.',
                            },
                            key: const ValueKey('fact-verdict'),
                            style: AppTextStyles.body(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ).copyWith(color: context.inkColor),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            card.why,
                            style: AppTextStyles.body(
                              fontSize: 15,
                            ).copyWith(color: context.mutedColor),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Wrap(
                            spacing: AppSpacing.md,
                            children: [
                              for (final source in card.sources)
                                _SourceLink(source: source),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _AnswerButton extends StatelessWidget {
  const _AnswerButton({
    super.key,
    required this.label,
    required this.chosen,
    required this.correct,
    required this.onTap,
  });

  final String label;
  final bool chosen;

  /// The right answer, shown once one is chosen.
  final bool correct;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = context.accent;
    final filled = chosen || correct;
    return SpringPressable(
      onTap: onTap,
      growth: 4,
      selected: chosen,
      inMutuallyExclusiveGroup: true,
      semanticLabel: label,
      semanticValue: correct ? 'The answer' : null,
      excludeChildSemantics: true,
      borderRadius: BorderRadius.circular(AppRadii.pill),
      child: AnimatedContainer(
        duration: Motion.of(context)(AppDurations.fast),
        constraints: const BoxConstraints(minHeight: 48),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadii.pill),
          color: correct
              ? accent.fill
              : chosen
              ? accent.surface
              : context.mutedColor.withValues(alpha: 0.1),
          border: Border.all(
            color: filled ? accent.border : Colors.transparent,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (correct) ...[
              Icon(AppIcons.check, size: 16, color: accent.onFill),
              const SizedBox(width: AppSpacing.xs),
            ],
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: AppTextStyles.body(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ).copyWith(color: correct ? accent.onFill : context.inkColor),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SourceLink extends StatelessWidget {
  const _SourceLink({required this.source});

  final ArticleSource source;

  @override
  Widget build(BuildContext context) => SpringPressable(
    onTap: () => openExternal(context, source.url),
    semanticLabel:
        'Source: ${source.publisher}, ${source.title}. Opens your '
        'browser',
    excludeChildSemantics: true,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Align(
        widthFactor: 1,
        alignment: Alignment.centerLeft,
        child: Text(
          '${source.publisher}: ${source.title}',
          style: AppTextStyles.footnote.copyWith(
            color: context.accent.text,
            decoration: TextDecoration.underline,
            decorationColor: context.accent.text,
          ),
        ),
      ),
    ),
  );
}
