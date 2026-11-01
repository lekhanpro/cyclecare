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

part 'home_sections.dart';
part 'home_week.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Home
//
// The redesign's front door, in the order of the approved handoff:
//   greeting -> cycle dial card (SLOT A) -> reference strip + confidence note
//   -> hormone chart card (SLOT B) -> cycle map card (SLOT C) -> check-in ->
//   every phase and window -> week -> care note -> upcoming -> your space ->
//   companion -> privacy line.
//
// One [CyclePhaseModel] is built at the top of the body and passed down, so
// every range on this page agrees with Calendar and Insights.
//
// Forecasts are always framed as estimates, and recorded vs estimated is said
// in words, never by colour alone.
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

/// Safe area, pull to refresh, the width-aware gutter and a content column
/// capped at [AppLayout.maxContentWidth].
class _PageShell extends StatelessWidget {
  const _PageShell({required this.child, required this.onRefresh});

  final Widget child;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final gutter = AppLayout.pageGutterFor(constraints.maxWidth);
          final safe = MediaQuery.paddingOf(context);
          return SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              gutter + safe.left,
              safe.top + AppSpacing.md,
              gutter + safe.right,
              AppSpacing.xxxl + safe.bottom,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppLayout.maxContentWidth,
                ),
                child: child,
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Loading: the page's own silhouette, announced once.
class _LoadingHome extends StatelessWidget {
  const _LoadingHome();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading your cycle',
      liveRegion: true,
      child: ExcludeSemantics(
        child: _PageShell(
          onRefresh: () async {},
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LoadingSkeleton(width: 120, height: 12),
              SizedBox(height: AppSpacing.sm),
              LoadingSkeleton(width: 240, height: 28),
              SizedBox(height: AppSpacing.xl),
              LoadingSkeleton(height: 420, radius: AppRadii.card),
              SizedBox(height: AppSpacing.md),
              LoadingSkeleton(height: 48, radius: AppRadii.compact),
              SizedBox(height: AppSpacing.lg),
              LoadingSkeleton(height: 220, radius: AppRadii.card),
            ],
          ),
        ),
      ),
    );
  }
}

/// Load failure: says nothing was lost and offers the retry.
class _LoadFailure extends ConsumerWidget {
  const _LoadFailure({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _PageShell(
      onRefresh: () => _reloadTracker(ref),
      child: Padding(
        padding: const EdgeInsets.only(top: AppSpacing.huge),
        child: ErrorRetryView(
          noteTitle: 'We could not load your cycle',
          noteMessage: 'Nothing was lost. Your entries stay on this phone. '
              'Pull down to refresh, or try again.',
          retryLabel: 'Try again',
          onRetry: () => _reloadTracker(ref),
          caption: 'Reference: ${error.runtimeType}',
        ),
      ),
    );
  }
}

// ─── Shared text helpers ─────────────────────────────────────────────────────

/// Caption text. The board uses 9-10 px; production floors it at 11.
TextStyle _caption(BuildContext context) =>
    AppTextStyles.body(fontSize: 11, height: 1.4)
        .copyWith(color: context.mutedColor);

/// Secondary copy inside cards.
TextStyle _small(BuildContext context) =>
    AppTextStyles.body(fontSize: 12, height: 1.45)
        .copyWith(color: context.mutedColor);

/// Row and card titles.
TextStyle _strong(BuildContext context, {double size = 13}) =>
    AppTextStyles.body(fontSize: size, height: 1.3, fontWeight: FontWeight.w600)
        .copyWith(color: context.inkColor);

/// "November 5–9" / "October 23–November 4".
String _longRange(DateTime start, DateTime end) {
  final f = DateFormat('MMMM d');
  if (isSameDate(start, end)) return f.format(start);
  if (start.month == end.month) return '${f.format(start)}–${end.day}';
  return '${f.format(start)}–${f.format(end)}';
}

/// "Nov 5–9" / "Dec 31–Jan 4".
String _shortRange(DateTime start, DateTime end) {
  if (isSameDate(start, end)) return shortDate(start);
  if (start.month == end.month) return '${shortDate(start)}–${end.day}';
  return '${shortDate(start)}–${shortDate(end)}';
}

IconData _phaseIcon(CyclePhase phase) => switch (phase) {
      CyclePhase.menstrual => AppIcons.period,
      CyclePhase.follicular => AppIcons.basics,
      CyclePhase.ovulation => AppIcons.ovulation,
      CyclePhase.luteal => AppIcons.luteal,
    };

/// How much history the estimate rests on, in plain words.
String _confidenceCopy(CyclePrediction p) {
  final n = p.cyclesTracked;
  if (n < 2) {
    return 'CycleCare is still learning your cycle. With fewer than two '
        'complete cycles logged, these dates come mostly from the lengths you '
        'entered, so expect them to move as you log.';
  }
  final shortest = p.shortestCycle;
  final longest = p.longestCycle;
  final spread = shortest != null && longest != null && shortest != longest
      ? ' Your cycles have run $shortest to $longest days.'
      : '';
  return 'Based on $n logged cycles, with '
      '${p.confidenceLabel.toLowerCase()} confidence.$spread Dates are '
      'estimates and can shift with stress, travel, illness and sleep.';
}

// ─── Body ────────────────────────────────────────────────────────────────────

class _HomeBody extends ConsumerWidget {
  const _HomeBody({required this.data});

