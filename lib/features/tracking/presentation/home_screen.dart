import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../settings/presentation/web_keeping.dart';
import '../../../core/providers/app_settings_provider.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../widgets/widgets.dart';
import '../../education/application/library_rules.dart' show afterLossProvider;
import '../../health_connect/application/health_connect_controller.dart';
import '../../health_connect/presentation/phone_cards.dart';
import '../../modes/application/conceive_controller.dart';
import '../../modes/domain/conceive_guidance.dart';
import '../../modes/mode_screens.dart' show PregnancyModeView;
import '../../modes/presentation/conceive_dashboard.dart';
import '../../modes/presentation/perimenopause_dashboard.dart';
import '../../pet/presentation/home_companion_card.dart';
import '../../pregnancy/application/postpartum_records_controller.dart';
import '../../pregnancy/presentation/postpartum_view.dart';
import '../../stories/presentation/story_rail.dart';
import '../application/cycle_tracker_controller.dart';
import '../../partner/application/partner_closed.dart';
import '../application/life_stage_provider.dart';
import '../domain/cycle_phase_model.dart';
import '../domain/life_stage.dart';
import 'calendar_day_sheet.dart' show DayPlace;
import 'home_actions.dart';
import 'home_care.dart';
import 'home_cycle_dial.dart';
import 'home_day.dart';
import 'home_insight.dart';
import 'home_logged.dart';
import 'home_my_cycles.dart';
import 'home_next.dart';
import 'home_status.dart';
import 'home_this_cycle.dart';
import 'home_tools.dart';
import 'home_week.dart';
import '../../period_care/period_care.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Home
//
// One screen for every goal. Top to bottom:
//
//   the days, then one sentence with the cycle drawn around it, then a row of
//   round actions. That is what the app is opened for. The first cards of the
//   day show their tops under it.
//
//   Then the day's log, today's care, the tools, and the cycles: what usually
//   comes next, this one, the ones after it, the last ones, and hormones.
//
// Nothing is folded. The page is a lazy list, so what is below the first
// screen is built when it is scrolled to.
//
// The strip, the ring and the log follow one chosen day ([HomeDay]). Every
// estimate goes through [estimatePolicyProvider], and where one is not shown
// the policy's own sentence says why.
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
  await ref.read(healthConnectProvider.notifier).refresh();
  ref.invalidate(cycleTrackerControllerProvider);
  try {
    await ref.read(cycleTrackerControllerProvider.future);
  } catch (_) {
    // Reported by the error branch of the screen.
  }
}

class _PageShell extends StatefulWidget {
  const _PageShell({required this.sections, required this.onRefresh});

  /// The parts of the page, given the side margin that rails run through.
  final List<Widget> Function(double gutter) sections;
  final Future<void> Function() onRefresh;

  /// Wider than this the ring and its actions drift apart.
  static const double _widest = 560;

  @override
  State<_PageShell> createState() => _PageShellState();
}

