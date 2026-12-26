import 'package:flutter/material.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../pregnancy/presentation/care_widgets.dart';
import '../domain/pregnancy_foods.dart';
import 'stage_widgets.dart';

/// Foods to avoid or take care with, searchable, each with its source.
/// General information that suits anyone, so it opens without a pregnancy.
class PregnancyFoodsScreen extends StatefulWidget {
  const PregnancyFoodsScreen({super.key});

  @override
  State<PregnancyFoodsScreen> createState() => _PregnancyFoodsScreenState();
}

class _PregnancyFoodsScreenState extends State<PregnancyFoodsScreen> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final found = searchFoods(_query);
    return GlassPageScaffold(
      title: 'Foods in pregnancy',
      children: [
        const StageHeader(
          scene: ArtScene.bowl,
          tone: AppTone.sage,
          intro:
              'Most foods are fine. These are the ones to avoid, limit or '
              'prepare with care.',
        ),
        const SectionGap(),
        TextField(
          controller: _search,
          onChanged: (v) => setState(() => _query = v),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            labelText: 'Search foods',
            hintText: 'For example brie, tuna or coffee',
            prefixIcon: const Icon(AppIcons.search),
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear search',
                    icon: const Icon(AppIcons.close),
                    onPressed: () => setState(() {
                      _search.clear();
                      _query = '';
                    }),
                  ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Semantics(
          liveRegion: true,
          child: Text(
            found.isEmpty
                ? 'Nothing on the list matches. If you are unsure about a '
                      'food, ask your midwife or doctor.'
                : '${found.length} ${found.length == 1 ? 'food' : 'foods'}',
            style: careBody(context, size: 13),
          ),
        ),
        for (final food in found) ...[
          const SizedBox(height: AppSpacing.md),
          _FoodCard(food: food),
        ],
        const SectionGap(),
        Text(foodsUnwell, style: careBody(context, size: 13)),
        const SectionGap(),
        SourceLinks(
          sources: [for (final s in FoodSource.values) (s.label, s.url)],
        ),
      ],
    );
  }
}

class _FoodCard extends StatelessWidget {
  const _FoodCard({required this.food});

  final FoodItem food;

  static String _symbol(FoodAdvice advice) => switch (advice) {
    FoodAdvice.avoid => 'none',
    FoodAdvice.limit => 'measurement_time',
    FoodAdvice.careful => 'nutrition',
  };

  @override
  Widget build(BuildContext context) => AppCard(
    emphasis: CardEmphasis.outlined,
    child: MergeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppSymbol(_symbol(food.advice), size: 36),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(food.name, style: careTitle(context, size: 15)),
                const SizedBox(height: 2),
                Text(
                  food.advice.label,
                  style: careBody(context, size: 13).copyWith(
                    color: context.accent.text,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(food.why, style: careBody(context)),
                if (food.instead != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    food.instead!,
                    style: careBody(context).copyWith(color: context.inkColor),
                  ),
                ],
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Source: ${food.sources.map((s) => s.label).join(', ')}',
                  style: careBody(context, size: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
