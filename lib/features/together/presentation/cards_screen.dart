import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../application/together_controller.dart';
import '../domain/together_card.dart';
import '../domain/together_records.dart';
import 'together_kit.dart';
import 'together_paths.dart';

/// Five decks, and the cards they wrote themselves.
class CardsScreen extends ConsumerWidget {
  const CardsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final records =
        ref.watch(togetherProvider).valueOrNull ?? const TogetherRecords();
    final own = [
      for (final deck in CardDeck.values)
        for (final card in records.ownCards[deck] ?? const <DeckCard>[])
          (deck, card),
    ];
    return GlassPageScaffold(
      title: 'Cards for two',
      children: [
        PictureGrid(
          itemCount: CardDeck.values.length,
          itemBuilder: (context, i, width) {
            final deck = CardDeck.values[i];
            return PictureCard(
              key: ValueKey('together-deck-${deck.id}'),
              title: deck.title,
              tone: deck.tone,
              picture: PaperArt(deck.scene, tone: deck.tone),
              width: width,
              height: 176,
              semanticLabel: '${deck.title}. ${deck.line}',
              onTap: () => context.push(TogetherPaths.deck(deck)),
            );
          },
        ),
        const SectionGap(large: true),
        GlassGroup(
          title: 'Your own cards',
          subtitle: own.isEmpty
              ? 'Write a question only you two would ask.'
              : null,
          children: [
            for (final (deck, card) in own)
              ThingRow(
                key: ValueKey('together-own-${card.id}'),
                title: card.text,
                line: 'In ${deck.title}',
                symbol: 'playing_cards',
                removeLabel: 'Remove this card',
                onRemove: () => _remove(context, ref, records, deck, card),
              ),
            ListRow(
              key: const ValueKey('together-write'),
              icon: AppIcons.edit,
              title: 'Write a card',
              showDivider: false,
              showChevron: true,
              onTap: () => writeCard(context, CardDeck.easy),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _remove(
    BuildContext context,
    WidgetRef ref,
    TogetherRecords before,
    CardDeck deck,
    DeckCard card,
  ) async {
    final controller = ref.read(togetherProvider.notifier);
    if (await saveTogether(
          context,
          () => controller.removeCard(deck, card.id),
        ) &&
        context.mounted) {
      showUndoToast(
        context,
        message: 'Card removed',
        onUndo: () => controller.restore(before),
      );
    }
  }
}

/// Opens the sheet to write a card. Gives back the deck and the card.
Future<(CardDeck, DeckCard)?> writeCard(BuildContext context, CardDeck deck) =>
    showAppSheet<(CardDeck, DeckCard)>(
      context: context,
      title: 'Write a card',
      child: _WriteCard(deck: deck),
    );

class _WriteCard extends ConsumerStatefulWidget {
  const _WriteCard({required this.deck});
  final CardDeck deck;

  @override
  ConsumerState<_WriteCard> createState() => _WriteCardState();
}

class _WriteCardState extends ConsumerState<_WriteCard> {
  final _words = TextEditingController();
  late CardDeck _deck = widget.deck;

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_words.text.trim().isEmpty) return;
    DeckCard? card;
    final saved = await saveTogether(context, () async {
      card = await ref
          .read(togetherProvider.notifier)
          .addCard(_deck, _words.text);
    });
    if (saved && card != null && mounted) {
      Navigator.of(context).pop((_deck, card!));
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      LineField(
        controller: _words,
        label: 'Your question, or something to do',
        limit: lineLimit,
        autofocus: true,
        onSubmitted: _save,
      ),
      const SizedBox(height: AppSpacing.lg),
      Semantics(
        header: true,
        child: Text(
          'Goes into',
          style: AppTextStyles.headline.copyWith(color: context.inkColor),
        ),
      ),
      const SizedBox(height: AppSpacing.sm),
      Wrap(
        spacing: AppSpacing.sm,
        children: [
          for (final deck in CardDeck.values)
            ItemPill(
              label: deck.title,
              tone: deck.tone,
              selected: deck == _deck,
              exclusive: true,
              onTap: () => setState(() => _deck = deck),
            ),
        ],
      ),
      const SizedBox(height: AppSpacing.lg),
      ListenableBuilder(
        listenable: _words,
        builder: (context, _) => GlassButton(
          key: const ValueKey('together-save-card'),
          label: 'Add it',
          expand: true,
          onPressed: _words.text.trim().isEmpty ? null : _save,
        ),
      ),
    ],
  );
}
