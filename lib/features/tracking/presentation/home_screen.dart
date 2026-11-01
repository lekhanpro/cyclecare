import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/app_settings_provider.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../widgets/widgets.dart';
import '../../pet/pet_models.dart';
import '../../pet/pet_provider.dart';
import '../application/cycle_tracker_controller.dart';
import '../domain/amenorrhea_result.dart';
import '../domain/cycle_models.dart';
import '../domain/cycle_phase_model.dart';
import '../domain/cycle_windows.dart';
import '../domain/phase_guidance.dart';
import 'home_cycle_explorer.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Home
//
// One question dominates this screen: where am I in my cycle, and when is the
// next period *estimated*? A single hero answers it — phase, ring, one plain
// sentence, one filled button — and nothing else on the page is allowed to
// compete with that block.
//
// Surface hierarchy is deliberately shallow. Exactly one surface is elevated
// (the glass hero); everything below it is a flat, hairline-bordered card or a
// tinted phase card. Six elevated tiles stacked down a page reads as six equal
// priorities, which is the same as none.
//
// Reading order below the hero, in priority order:
//   1. A footnote on the status itself (the PMS window).
//   2. Anything abnormal — a long gap, a late estimate, a wide spread.
//   3. Week context, for moving to another day.
//   4. Today's entry, one tap from empty to recorded.
//   5. Phase guidance.
//   6. Everything else, grouped into one quiet list behind a section label.
//
// Language rules applied throughout: a forecast is always framed as an
// estimate and hedged with "about", never stated as a fact, and status is never
// carried by colour alone — the phase pill, the alerts, and the logged-state
// row each carry an icon and name themselves in text.
// ─────────────────────────────────────────────────────────────────────────────

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(cycleTrackerControllerProvider);

    return Scaffold(
      body: state.when(
        loading: () => const _LoadingHome(),
        error: (error, _) => _LoadFailure(error: error),
        data: (data) => _HomeBody(data: data),
      ),
    );
  }
}

/// Re-reads the tracker for pull-to-refresh and the retry action.
///
/// The failure is swallowed here on purpose: the provider already carries it
/// into [HomeScreen], which renders the error surface. Letting the future throw
/// would additionally surface an unhandled error from a refresh gesture the
/// user has already been answered about.
Future<void> _reloadTracker(WidgetRef ref) async {
  ref.invalidate(cycleTrackerControllerProvider);
  try {
    await ref.read(cycleTrackerControllerProvider.future);
  } catch (_) {
    // Reported by the error branch of the screen.
  }
}

/// Page scaffolding shared by the loaded and failed states: safe area, pull to
/// refresh, a width-aware gutter, and a content column that stops growing at
/// [AppLayout.maxContentWidth] and centres itself on tablets.
class _PageShell extends StatelessWidget {
  const _PageShell({
    required this.child,
    required this.onRefresh,
    this.header,
    this.fillViewport = false,
  });

  final Widget child;
  final Future<void> Function() onRefresh;

  /// Full-bleed content above the gutter-padded body.
  ///
  /// The hero runs edge to edge and under the status bar, so it cannot sit
  /// inside the horizontal gutter or the SafeArea the body needs. Passing it
  /// separately is what lets one scroll view hold both.
  final Widget? header;

  /// Stretches the content to at least one viewport height, so a short
  /// placeholder sits centred rather than pinned under the status bar.
  final bool fillViewport;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      // Top is consumed by the header (or by the body's own padding when there
      // is no header), never by an outer SafeArea — that would leave a strip of
      // page colour above the hero and break the full bleed.
      edgeOffset: header == null ? 0 : MediaQuery.paddingOf(context).top,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final gutter = AppLayout.pageGutterFor(constraints.maxWidth);
          final safe = MediaQuery.paddingOf(context);

          Widget content = Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppLayout.maxContentWidth,
              ),
              child: child,
            ),
          );

          if (fillViewport) {
            content = ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: content,
            );
          }

          final body = Padding(
            padding: fillViewport
                ? EdgeInsets.only(
                    left: gutter + safe.left,
                    right: gutter + safe.right,
                  )
                : EdgeInsets.fromLTRB(
                    gutter + safe.left,
                    header == null ? AppSpacing.md : AppSpacing.lg,
                    gutter + safe.right,
                    AppSpacing.xxxl + safe.bottom,
                  ),
            child: content,
          );

          return SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: header == null
                ? EdgeInsets.only(top: safe.top)
                : EdgeInsets.zero,
            child: header == null
                ? body
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [header!, body],
                  ),
          );
        },
      ),
    );
  }
}

/// Loading, kept calm rather than blank.
///
/// A bare spinner on an empty page reads as a stall. Naming what is happening
/// costs one line and removes the ambiguity, and it gives assistive technology
/// something to announce.
class _LoadingHome extends StatelessWidget {
  const _LoadingHome();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xxl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox.square(
                dimension: AppSpacing.xxl,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  semanticsLabel: 'Loading your cycle',
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                'Getting your cycle ready',
                textAlign: TextAlign.center,
                style: text.labelLarge?.copyWith(color: context.mutedColor),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Load failure, kept actionable.
///
/// The raw exception is never the headline — it is unreadable to the person
/// holding the phone and it buries the one thing they can do about it. The
/// message says what happened and that nothing was lost; the type name and the
/// exception text stay as quiet footnotes for a bug report.
class _LoadFailure extends ConsumerWidget {
  const _LoadFailure({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final detail = error.toString().trim();

    return _PageShell(
      fillViewport: true,
      onRefresh: () => _reloadTracker(ref),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          EmptyState(
            icon: Icons.cloud_off_rounded,
            title: 'We could not load your cycle',
            message: 'Nothing was lost — your entries stay on this device. '
                'Pull down to refresh, or try again.',
            actionLabel: 'Try again',
            onAction: () => _reloadTracker(ref),
          ),
          Text(
            'Reference: ${error.runtimeType}',
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: text.labelSmall?.copyWith(color: context.subtleColor),
          ),
          if (detail.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xxs),
            Text(
              detail,
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: text.labelSmall?.copyWith(color: context.subtleColor),
            ),
          ],
        ],
      ),
    );
  }
}

