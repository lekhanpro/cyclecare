import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/haptics.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../application/together_controller.dart';
import '../data/guess_questions.dart';
import '../domain/guess_round.dart';
import '../domain/pass_game.dart';
import 'together_kit.dart';

/// How many questions one game has.
const int guessRounds = 5;

/// One picks in secret, the other guesses, and both open together. Then they
/// swap. No marks: at the end there are only the pictures.
class GuessScreen extends ConsumerStatefulWidget {
  const GuessScreen({super.key});

  @override
  ConsumerState<GuessScreen> createState() => _GuessScreenState();
}

class _GuessScreenState extends ConsumerState<GuessScreen> {
  final _game = PassGame<GuessAnswer>();

  /// Questions not asked yet. Refilled once all of them have been.
  final List<GuessQuestion> _left = [];
  List<GuessQuestion> _asked = const [];
  final List<GuessAnswer> _picked = [];
  GuessChoice _choice = const GuessChoice();
  int _at = 0;
  bool _started = false;

  GuessQuestion get _question => _asked[_at];
  bool get _over => _started && _at == _asked.length;

  @override
  void dispose() {
    _game.dispose();
    super.dispose();
  }

  void _start() {
    if (_left.length < guessRounds) {
      final again = [...guessQuestions]
        ..removeWhere(_asked.contains)
        ..removeWhere(_left.contains)
        ..shuffle(ref.read(togetherRandomProvider));
      _left.addAll(again);
    }
    Haptics.selection();
    setState(() {
      _asked = _left.take(guessRounds).toList();
      _left.removeRange(0, guessRounds);
      _picked.clear();
      _choice = const GuessChoice();
      _at = 0;
      _started = true;
    });
    _game.again();
  }

  void _answer() {
    final opens = _game.stage == PassStage.second;
    _game.answer(_choice.answer);
    // Felt by whoever holds it, as both sides open.
    opens ? Haptics.celebrate() : Haptics.commit();
    setState(() => _choice = const GuessChoice());
  }

  void _next() {
    Haptics.selection();
    setState(() {
      _picked.add(_game.answers!.first);
      _at++;
    });
    _game.again();
  }

  @override
  Widget build(BuildContext context) {
    if (!_started) return _intro();
    if (_over) return _end();
    return ListenableBuilder(
      listenable: _game,
      builder: (context, _) => PlayScaffold(
        title: 'Guess me',
        done: (_at + 1) / _asked.length,
        doneLabel: 'Question ${_at + 1} of ${_asked.length}',
        actions: switch (_game.stage) {
          PassStage.first || PassStage.second => [
            GlassButton(
              key: const ValueKey('together-answer'),
              label: _game.stage == PassStage.first
                  ? 'Hide my pick'
                  : 'Open both',
              expand: true,
              onPressed: _choice.complete ? _answer : null,
            ),
          ],
          PassStage.cover => const [],
          PassStage.open => [
            GlassButton(
              key: const ValueKey('together-swap'),
              label: _at + 1 == _asked.length
                  ? 'See all five'
                  : 'Swap and go on',
              expand: true,
              onPressed: _next,
            ),
          ],
        },
        child: BlurSwap(
          child: KeyedSubtree(
            key: ValueKey((_at, _game.stage)),
            child: switch (_game.stage) {
              PassStage.first => _Picker(
                eyebrow: 'Your pick, in secret',
                question: _question,
                choice: _choice,
                onChanged: (next) => setState(() => _choice = next),
              ),
              PassStage.cover => PassCover(
                line: 'The pick is covered. Now it is your turn to guess it.',
                onReady: _game.uncover,
              ),
              PassStage.second => _Picker(
                eyebrow: 'What did they pick?',
                question: _question,
                choice: _choice,
                onChanged: (next) => setState(() => _choice = next),
              ),
              PassStage.open => _Opened(
                question: _question,
                answers: _game.answers!,
              ),
            },
          ),
        ),
      ),
    );
  }

