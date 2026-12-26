import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../tracking/application/life_stage_provider.dart';
import '../../tracking/presentation/open_log.dart';
import '../application/patterns_provider.dart';
import '../domain/cycle_quiet.dart';
import '../domain/pattern_finder.dart';
import '../domain/pattern_items.dart';
import 'pattern_symbols.dart';

/// What goes together: links in the person's own records that hold up, in
/// plain words with the counts. Never a cause, never advice.
class PatternsScreen extends ConsumerWidget {
  const PatternsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final report = ref.watch(patternsProvider);
    final intro = Text(
      'Things that came up together in your own records, counted day by '
      'day. Together is not the same as one causing the other.',
      style: AppTextStyles.body(
        fontSize: 15,
        height: 1.45,
      ).copyWith(color: context.mutedColor),
    );
    final body = switch (report) {
      AsyncData(value: final value?) => _sections(context, ref, value),
      AsyncError() => [
        const EmptyStateView(
          icon: AppIcons.info,
          title: 'This could not be worked out',
          message: 'Your records are safe. Try again later.',
        ),
      ],
      _ => const [SkeletonListRows(semanticLabel: 'Looking at your records')],
    };
    return GlassPageScaffold(
      title: 'What goes together',
      children: [intro, const SectionGap(), ...body],
    );
  }

  List<Widget> _sections(
    BuildContext context,
    WidgetRef ref,
    PatternReport report,
  ) {
    final cycles = !cyclesAreQuiet(ref.watch(estimatePolicyProvider));
    if (!report.enoughDays) {
      return [
        EmptyStateView(
          icon: AppIcons.timeline,
          title: 'Nothing to look at yet',
          message:
              'Links show here once ${PatternRules.minLoggedDays} days are '
              'logged, so one unusual week is not mistaken for a pattern. '
              'You have logged ${report.loggedDays}.',
          actionLabel: 'Log today',
          actionIcon: AppIcons.plus,
          onAction: () => openLog(context, ref),
        ),
        const SectionGap(large: true),
        _HowItWorks(cycles: cycles),
      ];
    }
    if (report.links.isEmpty) {
      return [
        EmptyStateView(
          icon: AppIcons.sparkle,
          title: 'Nothing clear yet',
          message:
              'Nothing stood out clearly in ${report.loggedDays} logged days. '
              'That is common, and it is a fair answer: only links that hold '
              'up are shown. This looks again as you log.',
        ),
        const SectionGap(large: true),
        _HowItWorks(cycles: cycles, questions: report.questions),
      ];
    }
    final more = [
      for (final l in report.links)
        if (l.more) l,
    ];
    final less = [
      for (final l in report.links)
        if (!l.more) l,
    ];
    return [
      if (more.isNotEmpty) ...[
        Semantics(
          header: true,
          child: SectionHeader(
            title: 'More often together',
            subtitle: _count(more.length),
          ),
        ),
        for (final link in more) ...[
          PatternLinkCard(link: link),
          const SizedBox(height: AppSpacing.md),
        ],
        const SectionGap(),
      ],
      if (less.isNotEmpty) ...[
        Semantics(
          header: true,
          child: SectionHeader(
            title: 'Less often together',
            subtitle: _count(less.length),
          ),
        ),
        for (final link in less) ...[
          PatternLinkCard(link: link),
          const SizedBox(height: AppSpacing.md),
        ],
        const SectionGap(),
      ],
      _HowItWorks(cycles: cycles, questions: report.questions),
    ];
  }

  static String _count(int n) => n == 1 ? 'One link' : '$n links';
}

/// One link: the two pictures, a heading, the sentence with its counts and
/// two bars that show the same counts.
class PatternLinkCard extends StatelessWidget {
  const PatternLinkCard({super.key, required this.link});

  final PatternLink link;

