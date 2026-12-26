import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../application/together_controller.dart';
import '../domain/together_card.dart';
import '../domain/together_records.dart';
import 'together_kit.dart';

/// The lines and cards they chose to keep. Read here and nowhere else: never
/// announced, never added up.
class KeptScreen extends ConsumerWidget {
  const KeptScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final records =
        ref.watch(togetherProvider).valueOrNull ?? const TogetherRecords();
    final lines = [
      for (final thing in records.kept)
        if (!thing.isCard) thing,
    ];
    final cards = [
      for (final thing in records.kept)
        if (thing.isCard) thing,
    ];
    final controller = ref.read(togetherProvider.notifier);

    Future<void> remove(String message, Future<void> Function() change) async {
      if (await saveTogether(context, change) && context.mounted) {
        showUndoToast(
          context,
          message: message,
          onUndo: () => controller.restore(records),
        );
      }
    }

    Widget slip(KeptThing thing) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: _Slip(
        thing: thing,
        onRemove: () =>
            remove('Removed', () => controller.removeKept(thing.id)),
      ),
    );

    return GlassPageScaffold(
      title: 'Kept',
      children: [
        if (records.kept.isEmpty) ...[
          const PictureHeader(
            scene: ArtScene.keepsakes,
            tone: AppTone.magenta,
            height: 180,
          ),
          const SizedBox(height: AppSpacing.xl),
          Text(
            'An empty box is fine.',
            style: AppTextStyles.title2.copyWith(color: context.inkColor),
          ),
          const SizedBox(height: AppSpacing.xs),
          const SmallPrint(
            'Cards you keep and lines you write at the end of an evening land '
            'here.',
          ),
        ],
        if (lines.isNotEmpty) ...[
          const SectionHeader(title: 'Your lines'),
          for (final line in lines) slip(line),
          if (cards.isNotEmpty) const SectionGap(),
        ],
        if (cards.isNotEmpty) ...[
          const SectionHeader(title: 'Cards you kept'),
          for (final card in cards) slip(card),
        ],
        if (records.kept.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          const SmallPrint(
            'On this phone only. Anyone who can open the app here can read '
            'them.',
          ),
        ],
        if (records.kept.length > 1) ...[
          const SizedBox(height: AppSpacing.lg),
          GlassButton(
            key: const ValueKey('together-remove-kept'),
            label: 'Remove all of these',
            kind: GlassButtonKind.destructiveGlass,
            expand: true,
            onPressed: () => remove('All removed', controller.removeAllKept),
          ),
        ],
      ],
    );
  }
}

/// A slip of paper: the words, the day they were kept, and a way to let go.
class _Slip extends StatelessWidget {
  const _Slip({required this.thing, required this.onRemove});
  final KeptThing thing;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final deck = [
      for (final deck in CardDeck.values)
        if (thing.cardId?.startsWith('${deck.id}/') ?? false) deck,
    ].firstOrNull;
    final tone = thing.isCard ? deck?.tone ?? AppTone.neutral : AppTone.magenta;
    final radius = BorderRadius.circular(AppRadii.card);
    return LiquidBox(
      decoration: tonedGlass(context, tone, radius),
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.xl,
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  thing.text,
                  style: AppTextStyles.title3.copyWith(color: context.inkColor),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  [
                    if (deck != null) deck.title,
                    DateFormat('d MMMM y').format(thing.on),
                  ].join(', '),
                  style: AppTextStyles.footnote.copyWith(
                    color: tone.of(context).ink,
                  ),
                ),
              ],
            ),
          ),
          GlassIconButton(
            icon: AppIcons.close,
            size: 36,
            iconSize: 17,
            semanticLabel: 'Remove "${thing.text}"',
            onTap: onRemove,
          ),
        ],
      ),
    );
  }
}
