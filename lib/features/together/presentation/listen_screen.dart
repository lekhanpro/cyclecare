import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/services/haptics.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../self_care/presentation/comfort_cards.dart' show SourceLinks;
import '../data/together_sources.dart';
import 'together_kit.dart';
import 'warmth_screen.dart' show WhereFrom;

enum _Step { intro, ask, talk, end }

/// One talks, one listens, and they swap. A line shows roughly how far the turn
/// is; there is no clock, and it ends when they say so.
class ListenScreen extends ConsumerStatefulWidget {
  const ListenScreen({super.key});

  @override
  ConsumerState<ListenScreen> createState() => _ListenScreenState();
}

class _ListenScreenState extends ConsumerState<ListenScreen> {
  _Step _step = _Step.intro;
  int _minutes = 10;
  int _turn = 0;
  bool _helps = false;

  Timer? _timer;
  DateTime? _since;
  double _part = 0;

  DateTime get _now => ref.read(clockProvider)();

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _begin({required bool helps}) {
    Haptics.commit();
    setState(() {
      _helps = helps;
      _step = _Step.talk;
      _part = 0;
    });
    _since = _now;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => _follow());
  }

  /// Read from the clock and not added up, so it is right after the phone was
  /// put away.
  void _follow() {
    final gone = _now.difference(_since!).inSeconds / (_minutes * 60);
    if (gone >= 1) {
      _timer?.cancel();
      Haptics.celebrate();
    }
    setState(() => _part = gone.clamp(0, 1));
  }

  void _swap() {
    _timer?.cancel();
    Haptics.selection();
    setState(() {
      _turn++;
      _step = _turn == 2 ? _Step.end : _Step.ask;
    });
  }

  @override
  Widget build(BuildContext context) => switch (_step) {
    _Step.intro => _intro(),
    _Step.ask => _ask(),
    _Step.talk => _talk(),
    _Step.end => _end(),
  };

  Widget _intro() => GlassPageScaffold(
    title: 'Ten minutes each',
    bottomBar: GlassButton(
      key: const ValueKey('together-start'),
      label: 'Start',
      expand: true,
      onPressed: () => setState(() {
        _turn = 0;
        _step = _Step.ask;
      }),
    ),
    children: [
      const PictureHeader(
        scene: ArtScene.twoChairs,
        tone: AppTone.clay,
        height: 196,
      ),
      const SizedBox(height: AppSpacing.xl),
      Semantics(
        header: true,
        child: WholeWords(
          'One talks. One listens. Then you swap.',
          style: AppTextStyles.title1.copyWith(color: context.inkColor),
        ),
      ),
      const SizedBox(height: AppSpacing.sm),
      Text(
        'Best for something from outside the two of you: work, a friend, the '
        'way the day went.',
        style: AppTextStyles.bodyText.copyWith(color: context.inkColor),
      ),
      const SectionGap(large: true),
      const SectionHeader(title: 'How long for each?'),
      SegmentedTabs<int>(
        semanticLabel: 'Minutes for each',
        segments: const [
          SegmentOption(value: 5, label: '5 minutes'),
          SegmentOption(value: 10, label: '10 minutes'),
        ],
        value: _minutes,
        onChanged: (v) => setState(() => _minutes = v),
      ),
      const SectionGap(large: true),
      const WhereFrom(
        text: listenOrigin,
        sources: SourceLinks(sources: [copingReview]),
      ),
    ],
  );

  Widget _ask() => PlayScaffold(
    title: 'Ten minutes each',
    child: ListView(
      children: [
        PictureHeader(
          scene: ArtScene.twoChairs,
          tone: _turn == 0 ? AppTone.clay : AppTone.teal,
        ),
        const SizedBox(height: AppSpacing.xl),
        Text(
          _turn == 0 ? 'For whoever talks first' : 'Now the other one talks',
          style: AppTextStyles.headline.copyWith(
            color: (_turn == 0 ? AppTone.clay : AppTone.teal).of(context).ink,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Semantics(
          header: true,
          liveRegion: true,
          child: WholeWords(
            'What would you like?',
            style: AppTextStyles.title1.copyWith(color: context.inkColor),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        ChoiceGrid(
          children: [
            PictureChoice(
              key: const ValueKey('together-just-listen'),
              title: 'Just listen',
              subtitle: 'No fixing',
              symbol: 'someone_to_listen',
              onTap: () => _begin(helps: false),
            ),
            PictureChoice(
              key: const ValueKey('together-help-think'),
              title: 'Help me think',
              subtitle: 'Questions first',
              symbol: 'jigsaw',
              onTap: () => _begin(helps: true),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _talk() {
    final over = _part >= 1;
    return PlayScaffold(
      title: 'Ten minutes each',
      done: _part,
      doneLabel: over ? 'The turn is up' : 'How far this turn is',
      actions: [
        GlassButton(
          key: const ValueKey('together-swap'),
          label: _turn == 0 ? 'Swap' : 'That is both of us',
          expand: true,
          onPressed: _swap,
        ),
      ],
      child: BlurSwap(
        child: SizedBox.expand(
          key: ValueKey((_turn, over)),
          child: Semantics(
            liveRegion: true,
            child: over
                ? BigCard(
                    text: 'Finish the thought.',
                    line: _turn == 0
                        ? 'No hurry. Swap when the sentence is done.'
                        : 'No hurry. Then thank each other.',
                    tone: _turn == 0 ? AppTone.clay : AppTone.teal,
                    scene: ArtScene.twoChairs,
                  )
                : BigCard(
                    eyebrow: 'For the one listening',
                    text: _helps ? 'Listen first, then help.' : 'Just listen.',
                    line: _helps
                        ? 'Ask two questions before you offer one idea.'
                        : 'No advice yet. "And then?" is plenty.',
                    tone: _turn == 0 ? AppTone.clay : AppTone.teal,
                    scene: ArtScene.twoChairs,
                  ),
          ),
        ),
      ),
    );
  }

  Widget _end() => PlayScaffold(
    title: 'Ten minutes each',
    finishLabel: 'Close',
    actions: [
      GlassButton(
        key: const ValueKey('together-done'),
        label: 'Done',
        expand: true,
        onPressed: () => leaveTogether(context),
      ),
    ],
    child: const BigCard(
      text: 'Thank you for listening.',
      line: 'Say it to each other. Then have something nice to drink.',
      tone: AppTone.peach,
      scene: ArtScene.twoMugs,
    ),
  );
}