class _PageShellState extends State<_PageShell> {
  /// Where the rows on the page stand sideways. Not the page's own storage: a
  /// row without a name would find the page's place there as its own, and the
  /// week strip came back months away after a long scroll.
  final _rows = PageStorageBucket();

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: widget.onRefresh,
    child: StatusBarScrim(child: _scroll()),
  );

  Widget _scroll() => LayoutBuilder(
    builder: (context, constraints) {
      final gutter = constraints.maxWidth < AppLayout.narrowWidth
          ? AppSpacing.lg
          : AppSpacing.xl;
      final safe = MediaQuery.paddingOf(context);
      final spare =
          (constraints.maxWidth -
              safe.horizontal -
              gutter * 2 -
              _PageShell._widest) /
          2;
      final side = gutter + (spare > 0 ? spare : 0);
      return ListView(
        key: const PageStorageKey('home'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          side + safe.left,
          safe.top + AppSpacing.sm,
          side + safe.right,
          AppSpacing.xxxl + safe.bottom,
        ),
        children: [
          for (final section in widget.sections(gutter))
            PageStorage(
              key: section.key == null ? null : ValueKey(('row', section.key)),
              bucket: _rows,
              child: section,
            ),
        ],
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
        sections: (_) => const [
          SkeletonShimmer(
            child: Column(
              children: [
                SizedBox(height: AppSpacing.lg),
                ShimmerBlock(height: 72),
                SizedBox(height: AppSpacing.xl),
                ShimmerBlock(width: 300, height: 300, radius: 150),
                SizedBox(height: AppSpacing.xl),
                ShimmerBlock(height: 80),
                SizedBox(height: AppSpacing.lg),
                ShimmerBlock(height: 178),
              ],
            ),
          ),
        ],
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
    sections: (_) => [
      Padding(
        padding: const EdgeInsets.only(top: AppSpacing.huge),
        child: ErrorRetryView(
          noteTitle: 'We could not load your cycle',
          noteMessage:
              'Nothing was lost. Your entries stay on this phone. Pull down '
              'to refresh, or try again.',
          retryLabel: 'Try again',
          onRetry: () => _reloadTracker(ref),
          caption: 'Reference: ${error.runtimeType}',
        ),
      ),
    ],
  );
}

class _HomeBody extends ConsumerStatefulWidget {
  const _HomeBody({required this.data});

  final CycleTrackerState data;

  @override
  ConsumerState<_HomeBody> createState() => _HomeBodyState();
}

class _HomeBodyState extends ConsumerState<_HomeBody> {
  late final HomeDay _day = HomeDay(widget.data.today);

  /// Period starts saved while Home was here, for the ring's tick.
  int _saved = 0;

  @override
  void didUpdateWidget(_HomeBody old) {
    super.didUpdateWidget(old);
    final before = {for (final p in old.data.periods) p.id};
    final started = widget.data.periods.any(
      (p) =>
          !before.contains(p.id) &&
          old.data.periods.every((o) => o.startDate.isBefore(p.startDate)),
    );
    if (started && widget.data.periods.length > old.data.periods.length) {
      _saved++;
    }
    if (old.data.today != widget.data.today || started) {
      // After the frame: the ring listens, and it is being built.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _day.jump(widget.data.today);
      });
    }
  }

  @override
  void dispose() {
    _day.dispose();
    super.dispose();
  }

  CycleTrackerState get data => widget.data;

  static const _gap = SizedBox(height: AppSpacing.xl);

  @override
  Widget build(BuildContext context) {
    final policy = ref.watch(estimatePolicyProvider);
    final afterBirth = ref.watch(postpartumModeProvider);
    final pregnant = policy.stage == LifeStage.pregnant;
    final quiet =
        policy.stage == LifeStage.tryingToConceive &&
        (ref
                .watch(conceiveChoicesProvider)
                .valueOrNull
                ?.isQuietOn(data.today) ??
            false);
    return _PageShell(
      onRefresh: () => _reloadTracker(ref),
      sections: (gutter) => [
        ValueListenableBuilder(
          valueListenable: _day.looking,
          builder: (context, day, _) => _Header(data: data, day: day),
        ),
        const SizedBox(height: AppSpacing.sm),
        HomeWeek(data: data, day: _day, bleed: gutter, quiet: quiet),
        const WebBackupCard(),
        if (pregnant || afterBirth) ...[
          _BackToToday(day: _day, today: data.today),
          _insight(pregnant: pregnant),
          if (pregnant)
            PregnancyModeView(afterHero: _daily(gutter, showFlow: false))
          else
            PostpartumView(afterHero: _daily(gutter, showFlow: false)),
          _gap,
          HomeTools(bleed: gutter),
          _gap,
        ] else
          ..._cycle(context, policy, gutter, quiet: quiet),
        const HomePartnerCard(),
        const CompanionHomeCard(),
      ],
    );
  }

  /// The actions, the day's cards, the log and today's care, for the pages that
  /// lead with something other than the ring.
  Widget _daily(double gutter, {bool showFlow = true}) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _onDay((day) => HomeActions(data: data, day: day)),
      _gap,
      StoryRail(bleed: gutter),
      _gap,
      _log(showFlow: showFlow),
      const StepsCard(gap: AppSpacing.lg),
    ],
  );

  /// The chosen day's log, and with today's, what is still to do today.
  Widget _log({bool showFlow = true}) => _onDay(
    (day) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HomeLogged(data: data, day: day, showFlow: showFlow),
        if (isSameDate(day, data.today)) ...[
          const Padding(
            padding: EdgeInsets.only(top: AppSpacing.md),
            child: PeriodProductsCard(),
          ),
          const HomeCareCard(),
        ],
      ],
    ),
  );

  /// The note of the day. Today's advice is left to the log while the log is
  /// on today, where it sits under the picks that raise it.
  Widget _insight({bool pregnant = false, bool notes = true}) => _onDay(
    (day) => HomeInsight(
      data: data,
      pregnant: pregnant,
      notes: notes,
      showAdvice: !isSameDate(day, data.today),
    ),
  );

  /// A part of the page that is about the chosen day.
  Widget _onDay(Widget Function(DateTime day) build) => ValueListenableBuilder(
    valueListenable: _day.settled,
    builder: (context, day, _) => build(day),
  );

  List<Widget> _cycle(
    BuildContext context,
    EstimatePolicy policy,
    double gutter, {
    required bool quiet,
  }) {
    final settings = ref.watch(appSettingsSyncProvider);
    final conceiving = policy.stage == LifeStage.tryingToConceive;
    final choices = conceiving
        ? ref.watch(conceiveChoicesProvider).valueOrNull
        : null;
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
        ? openPositiveTest(
            periods: data.periods,
            logs: data.logs,
            today: data.today,
            dismissed: choices?.dismissedTest,
          )
        : null;
    if (positive != null) {
      return [
        _BackToToday(day: _day, today: data.today),
        // Today's advice, when the log below is on another day.
        _insight(notes: false),
        ConceiveDashboard(data: data, onHome: true),
        _gap,
        _daily(gutter),
        _gap,
        HomeTools(bleed: gutter),
        _gap,
      ];
    }

    final cycles = policy.stage != LifeStage.postpartum;
    final statusFor = homeStatusFor(ref, quiet: quiet);
    DayCycle? cycleOf(DateTime day) => DayCycle.of(
      data,
      day,
      model,
      policy,
      showOvulation:
          settings.showOvulation && policy.fertility && policy.phases && !quiet,
      phases: phases,
    );
    return [
      const SizedBox(height: AppSpacing.md),
      ValueListenableBuilder(
        valueListenable: _day.looking,
        builder: (context, day, _) {
          final today = isSameDate(day, data.today);
          final cycle = today ? null : cycleOf(day);
          final shown = cycle?.model ?? model;
          return CycleDial(
            status: status,
            model: shown,
            saved: _saved,
            cycle: cycle?.when ?? DialCycle.current,
            selectedDay: cycle?.day,
            showPhases: cycle?.phases ?? phases,
            words: today
                ? null
                : DayWords.of(
                    data,
                    day,
                    statusFor(day),
                    cycle: cycle,
                    cycleDay: DayPlace.of(data, day, policy)?.cycleDay,
                  ),
            onDayChanged: (number) => _day.look(
              number == null || shown == null
                  ? data.today
                  : cycleDayDate(shown, number),
            ),
            onExplain: data.prediction == null
                ? null
                : () => _explain(context, policy),
          );
        },
      ),
      const SizedBox(height: AppSpacing.md),
      _onDay((day) => HomeActions(data: data, day: day, status: status)),
      const SizedBox(height: AppSpacing.lg),
      _insight(),
      if (ref.watch(afterLossProvider)) const _SupportRow(),
      StoryRail(bleed: gutter, title: cycles ? 'For you today' : 'For you'),
      _gap,
      _log(),
      const StepsCard(gap: AppSpacing.lg),
      _gap,
      HomeTools(bleed: gutter),
      _gap,
      if (conceiving) ...[ConceiveDashboard(data: data, onHome: true), _gap],
      if (policy.stage == LifeStage.perimenopause) ...[
        PerimenopauseDashboard(data: data),
        _gap,
      ],
      if (cycles) const HomeNext(),
      if (model != null && phases) ...[
        HomeThisCycle(data: data, prediction: prediction!, model: model),
        _gap,
      ] else if (known && LaterPeriods.has(prediction)) ...[
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: LaterPeriods(prediction: prediction),
        ),
        _gap,
      ],
      if (cycles) ...[
        HomeMyCycles(
          data: data,
          fertility: !quiet,
          // The bar above is the cycle going on.
          running: !(model != null && phases),
        ),
        _gap,
      ],
      if (model != null && phases) ...[
        ValueListenableBuilder(
          valueListenable: _day.looking,
          builder: (context, day, _) {
            final number = calendarDaysBetween(model.cycleStart, day) + 1;
            return HomeHormones(
              model: model,
              // A day of another cycle is not on this picture.
              day: number >= 1 && number <= model.cycleLength
                  ? number
                  : model.cycleDay,
              onDayChanged: (day) => _day.look(cycleDayDate(model, day)),
            );
          },
        ),
        _gap,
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

/// After a loss, the way to help lines and to what the body may need. It asks
/// nothing, and goes once a period is recorded.
class _SupportRow extends StatelessWidget {
  const _SupportRow();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.lg),
    child: AppCard(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: ListRow(
        key: const ValueKey('home-support'),
        title: 'Support, if you want it',
        subtitle: 'People to talk to, and what your body may need',
        leading: const AppSymbol('someone_to_listen', size: 44),
        showDivider: false,
        showChevron: true,
        onTap: () => context.push(AppRoutes.pregnancy),
      ),
    ),
  );
}