  @override
  Widget build(BuildContext context) {
    final tone = link.more ? AppTone.violet : AppTone.teal;
    final roles = tone.of(context);
    return MergeSemantics(
      child: Semantics(
        container: true,
        label: '${link.title}. ${link.sentence} ${link.direction}.',
        excludeSemantics: true,
        child: AppCard(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _Picture(item: link.exposure),
                  Icon(
                    link.nextDay ? AppIcons.arrowForward : AppIcons.plus,
                    size: 18,
                    color: context.mutedColor,
                  ),
                  _Picture(item: link.outcome),
                  _Tag(
                    text: link.nextDay ? 'Next day' : 'Same day',
                    roles: roles,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                link.title,
                style: AppTextStyles.body(
                  fontSize: 17,
                  height: 1.3,
                  fontWeight: FontWeight.w700,
                ).copyWith(color: context.inkColor),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                link.sentence,
                style: AppTextStyles.body(
                  fontSize: 15,
                  height: 1.45,
                ).copyWith(color: context.inkColor),
              ),
              const SizedBox(height: AppSpacing.md),
              _ShareBar(
                label: link.nextDay ? 'The day after' : 'With it',
                count: link.withCount,
                days: link.withDays,
                color: roles.solid,
              ),
              const SizedBox(height: AppSpacing.sm),
              _ShareBar(
                label: 'Otherwise',
                count: link.otherCount,
                days: link.otherDays,
                color: context.mutedColor,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Picture extends StatelessWidget {
  const _Picture({required this.item});
  final PatternItem item;

  @override
  Widget build(BuildContext context) {
    final symbol = patternSymbol(item);
    if (symbol != null && AppSymbol.has(symbol)) {
      return AppSymbol(symbol, size: 40);
    }
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: AppTone.neutral.of(context).surface,
        shape: BoxShape.circle,
      ),
      child: Icon(
        AppIcons.tag,
        size: 20,
        color: AppTone.neutral.of(context).ink,
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text, required this.roles});
  final String text;
  final ToneRoles roles;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.sm,
      vertical: AppSpacing.xs,
    ),
    decoration: BoxDecoration(
      color: roles.surface,
      borderRadius: BorderRadius.circular(AppRadii.pill),
    ),
    child: Text(
      text,
      style: AppTextStyles.body(
        fontSize: 13,
        fontWeight: FontWeight.w700,
      ).copyWith(color: roles.ink),
    ),
  );
}

/// A share as a bar, with the count written beside it.
class _ShareBar extends StatelessWidget {
  const _ShareBar({
    required this.label,
    required this.count,
    required this.days,
    required this.color,
  });

  final String label;
  final int count;
  final int days;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final share = days == 0 ? 0.0 : count / days;
    final style = AppTextStyles.body(
      fontSize: 13,
      fontWeight: FontWeight.w600,
    ).copyWith(color: context.mutedColor);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: AppSpacing.sm,
          children: [
            Text(label, style: style),
            Text('$count of $days days', style: style),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: SizedBox(
            height: 8,
            child: Stack(
              children: [
                Positioned.fill(
                  child: ColoredBox(color: color.withValues(alpha: 0.14)),
                ),
                FractionallySizedBox(
                  widthFactor: share.clamp(0.0, 1.0),
                  heightFactor: 1,
                  child: ColoredBox(color: color),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The method, out in the open.
class _HowItWorks extends StatelessWidget {
  const _HowItWorks({required this.cycles, this.questions});

  /// Off in pregnancy and after one, where nothing is about cycles.
  final bool cycles;

  final int? questions;

  @override
  Widget build(BuildContext context) {
    final style = AppTextStyles.body(
      fontSize: 15,
      height: 1.45,
    ).copyWith(color: context.inkColor);
    final q = questions;
    final points = <String>[
      ('Only days you logged count. A day you did not log is left out, never '
          'read as a day without.'),
      ('Sleep, water, energy and pain count only on the days you recorded '
          'them.'),
      ('Both the same day and the next day are looked at, in both '
          'directions.'),
      if (cycles)
        ('Things that simply follow your cycle, such as cramps and medicine on '
            'period days, are compared within the same part of your cycle.'),
      if (q != null)
        ('This time $q pairs had enough days to look at. With that many, some '
            'would look linked by chance, so a link has to hold up after '
            'allowing for all of them.'),
      'Custom tags count only while private sections are shown.',
      ('These are counts, not a diagnosis or advice. If something worries '
          'you, a doctor or nurse can help.'),
    ];
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              'How this is worked out',
              style: AppTextStyles.body(
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ).copyWith(color: context.inkColor),
            ),
          ),
          for (final point in points)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: Text(point, style: style),
            ),
        ],
      ),
    );
  }
}