  final CycleTrackerState data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsSyncProvider);
    final prediction = data.prediction;
    final today = dateOnly(DateTime.now());
    final model = CyclePhaseModel.maybeFromPrediction(
      prediction,
      today: today,
      showFertileWindow: settings.showFertileWindow,
      showOvulation: settings.showOvulation,
    );

    var index = 0;
    Widget reveal(Widget child) => Reveal(
          index: (index++).clamp(0, 8),
          offsetY: AppSpacing.md,
          child: child,
        );

    final gap = _longGap(data.periods, today);
    final phase = model?.currentPhase ?? CyclePhase.follicular;

    return _PageShell(
      onRefresh: () => _reloadTracker(ref),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          reveal(_Greeting(data: data)),
          const SizedBox(height: AppSpacing.lg + AppSpacing.xxs),

          // Alerts lead when they apply: long gap outranks late, late
          // outranks irregular.
          if (gap != null) ...[
            reveal(_GapAlert(result: gap, today: today)),
            const SizedBox(height: AppSpacing.lg),
          ] else if (prediction != null && prediction.isLate) ...[
            reveal(_LateAlert(prediction: prediction, today: today)),
            const SizedBox(height: AppSpacing.lg),
          ] else if (prediction != null &&
              prediction.isIrregular &&
              prediction.cyclesTracked >= 3) ...[
            reveal(_ConfidenceNote(
              key: const ValueKey('home-irregular-alert'),
              title: 'Your cycles vary quite a bit',
              text: 'Lengths have ranged from ${prediction.shortestCycle} to '
                  '${prediction.longestCycle} days, so every estimate here is '
                  'wider than usual. Logging each period narrows it.',
            )),
            const SizedBox(height: AppSpacing.lg),
          ],

          if (prediction != null && model != null) ...[
            reveal(_DialCard(
              data: data,
              prediction: prediction,
              model: model,
              dial: _dialSlot(context, prediction, model),
            )),
            const SizedBox(height: AppSpacing.md),
            reveal(_ReferenceStrip(prediction: prediction, model: model)),
            const SizedBox(height: AppSpacing.lg),
            _hormoneSlot(model),
            reveal(_CycleMapCard(
              model: model,
              phaseBar: (selected, onSelected) =>
                  _phaseBarSlot(prediction, model, selected, onSelected),
            )),
            const SizedBox(height: AppSpacing.lg),
          ] else ...[
            reveal(_NoHistoryCard(today: today)),
            const SizedBox(height: AppSpacing.lg),
          ],

          reveal(_CheckInCard(data: data, today: today)),

          if (prediction != null && model != null) ...[
            const SizedBox(height: AppSpacing.xxl),
            reveal(_AllWindowsCard(
              data: data,
              prediction: prediction,
              model: model,
            )),
          ],

          ListSectionLabel(
            label: 'Your week',
            action: TextButton(
              onPressed: () => context.go(AppRoutes.calendar),
              child: const Text('View calendar'),
            ),
          ),
          _HomeWeek(data: data, today: today),
          const SizedBox(height: AppSpacing.xl + 2),
          if (model != null)
            _CareNote(phase: phase, cycleDay: model.cycleDay),

          if (prediction != null && prediction.upcomingCycles.isNotEmpty) ...[
            ListSectionLabel(
              label: 'Looking a little ahead',
              action: TextButton(
                onPressed: () => context.go(AppRoutes.insights),
                child: const Text('Your patterns'),
              ),
            ),
            _UpcomingCard(forecasts: prediction.upcomingCycles, today: today),
          ],

          const ListSectionLabel(label: 'Your space'),
          const _FeatureGrid(),
          const SizedBox(height: AppSpacing.xl),
          const _CompanionSection(),
          const SizedBox(height: AppSpacing.xl),
          const _PrivacyLine(),
        ],
      ),
    );
  }

  // SLOT C: phase bar + tabs. Today this is the existing PhaseTimeline with
  // interim phase tabs; the integrator swaps this one call for the
  // interactive bar, which takes the same selected/onSelected pair.
  Widget _phaseBarSlot(
    CyclePrediction prediction,
    CyclePhaseModel model,
    CyclePhase selected,
    ValueChanged<CyclePhase> onSelected,
  ) {
    final phases = <CyclePhase>[
      CyclePhase.menstrual,
      CyclePhase.follicular,
      if (model.showsOvulation) CyclePhase.ovulation,
      CyclePhase.luteal,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label: model.spokenSummary,
          child: ExcludeSemantics(
            child: PhaseTimeline(
              windows: CycleWindows.fromPrediction(prediction),
              today: model.today,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        SegmentedTabs<CyclePhase>(
          segments: [
            for (final p in phases)
              SegmentOption(value: p, label: p.label, icon: _phaseIcon(p)),
          ],
          value: phases.contains(selected) ? selected : phases.last,
          onChanged: onSelected,
          semanticLabel: 'Explore each phase',
        ),
      ],
    );
  }

  // SLOT A: cycle dial. The integrator swaps this one call for the
  // interactive dial; the card frame around it stays.
  Widget _dialSlot(
    BuildContext context,
    CyclePrediction prediction,
    CyclePhaseModel model,
  ) {
    final phases = PhaseColors.of(context);
    final late = prediction.isLate;
    final days = late ? prediction.daysLate : prediction.daysUntilPeriod;
    final phaseLabel = '${model.currentPhase.label} phase';
    return CycleRing(
      size: 220,
      strokeWidth: 16,
      cycleDay: model.cycleDay,
      cycleLength: model.cycleLength,
      segments: buildCycleSegments(
        cycleLength: model.cycleLength,
        periodLength: model.segments.first.endDay,
        ovulationDay: model.segments[2].startDay,
        colors: phases,
        showFertile: model.fertile != null,
        showOvulation: model.showsOvulation,
      ),
      centerLabel: late ? 'Past the estimate by' : 'Period in about',
      centerValue: days <= 0 ? 'Today' : '$days',
      centerCaption: days <= 0
          ? phaseLabel
          : '${days == 1 ? 'day' : 'days'} · $phaseLabel',
      semanticLabel: '${model.spokenSummary} '
          '${late ? 'Period ${prediction.daysLate} days past the estimate.' : 'Next period estimated in about $days days.'}',
    );
  }

  // SLOT B: hormone chart card. Nothing renders until the chart lands.
  Widget _hormoneSlot(CyclePhaseModel model) => const SizedBox.shrink();
}