class _HomeBody extends ConsumerWidget {
  const _HomeBody({required this.data});

  final CycleTrackerState data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phases = PhaseColors.of(context);
    final prediction = data.prediction;
    final settings = ref.watch(appSettingsSyncProvider);
    final today = dateOnly(DateTime.now());
    final phaseModel = CyclePhaseModel.maybeFromPrediction(
      prediction,
      today: today,
      showFertileWindow: settings.showFertileWindow,
      showOvulation: settings.showOvulation,
    );
    final phase = phaseModel?.currentPhase ?? CyclePhase.follicular;
    final swatch = phases.phase(phase);
    final pet = ref.watch(petProvider).valueOrNull;

    return _PageShell(
      onRefresh: () => _reloadTracker(ref),

      // The hero is the page's figure; everything in `child` is ground. That
      // split is deliberate and is the whole reason the screen now has a focal
      // point — see the note on [PhaseHero].
      header: _StatusHero(data: data, phaseModel: phaseModel),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1a — the hero's reference numbers, lifted off the hero itself so
          // that surface says one thing. Also the bridge between the saturated
          // block and the quiet page.
          if (prediction != null && phaseModel != null)
            Reveal(
              offsetY: AppSpacing.md,
              child: _StatRow(
                prediction: prediction,
                model: phaseModel,
              ),
            ),

          // The precise cycle dial and hormone illustration share one
          // presentation-state day. Forecast dates stay anchored to today.
          if (prediction != null && phaseModel != null) ...[
            const SizedBox(height: AppSpacing.lg),
            Reveal(
              index: 1,
              offsetY: AppSpacing.md,
              child: HomeCycleExplorer(
                model: phaseModel,
                prediction: prediction,
              ),
            ),
          ],

          // 1c — every phase window of this cycle at once, with dates. Placed
          // after the explorer so the compact overview and its dated detail
          // remain available alongside the interactive view.
          if (prediction != null && phaseModel != null) ...[
            const SizedBox(height: AppSpacing.lg),
            Reveal(
              index: 2,
              offsetY: AppSpacing.md,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SectionHeader(
                    title: 'Your cycle at a glance',
                    subtitle: 'Estimated from your recent cycles',
                  ),
                  PhaseTimeline(
                    windows: CycleWindows.fromPrediction(prediction),
                    model: phaseModel,
                    today: phaseModel.today,
                  ),
                ],
              ),
            ),
          ],

          // The PMS footnote that used to sit here is gone: the timeline above
          // lists the PMS window with its dates and countdown.

          // 2 — anomalies, only when they apply.
          ..._alerts(ref, prediction),

          // 3 — move to another day.
          Reveal(
            index: 3,
            offsetY: AppSpacing.md,
            child: _WeekSection(data: data),
          ),

          // 4 — today's entry.
          const SizedBox(height: AppSpacing.lg),
          Reveal(
            index: 4,
            offsetY: AppSpacing.md,
            child: _TodaySection(data: data),
          ),

          // A static, honest bridge to the existing companion tab. The
          // current selected pet and bundled artwork are available without
          // adding animation/runtime work here.
          const SizedBox(height: AppSpacing.lg),
          Reveal(
            index: 5,
            offsetY: AppSpacing.md,
            child: _CompanionEntry(pet: pet),
          ),

          // 4b — the next few periods and a pointer into Insights.
          if (prediction != null && prediction.upcomingCycles.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.lg),
            Reveal(
              index: 4,
              offsetY: AppSpacing.md,
              child: _UpcomingPeriods(forecasts: prediction.upcomingCycles),
            ),
          ],
          if (prediction != null) ...[
            const SizedBox(height: AppSpacing.lg),
            Reveal(
              index: 5,
              offsetY: AppSpacing.md,
              child: _InsightTeaser(prediction: prediction),
            ),
          ],

          // 5 — phase guidance.
          const SizedBox(height: AppSpacing.lg),
          Reveal(
            index: 5,
            offsetY: AppSpacing.md,
            child: _GuidanceCard(
              phase: phase,
              swatch: swatch,
              cycleDay: phaseModel?.cycleDay ?? 1,
            ),
          ),

          // 6 — everything else, one grouped list instead of six cards.
          const SizedBox(height: AppSpacing.xxl),
          const Reveal(
            index: 6,
            offsetY: AppSpacing.md,
            child: SectionHeader(
              title: 'Explore',
              subtitle: 'Tools and guidance for the rest of your health',
            ),
          ),
          const Reveal(
            index: 7,
            offsetY: AppSpacing.md,
            child: _ExploreList(),
          ),
        ],
      ),
    );
  }

  /// Alert cards, ordered most-urgent first. Returns an empty list in the
  /// normal case so the home screen stays quiet unless there is something to
  /// say — a dashboard that always shows a warning trains people to ignore it.
  List<Widget> _alerts(WidgetRef ref, CyclePrediction? prediction) {
    final widgets = <Widget>[];
    final gap = _AmenorrheaCheck.evaluate(data.periods);

    if (gap != null) {
      widgets
        ..add(const SizedBox(height: AppSpacing.md))
        ..add(Reveal(
          index: 2,
          offsetY: AppSpacing.md,
          child: _AmenorrheaCard(result: gap),
        ));
    } else if (prediction != null && prediction.isLate) {
      widgets
        ..add(const SizedBox(height: AppSpacing.md))
        ..add(Reveal(
          index: 2,
          offsetY: AppSpacing.md,
          child: InfoBanner(
            icon: Icons.schedule_rounded,
            tone: AppColors.warning,
            title: prediction.daysLate == 1
                ? 'Your period is 1 day past the estimate'
                : 'Your period is ${prediction.daysLate} days past the '
                    'estimate',
            message:
                'Timing shifts with stress, travel, illness, and sleep, and '
                'the estimate is only as good as the cycles behind it. If it '
                'stays off or something feels wrong, a clinician is the right '
                'next step.',
            actionLabel: 'Log it now',
            onAction: () => ref
                .read(cycleTrackerControllerProvider.notifier)
                .logPeriodStart(DateTime.now()),
          ),
        ));
    } else if (prediction != null &&
        prediction.isIrregular &&
        prediction.cyclesTracked >= 3) {
      widgets
        ..add(const SizedBox(height: AppSpacing.md))
        ..add(Reveal(
          index: 2,
          offsetY: AppSpacing.md,
          child: InfoBanner(
            icon: Icons.show_chart_rounded,
            tone: AppColors.info,
            title: 'Your cycles vary quite a bit',
            message: 'Lengths have ranged from ${prediction.shortestCycle} to '
                '${prediction.longestCycle} days, so every estimate here is '
                'wider than usual. Logging each period narrows it.',
          ),
        ));
    }

    return widgets;
  }
}

