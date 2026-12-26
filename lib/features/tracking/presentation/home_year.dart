import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/calendar_day.dart';
import '../../../widgets/widgets.dart';
import '../../education/application/library_rules.dart' show afterLossProvider;
import '../../patterns/patterns.dart';
import '../../patterns/presentation/your_year_screen.dart'
    show yourYearProvider;
import '../application/life_stage_provider.dart';

/// Whether [today] is near enough to the new year to look back: from
/// 15 December to 31 January.
bool isTurnOfYear(DateTime today) =>
    today.month == DateTime.january ||
    (today.month == DateTime.december && today.day >= 15);

/// How long after a loss Home does not offer the year, at least: eight weeks,
/// even once a period has been recorded. Until one is, it waits longer: the
/// year behind holds the pregnancy.
const int yearRestsAfterLossDays = 56;

/// "Your year as a story", one row at the turn of the year and only once there is
/// something in it. Nothing at all the rest of the time.
class HomeYear extends ConsumerWidget {
  const HomeYear({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    if (!isTurnOfYear(today)) return const SizedBox.shrink();
    final ended = ref.watch(postpartumProvider);
    // Not known yet is not "no loss".
    if (!ended.hasValue) return const SizedBox.shrink();
    final loss = ended.value;
    if (loss != null &&
        !loss.birth &&
        (ref.watch(afterLossProvider) ||
            calendarDaysBetween(loss.since, today) < yearRestsAfterLossDays)) {
      return const SizedBox.shrink();
    }
    if (!ref.watch(yourYearProvider.select((y) => y?.hasData ?? false))) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        child: ListRow(
          key: const ValueKey('home-year'),
          title: 'Your year as a story',
          subtitle: 'The last twelve months, drawn from your log',
          symbol: 'year_story',
          showChevron: true,
          showDivider: false,
          onTap: () => context.push<void>(PatternRoutes.yourYear),
        ),
      ),
    );
  }
}
