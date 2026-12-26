import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../tracking/application/life_stage_provider.dart';
import '../application/patterns_provider.dart';
import '../domain/cycle_compare.dart';
import '../domain/cycle_quiet.dart';
import '../domain/pattern_finder.dart';
import 'compare_cycles_screen.dart';
import 'pattern_routes.dart';
import 'your_year_screen.dart';

// ─────────────────────────────────────────────────────────────────────────────
// The way into each page from anywhere else: a card with a picture, a line
// about what is in it, and an arrow, because it opens a page.
// ─────────────────────────────────────────────────────────────────────────────

class _EntryCard extends StatelessWidget {
  const _EntryCard({
    required this.title,
    required this.subtitle,
    required this.symbol,
    required this.route,
  });

  final String title;
  final String subtitle;
  final String symbol;
  final String route;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
    child: ListRow(
      leading: AppSymbol(symbol, size: 44),
      title: title,
      subtitle: subtitle,
      showChevron: true,
      showDivider: false,
      onTap: () => context.push<void>(route),
    ),
  );
}

/// "What goes together": the strongest link, or how things stand.
class PatternsCard extends ConsumerWidget {
  const PatternsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final report = ref.watch(patternsProvider).valueOrNull;
    final subtitle = switch (report) {
      null => 'Looking at your records',
      PatternReport(enoughDays: false) =>
        'Shows links once ${PatternRules.minLoggedDays} days are logged',
      PatternReport(links: []) => 'Nothing clear yet',
      PatternReport(:final links) =>
        links.length == 1
            ? links.first.title
            : '${links.first.title}, and ${links.length - 1} more',
    };
    return _EntryCard(
      title: 'What goes together',
      subtitle: subtitle,
      symbol: 'patterns',
      route: PatternRoutes.patterns,
    );
  }
}

/// "Compare cycles": hidden in pregnancy and after a pregnancy ends.
class CompareCyclesCard extends ConsumerWidget {
  const CompareCyclesCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (cyclesAreQuiet(ref.watch(estimatePolicyProvider))) {
      return const SizedBox.shrink();
    }
    final choices = ref.watch(compareSourceProvider)?.choices;
    final subtitle = switch (choices) {
      null => 'Loading your cycles',
      CompareChoices(defaults: null) => 'Once two periods are recorded',
      CompareChoices(usualAvailable: true, current: _?) =>
        'This cycle beside your usual, day by day',
      _ => 'Two cycles side by side, day by day',
    };
    return _EntryCard(
      title: 'Compare cycles',
      subtitle: subtitle,
      symbol: 'compare_cycles',
      route: PatternRoutes.compareCycles,
    );
  }
}

/// "Your year as a story": opens the story.
class YourYearCard extends ConsumerWidget {
  const YourYearCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final year = ref.watch(yourYearProvider);
    final subtitle = switch (year) {
      null => 'Loading',
      final y when !y.hasData => 'Starts with your first log',
      final y => '${y.story.loggedDays} days, drawn from your log',
    };
    return _EntryCard(
      title: 'Your year as a story',
      subtitle: subtitle,
      symbol: 'year_story',
      route: PatternRoutes.yourYear,
    );
  }
}
