import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/app_settings_provider.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../widgets/widgets.dart';
import '../../modes/application/conceive_controller.dart';
import '../../modes/domain/conceive_guidance.dart';
import '../../modes/mode_screens.dart' show PregnancyModeView;
import '../../modes/presentation/conceive_dashboard.dart';
import '../../modes/presentation/perimenopause_dashboard.dart';
import '../../pet/presentation/home_companion_card.dart';
import '../../pregnancy/application/postpartum_records_controller.dart';
import '../../pregnancy/presentation/postpartum_view.dart';
import '../application/cycle_tracker_controller.dart';
import '../application/life_stage_provider.dart';
import '../domain/cycle_phase_model.dart';
import '../domain/life_stage.dart';
import 'home_actions.dart';
import 'home_care.dart';
import 'home_cycle_dial.dart';
import 'home_insight.dart';
import 'home_more.dart';
import 'home_quick_log.dart';
import 'home_status.dart';
import 'home_this_cycle.dart';
import 'home_week.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Home
//
// One screen for every goal. Top to bottom:
//
//   the week, then one sentence with the cycle drawn around it, then the one
//   thing to do about it, then today's log. That is the first screen, and most
//   days it is all anybody needs.
//
//   Below it, only while there is something true to say: advice or a pattern,
//   today's care, a partner, the companion. Then the detail, closed.
//
// Every estimate goes through [estimatePolicyProvider], and where one is not
// shown the policy's own sentence says why. No fact is on the page twice.
// ─────────────────────────────────────────────────────────────────────────────

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(cycleTrackerControllerProvider);
    return Scaffold(
      body: state.when(
        skipLoadingOnReload: true,
        loading: () => const _LoadingHome(),
        error: (error, _) => _LoadFailure(error: error),
        data: (data) => _HomeBody(data: data),
      ),
    );
  }
}

/// Re-reads the tracker for pull-to-refresh and the retry action. The failure
/// is swallowed: the provider already carries it into the error branch.
Future<void> _reloadTracker(WidgetRef ref) async {
  ref.invalidate(cycleTrackerControllerProvider);
  try {
    await ref.read(cycleTrackerControllerProvider.future);
  } catch (_) {
    // Reported by the error branch of the screen.
  }
}

class _PageShell extends StatelessWidget {
  const _PageShell({required this.child, required this.onRefresh});

  final Widget child;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: onRefresh,
    child: StatusBarScrim(child: _scroll()),
  );

  Widget _scroll() => LayoutBuilder(
      builder: (context, constraints) {
        final gutter = constraints.maxWidth < AppLayout.narrowWidth
            ? AppSpacing.lg
            : AppSpacing.xl;
        final safe = MediaQuery.paddingOf(context);
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            gutter + safe.left,
            safe.top + AppSpacing.sm,
            gutter + safe.right,
            AppSpacing.xxxl + safe.bottom,
          ),
          child: Center(
            child: ConstrainedBox(
              // Wider than this the ring and its buttons drift apart.
              constraints: const BoxConstraints(maxWidth: 560),
              child: child,
            ),
          ),
        );
      },
    );
}

/// The page's own outline while it loads, announced once.
class _LoadingHome extends StatelessWidget {
  const _LoadingHome();

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Loading your cycle',
    liveRegion: true,
    child: ExcludeSemantics(
      child: _PageShell(
        onRefresh: () async {},
        child: const SkeletonShimmer(
          child: Column(
            children: [
              SizedBox(height: AppSpacing.lg),
              ShimmerBlock(height: 72),
              SizedBox(height: AppSpacing.xl),
              ShimmerBlock(width: 300, height: 300, radius: 150),
              SizedBox(height: AppSpacing.xl),
              ShimmerBlock(height: 52),
              SizedBox(height: AppSpacing.lg),
              ShimmerBlock(height: 220),
            ],
          ),
        ),
      ),
    ),
  );
}

class _LoadFailure extends ConsumerWidget {
  const _LoadFailure({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context, WidgetRef ref) => _PageShell(
    onRefresh: () => _reloadTracker(ref),
    child: Padding(
      padding: const EdgeInsets.only(top: AppSpacing.huge),
      child: ErrorRetryView(
        noteTitle: 'We could not load your cycle',
        noteMessage:
            'Nothing was lost. Your entries stay on this phone. Pull down to '
            'refresh, or try again.',
        retryLabel: 'Try again',
        onRetry: () => _reloadTracker(ref),
        caption: 'Reference: ${error.runtimeType}',
      ),
    ),
  );
}

class _HomeBody extends ConsumerStatefulWidget {
  const _HomeBody({required this.data});

