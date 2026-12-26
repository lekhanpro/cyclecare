import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/providers/today_provider.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';
import '../../core/utils/calendar_day.dart';
import '../pregnancy/application/postpartum_records_controller.dart';
import '../pregnancy/application/pregnancy_controller.dart';
import '../pregnancy/presentation/care_widgets.dart';
import '../pregnancy/presentation/dating_sheet.dart';
import '../pregnancy/presentation/end_pregnancy_sheet.dart';
import '../pregnancy/presentation/ended_pregnancy_view.dart';
import '../pregnancy/presentation/help_screen.dart';
import '../pregnancy/presentation/postpartum_view.dart';
import '../pregnancy/presentation/pregnancy_home.dart';
import '../stages/application/first_period_controller.dart';
import '../stages/stage_routes.dart';
import '../tracking/application/cycle_tracker_controller.dart';
import '../tracking/application/life_stage_provider.dart';
import '../tracking/domain/cycle_models.dart';
import '../tracking/domain/life_stage.dart';
import 'presentation/conceive_dashboard.dart';
import 'presentation/perimenopause_dashboard.dart';
import 'tracking_mode.dart';

/// Changes the tracking goal, and ends first period mode if it was on. Records
/// stay.
///
/// While a pregnancy is being tracked, another goal would leave two answers to
/// "am I pregnant?", so the person is asked how the pregnancy ended first.
Future<bool> showModeChange(
  BuildContext context,
  WidgetRef ref,
  TrackingGoal target,
) async {
  final before = ref.read(cycleTrackerControllerProvider).valueOrNull;
  // While first period mode is on it is the choice in force, so going back to
  // the goal under it is a change too.
  if (before == null ||
      (before.preferences.goal == target &&
          !ref.read(estimatePolicyProvider).firstPeriods)) {
    return false;
  }
  final pregnancy = await ref.read(pregnancyProvider.future);
  if (!context.mounted) return false;
  if (pregnancy.isActive) {
    final ending = await openEndPregnancy(context);
    if (ending == null || !context.mounted) return false;
    if (ending != PregnancyEnding.mistake) {
      // Support and after-birth care come before any other goal.
      context.push('/pregnancy');
      return true;
    }
  }
  final mode = describeTrackingMode(target);
  final confirmed = await showGlassDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('Switch to ${target.label.toLowerCase()}?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(mode.intro),
            const SizedBox(height: 12),
            for (final focus in mode.focus)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(focus),
              ),
            const Text('Your records and reminders stay.'),
            const SizedBox(height: 12),
            Text(modeBoundary(target)),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Keep current mode'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Confirm switch'),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return false;
  try {
    final latest = ref.read(cycleTrackerControllerProvider).requireValue;
    await ref
        .read(cycleTrackerControllerProvider.notifier)
        .updatePreferences(latest.preferences.copyWith(goal: target));
    if ((await ref.read(firstPeriodModeProvider.future)).on) {
      await ref.read(firstPeriodModeProvider.notifier).turnOff();
    }
    if (context.mounted) context.go('/mode-introduction');
    return true;
  } catch (_) {
    if (context.mounted) {
      showAppToast(
        context,
        message: 'Could not save the mode change. Please try again.',
        kind: ToastKind.error,
      );
    }
    return false;
  }
}

/// Whether first period mode may be offered: not in a pregnancy, nor in the
/// time after one.
final firstPeriodModeOfferedProvider = Provider<bool>((ref) {
  final policy = ref.watch(estimatePolicyProvider);
  return policy.pause != EstimatePause.pregnancy &&
      policy.pause != EstimatePause.postpartum;
});

/// Turns first period mode on, after saying what it does, and opens its page.
/// Its switch, or any other goal, turns it off again.
Future<bool> showFirstPeriodMode(BuildContext context, WidgetRef ref) async {
  if (!ref.read(firstPeriodModeOfferedProvider)) return false;
  if ((await ref.read(firstPeriodModeProvider.future)).on) {
    if (context.mounted) context.push(StageRoutes.firstPeriod);
    return false;
  }
  if (!context.mounted) return false;
  final confirmed = await showGlassDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Switch to first periods?'),
      content: const SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('For before your first period, and the first years after it.'),
            SizedBox(height: 12),
            Text(
              'Early cycles vary a lot, so estimates wait until a few periods '
              'are recorded, and nothing is called late.',
            ),
            SizedBox(height: 12),
            Text('Your records and reminders stay.'),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Keep current mode'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Confirm switch'),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return false;
  final saved = await trySave(context, () async {
    // The mode first: from here on nothing about fertility can be shown.
    await ref
        .read(firstPeriodModeProvider.notifier)
        .turnOn(today: ref.read(todayProvider));
    final latest = await ref.read(cycleTrackerControllerProvider.future);
    await ref
        .read(cycleTrackerControllerProvider.notifier)
        .updatePreferences(
          latest.preferences.copyWith(goal: TrackingGoal.trackPeriods),
        );
  }, failure: 'Could not save the mode change. Please try again.');
  if (saved && context.mounted) context.push(StageRoutes.firstPeriod);
  return saved;
}

