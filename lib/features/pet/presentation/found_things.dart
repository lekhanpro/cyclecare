import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../domain/found_things.dart';
import '../pet_models.dart';
import '../pet_provider.dart';
import 'garden_art.dart';
import 'scenery_painter.dart' show gardenPlaces;

/// The shelf. Only what is there is shown: no empty places, no total.
class FoundThingsScreen extends ConsumerWidget {
  const FoundThingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(petProvider).valueOrNull ?? const CompanionState();
    final things = [
      for (final id in state.found.reversed) ?foundThingsById[id],
    ];
    return GlassPageScaffold(
      title: 'Found things',
      children: [
        if (things.isEmpty)
          EmptyState(
            title: 'Nothing here yet',
            message: '${state.name} sometimes brings something home.',
          )
        else ...[
          Text(
            'Brought home by ${state.name}. Any six can stand in the garden.',
            style: AppTextStyles.subheadline.copyWith(
              color: context.mutedColor,
            ),
          ),
          const SectionGap(),
          LayoutBuilder(
            builder: (context, box) {
              final scale = MediaQuery.textScalerOf(context).scale(13) / 13;
              const gap = AppSpacing.md;
              final columns = (box.maxWidth / (104 * scale)).floor().clamp(
                1,
                6,
              );
              final width = ((box.maxWidth - gap * (columns - 1)) / columns)
                  .floorToDouble();
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final thing in things)
                    SizedBox(
                      width: width,
                      child: _ShelfTile(
                        thing: thing,
                        placed: state.placed.containsValue(thing.id),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ],
    );
  }
}

class _ShelfTile extends StatelessWidget {
  const _ShelfTile({required this.thing, required this.placed});
  final FoundThing thing;
  final bool placed;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadii.control + 4);
    return SpringPressable(
      onTap: () => showFoundThing(context, thing),
      growth: 4,
      semanticLabel: thing.name,
      semanticValue: placed ? 'In the garden' : null,
      excludeChildSemantics: true,
      borderRadius: radius,
      child: Container(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.sm,
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.md,
        ),
        decoration: GlassDecoration.of(
          context,
          material: GlassMaterial.regular,
          borderRadius: radius,
        ),
        child: Column(
          children: [
            // Tinted: some of the things are the colour of paper.
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: PhaseColors.of(context).follicular.surface,
                borderRadius: BorderRadius.circular(AppRadii.control),
              ),
              child: Center(child: GardenPicture.thing(thing.id, size: 64)),
            ),
            const SizedBox(height: AppSpacing.sm),
            // Two lines for every name, so the shelf stays level.
            Stack(
              alignment: Alignment.center,
              children: [
                const Text('\n', style: _name),
                Text(
                  thing.name,
                  textAlign: TextAlign.center,
                  style: _name.copyWith(color: context.inkColor),
                ),
              ],
            ),
            if (placed)
              Icon(AppIcons.selfCare, size: 15, color: context.accent.text)
            else
              const SizedBox(height: 15),
          ],
        ),
      ),
    );
  }

  static const TextStyle _name = TextStyle(
    fontFamily: AppFonts.body,
    fontSize: 13,
    height: 1.35,
    fontWeight: FontWeight.w600,
  );
}

Future<void> showFoundThing(BuildContext context, FoundThing thing) =>
    showAppSheet<void>(
      context: context,
      title: thing.name,
      child: _FoundThingSheet(thing: thing),
    );

/// The thing up close, and where it stands. The places are named, so putting
/// it somewhere never needs a drag.
class _FoundThingSheet extends ConsumerStatefulWidget {
  const _FoundThingSheet({required this.thing});
  final FoundThing thing;

  @override
  ConsumerState<_FoundThingSheet> createState() => _FoundThingSheetState();
}

class _FoundThingSheetState extends ConsumerState<_FoundThingSheet> {
  bool _choosing = false;

  Future<void> _do(Future<void> Function(CompanionNotifier pet) change) async {
    try {
      await change(ref.read(petProvider.notifier));
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        showAppToast(
          context,
          message: 'Could not save. Please try again.',
          kind: ToastKind.error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final thing = widget.thing;
    final placed = ref.watch(petProvider).valueOrNull?.placed ?? const {};
    final here = placed.entries
        .where((e) => e.value == thing.id)
        .map((e) => e.key)
        .firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: GardenPicture.thing(thing.id, size: _choosing ? 88 : 168),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          thing.line,
          textAlign: TextAlign.center,
          style: AppTextStyles.bodyText.copyWith(color: context.inkColor),
        ),
        const SizedBox(height: AppSpacing.xl),
        if (!_choosing) ...[
          GlassButton(
            key: const ValueKey('found-place'),
            label: here == null ? 'Place in the garden' : 'Move it',
            expand: true,
            onPressed: () => setState(() => _choosing = true),
          ),
          if (here != null) ...[
            const SizedBox(height: AppSpacing.md),
            GlassButton(
              key: const ValueKey('found-put-away'),
              label: 'Put away',
              kind: GlassButtonKind.tonal,
              expand: true,
              onPressed: () => _do((pet) => pet.putAway(thing.id)),
            ),
          ],
        ] else
          GlassGroup(
            dividerInset: 0,
            children: [
              for (var i = 0; i < gardenPlaces.length; i++)
                ListRow(
                  key: ValueKey('found-slot-$i'),
                  title: gardenPlaces[i].name,
                  subtitle: switch (foundThingsById[placed[i]]) {
                    null => null,
                    final other when other.id == thing.id => 'It is here now',
                    final other => '${other.name} is here now',
                  },
                  trailing: i == here
                      ? Icon(AppIcons.check, color: context.accent.text)
                      : null,
                  onTap: () => _do((pet) => pet.place(thing.id, i)),
                ),
            ],
          ),
      ],
    );
  }
}