  final CycleTrackerState data;

  @override
  ConsumerState<_HomeBody> createState() => _HomeBodyState();
}

class _HomeBodyState extends ConsumerState<_HomeBody> {
  /// The cycle day being looked at on the ring, shared with the hormone
  /// picture. Null is today. A notifier, so a finger on the ring rebuilds the
  /// ring and not the page.
  final ValueNotifier<int?> _explored = ValueNotifier(null);

  @override
  void didUpdateWidget(_HomeBody old) {
    super.didUpdateWidget(old);
    // The cycle on the ring may have changed under the explored day.
    if (old.data.periods != widget.data.periods ||
        old.data.today != widget.data.today) {
      _explored.value = null;
    }
  }

  @override
  void dispose() {
    _explored.dispose();
    super.dispose();
  }

  CycleTrackerState get data => widget.data;

  @override
  Widget build(BuildContext context) {
    final policy = ref.watch(estimatePolicyProvider);
    final afterBirth = ref.watch(postpartumModeProvider);
    final List<Widget> body;
    if (policy.stage == LifeStage.pregnant) {
      body = [
        HomeInsight(data: data, pregnant: true),
        PregnancyModeView(
          afterHero: _Today(data: data, showFlow: false),
        ),
        const SizedBox(height: AppSpacing.lg),
      ];
    } else if (afterBirth) {
      body = [
        HomeInsight(data: data),
        PostpartumView(afterHero: _Today(data: data, showFlow: false)),
        const SizedBox(height: AppSpacing.lg),
      ];
    } else {
      body = _cycle(context, policy);
    }
    return _PageShell(
      onRefresh: () => _reloadTracker(ref),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Header(data: data),
          const SizedBox(height: AppSpacing.md),
          HomeWeek(data: data),
          const SizedBox(height: AppSpacing.xl),
          ...body,
          const HomePartnerCard(),
          const CompanionHomeCard(),
          const SizedBox(height: AppSpacing.xxl),
          const HomeMoreTools(),
        ],
      ),
    );
  }

  List<Widget> _cycle(BuildContext context, EstimatePolicy policy) {
    final settings = ref.watch(appSettingsSyncProvider);
    final conceiving = policy.stage == LifeStage.tryingToConceive;
    final choices = conceiving
        ? ref.watch(conceiveChoicesProvider).valueOrNull
        : null;
    final quiet = choices?.isQuietOn(data.today) ?? false;
    final status = HomeStatus.of(data, policy, fertile: !quiet);
    final prediction = policy.period ? data.prediction : null;
    final known = prediction != null && !prediction.isTimingUnknown;
    // Past the last likely day nobody knows when ovulation was, so the ring
    // and the cycle below stop placing it.
    final late = known && prediction.isLate;
    final phases = policy.phases && !late;
    final fertility = policy.fertility && !quiet && !late;
    final model = !known
        ? null
        : CyclePhaseModel.fromPrediction(
            prediction,
            today: data.today,
            showFertileWindow: settings.showFertileWindow && fertility,
            showOvulation: settings.showOvulation && fertility,
          );

    // A positive test changes what matters: a countdown to a period would be
    // the wrong thing to lead with.
    final positive = conceiving
        ? positiveTestDay(
            periods: data.periods,
            logs: data.logs,
            today: data.today,
          )
        : null;
    if (positive != null &&
        (choices?.dismissedTest == null ||
            !isSameDate(choices!.dismissedTest!, positive))) {
      return [
        ConceiveDashboard(data: data, onHome: true),
        const SizedBox(height: AppSpacing.lg),
        _Today(data: data),
        const SizedBox(height: AppSpacing.lg),
      ];
    }

    return [
      ValueListenableBuilder<int?>(
        valueListenable: _explored,
        builder: (context, day, _) => CycleDial(
          status: status,
          model: model,
          selectedDay: day,
          showPhases: phases,
          onDayChanged: (day) => _explored.value = day,
          onExplain: data.prediction == null
              ? null
              : () => _explain(context, policy),
        ),
      ),
      const SizedBox(height: AppSpacing.xl),
      HomeActions(data: data, status: status),
      const SizedBox(height: AppSpacing.lg),
      HomeInsight(data: data),
      _Today(data: data),
      const SizedBox(height: AppSpacing.lg),
      if (conceiving) ...[
        ConceiveDashboard(data: data, onHome: true),
        const SizedBox(height: AppSpacing.lg),
      ],
      if (policy.stage == LifeStage.perimenopause) ...[
        PerimenopauseDashboard(data: data),
        const SizedBox(height: AppSpacing.lg),
      ],
      if (model != null && phases) ...[
        HomeThisCycle(data: data, prediction: prediction!, model: model),
        const SizedBox(height: AppSpacing.lg),
      ],
      if (known && prediction.upcomingCycles.length > 1) ...[
        HomeLaterPeriods(prediction: prediction),
        const SizedBox(height: AppSpacing.lg),
      ],
      if (model != null && phases) ...[
        ValueListenableBuilder<int?>(
          valueListenable: _explored,
          builder: (context, day, _) => HomeHormones(
            model: model,
            day: day ?? model.cycleDay,
            onDayChanged: (day) =>
                _explored.value = day == model.dayToday ? null : day,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
      ],
    ];
  }

  Future<void> _explain(BuildContext context, EstimatePolicy policy) =>
      showAppSheet<void>(
        context: context,
        title: 'Why this estimate',
        child: EstimateReasons(data: data, policy: policy),
      );
}

/// Today's log and care, together.
class _Today extends StatelessWidget {
  const _Today({required this.data, this.showFlow = true});

  final CycleTrackerState data;
  final bool showFlow;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      HomeQuickLog(data: data, showFlow: showFlow),
      const SizedBox(height: AppSpacing.lg),
      const HomeCareCard(),
    ],
  );
}