/// The way back on pages without the ring, only while another day is chosen.
class _BackToToday extends StatelessWidget {
  const _BackToToday({required this.day, required this.today});

  final HomeDay day;
  final DateTime today;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: day.settled,
    builder: (context, chosen, _) => isSameDate(chosen, today)
        ? const SizedBox(height: AppSpacing.lg)
        : Center(
            child: TextButton(
              onPressed: () => day.jump(today),
              child: const Text('Back to today'),
            ),
          ),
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

class _Header extends ConsumerWidget {
  const _Header({required this.data, required this.day});

  final CycleTrackerState data;
  final DateTime day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = data.preferences.profileName.trim();
    final date = Semantics(
      header: true,
      label: DateFormat.MMMMEEEEd().format(day),
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: Text(
          DateFormat('EEE, MMM d').format(day),
          key: const ValueKey('home-date'),
          style: AppTextStyles.heading(
            fontSize: 25,
            letterSpacing: -0.6,
          ).copyWith(color: context.inkColor),
        ),
      ),
    );
    final buttons = [
      if (ref.watch(partnerClosedProvider) == null) ...[
        HeaderIconButton(
          key: const ValueKey('home-partner'),
          icon: AppIcons.partnerPair,
          semanticLabel: 'Partner',
          onTap: () => context.push(AppRoutes.partner),
        ),
        const SizedBox(width: AppSpacing.xs),
      ],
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
    ];
    // At large text the date needs the whole width.
    if (MediaQuery.textScalerOf(context).scale(10) > 13) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(mainAxisAlignment: MainAxisAlignment.end, children: buttons),
          date,
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: date),
        const SizedBox(width: AppSpacing.md),
        ...buttons,
      ],
    );
  }
}