  Widget _intro() => PlayScaffold(
    title: 'Guess me',
    finishLabel: 'Close',
    actions: [
      GlassButton(
        key: const ValueKey('together-start'),
        label: 'Start',
        expand: true,
        onPressed: _start,
      ),
    ],
    child: const BigCard(
      text: 'One picks in secret. The other guesses.',
      line: 'Then both cards open, and you swap. Five questions, no marks.',
      tone: AppTone.honey,
      scene: ArtScene.hiddenCard,
    ),
  );

  Widget _end() => PlayScaffold(
    title: 'Guess me',
    finishLabel: 'Close',
    actions: [
      EvenButtons(
        left: GlassButton(
          key: const ValueKey('together-again'),
          label: 'Five more',
          kind: GlassButtonKind.glass,
          expand: true,
          onPressed: _start,
        ),
        right: GlassButton(
          key: const ValueKey('together-done'),
          label: 'Done',
          expand: true,
          onPressed: () => leaveTogether(context),
        ),
      ),
    ],
    child: ListView(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      children: [
        Text(
          'What you two picked',
          style: AppTextStyles.title1.copyWith(color: context.inkColor),
        ),
        const SizedBox(height: AppSpacing.xs),
        const SmallPrint('Ask about the one you did not see coming.'),
        const SizedBox(height: AppSpacing.lg),
        for (final (i, question) in _asked.indexed) ...[
          if (i > 0) const SizedBox(height: AppSpacing.md),
          _Recap(question: question, answer: _picked[i]),
        ],
      ],
    ),
  );
}

/// "Live music and the cinema".
String _words(List<GuessPick> picks) => switch (picks) {
  [] => 'None of these',
  [final one] => one.label,
  [final one, final other, ...] =>
    '${one.label} and ${other.label[0].toLowerCase()}'
        '${other.label.substring(1)}',
};

/// A page that scrolls once it has to, all of it there for a screen reader.
class _Whole extends StatelessWidget {
  const _Whole({required this.children, this.centred = false});
  final List<Widget> children;
  final bool centred;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: box.maxHeight),
        child: Column(
          mainAxisAlignment: centred
              ? MainAxisAlignment.center
              : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    ),
  );
}

/// Four pictures, and the two answers that fit any question.
class _Picker extends StatelessWidget {
  const _Picker({
    required this.eyebrow,
    required this.question,
    required this.choice,
    required this.onChanged,
  });

  final String eyebrow;
  final GuessQuestion question;
  final GuessChoice choice;
  final ValueChanged<GuessChoice> onChanged;

  @override
  Widget build(BuildContext context) => _Whole(
    children: [
      Text(
        eyebrow,
        style: AppTextStyles.headline.copyWith(
          color: AppTone.honey.of(context).ink,
        ),
      ),
      const SizedBox(height: AppSpacing.xs),
      Semantics(
        header: true,
        child: WholeWords(
          question.text,
          style: AppTextStyles.title1.copyWith(color: context.inkColor),
        ),
      ),
      const SizedBox(height: AppSpacing.lg),
      ChoiceGrid(
        children: [
          for (final (i, pick) in question.picks.indexed)
            PictureChoice(
              key: ValueKey('together-pick-$i'),
              title: pick.label,
              symbol: pick.symbol,
              exclusive: !choice.both,
              selected: choice.picks.contains(i),
              onTap: () => onChanged(choice.tap(i)),
            ),
        ],
      ),
      const SizedBox(height: AppSpacing.md),
      Wrap(
        spacing: AppSpacing.sm,
        alignment: WrapAlignment.center,
        children: [
          ItemPill(
            key: const ValueKey('together-both'),
            symbol: 'both_of_them',
            label: choice.both ? 'Both: pick two' : 'Both',
            semanticLabel: 'Both, pick two pictures',
            tone: AppTone.honey,
            selected: choice.both,
            onTap: () => onChanged(choice.toggleBoth()),
          ),
          ItemPill(
            key: const ValueKey('together-none'),
            symbol: 'none',
            label: 'None of these',
            tone: AppTone.neutral,
            selected: choice.none,
            onTap: () => onChanged(choice.toggleNone()),
          ),
        ],
      ),
    ],
  );
}

