import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/haptics.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../application/together_controller.dart';
import '../domain/deck_run.dart';
import '../domain/together_card.dart';
import '../domain/together_records.dart';
import 'cards_screen.dart';
import 'together_kit.dart';

/// One deck, played by pushing cards aside.
class DeckScreen extends ConsumerStatefulWidget {
  const DeckScreen({super.key, required this.deck});
  final CardDeck deck;

  @override
  ConsumerState<DeckScreen> createState() => _DeckScreenState();
}

class _DeckScreenState extends ConsumerState<DeckScreen> {
  final _stack = GlobalKey<CardStackState>();
  DeckRun? _run;

  /// The words face the person sitting opposite.
  bool _turned = false;

  /// Until the first card is passed.
  bool _opening = true;

  CardDeck get _deck => widget.deck;

  DeckRun _start(TogetherRecords records) => DeckRun(
    cards: [...deckCards[_deck]!, ...?records.ownCards[_deck]],
    seen: records.seen[_deck] ?? const [],
    random: ref.read(togetherRandomProvider),
  );

  void _changed(DeckRun run) {
    setState(() {});
    // How far the deck is. Not worth a word when it cannot be stored.
    ref
        .read(togetherProvider.notifier)
        .setSeen(_deck, run.seen)
        .then((_) {}, onError: (_) {});
  }

  Future<void> _write() async {
    final written = await writeCard(context, _deck);
    if (written == null || !mounted) return;
    final (deck, card) = written;
    if (deck == _deck) setState(() => _run!.add(card));
  }

  @override
  Widget build(BuildContext context) {
    final records = ref.watch(togetherProvider);
    if (_run == null && records.isLoading) {
      return PlayScaffold(title: _deck.title, child: const SizedBox.shrink());
    }
    final kept = records.valueOrNull ?? const TogetherRecords();
    final run = _run ??= _start(kept);
    final card = run.current;
    if (card == null) {
      return PlayScaffold(
        title: _deck.title,
        actions: [
          GlassButton(
            key: const ValueKey('together-deck-again'),
            label: 'Shuffle again',
            expand: true,
            onPressed: () {
              run.restart();
              _changed(run);
            },
          ),
        ],
        child: BigCard(
          text: 'You have seen them all.',
          line:
              'Every card in this deck has had its turn. Shuffle them, or try '
              'another deck.',
          tone: _deck.tone,
          scene: ArtScene.cardFan,
        ),
      );
    }
    final isKept = kept.keeps(card.id);
    final growth = textGrowth(context);
    return PlayScaffold(
      title: _deck.title,
      actions: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final disc in [
              ItemDisc(
                key: const ValueKey('together-turn'),
                icon: AppIcons.autorenew,
                label: 'Turn',
                semanticLabel: 'Turn the card to the person opposite',
                selected: _turned,
                onTap: () {
                  Haptics.selection();
                  setState(() => _turned = !_turned);
                },
              ),
              ItemDisc(
                key: const ValueKey('together-heart'),
                icon: AppIcons.heart,
                tone: AppTone.magenta,
                label: isKept ? 'Kept' : 'Keep',
                semanticLabel: 'Keep this card',
                selected: isKept,
                onTap: () {
                  Haptics.commit();
                  saveTogether(
                    context,
                    () => ref
                        .read(togetherProvider.notifier)
                        .toggleCard(card.id, card.text),
                  );
                },
              ),
              ItemDisc(
                key: const ValueKey('together-shuffle'),
                icon: AppIcons.repeat,
                label: 'Shuffle',
                semanticLabel: 'Shuffle the cards that are left',
                onTap: () {
                  Haptics.selection();
                  setState(run.shuffle);
                },
              ),
              ItemDisc(
                key: const ValueKey('together-write-here'),
                icon: AppIcons.edit,
                label: 'Write',
                semanticLabel: 'Write a card of your own',
                onTap: _write,
              ),
            ])
              Flexible(
                // Four in a row: as large as the words may get there.
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.35,
                  child: disc,
                ),
              ),
          ],
        ),
        GlassButton(
          key: const ValueKey('together-next'),
          label: 'Next',
          expand: true,
          onPressed: () => _stack.currentState?.pass(-1),
        ),
      ],
      child: CardStack(
        key: _stack,
        onPassed: (_) {
          Haptics.selection();
          run.next();
          _opening = false;
          _changed(run);
        },
        under: run.after == null ? null : _face(run.after!, growth),
        top: Semantics(
          liveRegion: true,
          child: BlurSwap(child: _face(card, growth)),
        ),
      ),
    );
  }

  Widget _face(DeckCard card, double growth) => SizedBox.expand(
    key: ValueKey(card.id),
    child: BigCard(
      text: card.text,
      eyebrow: card.own ? 'Yours' : null,
      tone: _deck.tone,
      scene: card.sceneIn(_deck),
      turned: _turned,
      // Said once, before the first of the deeper ones.
      line: _deck == CardDeck.closer && _opening && card == _run?.current
          ? _deck.line
          : null,
    ),
  );
}
