import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../modes/domain/conceive_guidance.dart';
import '../../pregnancy/presentation/care_widgets.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../../tracking/application/life_stage_provider.dart';
import '../domain/two_week_wait.dart';
import 'fertility_chart_screen.dart' show fertilityChartAllowed;
import 'stage_widgets.dart';

/// The days between ovulation and a period. Calm and factual: what is known,
/// when a test can tell you something, and no reading of symptoms.
class TwoWeekWaitScreen extends ConsumerWidget {
  const TwoWeekWaitScreen({super.key});

  static const title = 'Waiting to test';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final policy = ref.watch(estimatePolicyProvider);
    if (!fertilityChartAllowed(policy)) {
      return const StageUnavailable(title: title);
    }
    final tracker = ref.watch(cycleTrackerControllerProvider).valueOrNull;
    final today = ref.watch(todayProvider);
    final wait = TwoWeekWait.from(
      prediction: tracker?.prediction,
      today: today,
      fertilityAllowed: policy.fertility && policy.period,
    );
    final format = DateFormat.MMMMd();
    // The existing advice, so the wording matches the conceive dashboard.
    final testLines = pregnancyTestAdvice(
      prediction: policy.period ? tracker?.prediction : null,
      logs: tracker?.logs ?? const [],
      today: today,
    );

    return GlassPageScaffold(
      title: title,
      children: [
        const StageHeader(
          scene: ArtScene.moonHills,
          tone: AppTone.blue,
          intro:
              'The days before a period can feel long. Here is what is '
              'known, without guessing.',
        ),
        const SectionGap(),
        if (wait != null)
          CareCard(
            title: wait.testReliableOn(today)
                ? 'A test can tell you something now'
                : 'About ${wait.daysToTest(today)} '
                      '${wait.daysToTest(today) == 1 ? 'day' : 'days'} '
                      'until a test is reliable',
            lines: [
              'Estimated ovulation: ${format.format(wait.ovulation)}, '
                  '${wait.fromSignal ? 'from what you logged' : 'from your calendar'}.',
              'Period estimated around ${format.format(wait.periodDue)}'
                  '${wait.rangeDays > 0 ? ', give or take ${wait.rangeDays} '
                            '${wait.rangeDays == 1 ? 'day' : 'days'}' : ''}.',
            ],
          )
        else
          const CareCard(
            title: 'No dates to show',
            lines: [
              'There is no estimate of ovulation in this cycle yet, or '
                  'fertility estimates are off. What is known still applies.',
            ],
          ),
        const SectionGap(),
        CareCard(
          title: 'When a test is reliable',
          children: [BulletLines(lines: testLines)],
        ),
        const SectionGap(),
        CareCard(
          title: 'What is known',
          children: [
            for (final (i, line) in twoWeekWaitKnown.indexed)
              SymbolLine(
                symbol: const ['calm', 'not_sure', 'self_care'][i],
                text: line,
              ),
          ],
        ),
        const SectionGap(),
        Text(
          'If you have pain low on one side, bleeding that is not like a '
          'period, or feel faint, get medical help straight away.',
          style: careBody(context, size: 13),
        ),
        const SectionGap(),
        const SourceLinks(sources: twoWeekWaitSources),
      ],
    );
  }
}
