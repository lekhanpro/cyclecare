import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_settings_provider.dart';
import '../../../core/providers/today_provider.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/units.dart';
import '../../../core/utils/calendar_day.dart';
import '../../../widgets/widgets.dart';
import '../../education/application/library_rules.dart' show afterLossProvider;
import '../../patterns/domain/pattern_finder.dart' show PatternRules;
import '../../patterns/patterns.dart';
import '../application/cycle_review_providers.dart';
import '../application/cycle_tracker_controller.dart';
import '../application/insights_controller.dart';
import '../application/life_stage_provider.dart';
import '../application/log_preferences_controller.dart';
import '../domain/cycle_models.dart' show DailyLog;
import '../domain/cycle_prediction_service.dart' show PredictionContext;
import '../domain/cycle_glance.dart';
import '../domain/insights_extras.dart';
import '../domain/insights_summary.dart';
import '../domain/life_stage.dart';
import 'calendar_screen.dart' show calendarEditRequestProvider;
import 'calendar_tone_chip.dart';
import 'cycle_review_screen.dart';
import 'insights_cycles.dart';
import 'insights_patterns.dart';
import 'insights_section.dart';
import 'open_log.dart';
import 'period_import_screen.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Insights
//
// One finding in words, how long cycles and periods usually are, and the two
// pages worth taking away. Then the cycles they came from, and everything that
// can be counted: how regular they are, how close estimates came, what symptoms
// come when, sleep and mood across the cycle, temperature, pain.
//
// Nothing is folded. A row of names stays on top and jumps to each part; the
// name of the part on screen is marked in it as the page scrolls.
//
// A section appears once there is enough for it to say something. What is
// still missing is named once, at the end, with a way to add it, instead of a
// page of empty cards.
//
// The counting is in domain/insights_summary.dart. These widgets only say it.
//
// Three rows open the pages of features/patterns: comparing cycles right under
// the cycles, what goes together after the symptoms, sleep and mood it is made
// from, and the year as a story at the end. They work out their line only
// while they are near the screen.
// ─────────────────────────────────────────────────────────────────────────────

/// A piece of the page. Built only when it is near the screen.
class _Block {
  const _Block(this.child, {this.name, this.tight = false});

  final Widget child;

  /// Starts a part of the page with this name in the row on top.
  final String? name;

  /// Belongs to the block above, so it sits closer.
  final bool tight;
}

class InsightsScreen extends ConsumerStatefulWidget {
  const InsightsScreen({super.key});

