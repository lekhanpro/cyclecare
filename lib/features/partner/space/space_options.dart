import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../application/partner_space_controller.dart';
import '../partner_kit.dart';
import 'space_kit.dart';

Future<void> showSpaceOptions(
  BuildContext context, {
  required String linkId,
  required String who,
}) => showAppSheet<void>(
  context: context,
  title: 'You and $who',
  child: _Options(linkId: linkId, who: who),
);

class _Options extends ConsumerWidget {
  const _Options({required this.linkId, required this.who});
  final String linkId;
  final String who;

  Future<void> _turnOff(BuildContext context, WidgetRef ref) async {
    if (!await confirmAction(
      context,
      title: 'Turn this off?',
      message:
          'Everything you both wrote here goes from this phone now, and from '
          '$who’s the next time it is open. They may notice.',
      confirmLabel: 'Turn off',
    )) {
      return;
    }
    if (!context.mounted) return;
    final done = await doInSpace(
      context,
      ref.read(partnerSpaceActionsProvider(linkId)).turnOff,
    );
    if (done && context.mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(partnerSpaceProvider(linkId));
    if (view == null) return const SizedBox.shrink();
    final actions = ref.read(partnerSpaceActionsProvider(linkId));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchRow(
          key: const ValueKey('space-picks-only'),
          title: 'Only pictures to pick',
          description:
              'No typed lines, from either of you. Ones already written are '
              'hidden.',
          value: view.picksOnly,
          onChanged: (v) => doInSpace(context, () => actions.picksOnly(v)),
        ),
        const SizedBox(height: AppSpacing.md),
        PartnerText.muted(
          'Answers go from both phones after about ten days. '
          '${view.isOwner ? 'Pausing your sharing closes this too, and '
                    'stopping it' : 'Disconnecting'} '
          'removes everything here.',
          size: 13,
        ),
        const SizedBox(height: AppSpacing.lg),
        GlassButton(
          key: const ValueKey('space-turn-off'),
          label: 'Turn off',
          kind: GlassButtonKind.tonal,
          expand: true,
          onPressed: () => _turnOff(context, ref),
        ),
      ],
    );
  }
}