/// Non-colour phase cue. Paired with the phase name so the pill never relies on
/// its tint to say which phase it is.
IconData _phaseIcon(CyclePhase phase) => switch (phase) {
      CyclePhase.menstrual => Icons.water_drop_rounded,
      CyclePhase.follicular => Icons.eco_rounded,
      CyclePhase.ovulation => Icons.wb_sunny_rounded,
      CyclePhase.luteal => Icons.nights_stay_rounded,
    };

// ─── Greeting ────────────────────────────────────────────────────────────────

class _Greeting extends StatelessWidget {
  const _Greeting({required this.data, this.onHero = false});

  final CycleTrackerState data;

  /// Renders in hero ink instead of page ink.
  final bool onHero;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? 'Good morning'
        : hour < 17
            ? 'Good afternoon'
            : 'Good evening';
    final name = data.preferences.profileName;
    final ink = HeroInk.of(context);

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                greeting,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.labelMedium?.copyWith(
                  color: onHero ? ink.secondary : context.mutedColor,
                ),
              ),
              Text(
                name.isNotEmpty ? name : 'Welcome back',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.titleLarge?.copyWith(
                  letterSpacing: -0.3,
                  color: onHero ? ink.primary : context.inkColor,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        _HeaderAction(
          icon: Icons.auto_awesome_rounded,
          label: 'Ask the CycleCare assistant',
          onHero: onHero,
          onTap: () => context.push(AppRoutes.aiChat),
        ),
        const SizedBox(width: AppSpacing.sm),
        _HeaderAction(
          icon: Icons.settings_rounded,
          label: 'Settings',
          initial: name.isNotEmpty ? name[0].toUpperCase() : null,
          tinted: true,
          onHero: onHero,
          onTap: () => context.push(AppRoutes.settings),
        ),
      ],
    );
  }
}

/// Icon-only header control. Icon-only means the label has to live in
/// semantics, and the box is a full touch target rather than a 42dp square
/// that happens to sit inside one.
class _HeaderAction extends StatelessWidget {
  const _HeaderAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.initial,
    this.tinted = false,
    this.onHero = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// Shown instead of [icon] when the profile has a name.
  final String? initial;

  final bool tinted;

  /// On the hero these become translucent white "scrims" rather than cards —
  /// a white card with a grey hairline looks pasted onto a saturated surface,
  /// while a wash of the surface's own light reads as part of it.
  final bool onHero;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadii.control);
    final ink = HeroInk.of(context);

    final fill = onHero
        ? Colors.white.withOpacity(tinted ? 0.26 : 0.16)
        : tinted
            ? context.accentColor.withOpacity(context.isDark ? 0.22 : 0.14)
            : context.cardColor.withOpacity(context.isDark ? 0.60 : 0.66);

    final border = onHero
        ? Border.all(
            color: Colors.white.withOpacity(0.28),
            width: AppStrokes.hairline,
          )
        : tinted
            ? null
            : Border.all(
                color: context.lineColor,
                width: AppStrokes.hairline,
              );

    final foreground = onHero ? ink.primary : context.accentColor;

    return Pressable(
      onTap: onTap,
      scale: 0.94,
      semanticLabel: label,
      excludeChildSemantics: true,
      borderRadius: radius,
      child: Container(
        width: AppLayout.minTouchTarget,
        height: AppLayout.minTouchTarget,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: fill,
          borderRadius: radius,
          border: border,
        ),
        child: initial == null
            ? Icon(icon, size: AppSpacing.xl, color: foreground)
            : Text(
                initial!,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w900,
                      color: foreground,
                    ),
              ),
      ),
    );
  }
}

// ─── Hero ────────────────────────────────────────────────────────────────────

/// The plain-language status the hero exists to say, split into the sentence
/// the eye reads and the sentence a screen reader hears.
///
/// Every phrasing here is hedged. The app is projecting from a handful of past
/// cycles, so "about" and "estimated" are load-bearing words, not padding.
@immutable
class _CycleStatus {
  const _CycleStatus({
    required this.headline,
    required this.detail,
    required this.spoken,
  });

  factory _CycleStatus.from(CyclePrediction prediction) {
    final date = DateFormat('EEE d MMM').format(prediction.nextPeriodStart);

    if (prediction.isLate) {
      final days = prediction.daysLate;
      final headline = days == 1
          ? 'Your period is a day past the estimate'
          : 'Your period is $days days past the estimate';
      return _CycleStatus(
        headline: headline,
        detail: 'The estimate was $date. Timing shifts for plenty of '
            'everyday reasons.',
        spoken: headline,
      );
    }

    if (prediction.daysUntilPeriod <= 0) {
      const headline = 'Your period is expected today';
      return _CycleStatus(
        headline: headline,
        detail: _basis(prediction, 'Estimated to start today'),
        spoken: headline,
      );
    }

    final days = prediction.daysUntilPeriod;
    final headline = days == 1
        ? 'Period expected in about a day'
        : 'Period expected in about $days days';
    return _CycleStatus(
      headline: headline,
      detail: _basis(prediction, 'Estimated around $date'),
      spoken: headline,
    );
  }

  /// Large, centred, and the loudest text on the screen.
  final String headline;

  /// The hedge: what the estimate is built on, and how much it might move.
  final String detail;

  /// Read instead of [headline] when the hero is announced as one node.
  final String spoken;

  static String _basis(CyclePrediction prediction, String lead) {
    if (prediction.cyclesTracked < 2) {
      return '$lead. CycleCare is still learning your pattern, so expect '
          'this to move.';
    }

    final shortest = prediction.shortestCycle;
    final longest = prediction.longestCycle;
    if (prediction.isIrregular && shortest != null && longest != null) {
      return '$lead. Your recent cycles ran $shortest to $longest days, so '
          'this may shift.';
    }

    return '$lead, based on your recent cycles.';
  }
}

