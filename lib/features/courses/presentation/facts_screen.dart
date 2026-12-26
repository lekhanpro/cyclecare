import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/swipe_pages.dart';
import '../../../widgets/widgets.dart';
import '../application/courses_controller.dart';
import 'fact_or_myth_card.dart';

/// Every fact or myth card, one at a time. Only the cards in sight are built.
class FactsScreen extends ConsumerStatefulWidget {
  const FactsScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(builder: (_) => const FactsScreen()),
      );

  @override
  ConsumerState<FactsScreen> createState() => _FactsScreenState();
}

class _FactsScreenState extends ConsumerState<FactsScreen> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final cards = ref.watch(factsProvider);
    final index = _index.clamp(0, cards.isEmpty ? 0 : cards.length - 1);
    return GlassPageScaffold(
      title: 'Fact or myth',
      bottomBar: cards.length < 2
          ? null
          : Row(
              children: [
                GlassIconButton(
                  key: const ValueKey('facts-back'),
                  icon: AppIcons.back,
                  semanticLabel: 'Previous card',
                  onTap: index == 0 ? null : () => setState(() => _index--),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: PrimaryButton(
                    key: const ValueKey('facts-next'),
                    label: 'Next card',
                    icon: AppIcons.arrowForward,
                    onPressed: index == cards.length - 1
                        ? null
                        : () => setState(() => _index++),
                  ),
                ),
              ],
            ),
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            'Card ${index + 1} of ${cards.length}',
            style: AppTextStyles.footnote.copyWith(color: context.mutedColor),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (cards.isNotEmpty)
          SwipePages(
            index: index,
            count: cards.length,
            onChanged: (i) => setState(() => _index = i),
            builder: (context, i) => FactOrMythCard(card: cards[i]),
          ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          'Tap an answer to see why. Nothing is kept or scored.',
          textAlign: TextAlign.center,
          style: AppTextStyles.footnote.copyWith(color: context.mutedColor),
        ),
      ],
    );
  }
}
