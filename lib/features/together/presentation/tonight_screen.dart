import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/services/haptics.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/calendar_day.dart';
import '../../../widgets/widgets.dart';
import '../application/together_controller.dart';
import '../domain/evening_idea.dart';
import '../domain/pass_game.dart';
import 'together_kit.dart';

/// Both look at the same few ideas in private. Only what both like is shown,
/// and nothing says who passed on the rest.
class TonightScreen extends ConsumerStatefulWidget {
  const TonightScreen({super.key});

  @override
  ConsumerState<TonightScreen> createState() => _TonightScreenState();
}

class _TonightScreenState extends ConsumerState<TonightScreen> {
  final _game = PassGame<Set<String>>();
  final _stack = GlobalKey<CardStackState>();
  TonightFilter _filter = const TonightFilter();
  List<EveningIdea> _hand = const [];
  final Set<String> _yes = {};
  int _at = 0;
  EveningIdea? _now;

  @override
  void dispose() {
    _game.dispose();
    super.dispose();
  }

  void _deal() {
    Haptics.commit();
    setState(() {
      _hand = ref.read(ideaDealerProvider).deal(_filter);
      _yes.clear();
      _at = 0;
    });
    _game.again();
  }

  void _say(bool yes) {
    Haptics.selection();
    final idea = _hand[_at];
    setState(() {
      yes ? _yes.add(idea.id) : _yes.remove(idea.id);
      _at++;
    });
    if (_at < _hand.length) return;
    final opens = _game.stage == PassStage.second;
    _game.answer({..._yes});
    if (opens) Haptics.celebrate();
    setState(() {
      _yes.clear();
      _at = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_hand.isEmpty) return _setup();
    if (_now != null) return _go(_now!);
    return ListenableBuilder(
      listenable: _game,
      builder: (context, _) => switch (_game.stage) {
        PassStage.first || PassStage.second => _choosing(),
        PassStage.cover => PlayScaffold(
          title: 'Tonight?',
          child: PassCover(
            line:
                'What was picked is covered. You see the same ideas, and in '
                'the end only the ones you both like.',
            onReady: _game.uncover,
          ),
        ),
        PassStage.open => _result(),
      },
    );
  }

  Widget _setup() => GlassPageScaffold(
    title: 'Tonight?',
    bottomBar: GlassButton(
      key: const ValueKey('together-ideas'),
      label: 'Show us some ideas',
      expand: true,
      onPressed: _deal,
    ),
    children: [
      const PictureHeader(
        scene: ArtScene.lightsOut,
        tone: AppTone.blue,
        height: 168,
      ),
      const SizedBox(height: AppSpacing.xl),
      Text(
        'Both of you say yes or no, one after the other. Only what you both '
        'like is shown.',
        style: AppTextStyles.bodyText.copyWith(color: context.inkColor),
      ),
      const SectionGap(large: true),
      const SectionHeader(title: 'Where?'),
      SegmentedTabs<IdeaWhere?>(
        semanticLabel: 'Where',
        segments: const [
          SegmentOption(value: IdeaWhere.home, label: 'At home'),
          SegmentOption(value: IdeaWhere.out, label: 'Out'),
          SegmentOption(value: null, label: 'Either'),
        ],
        value: _filter.where,
        onChanged: (v) =>
            setState(() => _filter = _filter.copyWith(where: () => v)),
      ),
      const SectionGap(),
      const SectionHeader(title: 'How are you both?'),
      SegmentedTabs<TonightPace?>(
        semanticLabel: 'How you both are',
        segments: const [
          SegmentOption(value: TonightPace.tired, label: 'Tired'),
          SegmentOption(value: TonightPace.up, label: 'Lively'),
          SegmentOption(value: null, label: 'Either'),
        ],
        value: _filter.pace,
        onChanged: (v) =>
            setState(() => _filter = _filter.copyWith(pace: () => v)),
      ),
      const SectionGap(),
      const SectionHeader(title: 'What may it cost?'),
      SegmentedTabs<bool>(
        semanticLabel: 'What it may cost',
        segments: const [
          SegmentOption(value: false, label: 'Nothing'),
          SegmentOption(value: true, label: 'A small treat'),
        ],
        value: _filter.treat,
        onChanged: (v) => setState(() => _filter = _filter.copyWith(treat: v)),
      ),
    ],
  );

  Widget _choosing() {
    final idea = _hand[_at];
    final under = _at + 1 < _hand.length ? _hand[_at + 1] : null;
    return PlayScaffold(
      title: 'Tonight?',
      done: (_at + 1) / _hand.length,
      doneLabel: 'Idea ${_at + 1} of ${_hand.length}',
      actions: [
        EvenButtons(
          left: GlassButton(
            key: const ValueKey('together-no'),
            label: 'No',
            kind: GlassButtonKind.glass,
            expand: true,
            onPressed: () => _stack.currentState?.pass(-1),
          ),
          right: GlassButton(
            key: const ValueKey('together-yes'),
            label: 'Yes',
            expand: true,
            onPressed: () => _stack.currentState?.pass(1),
          ),
        ),
        // Its place is kept, so the buttons never move under a thumb.
        Visibility(
          visible: _at > 0,
          maintainSize: true,
          maintainAnimation: true,
          maintainState: true,
          child: GlassButton(
            key: const ValueKey('together-back-one'),
            label: 'Back one',
            kind: GlassButtonKind.quiet,
            compact: true,
            expand: true,
            onPressed: () => setState(() => _at--),
          ),
        ),
      ],
      child: CardStack(
        key: _stack,
        onPassed: (side) => _say(side > 0),
        leftHint: const _Stamp('No', AppTone.neutral),
        rightHint: const _Stamp('Yes', AppTone.teal),
        under: under == null ? null : _face(under),
        top: Semantics(
          key: ValueKey('idea-${idea.id}'),
          liveRegion: true,
          child: _face(idea),
        ),
      ),
    );
  }

  Widget _face(EveningIdea idea) => BigCard(
    key: ValueKey(idea.id),
    text: idea.title,
    line: idea.line,
    tone: idea.tone,
    symbol: idea.symbol,
  );

  Widget _result() {
    final answers = _game.answers!;
    final shared = sharedYeses(_hand, answers.first, answers.second);
    if (shared.isEmpty) {
      return PlayScaffold(
        title: 'Tonight?',
        finishLabel: 'Close',
        actions: [
          GlassButton(
            key: const ValueKey('together-eight-more'),
            label: 'Try eight more',
            expand: true,
            onPressed: _deal,
          ),
        ],
        child: const BigCard(
          text: 'Nothing matched this time.',
          line:
              'That happens. There are plenty more ideas, or do nothing at '
              'all, together.',
          tone: AppTone.blue,
          scene: ArtScene.moonHills,
        ),
      );
    }
    return PlayScaffold(
      title: 'Tonight?',
      finishLabel: 'Close',
      actions: [
        GlassButton(
          key: const ValueKey('together-eight-more'),
          label: 'Eight more',
          kind: GlassButtonKind.quiet,
          expand: true,
          onPressed: _deal,
        ),
      ],
      child: ListView(
        padding: const EdgeInsets.only(bottom: AppSpacing.md),
        children: [
          Semantics(
            liveRegion: true,
            header: true,
            child: Text(
              'You both like',
              style: AppTextStyles.title1.copyWith(color: context.inkColor),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          for (final (i, idea) in shared.indexed) ...[
            if (i > 0) const SizedBox(height: AppSpacing.md),
            Reveal(
              index: i,
              child: _Match(
                idea: idea,
                onNow: () {
                  Haptics.commit();
                  setState(() => _now = idea);
                },
                onDay: () => _pickDay(idea),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _go(EveningIdea idea) => PlayScaffold(
    title: 'Tonight?',
    finishLabel: 'Close',
    actions: [
      GlassButton(
        key: const ValueKey('together-done'),
        label: 'Done',
        expand: true,
        onPressed: () => leaveTogether(context),
      ),
    ],
    child: BigCard(
      text: 'Go on, then.',
      line: '${idea.title}. Leave the phone behind if you can.',
      tone: idea.tone,
      symbol: idea.symbol,
    ),
  );

  Future<void> _pickDay(EveningIdea idea) async {
    final today = ref.read(todayProvider);
    final day = await showDatePicker(
      context: context,
      initialDate: addCalendarDays(today, 1),
      firstDate: today,
      lastDate: DateTime(today.year + 2, today.month, today.day),
      helpText: idea.title,
    );
    if (day == null || !mounted) return;
    final saved = await saveTogether(
      context,
      () => ref
          .read(togetherProvider.notifier)
          .savePlan(name: idea.title, symbol: idea.symbol, day: day),
    );
    if (saved && mounted) {
      showAppToast(context, message: 'It is in Coming up');
    }
  }
}

/// The word that comes up on a card held to one side.
class _Stamp extends StatelessWidget {
  const _Stamp(this.word, this.tone);
  final String word;
  final AppTone tone;

  @override
  Widget build(BuildContext context) {
    final roles = tone.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: roles.solid,
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.sm,
        ),
        child: Text(
          word,
          style: AppTextStyles.headline.copyWith(color: roles.onSolid),
        ),
      ),
    );
  }
}

class _Match extends StatelessWidget {
  const _Match({required this.idea, required this.onNow, required this.onDay});

  final EveningIdea idea;
  final VoidCallback onNow;
  final VoidCallback onDay;

  @override
  Widget build(BuildContext context) {
    final now = GlassButton(
      key: ValueKey('together-now-${idea.id}'),
      label: 'Do it now',
      kind: GlassButtonKind.tonal,
      compact: true,
      expand: true,
      onPressed: onNow,
    );
    final day = GlassButton(
      key: ValueKey('together-day-${idea.id}'),
      label: 'Pick a day',
      kind: GlassButtonKind.glass,
      compact: true,
      expand: true,
      onPressed: onDay,
    );
    final large = textGrowth(context) > 1.4;
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          idea.title,
          style: AppTextStyles.headline.copyWith(color: context.inkColor),
        ),
        const SizedBox(height: AppSpacing.xxs),
        SmallPrint(idea.line),
      ],
    );
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (large) ...[
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppSymbol(idea.symbol, size: 64),
            ),
            const SizedBox(height: AppSpacing.sm),
            words,
          ] else
            Row(
              children: [
                AppSymbol(idea.symbol, size: 64),
                const SizedBox(width: AppSpacing.lg),
                Expanded(child: words),
              ],
            ),
          const SizedBox(height: AppSpacing.md),
          if (large) ...[
            now,
            const SizedBox(height: AppSpacing.sm),
            day,
          ] else
            EvenButtons(left: now, right: day),
        ],
      ),
    );
  }
}