/// One surface, one job: where am I, when is the next period estimated, and
/// what is the single thing to do about it.
class _StatusHero extends ConsumerWidget {
  const _StatusHero({required this.data, required this.phaseModel});

  final CycleTrackerState data;
  final CyclePhaseModel? phaseModel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prediction = data.prediction;
    final phases = PhaseColors.of(context);

    if (prediction == null) {
      // No cycles yet, so no phase to read. Follicular is the neutral default
      // the rest of the screen already falls back to.
      return _HeroSetup(swatch: phases.phase(CyclePhase.follicular));
    }

    final model = phaseModel!;
    final text = Theme.of(context).textTheme;
    final phase = model.currentPhase;
    final swatch = phases.phase(phase);
    final status = _CycleStatus.from(prediction);
    final loggedToday = data.periodFor(model.today) != null;

    // One merged summary for assistive technology. The pill, the ring, the
    // sentence, and the fact row are all facets of the same fact, and reading
    // them as six separate nodes is worse than reading one sentence.
    final dayClause = 'cycle day ${model.cycleDay} of about '
        '${model.cycleLength}';
    final confidenceClause =
        'estimate confidence ${prediction.confidenceLabel.toLowerCase()}';
    final summary = <String>[
      '${phase.label} phase',
      status.spoken,
      dayClause,
      confidenceClause,
    ].join('. ');

    final ink = HeroInk.of(context);

    return PhaseHero(
      swatch: swatch,
      child: Column(
        children: [
          _Greeting(data: data, onHero: true),
          const SizedBox(height: AppSpacing.lg),
          Semantics(
            container: true,
            label: summary,
            child: ExcludeSemantics(
              child: Column(
                children: [
                  _PhasePill(phase: phase, swatch: swatch, onHero: true),
                  const SizedBox(height: AppSpacing.lg),

                  // The ring carries cycle position and, in its middle, the one
                  // number the screen exists to answer: days until the next
                  // period. The old hero put cycle day in the centre and the
                  // countdown in a sentence below, which buried the headline
                  // fact under the reference fact.
                  LayoutBuilder(
                    builder: (context, constraints) {
                      // Smaller than it looks like it should be. At 244 the
                      // hero ran to ~70% of a 844dp viewport and pushed the
                      // whole page below the fold; the ring is the focal point
                      // but it does not need to be the entire first screen.
                      final scale = MediaQuery.textScalerOf(context).scale(1);
                      final ceiling = scale > 1.3 ? 206.0 : 176.0;
                      final size =
                          constraints.maxWidth.clamp(152.0, ceiling).toDouble();

                      return HeroCycleRing(
                        size: size,
                        strokeWidth:
                            (size * 0.055).clamp(10.0, 14.0).toDouble(),
                        cycleDay: prediction.cycleDay,
                        cycleLength: prediction.averageCycleLength,
                        segments: buildCycleSegments(
                          cycleLength: prediction.averageCycleLength,
                          periodLength: prediction.averagePeriodLength,
                          ovulationDay: ovulationDay,
                          colors: phases,
                          showFertile: settings.showFertileWindow,
                          showOvulation: settings.showOvulation,
                        ),
                        child: _HeroCentre(
                          prediction: prediction,
                          size: size,
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    status.detail,
                    textAlign: TextAlign.center,
                    style: text.bodySmall?.copyWith(color: ink.secondary),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          // Exactly one filled action. On a saturated ground the filled button
          // inverts — white surface, phase-coloured label — because a rose
          // button on a rose block has nothing to push against.
          BlurSwap(
            child: KeyedSubtree(
              key: ValueKey(loggedToday),
              child: loggedToday
                  ? _HeroActions(
                      primary: _HeroButton(
                        label: 'Log today',
                        icon: Icons.edit_note_rounded,
                        phase: phase,
                        onPressed: () => context.go(AppRoutes.log),
                      ),
                      secondary: const _QuietNote(
                        icon: Icons.check_circle_rounded,
                        label: 'Period logged for today',
                        onHero: true,
                      ),
                    )
                  : _HeroActions(
                      primary: _HeroButton(
                        label: 'Log period today',
                        icon: Icons.water_drop_rounded,
                        phase: phase,
                        onPressed: () async {
                          await ref
                              .read(cycleTrackerControllerProvider.notifier)
                              .logPeriodStart(DateTime.now());
                          if (!context.mounted) return;
                          showAppToast(
                            context,
                            message: 'Period logged for today',
                          );
                        },
                      ),
                      secondary: _HeroTextButton(
                        label: 'Log symptoms instead',
                        onPressed: () => context.go(AppRoutes.log),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The centre of the hero ring: the countdown, large, with its unit and the
/// cycle-day reference kept small beneath it.
///
/// One number is allowed to be big here. The previous hero had a 70dp cycle-day
/// numeral in the ring *and* a 22dp headline sentence repeating the countdown
/// underneath — two headlines, so neither led.
class _HeroCentre extends StatelessWidget {
  const _HeroCentre({required this.prediction, required this.size});

  final CyclePrediction prediction;
  final double size;

  @override
  Widget build(BuildContext context) {
    final ink = HeroInk.of(context);
    final late = prediction.isLate;
    final days = late ? prediction.daysLate : prediction.daysUntilPeriod;

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          late ? 'DAYS LATE' : 'PERIOD IN',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.3,
            color: ink.secondary,
          ),
        ),
        const SizedBox(height: AppSpacing.xxs),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              days == 0 ? 'Today' : '$days',
              style: TextStyle(
                fontSize: size * 0.33,
                height: 1,
                fontWeight: FontWeight.w900,
                letterSpacing: -2,
                color: ink.primary,
              ),
            ),
          ),
        ),
        if (days != 0) ...[
          const SizedBox(height: AppSpacing.xxs),
          Text(
            days == 1 ? 'day' : 'days',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: ink.secondary,
            ),
          ),
        ],
        // Cycle day deliberately *not* repeated here — it is the first figure
        // in the stat card directly below. The ring centre carries exactly one
        // fact, which is the point of the ring centre.
      ],
    );
  }
}

/// The hero's primary action: a white pill on the saturated ground.
///
/// Inverted rather than filled with the brand colour, which would be a rose
/// button on a rose block. White is the only fill with real contrast against
/// every phase hue, and it keeps the button reading as the one thing to press.
class _HeroButton extends StatelessWidget {
  const _HeroButton({
    required this.label,
    required this.icon,
    required this.phase,
    required this.onPressed,
  });

  final String label;
  final IconData icon;

  /// The phase, not its swatch: the label colour has to be resolved against a
  /// fixed light brightness rather than the ambient one. See [build].
  final CyclePhase phase;

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadii.pill);

    // The button surface is white in *both* themes, so its label must be the
    // light-mode phase tone in both. `swatch.text` is lifted toward white in
    // dark mode — correct on a dark card, but it rendered as pale pink on
    // white here and failed contrast. Resolving the swatch against a fixed
    // light brightness keeps the label dark enough to read.
    final label0 =
        const PhaseColors.forBrightness(Brightness.light).phase(phase).text;

    return Pressable(
      onTap: onPressed,
      scale: 0.97,
      borderRadius: radius,
      semanticLabel: label,
      excludeChildSemantics: true,
      child: Container(
        width: double.infinity,
        height: AppLayout.buttonHeight,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: radius,
          boxShadow: AppElevation.low(false),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: AppSpacing.xl, color: label0),
            const SizedBox(width: AppSpacing.sm),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w900,
                      color: label0,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The hero's secondary action. A plain text button, but in hero ink — the
/// themed TextButton uses the brand colour, which disappears on this surface.
class _HeroTextButton extends StatelessWidget {
  const _HeroTextButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final ink = HeroInk.of(context);

    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: ink.primary,
        overlayColor: Colors.white,
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: ink.secondary,
            ),
      ),
    );
  }
}

/// Stacks the single primary action above its secondary, so the hierarchy is
/// vertical rather than two equal buttons fighting across a row.
class _HeroActions extends StatelessWidget {
  const _HeroActions({required this.primary, required this.secondary});

  final Widget primary;
  final Widget secondary;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        primary,
        const SizedBox(height: AppSpacing.xs),
        secondary,
      ],
    );
  }
}

/// First run: no cycles yet, so no ring and no estimate to dress up.
class _HeroSetup extends ConsumerWidget {
  const _HeroSetup({required this.swatch});

  final PhaseSwatch swatch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final ink = HeroInk.of(context);

    // Still the hero surface on first run. Falling back to a plain card here
    // would mean the app's strongest visual moment only appears once there is
    // data, so a new user's first impression would be the weakest version of
    // the screen.
    return PhaseHero(
      swatch: swatch,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.xxl,
        AppSpacing.xl,
        AppSpacing.xxl,
      ),
      child: Column(
        children: [
          Icon(Icons.favorite_rounded, size: 40, color: ink.secondary),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Let\'s set up your cycle',
            textAlign: TextAlign.center,
            style: text.headlineSmall?.copyWith(
              letterSpacing: -0.4,
              color: ink.primary,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Add the first day of your last period and CycleCare can start '
            'estimating from there.',
            textAlign: TextAlign.center,
            style: text.bodySmall?.copyWith(color: ink.secondary),
          ),
          const SizedBox(height: AppSpacing.xl),
          _HeroButton(
            label: 'Log my period',
            icon: Icons.water_drop_rounded,
            phase: CyclePhase.follicular,
            onPressed: () => ref
                .read(cycleTrackerControllerProvider.notifier)
                .logPeriodStart(DateTime.now()),
          ),
        ],
      ),
    );
  }
}

