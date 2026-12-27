import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../pregnancy/presentation/care_widgets.dart';
import '../application/pain_map_controller.dart';
import 'body_figure.dart';

/// The way into the pain map for any page: today's marks, or the question.
class PainMapCard extends ConsumerWidget {
  const PainMapCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final marked = (ref.watch(painMapProvider).valueOrNull ?? const [])
        .where((d) => d.day == today && d.marks.isNotEmpty)
        .firstOrNull;
    final large = MediaQuery.textScalerOf(context).scale(16) > 21;
    final figure = BodyPair(
      height: 132,
      levels: {
        for (final entry
            in (marked?.marks ?? const <String, PainMark>{}).entries)
          entry.key: entry.value.strength,
      },
    );
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          marked == null ? 'Does it hurt today?' : 'Where it hurts today',
          style: careTitle(context),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          marked?.sentence ??
              'Tap the places on a body. Over time you see where it hurts '
                  'most.',
          style: careBody(context),
        ),
      ],
    );
    return SpringPressable(
      key: const ValueKey('pain-map-card'),
      onTap: () => context.push(AppRoutes.painMap),
      growth: -4,
      borderRadius: BorderRadius.circular(AppRadii.card),
      semanticLabel: marked == null
          ? 'Pain map. Does it hurt today?'
          : 'Pain map. Today: ${marked.sentence}',
      semanticHint: 'Opens the body to mark',
      excludeChildSemantics: true,
      child: AppCard(
        child: large
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(child: figure),
                  const SizedBox(height: AppSpacing.md),
                  words,
                ],
              )
            : Row(
                children: [
                  figure,
                  const SizedBox(width: AppSpacing.md),
                  Expanded(child: words),
                ],
              ),
      ),
    );
  }
}