  @override
  ConsumerState<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends ConsumerState<InsightsScreen> {
  /// What was last shown. The tab stays alive in the background, where nothing
  /// is worked out again until someone looks.
  AsyncValue<InsightsSummary> _shown = const AsyncLoading();

  final _scroll = ScrollController();
  final _list = GlobalKey();
  List<_Block> _blocks = const [];

  /// The part of the page on screen, by name.
  final _part = ValueNotifier<String?>(null);

  /// Set while a tap is taking the page somewhere, so the row does not run
  /// through every part on the way.
  bool _jumping = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_look);
  }

  @override
  void dispose() {
    _scroll.dispose();
    _part.dispose();
    super.dispose();
  }

  // ── Parts of the page ─────────────────────────────────────────────────────

  /// Height of the bars over the top of the list.
  double _top = 0;

  RenderSliverMultiBoxAdaptor? get _sliver =>
      switch (_list.currentContext?.findRenderObject()) {
        final RenderSliverMultiBoxAdaptor list => list,
        _ => null,
      };

  /// Where block [index] starts, or null while it is not built.
  double? _offsetOf(int index) {
    final list = _sliver;
    if (list == null) return null;
    for (
      var child = list.firstChild;
      child != null;
      child = list.childAfter(child)
    ) {
      if (list.indexOf(child) == index) {
        return list.constraints.precedingScrollExtent +
            list.childScrollOffset(child)! -
            _top;
      }
    }
    return null;
  }

  void _look() {
    if (_jumping || !mounted) return;
    final list = _sliver;
    if (list == null) return;
    // A part counts as on screen once its title is in the upper third.
    final line = _scroll.offset + _scroll.position.viewportDimension / 3 - _top;
    var last = -1;
    for (
      var child = list.firstChild;
      child != null;
      child = list.childAfter(child)
    ) {
      final offset =
          list.constraints.precedingScrollExtent +
          list.childScrollOffset(child)! -
          _top;
      if (offset > line && last >= 0) break;
      last = list.indexOf(child);
      if (offset > line) break;
    }
    String? part;
    for (var i = 0; i <= last && i < _blocks.length; i++) {
      part = _blocks[i].name ?? part;
    }
    _part.value = part;
  }

  /// Takes the page to the part called [name]. Parts far away are not built
  /// yet, so the page walks towards them first.
  Future<void> _jumpTo(String name) async {
    final index = _blocks.indexWhere((block) => block.name == name);
    if (index < 0 || !_scroll.hasClients) return;
    _jumping = true;
    _part.value = name;
    for (var tries = 0; tries < 60 && mounted; tries++) {
      final position = _scroll.position;
      final offset = _offsetOf(index);
      if (offset != null) {
        final to = offset.clamp(0.0, position.maxScrollExtent);
        Motion.of(context).reduced
            ? _scroll.jumpTo(to)
            : await _scroll.animateTo(
                to,
                duration: AppDurations.normal,
                curve: AppCurves.out,
              );
        break;
      }
      final list = _sliver;
      final first = list?.firstChild;
      if (list == null || first == null) break;
      final step = position.viewportDimension * 0.8;
      _scroll.jumpTo(
        (position.pixels + (index < list.indexOf(first) ? -step : step)).clamp(
          0.0,
          position.maxScrollExtent,
        ),
      );
      await WidgetsBinding.instance.endOfFrame;
    }
    _jumping = false;
  }

  @override
  Widget build(BuildContext context) {
    if (TickerMode.valuesOf(context).enabled) {
      _shown = ref.watch(insightsProvider);
    }
    final summary = _shown.valueOrNull;
    _blocks = summary == null
        ? const []
        : ref.watch(afterLossProvider)
        ? _afterLoss(context, summary)
        : summary.cycles.isEmpty
        ? [const _Block(_NoPeriods()), ..._withoutPeriods()]
        : _sections(context, summary);
    final names = [for (final block in _blocks) ?block.name];
    if (names.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _look());
    }
    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: GlassAppBar(
        title: const Text('Insights'),
        bottom: names.length < 2
            ? null
            : _PartsRow(
                names: names,
                part: _part,
                onTap: _jumpTo,
                height: math.max(
                  52,
                  MediaQuery.textScalerOf(context).scale(14) * 1.2 + 28,
                ),
              ),
      ),
      body: _shown.when(
        skipLoadingOnReload: true,
        loading: () => _page(const [
          _Block(SizedBox(height: AppSpacing.md)),
          _Block(
            SkeletonListRows(
              count: 5,
              semanticLabel: 'Working out your insights',
            ),
          ),
        ]),
        error: (_, __) => _page([
          _Block(
            EmptyState(
              icon: AppIcons.refresh,
              title: 'Could not open your insights',
              message: 'Your records are still on this phone.',
              actionLabel: 'Try again',
              onAction: () => ref.invalidate(insightsProvider),
            ),
          ),
        ]),
        data: (_) => _page(_blocks),
      ),
    );
  }

  Widget _page(List<_Block> blocks) => LayoutBuilder(
    builder: (context, constraints) {
      final side = constraints.maxWidth > AppLayout.maxContentWidth
          ? (constraints.maxWidth - AppLayout.maxContentWidth) / 2 +
                AppSpacing.xxl
          : constraints.maxWidth < AppLayout.narrowWidth
          ? AppSpacing.md
          : AppSpacing.lg;
      _top = MediaQuery.paddingOf(context).top;
      return CustomScrollView(
        controller: _scroll,
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              side,
              _top,
              side,
              AppSpacing.xxl + MediaQuery.paddingOf(context).bottom,
            ),
            sliver: SliverList.builder(
              key: _list,
              itemCount: blocks.length,
              // The gap is part of the block under it, so a jump lands with
              // some air over the title.
              itemBuilder: (_, i) => Padding(
                padding: EdgeInsets.only(
                  top: blocks[i].tight ? AppSpacing.sm : AppSpacing.md,
                ),
                child: blocks[i].child,
              ),
            ),
          ),
        ],
      );
    },
  );

  static const _together = _Block(WhileSeen(child: PatternsCard()));
  static const _yearStory = _Block(WhileSeen(child: YourYearCard()));

  /// Logs behind the page. The list is the same one until a record changes.
  List<DailyLog> _logs() =>
      ref.watch(
        cycleTrackerControllerProvider.select((s) => s.valueOrNull?.logs),
      ) ??
      const [];

  /// Days with something logged since [since], counted no further than
  /// [enough].
  static int _loggedDays(
    List<DailyLog> logs, {
    DateTime? since,
    required int enough,
  }) {
    final days = <DateTime>{};
    for (final log in logs) {
      if (days.length >= enough) break;
      final day = calendarDay(log.date);
      if (log.hasObservations && (since == null || !day.isBefore(since))) {
        days.add(day);
      }
    }
    return days.length;
  }

  /// Logged days behind "What goes together", up to the number it needs.
  int _daysTogether() =>
      _loggedDays(_logs(), enough: PatternRules.minLoggedDays);

  /// A story needs something to draw: a week of logged days in the last year.
  bool _hasYear() =>
      _loggedDays(
        _logs(),
        since: addCalendarDays(ref.watch(todayProvider), -364),
        enough: 7,
      ) >=
      7;

  /// Days can be logged without any period, in a pregnancy for one.
  List<_Block> _withoutPeriods() => [
    if (_daysTogether() >= PatternRules.minLoggedDays) _together,
    if (_hasYear()) _yearStory,
  ];

  /// After a loss nothing here is about cycles, not even past ones, and
  /// nothing asks for more. What is left is not cyclic.
  List<_Block> _afterLoss(BuildContext context, InsightsSummary summary) => [
    const _Block(
      InsightNote(text: 'Everything you recorded before is kept.'),
    ),
    _Block(
      FurtherCards(
        patterns: 0,
        onReport: () => context.push(AppRoutes.healthReport),
        onYear: null,
      ),
    ),
    if (_daysTogether() >= PatternRules.minLoggedDays) _together,
    if (summary.weights.length >= 3)
      _Block(
        WeightSection(
          weights: summary.weights,
          unit: ref.watch(appSettingsSyncProvider.select((s) => s.units)).weight,
        ),
      ),
    if (_hasYear()) _yearStory,
    const _Block(
      InsightNote(
        text:
            'These are counts of what you logged. They cannot say why '
            'something happens, and they are not a diagnosis.',
      ),
    ),
  ];

  List<_Block> _sections(BuildContext context, InsightsSummary summary) {
    final policy = ref.watch(estimatePolicyProvider);
    final units = ref.watch(appSettingsSyncProvider.select((s) => s.units));
    final preferences = ref.watch(
      cycleTrackerControllerProvider.select((s) => s.valueOrNull?.preferences),
    );
    final hidePrivate = ref.watch(logPrivacyProvider);
    final showChecks = ref.watch(
      appSettingsSyncProvider.select((s) => s.showDeviationNotices),
    );
    final report = showChecks ? ref.watch(cycleDeviationReportProvider) : null;
    final birthYear = preferences?.profileBirthYear;
    final age = birthYear == null
        ? null
        : ref.watch(todayProvider).year - birthYear;
    final between =
        policy.stage == LifeStage.pregnant ||
        policy.stage == LifeStage.postpartum;
    final cycles = [
      for (final cycle in summary.cycles)
        // A cycle does not run through a pregnancy.
        if (!between || !cycle.isCurrent) cycle,
    ];
    final accuracy = summary.accuracy;
    final repeating = [
      for (final row in summary.symptoms)
        if (row.cycles >= 2) row,
    ];
    final most = [
      for (final row in repeating)
        for (final count in row.byDay) count,
    ].fold(1, math.max);
    return [
      _Block(
        FindingCard(
          finding: between && summary.finding.kind == FindingKind.firstCycle
              ? Finding(FindingKind.none, policy.explanation!, '')
              : summary.finding,
        ),
      ),
      if (!between)
        _Block(
          UsualNumbers(
            usual: UsualLengths.of(
              periods:
                  ref.watch(
                    cycleTrackerControllerProvider.select(
                      (s) => s.valueOrNull?.periods,
                    ),
                  ) ??
                  const [],
              today: ref.watch(todayProvider),
              policy: policy,
              marks: showChecks,
              age: age,
              context:
                  ref.watch(
                    cycleTrackerControllerProvider.select(
                      (s) => s.valueOrNull?.context,
                    ),
                  ) ??
                  const PredictionContext(),
            ),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const CycleReviewScreen(checksFirst: true),
              ),
            ),
          ),
        ),
      _Block(
        FurtherCards(
          patterns: report == null
              ? 0
              : report.detected.length + report.worthNoting.length,
          onReport: () => context.push(AppRoutes.healthReport),
          onYear: () => context.push(AppRoutes.cycleReview),
        ),
      ),
      if (cycles.isNotEmpty)
        _Block(CycleHistorySection(cycles: cycles), name: 'Cycles'),
      if (!between && cycles.length >= 2)
        const _Block(WhileSeen(child: CompareCyclesCard()), tight: true),
      if (summary.regularity case final regularity?)
        _Block(
          RegularitySection(
            regularity: regularity,
            cycles: [
              for (final cycle in summary.cycles)
                if (cycle.counts) cycle,
            ],
            report: report,
            age: age,
          ),
          name: 'Trend',
        ),
      if (policy.period && accuracy != null)
        _Block(AccuracySection(accuracy: accuracy), name: 'Estimates')
      else if (!policy.period && policy.explanation != null && !between)
        _Block(InsightNote(text: policy.explanation!)),
      if (repeating.isNotEmpty) ...[
        _Block(
          SymptomTimingSection(rows: repeating, summary: summary),
          name: 'Symptoms',
        ),
        for (final row in repeating)
          _Block(
            SymptomStrip(
              row: row,
              most: most,
              periodDays: preferences?.averagePeriodLength ?? 5,
            ),
            tight: true,
          ),
      ],
      if (PartsSection.hasEnough(summary))
        _Block(PartsSection(summary: summary), name: 'Sleep and mood'),
      if (_daysTogether() >= PatternRules.minLoggedDays) _together,
      if (summary.temperatures.isNotEmpty)
        _Block(
          TemperatureSection(
            cycles: summary.temperatures,
            lanes: summary.temperatureDays,
            unit: units.temperature,
            showPrivate: !hidePrivate,
            // A cover line is about ovulation, so it follows fertility.
            coverLine: policy.fertility,
          ),
          name: 'Temperature',
        ),
      if (summary.pain.painDays >= 3)
        _Block(PainSection(summary: summary), name: 'Pain'),
      if (summary.weights.length >= 3)
        _Block(
          WeightSection(weights: summary.weights, unit: units.weight),
          name: 'Weight',
        ),
      if (_hasYear()) _yearStory,
      if (_missing(context, summary, units, between: between) case final missing
          when missing.isNotEmpty)
        _Block(MissingSection(items: missing)),
      const _Block(
        InsightNote(
          text:
              'These are counts of what you logged. They cannot say why '
              'something happens, and they are not a diagnosis.',
        ),
      ),
    ];
  }

  /// What would show more, most useful first, each with a way to do it.
  List<MissingInsight> _missing(
    BuildContext context,
    InsightsSummary summary,
    Units units, {
    required bool between,
  }) => [
    // Nothing cyclic is asked for in pregnancy or after a birth.
    if (!between && summary.completed < minCyclesForInsight)
      MissingInsight(
        title: 'How regular your cycles are',
        needs:
            'Needs $minCyclesForInsight finished cycles. You have '
            '${summary.completed}.',
        action: 'Add past periods',
        onTap: () => _addPastPeriods(context, ref),
      ),
    if (!between && summary.symptoms.every((row) => row.cycles < 2))
      MissingInsight(
        title: 'When symptoms come',
        needs: 'Needs the same symptom logged in 2 cycles.',
        action: 'Log today',
        onTap: () => openLog(context, ref),
      ),
    if (!between && !PartsSection.hasEnough(summary))
      MissingInsight(
        title: 'Sleep, energy and mood across your cycle',
        needs:
            'Needs $kMinDaysPerPart logged days during periods and '
            '$kMinDaysPerPart at other times, in finished cycles.',
        action: 'Log today',
        onTap: () => openLog(context, ref),
      ),
    if (_daysTogether() case final days
        when days < PatternRules.minLoggedDays)
      MissingInsight(
        title: 'What goes together',
        needs:
            'Needs ${PatternRules.minLoggedDays} logged days. You have '
            '$days.',
        action: 'Log today',
        onTap: () => openLog(context, ref),
      ),
  ];
}

