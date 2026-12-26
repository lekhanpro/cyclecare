import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../application/partner_space_controller.dart';
import '../domain/shared_space.dart';
import '../domain/space_catalog.dart';
import '../partner_kit.dart';

// Pieces of the space for two. Everything here is given a [SpaceView] or parts
// of one, which say nothing about the other person that is not to be seen yet.
// So no text below may say "waiting", "not answered" or when something was done.

/// The name they go by, or words for it.
String spaceName(String name) =>
    name.trim().isEmpty ? 'your partner' : name.trim();

String startOf(String text) => text[0].toUpperCase() + text.substring(1);

/// What the person reads when the space cannot be used right now.
String spaceSentence(SpaceGate gate) => switch (gate) {
  SpaceGate.paused =>
    'Your sharing is paused, so this is too. It comes back when you resume.',
  SpaceGate.held =>
    'This is on hold with the rest of your sharing, until you choose again.',
  SpaceGate.update => 'Update CycleCare to see what is here.',
  _ =>
    'This opens when you both have the newest CycleCare and have turned it '
        'on.',
};

/// Does [change] and says so when it could not be done.
Future<bool> doInSpace(
  BuildContext context,
  Future<String?> Function() change,
) async {
  final problem = await change();
  if (problem != null && context.mounted) {
    showAppToast(context, message: problem, kind: ToastKind.warning);
  }
  return problem == null;
}

/// A page of the space. If the space closes while it is open, everything on it
/// goes and the one sentence stays.
class SpacePage extends ConsumerWidget {
  const SpacePage({
    super.key,
    required this.linkId,
    required this.title,
    required this.builder,
    this.bottomBar,
  });

  final String linkId;
  final String title;
  final List<Widget> Function(BuildContext context, SpaceView view) builder;
  final Widget? Function(BuildContext context, SpaceView view)? bottomBar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(partnerSpaceProvider(linkId));
    final open = view != null && view.isOpen;
    return GlassPageScaffold(
      title: title,
      bottomBar: open ? bottomBar?.call(context, view) : null,
      children: open
          ? builder(context, view)
          : [SpaceClosedCard(gate: view?.gate ?? SpaceGate.closed)],
    );
  }
}

class SpaceClosedCard extends StatelessWidget {
  const SpaceClosedCard({super.key, required this.gate});
  final SpaceGate gate;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.all(AppSpacing.lg),
    child: PartnerText.muted(
      spaceSentence(gate),
      key: const ValueKey('space-closed'),
      size: 15,
    ),
  );
}

/// One line of the person's own, counted the way it is kept.
class SpaceLineField extends StatelessWidget {
  const SpaceLineField({
    super.key,
    required this.controller,
    required this.label,
    required this.limit,
    this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final int limit;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    minLines: 1,
    maxLines: 4,
    keyboardType: TextInputType.text,
    textInputAction: TextInputAction.done,
    textCapitalization: TextCapitalization.sentences,
    inputFormatters: [
      TextInputFormatter.withFunction(
        (before, after) => after.text.runes.length > limit ? before : after,
      ),
    ],
    decoration: InputDecoration(labelText: label),
    onChanged: onChanged,
  );
}

/// One person's side of a pair: who, the picture they picked and what they
/// added.
class SpaceAnswerRow extends StatelessWidget {
  const SpaceAnswerRow({
    super.key,
    required this.who,
    required this.pick,
    required this.line,
  });
  final String who;
  final SpacePick pick;
  final String line;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppSymbol(pick.symbol, size: 52),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PartnerText.muted(who, size: 13),
              PartnerText(pick.label, size: 16, strong: true),
              if (line.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xxs),
                PartnerText(line),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

/// The words of a question, large.
class SpaceQuestionText extends StatelessWidget {
  const SpaceQuestionText(this.text, {super.key, this.size = 28});
  final String text;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      style: AppTextStyles.heading(
        fontSize: size,
        height: 1.2,
      ).copyWith(color: context.inkColor),
    ),
  );
}