// ─── Greeting ────────────────────────────────────────────────────────────────

class _Greeting extends StatelessWidget {
  const _Greeting({required this.data});

  final CycleTrackerState data;

  @override
  Widget build(BuildContext context) {
    final name = data.preferences.profileName.trim();

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                DateFormat('EEEE, MMMM d').format(DateTime.now()),
                style: _small(context),
              ),
              const SizedBox(height: AppSpacing.xs),
              Semantics(
                header: true,
                child: Text(
                  'Your day, at a glance.',
                  style: AppTextStyles.heading(fontSize: 27, letterSpacing: -0.9)
                      .copyWith(color: context.inkColor),
                ),
              ),
            ],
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
            icon: AppIcons.person,
            semanticLabel: 'Your space and settings',
            onTap: () => context.push(AppRoutes.settings),
          )
        else
          HeaderAvatar(
            initial: name,
            diameter: 42,
            semanticLabel: 'Your space and settings',
            onTap: () => context.push(AppRoutes.settings),
          ),
      ],
    );
  }
}

// ─── Shared surfaces ─────────────────────────────────────────────────────────

/// The page's paper card: hairline, soft warm depth, 22 radius.
class _HomeCard extends StatelessWidget {
  const _HomeCard({
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(16, 17, 16, 14),
    this.color,
    this.bordered = true,
    this.radius = AppRadii.card,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final bool bordered;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? context.cardColor,
        borderRadius: BorderRadius.circular(radius),
        border: bordered
            ? Border.all(color: context.lineColor, width: AppStrokes.hairline)
            : null,
        boxShadow: bordered ? AppElevation.low(context.isDark) : null,
      ),
      child: child,
    );
  }
}