class ModeIntroductionScreen extends ConsumerWidget {
  const ModeIntroductionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(cycleTrackerControllerProvider);
    return Scaffold(
      appBar: GlassAppBar(title: const Text('Your tracking mode')),
      body: state.when(
        loading: () => const Padding(
          padding: EdgeInsets.all(AppSpacing.xxl),
          child: SkeletonListRows(),
        ),
        error: (_, __) => Center(
          child: ErrorRetryView(
            noteTitle: 'Could not load your mode',
            noteMessage: 'Your records are unchanged. Try again.',
            retryLabel: 'Try again',
            onRetry: () => ref.invalidate(cycleTrackerControllerProvider),
          ),
        ),
        data: (data) {
          final mode = describeTrackingMode(data.preferences.goal);
          return _ModePage(
            children: [
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: AppSymbol(mode.symbol, size: 88),
              ),
              const SizedBox(height: 24),
              Text(mode.title, style: AppTextStyles.heading(fontSize: 32)),
              const SizedBox(height: 12),
              Text(mode.intro),
              const SizedBox(height: 24),
              AppCard(
                child: Column(
                  children: [
                    for (final focus in mode.focus)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(AppIcons.check),
                        title: Text(focus),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Text(
                modeBoundary(data.preferences.goal),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              const Text(
                'Change your mode anytime in Settings. Your records stay.',
              ),
              const SizedBox(height: 24),
              PrimaryButton(
                label: 'Open my dashboard',
                onPressed: () => context.go('/home'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class ModeDashboardScreen extends ConsumerWidget {
  const ModeDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(cycleTrackerControllerProvider);
    return Scaffold(
      appBar: GlassAppBar(
        title: const Text('My dashboard'),
        actions: [
          IconButton(
            tooltip: 'About my mode',
            onPressed: () => context.push('/mode-introduction'),
            icon: const Icon(AppIcons.info),
          ),
          IconButton(
            tooltip: 'Settings',
            onPressed: () => context.push('/settings'),
            icon: const Icon(AppIcons.settings),
          ),
        ],
      ),
      body: state.when(
        loading: () => const Padding(
          padding: EdgeInsets.all(AppSpacing.xxl),
          child: SkeletonListRows(),
        ),
        error: (_, __) => Center(
          child: ErrorRetryView(
            noteTitle: 'Could not load your mode',
            noteMessage: 'Your records are unchanged. Try again.',
            retryLabel: 'Try again',
            onRetry: () => ref.invalidate(cycleTrackerControllerProvider),
          ),
        ),
        data: (data) {
          final policy = ref.watch(estimatePolicyProvider);
          final paused = policy.pause == EstimatePause.postpartum;
          // After a loss there is support here, and nothing else.
          if (paused &&
              ref.watch(postpartumProvider).valueOrNull?.birth == false) {
            return const _ModePage(children: [EndedPregnancyView()]);
          }
          final firstPeriods = policy.firstPeriods;
          // The goal waits while something else decides what may be shown.
          final goal = firstPeriods || paused
              ? TrackingGoal.trackPeriods
              : data.preferences.goal;
          if (ref.watch(postpartumModeProvider)) {
            return _ModePage(
              children: [const PostpartumView(), ..._tools(context)],
            );
          }
          return _ModePage(
            children: [
              Semantics(
                header: true,
                child: Text(
                  firstPeriods
                      ? 'Your first periods'
                      : describeTrackingMode(goal).title,
                  style: AppTextStyles.heading(fontSize: 28),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                DateFormat.yMMMMd().format(ref.watch(todayProvider)),
                style: careBody(context, size: 13),
              ),
              const SizedBox(height: AppSpacing.lg),
              switch (goal) {
                TrackingGoal.pregnancy => const PregnancyModeView(),
                TrackingGoal.tryingToConceive => ConceiveDashboard(data: data),
                TrackingGoal.perimenopause => PerimenopauseDashboard(
                  data: data,
                ),
                _ => _SummaryMode(data: data),
              },
              if (firstPeriods) ...[
                const SizedBox(height: AppSpacing.md),
                GlassGroup(
                  dividerInset: 72,
                  padding: EdgeInsets.zero,
                  children: [
                    ListRow(
                      key: const ValueKey('open-first-period'),
                      symbol: 'first_period',
                      title: 'First periods',
                      subtitle: 'What to expect, what to use, who to tell',
                      showDivider: false,
                      showChevron: true,
                      onTap: () => context.push(StageRoutes.firstPeriod),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              Text(
                firstPeriods
                    ? 'Patterns describe your records. Estimates are not a '
                          'diagnosis.'
                    : modeBoundary(goal),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              ..._tools(context),
            ],
          );
        },
      ),
    );
  }

  /// The same short set of ways onward from every mode.
  List<Widget> _tools(BuildContext context) => [
    const SectionGap(large: true),
    GlassGroup(
      dividerInset: 72,
      padding: EdgeInsets.zero,
      children: [
        _link(
          context,
          'Patterns',
          'What your records show over time',
          'insights',
          '/insights',
        ),
        _link(
          context,
          'Report',
          'Choose records and preview before sharing',
          'report_for_doctor',
          '/health-report',
        ),
        _link(
          context,
          'Reminders',
          'Your schedules and permission',
          'reminders',
          '/reminders',
        ),
        _link(
          context,
          'Care',
          'Check in, breathe, comfort ideas',
          'self_care',
          '/pet',
        ),
        _link(
          context,
          'Home',
          'Today, your log and every tool',
          'log',
          '/home',
        ),
      ],
    ),
  ];

  Widget _link(
    BuildContext context,
    String title,
    String subtitle,
    String symbol,
    String route,
  ) => ListRow(
    title: title,
    subtitle: subtitle,
    leading: AppSymbol(symbol, size: 44),
    showDivider: false,
    // The tabs are places, not pages on top of this one.
    showChevron: true,
    onTap: () => const {'/home', '/insights', '/pet'}.contains(route)
        ? context.go(route)
        : context.push(route),
  );
}

/// The pregnancy page, or the way to set its dates. [afterHero] goes under the
/// first card, which is where Home puts today's log.
class PregnancyModeView extends ConsumerWidget {
  const PregnancyModeView({super.key, this.afterHero});

  final Widget? afterHero;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(pregnancyProvider)
      .when(
        skipLoadingOnReload: true,
        loading: () => const SkeletonListRows(),
        error: (_, __) => ErrorRetryView(
          noteTitle: 'Could not open your pregnancy details',
          noteMessage: 'Your records are unchanged. Try again.',
          retryLabel: 'Try again',
          onRetry: () => ref.invalidate(pregnancyProvider),
        ),
        data: (pregnancy) => pregnancy.isActive
            ? PregnancyHome(pregnancy: pregnancy, afterHero: afterHero)
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CareCard(
                    title: 'Add your dates',
                    lines: const [
                      'No pregnancy dates have been set.',
                      'Use your last period, a scan, a conception date or an '
                          'IVF transfer.',
                    ],
                    children: [
                      const SizedBox(height: AppSpacing.lg),
                      PrimaryButton(
                        label: 'Set your dates',
                        onPressed: () => openPregnancyDates(context, ref),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  HelpCard(onTap: () => openHelp(context)),
                  if (afterHero != null) ...[const SectionGap(), afterHero!],
                ],
              ),
      );
}

/// Period tracking and wellbeing: a short summary and one action.
class _SummaryMode extends ConsumerWidget {
  const _SummaryMode({required this.data});

  final CycleTrackerState data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final policy = ref.watch(estimatePolicyProvider);
    final prediction = data.prediction;
    final recent = [
      for (final log in data.logs)
        if (calendarDaysBetween(log.date, today) case >= 0 && < 30) log,
    ];
    final wellbeing = data.preferences.goal == TrackingGoal.symptomWellness;
    return CareCard(
      title: wellbeing ? 'Your last 30 days' : 'Next period estimate',
      lines: wellbeing
          ? [
              '${recent.length} days logged',
              '${recent.where((l) => l.mood != null).length} days with mood',
              '${recent.where((l) => l.symptoms.isNotEmpty).length} days with '
                  'symptoms',
            ]
          : [
              if (!policy.period)
                policy.explanation!
              else if (prediction == null)
                'Log a period to see an estimate.'
              // The words Home uses for these two cases.
              else if (prediction.timingUnknownReason case final reason?)
                reason
              else if (prediction.isLate && policy.late)
                'Later than estimated.'
              else if (prediction.hasRange)
                'Estimated between '
                    '${DateFormat.MMMd().format(prediction.periodRangeStart)} '
                    'and '
                    '${DateFormat.MMMd().format(prediction.periodRangeEnd)}.'
              else
                'Estimated around '
                    '${DateFormat.MMMd().format(prediction.nextPeriodStart)}.',
              '${data.periods.length} period starts recorded.',
            ],
      children: [
        const SizedBox(height: AppSpacing.lg),
        PrimaryButton(
          label: 'Log today',
          icon: AppIcons.notes,
          onPressed: () => openTodayLog(context, ref),
        ),
      ],
    );
  }
}

class _ModePage extends StatelessWidget {
  const _ModePage({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding:
        const EdgeInsets.all(AppSpacing.xl) +
        EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    ),
  );
}