class _PhasePill extends StatelessWidget {
  const _PhasePill({
    required this.phase,
    required this.swatch,
    this.onHero = false,
  });

  final CyclePhase phase;
  final PhaseSwatch swatch;

  /// On the hero the pill is a translucent white scrim. Its usual phase tint
  /// would be the same hue as the surface behind it, so it would vanish.
  final bool onHero;

  @override
  Widget build(BuildContext context) {
    final ink = HeroInk.of(context);
    final foreground = onHero ? ink.primary : swatch.text;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: onHero
            ? Colors.white.withOpacity(0.18)
            : swatch.fill.withOpacity(context.isDark ? 0.26 : 0.15),
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(
          color: onHero ? Colors.white.withOpacity(0.30) : swatch.border,
          width: AppStrokes.hairline,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_phaseIcon(phase), size: AppSpacing.lg, color: foreground),
          const SizedBox(width: AppSpacing.sm),
          Flexible(
            child: Text(
              '${phase.label} phase',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                    color: foreground,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Supporting numbers, set as running text rather than columns of numerals.
///
/// The hero already has one large number in the ring and one large sentence
/// under it; a row of three more bold figures competes with both. Wrapped text
/// keeps them available without promoting them, and survives 200% scale on a
/// 320dp screen where a three-across row does not.
/// The three reference numbers, as a card under the hero rather than a line
/// inside it.
///
/// They used to be wrapped running text in the hero's bottom third. Two things
/// were wrong with that: it added ~90dp to a surface that was already running
/// to 70% of the viewport, and it put reference data on the same surface as the
/// headline fact, so the hero was saying four things instead of one.
///
/// As a card they also do a second job — they are the first thing below the
/// hero, so they bridge the saturated block and the quiet page instead of
/// leaving the fold to a bare footnote.
class _StatRow extends StatelessWidget {
  const _StatRow({required this.prediction});

  final CyclePrediction prediction;

  @override
  Widget build(BuildContext context) {
    final cycles = prediction.cyclesTracked;

    return AppCard(
      emphasis: CardEmphasis.raised,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.lg,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _Stat(
              label: 'Cycle day',
              value: '${prediction.cycleDay}',
              unit: 'of ${prediction.averageCycleLength}',
            ),
          ),
          const _StatDivider(),
          Expanded(
            child: _Stat(
              label: 'Typical cycle',
              value: '${prediction.averageCycleLength}',
              unit: 'days',
            ),
          ),
          const _StatDivider(),
          Expanded(
            child: _Stat(
              label: 'Confidence',
              value: prediction.confidenceLabel,
              unit: cycles == 1 ? '1 cycle' : '$cycles cycles',
              compact: true,
            ),
          ),
        ],
      ),
    );
  }
}

/// One figure in [_StatRow]: label above, number large, unit beneath.
class _Stat extends StatelessWidget {
  const _Stat({
    required this.label,
    required this.value,
    required this.unit,
    this.compact = false,
  });

