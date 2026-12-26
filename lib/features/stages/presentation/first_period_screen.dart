import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../pregnancy/application/pregnancy_controller.dart';
import '../../pregnancy/presentation/care_widgets.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../../tracking/application/life_stage_provider.dart';
import '../application/first_period_controller.dart';
import '../domain/first_period.dart';
import 'stage_widgets.dart';

/// First periods: what to expect, what to use, who to tell, and when to see
/// a doctor. Nothing about fertility or sex.
class FirstPeriodScreen extends ConsumerWidget {
  const FirstPeriodScreen({super.key});

  static const title = 'First periods';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(pregnancyProvider).valueOrNull?.isActive ?? false) {
      return const StageUnavailable(title: title);
    }
    final mode =
        ref.watch(firstPeriodModeProvider).valueOrNull ??
        const FirstPeriodMode();
    final periods =
        ref.watch(cycleTrackerControllerProvider).valueOrNull?.periods.length ??
        0;
    final stage = mode.stageWith(recordedPeriods: periods);
    final policy = ref.watch(estimatePolicyProvider);
    final today = ref.watch(todayProvider);
    final notifier = ref.read(firstPeriodModeProvider.notifier);

    return GlassPageScaffold(
      title: title,
      children: [
        StageHeader(
          scene: ArtScene.flower,
          tone: AppTone.rose,
          intro: stage == FirstPeriodStage.notYet
              ? 'Periods are a normal part of growing up. Here is what to '
                    'expect, and how to be ready.'
              : 'The first couple of years are when periods find their '
                    'rhythm. Here is what helps.',
        ),
        const SectionGap(),
        AppCard(
          child: Row(
            children: [
              const AppSymbol('period_coming', size: 40),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'First period mode',
                      style: careTitle(context, size: 15),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      mode.on
                          ? 'On. No fertility, no late notices, and no dates '
                                'until a few periods are recorded.'
                          : 'Off.',
                      style: careBody(context, size: 13),
                    ),
                  ],
                ),
              ),
              DragSwitch(
                value: mode.on,
                semanticLabel: 'First period mode',
                onChanged: (on) => trySave(
                  context,
                  () => on ? notifier.turnOn(today: today) : notifier.turnOff(),
                ),
              ),
            ],
          ),
        ),
        if (mode.on && policy.explanation != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(policy.explanation!, style: careBody(context, size: 13)),
        ],
        if (mode.pastFirstYears(today)) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            'It has been two years since your first period. You can turn '
            'this mode off whenever you like.',
            style: careBody(context, size: 13),
          ),
        ],
        const SectionGap(),
        if (stage == FirstPeriodStage.notYet) ...[
          CareCard(
            title: 'Signs it may be coming',
            children: [
              for (final (i, line) in FirstPeriodGuide.signs.indexed)
                SymbolLine(
                  symbol: const [
                    'tender_breasts',
                    'appearance',
                    'discharge_creamy',
                    'year_review',
                  ][i],
                  text: line,
                ),
            ],
          ),
          const SectionGap(),
          CareCard(
            title: 'What to keep in your bag',
            children: [
              for (final line in FirstPeriodGuide.pack)
                SymbolLine(symbol: 'self_care', text: line),
            ],
          ),
          const SectionGap(),
        ],
        Semantics(
          header: true,
          child: Text('What to use', style: careTitle(context)),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'There is no right choice. Many people start with pads and try '
          'others later.',
          style: careBody(context),
        ),
        for (final topic in FirstPeriodGuide.products) ...[
          const SizedBox(height: AppSpacing.md),
          AppCard(
            emphasis: CardEmphasis.outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    AppSymbol(topic.symbol, size: 36),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(topic.title, style: careTitle(context)),
                      ),
                    ),
                  ],
                ),
                BulletLines(lines: topic.lines),
              ],
            ),
          ),
        ],
        const SectionGap(),
        const CareCard(
          title: 'Telling someone',
          children: [BulletLines(lines: FirstPeriodGuide.tellSomeone)],
        ),
        const SectionGap(),
        const CareCard(
          title: 'Uneven is usual',
          children: [BulletLines(lines: FirstPeriodGuide.varies)],
        ),
        const SectionGap(),
        CareCard(
          title: 'When to see a doctor or nurse',
          children: [
            const BulletLines(lines: FirstPeriodGuide.seeDoctor),
            const SizedBox(height: AppSpacing.md),
            Text(
              FirstPeriodGuide.urgent,
              style: careBody(context).copyWith(color: context.inkColor),
            ),
          ],
        ),
        const SectionGap(),
        const SourceLinks(sources: FirstPeriodGuide.sources),
      ],
    );
  }
}