/// A card's DM Sans title with an optional trailing element.
class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: AppTextStyles.body(
                fontSize: 16,
                height: 1.3,
                letterSpacing: -0.4,
                fontWeight: FontWeight.w600,
              ).copyWith(color: context.inkColor),
            ),
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: AppSpacing.sm),
          trailing!,
        ],
      ],
    );
  }
}

/// A condition, not an action: icon plus text at touch-target height so it
/// can stand in for a button without shifting the layout.
class _QuietNote extends StatelessWidget {
  const _QuietNote({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: AppLayout.minTouchTarget),
      alignment: Alignment.center,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          ExcludeSemantics(
            child: Icon(icon, size: AppSpacing.lg, color: context.accent.text),
          ),
          const SizedBox(width: AppSpacing.xs),
          Flexible(
            child: Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: _small(context),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Dial card ───────────────────────────────────────────────────────────────

class _DialCard extends ConsumerWidget {
  const _DialCard({
    required this.data,
    required this.prediction,
    required this.model,
    required this.dial,
  });

  final CycleTrackerState data;
  final CyclePrediction prediction;
  final CyclePhaseModel model;
  final Widget dial;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = context.accent;
    final f = DateFormat('MMM d');
    final range =
        '${f.format(model.cycleStart)} — ${f.format(model.cycleEnd)}'.toUpperCase();
    final loggedToday = data.periodFor(model.today) != null;
    final controller = ref.read(cycleTrackerControllerProvider.notifier);

    return _HomeCard(
      padding: const EdgeInsets.fromLTRB(17, 19, 17, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      range,
                      style: AppTextStyles.overline
                          .copyWith(color: context.mutedColor),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Semantics(
                      header: true,
                      child: Text(
                        'Your cycle',
                        style: AppTextStyles.heading(
                          fontSize: 26,
                          letterSpacing: -0.8,
                        ).copyWith(color: context.inkColor),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              _StatusPill(
                label: 'Day ${model.cycleDay} of ${model.cycleLength}',
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Center(child: dial),
          const SizedBox(height: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: context.lineColor)),
            ),
            child: Row(
              children: [
                ExcludeSemantics(
                  child: Icon(AppIcons.calendar, size: 21, color: accent.text),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        prediction.isLate
                            ? 'Period estimate was'
                            : 'Next period estimate',
                        style: _caption(context),
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        _longRange(
                          prediction.nextPeriodStart,
                          prediction.nextPeriodEnd,
                        ),
                        style: _strong(context),
                      ),
                    ],
                  ),
                ),
                HeaderIconButton(
                  icon: AppIcons.help,
                  semanticLabel: 'About this estimate',
                  onTap: () => showAppSheet<void>(
                    context: context,
                    title: 'About this estimate',
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.xl,
                        0,
                        AppSpacing.xl,
                        AppSpacing.xxl,
                      ),
                      child: Text(
                        _confidenceCopy(prediction),
                        style: AppTextStyles.body(fontSize: 14)
                            .copyWith(color: context.inkColor),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  onPressed: () {
                    controller.selectDate(model.today);
                    context.go(AppRoutes.log);
                  },
                  icon: const Icon(AppIcons.plus, size: 18),
                  label: const Text(
                    'Log today',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: loggedToday
                    ? const _QuietNote(
                        icon: AppIcons.check,
                        label: 'Period logged',
                      )
                    : OutlinedButton.icon(
                        onPressed: () async {
                          await controller.logPeriodStart(model.today);
                          if (!context.mounted) return;
                          showAppToast(
                            context,
                            message: 'Period logged for today',
                          );
                        },
                        icon: const Icon(AppIcons.period, size: 18),
                        label: const Text(
                          'Log period',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm + 1,
        vertical: AppSpacing.xs + 2,
      ),
      decoration: BoxDecoration(
        color: context.canvasColor,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: context.lineColor, width: AppStrokes.hairline),
      ),
      child: Text(label, style: _caption(context)),
    );
  }
}

// ─── Reference strip ─────────────────────────────────────────────────────────

/// Average cycle, average period, and how many cycles the estimate rests on.
/// The third figure is a button that opens the confidence explanation; with
/// thin history that explanation is always shown, and the first two figures
/// say they come from the user's settings rather than from measurement.
class _ReferenceStrip extends StatefulWidget {
  const _ReferenceStrip({required this.prediction, required this.model});

  final CyclePrediction prediction;
  final CyclePhaseModel model;

  @override
  State<_ReferenceStrip> createState() => _ReferenceStripState();
}

class _ReferenceStripState extends State<_ReferenceStrip> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.prediction;
    final learning = !widget.model.history.isSufficient;
    final cycles = p.cyclesTracked;
    final motion = Motion.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _RefStat(
                value: '${p.averageCycleLength}',
                unit: 'days',
                label: learning ? 'Cycle, from settings' : 'Average cycle',
              ),
            ),
            Expanded(
              child: _RefStat(
                value: '${p.averagePeriodLength}',
                unit: 'days',
                label: learning ? 'Period, from settings' : 'Average period',
              ),
            ),
            Expanded(
              flex: 1,
              child: Pressable(
                onTap: () => setState(() => _open = !_open),
                semanticLabel: '$cycles ${cycles == 1 ? 'cycle' : 'cycles'} '
                    'behind this estimate',
                semanticHint: _open
                    ? 'Hide the explanation'
                    : 'Show how confident this estimate is',
                excludeChildSemantics: true,
                borderRadius: BorderRadius.circular(AppRadii.compact),
                child: Container(
                  decoration: BoxDecoration(
                    border: Border(
                      left: BorderSide(color: context.lineColor),
                    ),
                  ),
                  child: _RefStat(
                    value: '$cycles',
                    unit: cycles == 1 ? 'cycle' : 'cycles',
                    label: 'Behind this estimate',
                    trailingIcon: AppIcons.help,
                  ),
                ),
              ),
            ),
          ],
        ),
        AnimatedSize(
          duration: motion(AppDurations.normal),
          curve: AppCurves.out,
          alignment: Alignment.topCenter,
          child: _open || learning
              ? Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: _ConfidenceNote(
                    title: learning ? 'Still learning your cycle' : null,
                    text: _confidenceCopy(p),
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

class _RefStat extends StatelessWidget {
  const _RefStat({
    required this.value,
    required this.unit,
    required this.label,
    this.trailingIcon,
  });

  final String value;
  final String unit;
  final String label;
  final IconData? trailingIcon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs + 2,
        vertical: AppSpacing.xs,
      ),
      child: Column(
        children: [
          Text.rich(
            TextSpan(
              text: value,
              style: AppTextStyles.body(
                fontSize: 19,
                height: 1.3,
                letterSpacing: -0.6,
                fontWeight: FontWeight.w600,
              ).copyWith(color: context.inkColor),
              children: [
                TextSpan(text: ' $unit', style: _caption(context)),
              ],
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.xxs),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: _caption(context),
                ),
              ),
              if (trailingIcon != null) ...[
                const SizedBox(width: 3),
                Icon(trailingIcon, size: 12, color: context.mutedColor),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _ConfidenceNote extends StatelessWidget {
  const _ConfidenceNote({super.key, required this.text, this.title});

  final String text;
  final String? title;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(AppRadii.compact + 4),
        border: Border.all(color: context.lineColor, width: AppStrokes.hairline),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: Icon(AppIcons.info, size: 16, color: context.mutedColor),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null) ...[
                  Text(title!, style: _strong(context, size: 12)),
                  const SizedBox(height: AppSpacing.xxs),
                ],
                Text(text, style: _small(context)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── No history ──────────────────────────────────────────────────────────────

/// Nothing logged: no dates are invented. One action starts the model.
class _NoHistoryCard extends ConsumerWidget {
  const _NoHistoryCard({required this.today});

  final DateTime today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _HomeCard(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: EmptyStateView(
        icon: AppIcons.cycle,
        title: 'Let’s find your rhythm.',
        message: 'Add the first day of your last period and CycleCare can '
            'start estimating. Until then there are no dates to show, and '
            'nothing here is a guess.',
        actionLabel: 'Log my period',
        actionIcon: AppIcons.period,
        onAction: () async {
          await ref
              .read(cycleTrackerControllerProvider.notifier)
              .logPeriodStart(today);
          if (!context.mounted) return;
          showAppToast(context, message: 'Period logged for today');
        },
      ),
    );
  }
}