  final String label;
  final String value;
  final String unit;

  /// Word values ('Moderate') need a smaller size than numerals to survive a
  /// third of a 360dp screen.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: '$label: $value $unit',
      child: ExcludeSemantics(
        child: Column(
          children: [
            Text(
              label.toUpperCase(),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.7,
                color: context.mutedColor,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: TextStyle(
                  fontSize: compact ? 19 : 26,
                  height: 1.05,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.6,
                  color: context.inkColor,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              unit,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: context.subtleColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatDivider extends StatelessWidget {
  const _StatDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: AppStrokes.hairline,
      height: 42,
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      color: context.lineColor,
    );
  }
}

/// Quiet centred icon-plus-text row. Used for confirmations and footnotes —
/// anything that states a condition rather than offering an action.
///
/// Not a disabled button: a greyed-out control invites taps that do nothing,
/// while a row that names its state does not. Sized to the minimum touch target
/// so swapping it in for a button does not shift the layout underneath.
class _QuietNote extends StatelessWidget {
  const _QuietNote({
    required this.icon,
    required this.label,
    this.onHero = false,
  });

  final IconData icon;
  final String label;

  /// On the hero, both icon and text take hero ink. A semantic tone (the green
  /// success tick) is dropped there — it reads as dirt on a saturated ground,
  /// and the icon shape already carries the meaning.
  final bool onHero;

  @override
  Widget build(BuildContext context) {
    final ink = HeroInk.of(context);

    return Container(
      constraints: const BoxConstraints(minHeight: AppLayout.minTouchTarget),
      alignment: Alignment.center,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          ExcludeSemantics(
            child: Icon(
              icon,
              size: AppSpacing.lg,
              color: onHero ? ink.primary : context.mutedColor,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Flexible(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: onHero ? ink.secondary : context.mutedColor,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}


// ─── Week ────────────────────────────────────────────────────────────────────

class _WeekSection extends ConsumerWidget {
  const _WeekSection({required this.data});

  final CycleTrackerState data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(cycleTrackerControllerProvider.notifier);

    return AppCard(
      emphasis: CardEmphasis.raised,
      padding: AppInsets.compactCard,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  DateFormat('MMMM yyyy').format(data.selectedDate),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: context.inkColor,
                      ),
                ),
              ),
              // Loose-flex plus an end-aligned box: the link keeps half the row
              // as its ceiling so a long label ellipsises instead of pushing
              // the month off-screen at large text, but it still sits flush
              // with the trailing edge instead of floating mid-row.
              Flexible(
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: _QuietLink(
                    label: 'Full calendar',
                    semanticLabel: 'Open the full calendar',
                    onTap: () => context.go(AppRoutes.calendar),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          WeekStrip(
            selectedDate: data.selectedDate,
            statusFor: data.statusFor,
            hasLogFor: data.hasLogFor,
            onSelected: controller.selectDate,
          ),
        ],
      ),
    );
  }
}

/// Text-plus-chevron secondary action. Visually quiet, but still a full-height
/// touch target and still labelled for assistive technology.
class _QuietLink extends StatelessWidget {
  const _QuietLink({
    required this.label,
    required this.onTap,
    this.semanticLabel,
  });

  final String label;
  final VoidCallback onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadii.compact);

    return Pressable(
      onTap: onTap,
      scale: 0.94,
      semanticLabel: semanticLabel ?? label,
      excludeChildSemantics: true,
      borderRadius: radius,
      minimumSize: const Size(0, AppLayout.minTouchTarget),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: context.accentColor,
                    ),
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: AppSpacing.lg,
              color: context.accentColor,
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Today ───────────────────────────────────────────────────────────────────

class _TodaySection extends ConsumerWidget {
  const _TodaySection({required this.data});

  final CycleTrackerState data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final today = dateOnly(DateTime.now());
    final log = data.logFor(today);
    final controller = ref.read(cycleTrackerControllerProvider.notifier);

    return AppCard(
      emphasis: CardEmphasis.raised,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      log == null ? 'How are you today?' : 'Today\'s log',
                      style: text.titleMedium?.copyWith(
                        fontWeight: FontWeight.w900,
                        color: context.inkColor,
                      ),
                    ),
                    Text(
                      DateFormat('EEEE d MMMM').format(today),
                      style:
                          text.labelSmall?.copyWith(color: context.mutedColor),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: _QuietLink(
                    label: log == null ? 'Add' : 'Edit',
                    semanticLabel: log == null
                        ? 'Add a full log for today'
                        : 'Edit today\'s log',
                    onTap: () {
                      controller.selectDate(today);
                      context.go(AppRoutes.log);
                    },
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (log == null)
            _QuickMoodRow(
              onPick: (mood) async {
                await controller.saveLog(DailyLog(date: today, mood: mood));
                if (!context.mounted) return;
                showAppToast(context, message: 'Logged $mood for today');
              },
            )
          else
            _LoggedChips(log: log),
        ],
      ),
    );
  }
}

/// One-tap mood entry.
///
/// The fastest possible path from opening the app to having logged something.
/// Most days a user has thirty seconds, not three minutes, and a tracker that
/// demands the full form gets abandoned.
///
/// Laid out as a [Wrap] rather than a six-across row: six fixed columns fit a
/// 360dp screen at default text and nothing else.
class _QuickMoodRow extends StatelessWidget {
  const _QuickMoodRow({required this.onPick});

  final ValueChanged<String> onPick;

  static const _moods = <({IconData icon, String label})>[
    (icon: AppIcons.moodHappy, label: 'Happy'),
    (icon: AppIcons.moodCalm, label: 'Calm'),
    (icon: AppIcons.moodFocused, label: 'Focused'),
    (icon: AppIcons.moodIrritable, label: 'Irritable'),
    (icon: AppIcons.moodSad, label: 'Sad'),
    (icon: AppIcons.moodAnxious, label: 'Anxious'),
  ];

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.md,
      runSpacing: AppSpacing.md,
      children: [
        for (final mood in _moods)
          _MoodButton(
            icon: mood.icon,
            label: mood.label,
            onTap: () => onPick(mood.label),
          ),
      ],
    );
  }
}

class _MoodButton extends StatelessWidget {
  const _MoodButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Pressable(
      onTap: onTap,
      scale: 0.9,
      semanticLabel: label,
      semanticHint: 'Log this mood for today',
      excludeChildSemantics: true,
      borderRadius: BorderRadius.circular(AppRadii.control),
      minimumSize: Size.zero,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: AppLayout.minTouchTarget,
            height: AppLayout.minTouchTarget,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: context.accentColor.withOpacity(
                context.isDark ? 0.18 : 0.08,
              ),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 24, color: context.accentColor),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            label,
            style: text.labelSmall?.copyWith(color: context.mutedColor),
          ),
        ],
      ),
    );
  }
}