/// Where an estimate comes from, one idea per line.
class EstimateReasons extends StatelessWidget {
  const EstimateReasons({super.key, required this.data, required this.policy});

  final CycleTrackerState data;
  final EstimatePolicy policy;

  @override
  Widget build(BuildContext context) {
    final p = data.prediction!;
    final change = data.estimateChange;
    final lines = [
      if (p.isTimingUnknown)
        p.timingUnknownReason!
      else if (p.hasRange)
        'About four in five periods should start between '
            '${shortDate(p.periodRangeStart)} and '
            '${shortDate(p.periodRangeEnd)}.',
      p.estimateBasis,
      p.variationSummary,
      if (policy.fertility) p.ovulationBasis,
      'It is an estimate, and never a way to avoid pregnancy.',
    ];
    final body = AppTextStyles.body(
      fontSize: 16,
      height: 1.45,
    ).copyWith(color: context.inkColor);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (change != null) ...[
          AppCard(
            emphasis: CardEmphasis.tinted,
            padding: AppInsets.compactCard,
            child: Text('${change.summary} ${change.because}', style: body),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        for (final line in lines)
          if (line.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: Text(line, style: body),
            ),
        const SizedBox(height: AppSpacing.sm),
        GlassButton(
          label: 'Check your past periods',
          kind: GlassButtonKind.tonal,
          expand: true,
          onPressed: () {
            Navigator.of(context).pop();
            context.go(AppRoutes.calendar);
          },
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.data});

  final CycleTrackerState data;

  @override
  Widget build(BuildContext context) {
    final name = data.preferences.profileName.trim();
    final large = MediaQuery.textScalerOf(context).scale(10) > 13;
    return Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              DateFormat(large ? 'EEE, MMM d' : 'EEEE, MMM d').format(data.today),
              key: const ValueKey('home-date'),
              style: AppTextStyles.heading(
                fontSize: 23,
                letterSpacing: -0.5,
              ).copyWith(color: context.inkColor),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        HeaderIconButton(
          icon: AppIcons.ai,
          semanticLabel: 'Ask the CycleCare assistant',
          onTap: () => context.push(AppRoutes.aiChat),
        ),
        const SizedBox(width: AppSpacing.xs),
        if (name.isEmpty)
          HeaderIconButton(
            icon: AppIcons.settings,
            semanticLabel: 'Settings',
            onTap: () => context.push(AppRoutes.settings),
          )
        else
          HeaderAvatar(
            initial: name,
            diameter: 42,
            semanticLabel: 'Settings',
            onTap: () => context.push(AppRoutes.settings),
          ),
      ],
    );
  }
}
