import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/today_provider.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../core/utils/calendar_day.dart';
import '../../widgets/widgets.dart';
import '../tracking/application/life_stage_provider.dart';
import 'application/pregnancy_controller.dart';
import 'presentation/dating_sheet.dart';
import 'presentation/ended_pregnancy_view.dart';
import 'presentation/postpartum_view.dart';
import 'presentation/pregnancy_home.dart';

export 'application/pregnancy_controller.dart';
export 'domain/pregnancy_state.dart';

/// What this page is now. Settings gives its row the same name.
final pregnancyPageTitleProvider = Provider<String>((ref) {
  final ended = ref.watch(postpartumProvider).valueOrNull;
  if (ended == null ||
      (ref.watch(pregnancyProvider).valueOrNull?.isActive ?? false)) {
    return 'Pregnancy';
  }
  return ended.birth ? 'After birth' : 'Support';
});

/// Pregnancy, the year after a birth, or the quiet page after a loss.
class PregnancyScreen extends ConsumerWidget {
  const PregnancyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pregnancy = ref.watch(pregnancyProvider);
    final ended = ref.watch(postpartumProvider).valueOrNull;
    final active = pregnancy.valueOrNull?.isActive ?? false;

    return GlassPageScaffold(
      title: ref.watch(pregnancyPageTitleProvider),
      children: [
        pregnancy.when(
          skipLoadingOnReload: true,
          loading: () => const SkeletonListRows(),
          error: (_, __) => ErrorRetryView(
            noteTitle: 'Could not open your pregnancy details',
            noteMessage: 'Your records are unchanged. Try again.',
            retryLabel: 'Try again',
            onRetry: () => ref.invalidate(pregnancyProvider),
          ),
          data: (value) => value.isActive
              ? PregnancyHome(pregnancy: value, onItsPage: true)
              : ended == null
              ? const PregnancySetup()
              : ended.birth
              ? const PostpartumView()
              : const EndedPregnancyView(),
        ),
        if (!active &&
            ended != null &&
            calendarDaysBetween(ended.since, ref.watch(todayProvider)) >= 28)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xl),
            child: TextButton(
              onPressed: () => openPregnancyDates(context, ref),
              child: const Text('Start pregnancy tracking'),
            ),
          ),
      ],
    );
  }
}

/// Shown before any dates are set.
class PregnancySetup extends ConsumerWidget {
  const PregnancySetup({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      EmptyState(
        symbol: 'goal_pregnancy',
        title: 'Follow your pregnancy',
        message:
            'Week by week guides, appointments and lists, in one private '
            'place. Your period estimates pause while it is on.',
        actionLabel: 'Set your dates',
        onAction: () => openPregnancyDates(context, ref),
      ),
      const GlassGroup(
        title: 'What is here',
        dividerInset: 72,
        padding: EdgeInsets.zero,
        children: [
          ListRow(
            leading: AppSymbol('pregnancy_week', size: 44),
            title: 'Your week',
            subtitle: 'Development, your body, and when to call',
            showDivider: false,
          ),
          ListRow(
            leading: AppSymbol('appointment', size: 44),
            title: 'Appointments',
            subtitle: 'With questions to ask and a reminder',
            showDivider: false,
          ),
          ListRow(
            leading: AppSymbol('hospital_bag', size: 44),
            title: 'Lists',
            subtitle: 'To do, hospital bag and birth preferences',
            showDivider: false,
          ),
          ListRow(
            leading: AppSymbol('contraction_timer', size: 44),
            title: 'Contraction timer',
            subtitle: 'Timings to share with your care team',
            showDivider: false,
          ),
        ],
      ),
    ],
  );
}