class _LoggedChips extends StatelessWidget {
  const _LoggedChips({required this.log});

  final DailyLog log;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final items = <String>[
      if (log.flow != null && log.flow != FlowIntensity.none)
        '${log.flow!.label} flow',
      if (log.mood != null && log.mood!.isNotEmpty) log.mood!,
      ...log.symptoms,
      if ((log.painLevel ?? 0) > 0) 'Pain ${log.painLevel}/10',
      if ((log.waterMl ?? 0) > 0) '${log.waterMl} ml',
      if (log.sleepHours != null) '${log.sleepHours}h sleep',
    ];

    if (items.isEmpty) {
      return Text(
        'Logged, but nothing recorded yet.',
        style: text.bodySmall?.copyWith(color: context.mutedColor),
      );
    }

    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        for (final item in items)
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xs,
            ),
            decoration: BoxDecoration(
              color: context.accentColor.withOpacity(
                context.isDark ? 0.20 : 0.10,
              ),
              borderRadius: BorderRadius.circular(AppRadii.pill),
            ),
            child: Text(
              item,
              style: text.labelMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: context.isDark ? context.inkColor : context.accentColor,
              ),
            ),
          ),
      ],
    );
  }
}

// ─── Phase guidance ──────────────────────────────────────────────────────────

/// Phase guidance on a phase-tinted surface.
///
/// A [PhaseCard] rather than a second white card: the tint plus the leading
/// marker tie the tip to the phase named in the hero, and it keeps the page
/// from becoming a stack of identical rectangles. The emoji sits directly on the
/// tint — wrapping it in its own tinted tile would be a tint inside a tint for
/// one semantic unit.
class _GuidanceCard extends StatelessWidget {
  const _GuidanceCard({
    required this.phase,
    required this.swatch,
    required this.cycleDay,
  });

  final CyclePhase phase;
  final PhaseSwatch swatch;
  final int cycleDay;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    // Keyed off the cycle day so the tip rotates daily but stays stable within
    // a day — a card that changes on every rebuild is unreadable.
    final tip = PhaseGuidance.tipFor(phase, day: cycleDay);