/// The names of the parts of the page, always in reach.
class _PartsRow extends StatefulWidget implements PreferredSizeWidget {
  const _PartsRow({
    required this.names,
    required this.part,
    required this.onTap,
    required this.height,
  });

  final List<String> names;
  final ValueListenable<String?> part;
  final ValueChanged<String> onTap;
  final double height;

  @override
  Size get preferredSize => Size.fromHeight(height);

  @override
  State<_PartsRow> createState() => _PartsRowState();
}

class _PartsRowState extends State<_PartsRow> {
  final _chips = <String, GlobalKey>{};

  @override
  void initState() {
    super.initState();
    widget.part.addListener(_follow);
  }

  @override
  void didUpdateWidget(_PartsRow old) {
    super.didUpdateWidget(old);
    if (old.part == widget.part) return;
    old.part.removeListener(_follow);
    widget.part.addListener(_follow);
  }

  @override
  void dispose() {
    widget.part.removeListener(_follow);
    super.dispose();
  }

  /// Keeps the marked name in sight.
  void _follow() {
    final chip = _chips[widget.part.value]?.currentContext;
    if (chip == null) return;
    // Only the row: the page itself must not move.
    Scrollable.of(chip).position.ensureVisible(
      chip.findRenderObject()!,
      alignment: 0.5,
      duration: Motion.of(context)(AppDurations.fast),
      curve: AppCurves.out,
    );
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: widget.height,
    child: Semantics(
      container: true,
      explicitChildNodes: true,
      label: 'Parts of this page',
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        child: ValueListenableBuilder<String?>(
          valueListenable: widget.part,
          builder: (context, part, _) => Row(
            children: [
              for (final (i, name) in widget.names.indexed) ...[
                if (i > 0) const SizedBox(width: 6),
                KeyedSubtree(
                  key: _chips[name] ??= GlobalKey(),
                  child: ToneChip(
                    key: ValueKey('insights-part-$name'),
                    label: name,
                    selected: name == part,
                    onTap: () => widget.onTap(name),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

/// Opens the calendar ready to mark days, a cycle back from today.
void _addPastPeriods(BuildContext context, WidgetRef ref) {
  ref.read(calendarEditRequestProvider.notifier).state = addCalendarDays(
    ref.read(todayProvider),
    -28,
  );
  context.go(AppRoutes.calendar);
}

/// Nothing recorded: say what this page needs and offer both ways to do it.
class _NoPeriods extends ConsumerWidget {
  const _NoPeriods();

  @override
  Widget build(BuildContext context, WidgetRef ref) => NothingYet(
    symbol: 'goal_track_cycle',
    title: 'Start with your last few periods',
    message:
        'Dates you remember are enough. Three finished cycles show how '
        'regular they are.',
    actionLabel: 'Add past periods',
    onAction: () => _addPastPeriods(context, ref),
    other: TextButton(
      key: const ValueKey('insights-import'),
      onPressed: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const PeriodImportScreen()),
      ),
      child: const Text('Import from a file'),
    ),
  );
}
