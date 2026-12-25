import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../application/companion_providers.dart';
import '../domain/companion_day.dart';
import '../domain/companion_notes.dart';
import '../domain/sky.dart';
import '../domain/temper.dart';
import '../pet_models.dart';
import '../pet_provider.dart';
import 'garden_scene.dart';
import 'pet_actor.dart';
import 'pet_controller.dart';

/// The companion on Home: a small window onto the garden and today's note.
/// Takes no room at all when it is quiet or hidden.
class HomeCompanionCard extends ConsumerStatefulWidget {
  const HomeCompanionCard({super.key, this.margin = EdgeInsets.zero});

  final EdgeInsets margin;

  @override
  ConsumerState<HomeCompanionCard> createState() => _HomeCompanionCardState();
}

class _HomeCompanionCardState extends ConsumerState<HomeCompanionCard> {
  final _pet = PetController();
  int _answered = 0;
  String? _noted;

  @override
  void dispose() {
    _pet.dispose();
    super.dispose();
  }

  void _after(CompanionDay day, CompanionNote? note, int saved) {
    // Off on the other tabs: then it waits until the card can be seen.
    if (!TickerMode.valuesOf(context).enabled) return;
    final hop = saved != _answered;
    final fresh = note != null && note.text != _noted;
    if (!hop && !fresh) return;
    _answered = saved;
    _noted = note?.text;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (hop) _pet.answerRecord(gentle: day.gentle);
      if (fresh) {
        ref
            .read(petProvider.notifier)
            .noteShown(day, note)
            .catchError((Object _) {});
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(petProvider).valueOrNull;
    if (state == null || state.visibility != CompanionVisibility.show) {
      return const SizedBox.shrink();
    }
    final day = ref.watch(companionDayProvider);
    final note = ref.watch(companionNoteProvider);
    final now = ref.read(clockProvider)();
    _pet.rest(restingMood(day, now), quiet: day?.loss ?? false);
    if (day != null) _after(day, note, ref.watch(savedRecordProvider));

    final text = note?.text ?? '${state.name} is in the garden.';
    final large = MediaQuery.textScalerOf(context).scale(14) > 14 * 1.4;
    final radius = BorderRadius.circular(AppRadii.card);
    final window = ClipRRect(
      borderRadius: BorderRadius.circular(AppRadii.card - 8),
      child: SizedBox(
        width: large ? double.infinity : 104,
        height: 104,
        child: GardenScene(
          type: state.type,
          controller: _pet,
          band: SkyBand.at(now),
          still: companionHoldsStill(context, state.motion),
          gentle: day?.gentle ?? false,
          petShare: .86,
          petFoot: .93,
          rounded: false,
          touchable: false,
        ),
      ),
    );
    final words = Text(
      text,
      style: AppTextStyles.heading(fontSize: 17).copyWith(
        fontFamily: AppFonts.serif,
        fontWeight: FontWeight.w400,
        height: 1.35,
        letterSpacing: 0,
        color: context.inkColor,
      ),
    );
    return Padding(
      padding: widget.margin,
      child: SpringPressable(
        key: const ValueKey('home-companion'),
        onTap: () => context.go(AppRoutes.pet),
        growth: -4,
        semanticLabel: '${state.name}. $text',
        semanticHint: 'Opens Care',
        excludeChildSemantics: true,
        borderRadius: radius,
        child: GlassPanel(
          borderRadius: radius,
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: large
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    window,
                    Padding(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      child: words,
                    ),
                  ],
                )
              : Row(
                  children: [
                    window,
                    const SizedBox(width: AppSpacing.lg),
                    Expanded(child: words),
                    const SizedBox(width: AppSpacing.sm),
                    Icon(AppIcons.forward, size: 16, color: context.mutedColor),
                    const SizedBox(width: AppSpacing.sm),
                  ],
                ),
        ),
      ),
    );
  }
}
