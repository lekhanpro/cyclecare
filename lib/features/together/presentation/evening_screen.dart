import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/haptics.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../application/together_controller.dart';
import '../domain/evening.dart';
import '../domain/together_card.dart';
import '../domain/together_records.dart';
import 'hands_screen.dart';
import 'together_kit.dart';

/// The cards of one Time for two, one at a time. Nothing about it is stored,
/// unless they write a line at the end.
class EveningScreen extends ConsumerStatefulWidget {
  const EveningScreen({super.key, required this.hand, required this.feel});

  final List<EveningCard> hand;
  final EveningFeel feel;

  @override
  ConsumerState<EveningScreen> createState() => _EveningScreenState();
}

class _EveningScreenState extends ConsumerState<EveningScreen> {
  late final List<EveningCard> _hand = [...widget.hand];
  final _stack = GlobalKey<CardStackState>();
  int _at = 0;
  bool _done = false;

  void _next() {
    Haptics.selection();
    setState(() {
      if (_at + 1 == _hand.length) {
        _done = true;
      } else {
        _at++;
      }
    });
  }

  /// Another card in the same place. When there is none, on to the next.
  void _skip() {
    final other = ref
        .read(eveningDealerProvider)
        .instead(_hand, _at, widget.feel);
    if (other == null) {
      _next();
      return;
    }
    Haptics.selection();
    setState(() => _hand[_at] = other);
  }

  @override
  Widget build(BuildContext context) {
    if (_done) return const EveningEnd();
    final card = _hand[_at];
    final under = _at + 1 < _hand.length ? _hand[_at + 1] : null;
    return PlayScaffold(
      title: 'Time for two',
      done: (_at + 1) / _hand.length,
      doneLabel: 'Card ${_at + 1} of ${_hand.length}',
      onFinish: () => setState(() => _done = true),
      actions: [
        EvenButtons(
          left: GlassButton(
            key: const ValueKey('together-skip'),
            label: 'Skip',
            kind: GlassButtonKind.glass,
            expand: true,
            onPressed: _skip,
          ),
          right: GlassButton(
            key: const ValueKey('together-next'),
            label: 'Next',
            expand: true,
            onPressed: () => _stack.currentState?.pass(-1),
          ),
        ),
      ],
      child: CardStack(
        key: _stack,
        onPassed: (_) => _next(),
        under: under == null ? null : _face(under),
        top: Semantics(
          key: ValueKey(card.id),
          liveRegion: true,
          child: BlurSwap(child: _face(card, live: true)),
        ),
      ),
    );
  }

  Widget _face(EveningCard card, {bool live = false}) => SizedBox.expand(
    key: ValueKey('face-${card.id}'),
    child: BigCard(
      text: card.text,
      eyebrow: card.kind.label,
      tone: card.kind.tone,
      scene: card.scene,
      below: !card.opensCircles || !live
          ? null
          : GlassButton(
              key: const ValueKey('together-open-circles'),
              label: 'Open the two circles',
              kind: GlassButtonKind.glass,
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const HandsScreen()),
              ),
            ),
    ),
  );
}

/// The end of an evening. It asks for nothing.
class EveningEnd extends ConsumerStatefulWidget {
  const EveningEnd({super.key});

  @override
  ConsumerState<EveningEnd> createState() => _EveningEndState();
}

class _EveningEndState extends ConsumerState<EveningEnd> {
  late final _closing =
      eveningClosings[ref
          .read(togetherRandomProvider)
          .nextInt(eveningClosings.length)];
  bool _kept = false;

  Future<void> _keep() async {
    final kept = await showAppSheet<bool>(
      context: context,
      title: 'A line about tonight',
      child: const _KeepLine(),
    );
    if (mounted && kept == true) setState(() => _kept = true);
  }

  @override
  Widget build(BuildContext context) => PlayScaffold(
    title: 'Time for two',
    finishLabel: 'Close',
    actions: [
      GlassButton(
        key: const ValueKey('together-done'),
        label: 'Done',
        expand: true,
        onPressed: () => leaveTogether(context),
      ),
      if (_kept)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
          child: SmallPrint('Kept, on this phone.', align: TextAlign.center),
        )
      else
        GlassButton(
          key: const ValueKey('together-keep-line'),
          label: 'Keep a line about tonight',
          kind: GlassButtonKind.quiet,
          expand: true,
          onPressed: _keep,
        ),
    ],
    child: Reveal(
      child: BigCard(
        text: _closing.title,
        line: _closing.line,
        tone: AppTone.peach,
        scene: ArtScene.twoMugs,
      ),
    ),
  );
}

class _KeepLine extends ConsumerStatefulWidget {
  const _KeepLine();

  @override
  ConsumerState<_KeepLine> createState() => _KeepLineState();
}

class _KeepLineState extends ConsumerState<_KeepLine> {
  final _line = TextEditingController();

  @override
  void dispose() {
    _line.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_line.text.trim().isEmpty) return;
    final saved = await saveTogether(
      context,
      () => ref.read(togetherProvider.notifier).keepLine(_line.text),
    );
    if (saved && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      LineField(
        controller: _line,
        label: 'One line',
        limit: lineLimit,
        autofocus: true,
        onSubmitted: _save,
      ),
      const SizedBox(height: AppSpacing.md),
      const SmallPrint(
        'It is kept on this phone, under Kept. Anyone who can open the app here '
        'can read it, and you can remove it there at any time.',
      ),
      const SizedBox(height: AppSpacing.lg),
      ListenableBuilder(
        listenable: _line,
        builder: (context, _) => GlassButton(
          key: const ValueKey('together-save-line'),
          label: 'Keep it',
          expand: true,
          onPressed: _line.text.trim().isEmpty ? null : _save,
        ),
      ),
    ],
  );
}