    return PhaseCard(
      swatch: swatch,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: Icon(tip.icon, size: 24, color: swatch.text),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tip.title,
                      style: text.titleSmall?.copyWith(
                        fontWeight: FontWeight.w900,
                        color: context.inkColor,
                      ),
                    ),
                    Text(
                      '${phase.label} phase',
                      style: text.labelSmall?.copyWith(color: swatch.text),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            tip.body,
            style: text.bodySmall?.copyWith(
              color: context.isDark
                  ? context.inkColor.withOpacity(0.84)
                  : context.mutedColor,
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Explore ─────────────────────────────────────────────────────────────────

/// The remaining destinations, as one grouped list on a single quiet surface.
///
/// Six individually elevated tiles read as six competing priorities and stack
/// six shadows down the page. One outlined card with hairline-separated rows
/// says the same thing at a fraction of the visual cost, and it is the shape
/// people already know from platform settings lists.
///
/// One column at every width by choice: the rows carry two lines of text, and a
/// 2- or 3-across grid of them is the first thing to collapse at 200% text
/// scale. The page is width-capped for tablets instead.
class _ExploreList extends StatelessWidget {
  const _ExploreList();

  static const double _iconSize = AppSpacing.huge;
  static const double _textInset = AppSpacing.lg + _iconSize + AppSpacing.md;

  @override
  Widget build(BuildContext context) {
    const items =
        <({IconData icon, String title, String subtitle, String route})>[
      (
        icon: AppIcons.pill,
        title: 'Birth control',
        subtitle: 'Daily check-ins and streaks',
        route: AppRoutes.birthControl,
      ),
      (
        icon: AppIcons.pregnancy,
        title: 'Pregnancy',
        subtitle: 'Week by week and kick counter',
        route: AppRoutes.pregnancy,
      ),
      (
        icon: AppIcons.conditions,
        title: 'Health conditions',
        subtitle: 'PCOS, endometriosis, PMDD',
        route: AppRoutes.health,
      ),
      (
        icon: AppIcons.library,
        title: 'Learn',
        subtitle: 'Evidence-based articles',
        route: AppRoutes.education,
      ),
      (
        icon: AppIcons.reminders,
        title: 'Reminders',
        subtitle: 'Periods, pills, check-ins',
        route: AppRoutes.reminders,
      ),
      (
        icon: AppIcons.partnerPair,
        title: 'Share with partner',
        subtitle: 'Read-only cycle summary',
        route: AppRoutes.partner,
      ),
    ];

    final radius = BorderRadius.circular(AppRadii.card);

    return AppCard(
      emphasis: CardEmphasis.outlined,
      padding: EdgeInsets.zero,
      borderRadius: radius,
      child: ClipRRect(
        borderRadius: radius,
        child: Column(
          children: [
            for (var index = 0; index < items.length; index++) ...[
              if (index > 0)
                Divider(
                  height: AppStrokes.hairline,
                  thickness: AppStrokes.hairline,
                  indent: _textInset,
                  endIndent: AppSpacing.lg,
                  color: context.lineColor,
                ),
              _ExploreRow(
                icon: items[index].icon,
                title: items[index].title,
                subtitle: items[index].subtitle,
                iconSize: _iconSize,
                onTap: () => context.push(items[index].route),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ExploreRow extends StatelessWidget {
  const _ExploreRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.iconSize,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final double iconSize;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Pressable(
      onTap: onTap,
      scale: 0.99,
      semanticLabel: title,
      semanticHint: subtitle,
      excludeChildSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        child: Row(
          children: [
            Container(
              width: iconSize,
              height: iconSize,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: context.accentColor.withOpacity(
                  context.isDark ? 0.20 : 0.10,
                ),
                borderRadius: BorderRadius.circular(AppRadii.compact),
              ),
              child: Icon(
                icon,
                size: iconSize * 0.5,
                color: context.accentColor,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: text.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: context.inkColor,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: text.labelSmall?.copyWith(color: context.mutedColor),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Icon(
              Icons.chevron_right_rounded,
              size: AppSpacing.xl,
              color: context.subtleColor,
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Long-gap detection ──────────────────────────────────────────────────────

/// Flags an unusually long gap since the last recorded period.
///
/// Deliberately conservative: nothing is shown before 46 days, because a single
/// long cycle is common and a tracker that cries wolf about it is worse than
/// useless. The copy never names a condition — that is a clinician's call, and
/// the app's job is to prompt the visit, not pre-empt it.
class _AmenorrheaCheck {
  static AmenorrheaResult? evaluate(List<CycleEvent> periods) {
    if (periods.isEmpty) return null;

    final sorted = List<CycleEvent>.from(periods)
      ..sort((a, b) => b.startDate.compareTo(a.startDate));
    final daysSince = dateOnly(DateTime.now())
        .difference(dateOnly(sorted.first.startDate))
        .inDays;

    if (daysSince <= 45) return null;

    final severity = daysSince >= 180
        ? AmenorrheaSeverity.severe
        : daysSince >= 90
            ? AmenorrheaSeverity.moderate
            : AmenorrheaSeverity.mild;

    return AmenorrheaResult(
      severity: severity,
      daysSinceLastPeriod: daysSince,
      lastPeriodDate: sorted.first.startDate,
      description:
          '$daysSince days since your last logged period. ${severity.description}.',
      recommendations: const [
        'Check whether any periods are missing from your log',
        'Note recent changes in stress, weight, travel, or medication',
        'Consider talking to a healthcare provider',
      ],
    );
  }
}

class _AmenorrheaCard extends StatelessWidget {
  const _AmenorrheaCard({required this.result});

  final AmenorrheaResult result;

  @override
  Widget build(BuildContext context) {
    final tone = switch (result.severity) {
      AmenorrheaSeverity.none => AppColors.success,
      AmenorrheaSeverity.mild => AppColors.warning,
      AmenorrheaSeverity.moderate => const Color(0xFFF4732A),
      AmenorrheaSeverity.severe => AppColors.error,
    };

    return InfoBanner(
      icon: Icons.event_busy_rounded,
      tone: tone,
      title: result.severity.displayName,
      message: '${result.description}\n\n'
          'This is an observation from your logs, not a diagnosis.',
    );
  }
}


// ─── Upcoming periods ────────────────────────────────────────────────────────

/// The next few estimated periods, for planning travel and events.
///
/// Capped at what the predictor projects (three). Each later estimate inherits
/// the error of the one before, so the copy says "about" and the rows fade.
class _UpcomingPeriods extends StatelessWidget {
  const _UpcomingPeriods({required this.forecasts});

  final List<CycleForecast> forecasts;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final swatch = PhaseColors.of(context).predicted;
    final today = dateOnly(DateTime.now());
    final f = DateFormat('EEE d MMM');

    return AppCard(
      emphasis: CardEmphasis.raised,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Upcoming periods',
              style: text.titleMedium?.copyWith(
                fontWeight: FontWeight.w900,
                color: context.inkColor,
              )),
          Text('Estimates get less certain the further ahead they are',
              style: text.labelSmall?.copyWith(color: context.mutedColor)),
          const SizedBox(height: AppSpacing.md),
          for (var i = 0; i < forecasts.length; i++) ...[
            if (i > 0) Divider(height: 1, color: context.lineColor),
            Opacity(
              opacity: 1 - i * 0.18,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                child: Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: swatch.surface,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(AppIcons.period, size: 16, color: swatch.text),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Text(
                        '${f.format(forecasts[i].periodStart)} – '
                        '${DateFormat('d MMM').format(forecasts[i].periodEnd)}',
                        style: text.bodyMedium?.copyWith(
                          color: context.inkColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      'in about ${forecasts[i].periodStart.difference(today).inDays} days',
                      style: text.labelSmall?.copyWith(color: context.mutedColor),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ─── Insight teaser ──────────────────────────────────────────────────────────

/// One line of pattern, with the way into the full Insights screen.
class _InsightTeaser extends ConsumerWidget {
  const _InsightTeaser({required this.prediction});

  final CyclePrediction prediction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final streak = ref.watch(cycleAnalyticsProvider)?.loggingStreak() ?? 0;
    final spread = prediction.cycleLengthVariation;
    final regularity = prediction.cyclesTracked < 3
        ? 'Log a few more cycles to see how regular yours are.'
        : spread < 2
            ? 'Your cycles have been steady, within about '
                '${spread.toStringAsFixed(1)} days of each other.'
            : 'Your cycle length has varied by about '
                '${spread.toStringAsFixed(1)} days.';

    return AppCard(
      emphasis: CardEmphasis.raised,
      onTap: () => context.go(AppRoutes.insights),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: context.accentColor.withOpacity(context.isDark ? 0.2 : 0.1),
              borderRadius: BorderRadius.circular(AppRadii.compact),
            ),
            child: Icon(AppIcons.insights, color: context.accentColor),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(regularity,
                    style: text.bodyMedium?.copyWith(color: context.inkColor)),
                if (streak > 1) ...[
                  const SizedBox(height: AppSpacing.xxs),
                  Text('$streak days logged in a row',
                      style:
                          text.labelSmall?.copyWith(color: context.mutedColor)),
                ],
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: context.subtleColor),
        ],
      ),
    );
  }
}
