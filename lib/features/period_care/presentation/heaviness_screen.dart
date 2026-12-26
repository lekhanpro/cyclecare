import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../health/presentation/health_widgets.dart';
import '../../pregnancy/presentation/care_widgets.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../application/period_products_controller.dart';
import '../domain/heaviness.dart';

/// Every finished period with what its changes add up to. An estimate to bring
/// to a doctor, never a verdict.
class HeavinessScreen extends ConsumerWidget {
  const HeavinessScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final finished = finishedPeriods(
      ref.watch(cycleTrackerControllerProvider).valueOrNull?.periods ??
          const [],
      ref.watch(periodProductsProvider).valueOrNull?.wears ?? const [],
      today: ref.watch(todayProvider),
    );
    final tell = finished.any((e) => e.heaviness.tellDoctor);
    return GlassPageScaffold(
      title: 'How heavy was it?',
      children: [
        if (finished.isEmpty)
          const EmptyState(
            icon: AppIcons.flow,
            title: 'Nothing to add up yet',
            message:
                'Log your changes and how full each one was. When the period '
                'has ended, you see here what they add up to.',
          )
        else ...[
          for (final (i, entry) in finished.take(12).indexed) ...[
            if (i > 0) const SizedBox(height: AppSpacing.lg),
            HeavinessCard(entry: entry),
          ],
          if (tell) ...[
            const SizedBox(height: AppSpacing.lg),
            const _IronCard(),
          ],
          const SizedBox(height: AppSpacing.lg),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: ListRow(
              leading: const AppSymbol('report_for_doctor', size: 44),
              title: 'Take it to a doctor',
              subtitle: 'These numbers are part of your report',
              showChevron: true,
              showDivider: false,
              onTap: () => context.push(AppRoutes.healthReport),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        const _AboutChart(),
      ],
    );
  }
}

class HeavinessCard extends StatelessWidget {
  const HeavinessCard({super.key, required this.entry});

  final PeriodHeaviness entry;

  @override
  Widget build(BuildContext context) {
    final (:period, :heaviness) = entry;
    final days = DateFormat.MMMd();
    return AppCard(
      borderColor: heaviness.tellDoctor
          ? AppTone.clay.of(context).border
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${days.format(period.startDate)} to '
            '${DateFormat.yMMMd().format(period.endDate!)}',
            style: careBody(context),
          ),
          Semantics(
            header: true,
            child: Text(
              heaviness.tellDoctor
                  ? 'Worth telling a doctor'
                  : '${heaviness.changes} '
                        '${heaviness.changes == 1 ? 'change' : 'changes'}'
                        '${heaviness.judged > 0 ? ', ${heaviness.soaked} full' : ''}',
              style: AppTextStyles.title3.copyWith(color: context.inkColor),
            ),
          ),
          if (heaviness.points case final points?) ...[
            const SizedBox(height: AppSpacing.lg),
            _ChartBar(points: points),
          ],
          if (heaviness.ml > 0) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              '${heaviness.ml} ml measured in a cup or disc',
              style: healthBody(context),
            ),
          ],
          if (heaviness.reasons.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            HealthBullets(heaviness.reasons),
          ],
          if (heaviness.otherSigns.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Text('Also worth saying', style: careTitle(context, size: 15)),
            const SizedBox(height: AppSpacing.xs),
            HealthBullets(heaviness.otherSigns),
          ],
          if (heaviness.gaps case final gaps?) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(gaps, style: healthNote(context)),
          ],
          if (!heaviness.tellDoctor) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'A low number does not mean all is well. If your periods get in '
              'the way of your life, that is reason enough to ask.',
              style: healthNote(context),
            ),
          ],
        ],
      ),
    );
  }
}

/// The number on a line with the 100 of the paper marked.
class _ChartBar extends StatelessWidget {
  const _ChartBar({required this.points});

  final int points;

  @override
  Widget build(BuildContext context) {
    final roles = AppTone.rose.of(context);
    final top = points > 160 ? points * 1.15 : 180.0;
    return Semantics(
      label:
          'About $points on the picture chart. The line of the paper is at '
          '$chartLine.',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 6,
            children: [
              Text(
                'About $points',
                style: AppTextStyles.title1.copyWith(color: context.inkColor),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text('on the picture chart', style: careBody(context)),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          LayoutBuilder(
            builder: (context, box) {
              final line = box.maxWidth * chartLine / top;
              return SizedBox(
                height: 22,
                child: Stack(
                  alignment: AlignmentDirectional.centerStart,
                  children: [
                    Container(
                      height: 12,
                      decoration: BoxDecoration(
                        color: roles.surface,
                        borderRadius: BorderRadius.circular(AppRadii.pill),
                      ),
                    ),
                    Container(
                      height: 12,
                      width: (box.maxWidth * points / top).clamp(
                        12,
                        box.maxWidth,
                      ),
                      decoration: BoxDecoration(
                        color: roles.solid,
                        borderRadius: BorderRadius.circular(AppRadii.pill),
                      ),
                    ),
                    PositionedDirectional(
                      start: line - 1,
                      top: 0,
                      bottom: 0,
                      child: Container(width: 2.5, color: context.inkColor),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 2),
          Text(
            'The mark is $chartLine, where the paper drew its line',
            style: healthNote(context),
          ),
        ],
      ),
    );
  }
}

class _IronCard extends StatelessWidget {
  const _IronCard();

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text('Mention these too', style: careTitle(context)),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Losing a lot of blood can leave you short of iron. A blood test '
          'shows it. Say so if you have any of these:',
          style: healthBody(context),
        ),
        const SizedBox(height: AppSpacing.md),
        const HealthBullets(ironSigns),
        Text(
          'Source: NHS, Iron deficiency anaemia',
          style: healthNote(context),
        ),
      ],
    ),
  );
}

class _AboutChart extends StatelessWidget {
  const _AboutChart();

  @override
  Widget build(BuildContext context) => AppCard(
    emphasis: CardEmphasis.outlined,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text('About this number', style: careTitle(context)),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Doctors use a chart with pictures of pads and tampons. Each one '
          'counts for how full it was: 1, 5 or 20 for a pad, 1, 5 or 10 for a '
          'tampon, and a few more for clots and leaks. In the first study, '
          '$chartLine or more went with losing over $heavyMl ml in one period.',
          style: healthBody(context),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'It is judged by eye and made for the pads and tampons of 1990. It '
          'does not know cups, discs or period pants, and later studies put the '
          'line anywhere from 50 to 185. It is a way to start a talk with a '
          'doctor, not a diagnosis.',
          style: healthBody(context),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Higham and others, Br J Obstet Gynaecol 1990;97:734. Magnay and '
          'others, BMC Women’s Health 2020;20:24.',
          style: healthNote(context),
        ),
      ],
    ),
  );
}