/// The pick and the guess, side by side.
class _Opened extends StatelessWidget {
  const _Opened({required this.question, required this.answers});

  final GuessQuestion question;
  final ({GuessAnswer first, GuessAnswer second}) answers;

  @override
  Widget build(BuildContext context) {
    final same = answers.first == answers.second;
    final sides = [
      _Side(title: 'Picked', question: question, answer: answers.first),
      _Side(
        title: 'Guessed',
        question: question,
        answer: answers.second,
        index: 1,
      ),
    ];
    final stacked = textGrowth(context) > 1.4;
    return _Whole(
      centred: true,
      children: [
        Text(
          question.text,
          style: AppTextStyles.headline.copyWith(
            color: AppTone.honey.of(context).ink,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Semantics(
          header: true,
          liveRegion: true,
          child: Text(
            same ? 'The same.' : 'Tell me more.',
            style: AppTextStyles.title1.copyWith(color: context.inkColor),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        if (stacked)
          for (final side in sides) ...[
            side,
            const SizedBox(height: AppSpacing.md),
          ]
        else
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: sides.first),
                const SizedBox(width: AppSpacing.md),
                Expanded(child: sides.last),
              ],
            ),
          ),
        const SizedBox(height: AppSpacing.lg),
        SmallPrint(
          same
              ? 'Say how you knew.'
              : 'There is a story behind that pick. Ask for it.',
          align: TextAlign.center,
        ),
      ],
    );
  }
}

class _Side extends StatelessWidget {
  const _Side({
    required this.title,
    required this.question,
    required this.answer,
    this.index = 0,
  });

  final String title;
  final GuessQuestion question;
  final GuessAnswer answer;
  final int index;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadii.card);
    final picks = [for (final i in answer.picks) question.picks[i]];
    return Reveal(
      index: index * 3,
      offsetY: 22,
      child: Semantics(
        container: true,
        label:
            '$title: '
            '${_words(picks)}',
        excludeSemantics: true,
        child: LiquidBox(
          decoration: tonedGlass(context, AppTone.honey, radius),
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            children: [
              Text(
                title,
                style: AppTextStyles.footnote.copyWith(
                  color: AppTone.honey.of(context).ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              if (picks.isEmpty)
                const AppSymbol('none', size: 112)
              else if (picks.length == 1)
                AppSymbol(picks.first.symbol, size: 112)
              else
                SizedBox(
                  width: 128,
                  height: 112,
                  child: Stack(
                    children: [
                      Align(
                        alignment: Alignment.topLeft,
                        child: AppSymbol(picks.first.symbol, size: 78),
                      ),
                      Align(
                        alignment: Alignment.bottomRight,
                        child: AppSymbol(picks.last.symbol, size: 78),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: AppSpacing.md),
              Text(
                _words(picks),
                textAlign: TextAlign.center,
                style: AppTextStyles.headline.copyWith(color: context.inkColor),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Recap extends StatelessWidget {
  const _Recap({required this.question, required this.answer});
  final GuessQuestion question;
  final GuessAnswer answer;

  @override
  Widget build(BuildContext context) {
    final picks = [for (final i in answer.picks) question.picks[i]];
    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.xs,
      ),
      child: ListRow(
        title: _words(picks),
        subtitle: question.text,
        showDivider: false,
        leading: picks.length == 2
            ? SizedBox(
                width: 64,
                height: 44,
                child: Stack(
                  children: [
                    AppSymbol(picks.first.symbol, size: 44),
                    Positioned(
                      right: 0,
                      child: AppSymbol(picks.last.symbol, size: 44),
                    ),
                  ],
                ),
              )
            : AppSymbol(picks.isEmpty ? 'none' : picks.first.symbol, size: 44),
      ),
    );
  }
}
