import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../application/partner_space_controller.dart';
import '../partner_kit.dart';
import 'space_kit.dart';

/// What the space is, before anybody turns it on.
class SpaceStartScreen extends ConsumerStatefulWidget {
  const SpaceStartScreen({
    super.key,
    required this.linkId,
    required this.who,
    required this.isOwner,
  });
  final String linkId;
  final String who;
  final bool isOwner;

  @override
  ConsumerState<SpaceStartScreen> createState() => _SpaceStartScreenState();
}

class _SpaceStartScreenState extends ConsumerState<SpaceStartScreen> {
  bool _busy = false;

  Future<void> _turnOn() async {
    setState(() => _busy = true);
    final done = await doInSpace(
      context,
      ref.read(partnerSpaceActionsProvider(widget.linkId)).turnOn,
    );
    if (!mounted) return;
    if (done) return Navigator.of(context).pop();
    setState(() => _busy = false);
  }

  static List<String> _facts(String who) {
    final where =
        'What you write here goes to $who’s phone. It is encrypted on the way, '
        'and only the two of you can read it.';
    const apart =
        'It has nothing to do with what is shared about a cycle. Each has its '
        'own switch, and a pause covers both.';
    return [
      where,
      apart,
      'They can keep a copy of anything they see.',
      'It opens once you have both turned it on.',
    ];
  }

  @override
  Widget build(BuildContext context) {
    final who = widget.who;
    return GlassPageScaffold(
      title: 'For two',
      bottomBar: GlassButton(
        key: const ValueKey('space-turn-on'),
        label: 'Turn on',
        expand: true,
        state: _busy ? GlassButtonState.loading : GlassButtonState.idle,
        onPressed: _turnOn,
      ),
      children: [
        const PictureHeader(
          scene: ArtScene.teaCup,
          tone: AppTone.honey,
          height: 170,
        ),
        const SizedBox(height: AppSpacing.xl),
        SpaceQuestionText('A small space for you and $who'),
        const SizedBox(height: AppSpacing.lg),
        PartnerGroup(
          children: [
            const ListRow(
              symbol: 'two_voices',
              title: 'A question',
              subtitle: 'You see both answers when there are two.',
            ),
            const ListRow(
              symbol: 'picnic',
              title: 'Plans',
              subtitle: 'An idea and a day. Either of you can take one away.',
            ),
            ListRow(
              symbol: 'candle',
              title: widget.isOwner ? 'Tonight I would like' : 'Tonight',
              subtitle: widget.isOwner
                  ? 'A small wish for this evening.'
                  : 'A small wish from $who, for that evening.',
              showDivider: false,
            ),
          ],
        ),
        const SectionGap(),
        for (final text in _facts(who))
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: PartnerText.muted(text, size: 15),
          ),
      ],
    );
  }
}
