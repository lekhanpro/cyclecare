import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_settings_provider.dart';
import '../../../core/providers/today_provider.dart';
import '../../../core/services/haptics.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../widgets/edge_swipe_guard.dart';
import '../../../widgets/widgets.dart';
import '../application/cycle_tracker_controller.dart';
import '../application/life_stage_provider.dart';
import '../domain/cycle_models.dart';
import '../domain/life_stage.dart';
import 'calendar_day_sheet.dart';
import 'calendar_list_view.dart';
import 'calendar_months.dart';
import 'calendar_year_view.dart';
import 'period_start_prompt.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Calendar
//
// Month, Year and List are the same records three ways. In Month the months run
// down the page over the day being looked at, and both stay live: tap a day and
// only the panel changes.
//
// "Edit period dates" turns that same grid into something to fill in: tap a
// day, or draw across several, then save. That covers a forgotten period, a
// wrong start, a missing end and years of history.
//
// The key is drawn by the same painter as the grid.
// ─────────────────────────────────────────────────────────────────────────────

/// Set to a day to open the calendar there with period days ready to edit.
final calendarEditRequestProvider = StateProvider<DateTime?>((_) => null);

/// Set to a day to open the calendar on it.
final calendarDayRequestProvider = StateProvider<DateTime?>((_) => null);

enum _View { month, year, list }

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  final _months = GlobalKey<CalendarMonthsState>();
  _View _view = _View.month;

  /// The day in the panel. Null follows today.
  DateTime? _day;

  /// The month looked at, where one is shown at a time.
  late DateTime _month = _monthOf(ref.read(todayProvider));
  late int _year = _month.year;

  /// The day to open the list of months on when it is next shown.
  late DateTime _openOn = ref.read(todayProvider);

  final _todayInView = ValueNotifier(true);
  _PaintSession? _painting;

  /// The first and last month on screen.
  (DateTime, DateTime)? _inView;

  static DateTime _monthOf(DateTime day) => DateTime(day.year, day.month);

  @override
  void initState() {
    super.initState();
    void onRequest(
      StateProvider<DateTime?> provider,
      void Function(DateTime day, CycleTrackerState data) open,
    ) => ref.listenManual(provider, (_, day) {
      if (day == null) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref.read(provider.notifier).state = null;
        final data = ref.read(cycleTrackerControllerProvider).valueOrNull;
        if (data != null) open(day, data);
      });
    }, fireImmediately: true);
    onRequest(calendarEditRequestProvider, (day, data) {
      _open(day);
      _startPainting(data);
    });
    onRequest(calendarDayRequestProvider, (day, _) {
      _open(day);
      setState(() => _day = day);
    });
    // A period recorded elsewhere while editing (the log can open over the
    // calendar) shows on the grid, and Save keeps it.
    ref.listenManual(
      cycleTrackerControllerProvider.select((s) => s.valueOrNull?.periods),
      (_, periods) {
        if (periods != null) _painting?.rebase(periods);
      },
    );
  }

  @override
  void dispose() {
    _todayInView.dispose();
    _painting?.dispose();
    super.dispose();
  }

  // ── Moving about ──────────────────────────────────────────────────────────

  /// Shows the month view with [day] in the middle.
  void _open(DateTime day, {bool animate = false}) {
    setState(() {
      _view = _View.month;
      _month = _monthOf(day);
      _openOn = day;
      _inView = null;
    });
    _months.currentState?.show(day, animate: animate);
  }

  void _setView(_View view) {
    setState(() {
      if (view == _View.year) _year = _month.year;
      if (view == _View.month && _view != _View.month) {
        final DateTime today = ref.read(todayProvider);
        final day = _day ?? today;
        // Back to where the months were, on the day if it is in there.
        _openOn = _monthOf(day) == _month
            ? day
            : DateTime(_month.year, _month.month, 15);
      }
      _view = view;
    });
  }

  void _seeMonths(MonthsInView seen) {
    _todayInView.value = seen.today;
    _month = seen.focus;
    _inView = (seen.first, seen.last);
    _painting
      ?..see(seen.first)
      ..see(seen.last);
  }

  void _turnTo(DateTime month) {
    setState(() => _month = month);
    _inView = null;
    _painting?.see(month);
  }

  void _toToday() {
    Haptics.selection();
    final today = ref.read(todayProvider);
    if (_painting == null) setState(() => _day = null);
    _open(today, animate: true);
  }

  // ── Editing period days ───────────────────────────────────────────────────

  void _startPainting(CycleTrackerState data) {
    if (_painting != null) return;
    setState(() {
      _view = _View.month;
      _painting = _PaintSession(data.periods, today: data.today)
        ..see(_inView?.$1 ?? _month)
        ..see(_inView?.$2 ?? _month);
    });
  }

  void _stopPainting() {
    final session = _painting;
    setState(() => _painting = null);
    WidgetsBinding.instance.addPostFrameCallback((_) => session?.dispose());
  }

  /// System back while editing. Unsaved days are only dropped once the
  /// person says so: an edge swipe can come by accident in the middle of a
  /// drag.
  Future<void> _leavePainting() async {
    final session = _painting;
    if (session == null) return;
    if (!session.changed) return _stopPainting();
    final discard = await showAppSheet<bool>(
      context: context,
      title: 'Discard your changes?',
      child: Builder(
        builder: (sheet) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'The period days you changed have not been saved.',
              style: AppTextStyles.body(
                fontSize: 15,
                height: 1.45,
              ).copyWith(color: sheet.mutedColor),
            ),
            const SizedBox(height: AppSpacing.xl),
            PrimaryButton(
              label: 'Keep editing',
              onPressed: () => Navigator.of(sheet).pop(false),
            ),
            const SizedBox(height: AppSpacing.sm),
            PrimaryButton(
              label: 'Discard',
              outlined: true,
              onPressed: () => Navigator.of(sheet).pop(true),
            ),
          ],
        ),
      ),
    );
    if (discard == true && mounted && identical(_painting, session)) {
      _stopPainting();
    }
  }

  Future<void> _savePainting() async {
    final session = _painting!;
    if (!session.changed) return _stopPainting();
    final saved = await recordPeriodDays(
      context,
      ref,
      added: session.added,
      removed: session.removed,
      from: session.from,
      to: session.to,
    );
    if (saved && mounted && identical(_painting, session)) _stopPainting();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(cycleTrackerControllerProvider);
    final painting = _painting != null;
    return PopScope(
      canPop: !painting && _view == _View.month,
      onPopInvokedWithResult: (popped, _) {
        if (popped) return;
        painting ? _leavePainting() : _setView(_View.month);
      },
      child: Scaffold(
        extendBody: true,
        bottomNavigationBar: painting
            ? _PaintBar(
                session: _painting!,
                onCancel: _stopPainting,
                onSave: _savePainting,
              )
            : null,
        body: SafeArea(
          bottom: false,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final gutter = constraints.maxWidth < 420
                  ? AppSpacing.md
                  : AppSpacing.xxl;
              final width = math.min(constraints.maxWidth, 560 + gutter * 2);
              return Center(
                child: SizedBox(
                  width: width,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          gutter,
                          AppSpacing.sm,
                          gutter,
                          AppSpacing.sm,
                        ),
                        child: painting
                            ? const _EditHeading()
                            : SegmentedTabs<_View>(
                                semanticLabel: 'Calendar view',
                                segments: const [
                                  SegmentOption(
                                    value: _View.month,
                                    label: 'Month',
                                  ),
                                  SegmentOption(
                                    value: _View.year,
                                    label: 'Year',
                                  ),
                                  SegmentOption(
                                    value: _View.list,
                                    label: 'List',
                                  ),
                                ],
                                value: _view,
                                onChanged: state.hasValue ? _setView : null,
                              ),
                      ),
                      Expanded(
                        child: EdgeSwipeGuard(
                          active: painting,
                          child: state.when(
                            skipLoadingOnReload: true,
                            loading: () => const _CalendarLoading(),
                            error: (_, __) => _CalendarError(
                              onRetry: () => ref.invalidate(
                                cycleTrackerControllerProvider,
                              ),
                            ),
                            data: (data) => switch (_view) {
                              _View.month => _monthView(data, gutter),
                              _View.year => _yearView(data, gutter),
                              _View.list => Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: gutter,
                                ),
                                child: CalendarListView(data: data),
                              ),
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  double _pageEnd(BuildContext context) =>
      AppSpacing.xxl + MediaQuery.paddingOf(context).bottom;

  Widget _yearView(CycleTrackerState data, double gutter) =>
      SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          gutter,
          AppSpacing.xs,
          gutter,
          _pageEnd(context),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CalendarYearView(
              year: _year,
              today: data.today,
              statusFor: ref.watch(markedStatusProvider),
              weekStart: ref.watch(
                appSettingsSyncProvider.select((s) => s.weekStart),
              ),
              onOpenMonth: (month) {
                Haptics.selection();
                _open(
                  month == _monthOf(data.today)
                      ? data.today
                      : DateTime(month.year, month.month, 15),
                );
              },
              onYearChanged: (year) => setState(() => _year = year),
            ),
            const SizedBox(height: AppSpacing.lg),
            CalendarKey(policy: ref.watch(estimatePolicyProvider), year: true),
          ],
        ),
      );

  Widget _monthView(CycleTrackerState data, double gutter) => LayoutBuilder(
    builder: (context, constraints) {
      // A short screen or large text has no room for two things that scroll:
      // one month at a time, then the day, down a single page.
      final roomy =
          constraints.maxHeight >= CalendarMonths.heightOf(context) + 300 &&
          MediaQuery.textScalerOf(context).scale(10) <= 13;
      return roomy
          ? _twoParts(data, gutter, constraints.maxHeight)
          : _onePage(data, gutter);
    },
  );

  /// The grid over the day, each scrolling by itself.
  Widget _twoParts(CycleTrackerState data, double gutter, double height) {
    final weekStart = ref.watch(
      appSettingsSyncProvider.select((s) => s.weekStart),
    );
    final session = _painting;
    final statusFor = ref.watch(markedStatusProvider);
    final likelihoodFor = ref.watch(periodLikelihoodProvider);
    // [inside] the page, whose bottom counts the bar with Save on it.
    Widget months(BuildContext inside, Set<DateTime>? painted) =>
        CalendarMonths(
          key: _months,
          today: data.today,
          openOn: _openOn,
          selected: painted == null ? _day ?? data.today : null,
          weekStart: weekStart,
          statusFor: painted == null ? statusFor : _paintedStatus(painted),
          likelihoodFor: painted == null ? likelihoodFor : null,
          hasLogFor: painted == null ? data.hasLogFor : null,
          onSelected: (day) => setState(() => _day = day),
          onVisible: _seeMonths,
          onPaint: session?.paint,
          gutter: gutter,
          bottomInset: session == null
              ? 0
              : MediaQuery.paddingOf(inside).bottom,
        );
    final list = ValueListenableBuilder<Set<DateTime>?>(
      valueListenable: session?.days ?? _nothingPainted,
      builder: (inside, painted, __) => months(inside, painted),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: gutter),
          child: CalendarWeekdays(weekStart: weekStart),
        ),
        Divider(height: _rule, thickness: 1, color: context.lineColor),
        Expanded(child: list),
        if (session == null)
          SizedBox(
            height:
                height -
                CalendarWeekdays.heightOf(context) -
                _rule -
                math.max(CalendarMonths.heightOf(context), height * 0.45),
            child: Column(
              children: [
                // Under the grid, not over it: every day can be read and tapped.
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    gutter,
                    AppSpacing.xs,
                    gutter,
                    AppSpacing.sm,
                  ),
                  child: Row(
                    children: [
                      const Spacer(),
                      _EditButton(
                        empty: data.periods.isEmpty,
                        onPressed: () => _startPainting(data),
                      ),
                      Expanded(
                        child: Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: _TodayButton(
                            inView: _todayInView,
                            onTap: _toToday,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: _DaySurface(
                    child: BlurSwap(
                      key: const ValueKey('calendar-day-panel'),
                      child: ListView(
                        key: ValueKey(_day ?? data.today),
                        primary: false,
                        padding: EdgeInsets.fromLTRB(
                          AppSpacing.xl,
                          AppSpacing.lg,
                          AppSpacing.xl,
                          _pageEnd(context),
                        ),
                        children: _dayParts(data),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  /// Height of the line under the names of the days.
  static const double _rule = 7;

  static final _nothingPainted = ValueNotifier<Set<DateTime>?>(null);

  static DayStatus Function(DateTime) _paintedStatus(Set<DateTime> painted) =>
      (day) => painted.contains(day) ? DayStatus.period : DayStatus.normal;

  List<Widget> _dayParts(CycleTrackerState data) {
    final day = _day ?? data.today;
    return [
      DayPanel(
        day: day,
        onAction: (action) => carryOutDayAction(context, ref, day, action),
      ),
      const SizedBox(height: AppSpacing.xl),
      CalendarKey(policy: ref.watch(estimatePolicyProvider)),
    ];
  }

  Widget _onePage(CycleTrackerState data, double gutter) {
    final session = _painting;
    final weekStart = ref.watch(
      appSettingsSyncProvider.select((s) => s.weekStart),
    );
    final statusFor = ref.watch(markedStatusProvider);
    final likelihoodFor = ref.watch(periodLikelihoodProvider);
    return ListView(
      padding: EdgeInsets.fromLTRB(
        gutter,
        AppSpacing.xs,
        gutter,
        _pageEnd(context),
      ),
      children: [
        ValueListenableBuilder<Set<DateTime>?>(
          valueListenable: session?.days ?? _nothingPainted,
          builder: (_, painted, __) => CycleCalendar(
            month: _month,
            today: data.today,
            selectedDate: painted == null ? _day ?? data.today : null,
            weekStart: weekStart,
            statusFor: painted == null ? statusFor : _paintedStatus(painted),
            likelihoodFor: painted == null ? likelihoodFor : null,
            hasLogFor: painted == null ? data.hasLogFor : null,
            onSelected: (day) => setState(() => _day = day),
            onMonthChanged: _turnTo,
            onPaint: session?.paint,
          ),
        ),
        if (session == null) ...[
          const SizedBox(height: AppSpacing.md),
          Center(
            child: _EditButton(
              empty: data.periods.isEmpty,
              onPressed: () => _startPainting(data),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          ..._dayParts(data),
        ],
      ],
    );
  }
}

class _EditHeading extends StatelessWidget {
  const _EditHeading();

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: AppLayout.minTouchTarget),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Semantics(
          header: true,
          child: Text(
            'Edit period dates',
            textAlign: TextAlign.center,
            style: AppTextStyles.headline.copyWith(color: context.inkColor),
          ),
        ),
        Text(
          'Tap a day, or draw across several.',
          textAlign: TextAlign.center,
          style: AppTextStyles.footnote.copyWith(color: context.mutedColor),
        ),
      ],
    ),
  );
}

class _EditButton extends StatelessWidget {
  const _EditButton({required this.empty, required this.onPressed});

  final bool empty;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => GlassButton(
    key: const ValueKey('calendar-edit-periods'),
    label: empty ? 'Add period dates' : 'Edit period dates',
    compact: true,
    onPressed: () {
      Haptics.selection();
      onPressed();
    },
  );
}

/// Takes the months back to today. Only there while today is out of sight.
class _TodayButton extends StatelessWidget {
  const _TodayButton({required this.inView, required this.onTap});

  final ValueListenable<bool> inView;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: inView,
    builder: (context, inView, button) => AnimatedSwitcher(
      duration: Motion.of(context)(AppDurations.fast),
      child: inView ? const SizedBox.shrink() : button,
    ),
    child: GlassIconButton(
      key: const ValueKey('calendar-today'),
      icon: AppIcons.today,
      semanticLabel: 'Back to today',
      material: GlassMaterial.thick,
      color: context.accent.text,
      onTap: onTap,
    ),
  );
}

/// The sheet of the page the day sits on, under the grid.
class _DaySurface extends StatelessWidget {
  const _DaySurface({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.vertical(top: Radius.circular(AppRadii.hero));
    return DecoratedBox(
      decoration: GlassDecoration.of(
        context,
        material: GlassMaterial.thick,
        elevation: GlassElevation.raised,
        borderRadius: radius,
      ),
      child: ClipRRect(borderRadius: radius, child: child),
    );
  }
}

/// Period days while they are being painted. Nothing is stored until Save,
/// and Save sends only what was painted: the days [added] and [removed], laid
/// over what is stored by then.
class _PaintSession {
  _PaintSession(List<CycleEvent> periods, {required this.today})
    : _before = _daysOf(periods);

  static Set<DateTime> _daysOf(List<CycleEvent> periods) => {
    for (final period in periods)
      ...calendarDayRange(period.startDate, period.lastRecordedDay),
  };

  final DateTime today;

  /// The recorded days the painting is laid over.
  Set<DateTime> _before;
  late final ValueNotifier<Set<DateTime>> days = ValueNotifier({..._before});

  Set<DateTime> get added => days.value.difference(_before);
  Set<DateTime> get removed => _before.difference(days.value);

  /// The stored periods changed under the session: keep what was painted,
  /// over the new records.
  void rebase(List<CycleEvent> periods) {
    final now = _daysOf(periods);
    if (now.length == _before.length && now.containsAll(_before)) return;
    final old = _before;
    final plus = added;
    final minus = removed;
    _before = now;
    // A stroke under way goes on over the new records too.
    if (_anchor != null) {
      _base = {...now, ..._base.difference(old)}
        ..removeAll(old.difference(_base));
    }
    days.value = {...now, ...plus}..removeAll(minus);
  }

  /// The months that were on screen. Saving never touches any others.
  DateTime? _first;
  DateTime? _last;

  DateTime get from => _first ?? today;
  DateTime get to {
    final last = _last;
    if (last == null) return today;
    final end = DateTime(last.year, last.month + 1, 0);
    return end.isAfter(today) ? today : end;
  }

  void see(DateTime month) {
    if (_first == null || month.isBefore(_first!)) _first = month;
    if (_last == null || month.isAfter(_last!)) _last = month;
  }

  bool get changed =>
      days.value.length != _before.length || !days.value.containsAll(_before);

  /// The first day touched decides whether this stroke adds or removes, and the
  /// stroke is always the whole run from there, so a fast finger leaves no gaps
  /// and drawing back shortens it.
  DateTime? _anchor;
  bool _adding = true;
  Set<DateTime> _base = const {};

  void paint(DateTime date, {required bool start}) {
    final day = calendarDay(date);
    if (start || _anchor == null) {
      _anchor = day;
      _base = {...days.value};
      _adding = !_base.contains(day);
    }
    final a = _anchor!.isBefore(day) ? _anchor! : day;
    final b = _anchor!.isBefore(day) ? day : _anchor!;
    final run = calendarDayRange(a, b).where((d) => !d.isAfter(today));
    see(DateTime(day.year, day.month));
    days.value = _adding ? {..._base, ...run} : _base.difference(run.toSet());
  }

  void dispose() => days.dispose();
}

class _PaintBar extends StatelessWidget {
  const _PaintBar({
    required this.session,
    required this.onCancel,
    required this.onSave,
  });

  final _PaintSession session;
  final VoidCallback onCancel;
  final Future<void> Function() onSave;

  @override
  Widget build(BuildContext context) => SafeArea(
    minimum: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: GlassSurface(
            tone: GlassTone.chrome,
            elevation: GlassElevation.floating,
            borderRadius: BorderRadius.circular(AppRadii.sheet),
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: ValueListenableBuilder<Set<DateTime>>(
              valueListenable: session.days,
              builder: (context, _, __) {
                final cancel = GlassButton(
                  label: 'Cancel',
                  kind: GlassButtonKind.quiet,
                  expand: true,
                  onPressed: onCancel,
                );
                final save = GlassButton(
                  label: 'Save',
                  expand: true,
                  onPressed: session.changed ? onSave : null,
                );
                // Side by side, large text would break inside a word.
                return MediaQuery.textScalerOf(context).scale(10) > 15
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [save, cancel],
                      )
                    : Row(
                        children: [
                          Expanded(child: cancel),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(child: save),
                        ],
                      );
              },
            ),
          ),
        ),
      ),
    ),
  );
}

/// What each mark means, drawn by the painter that draws the marks. Only marks
/// this person can see are listed.
class CalendarKey extends StatelessWidget {
  const CalendarKey({super.key, required this.policy, this.year = false});

  final EstimatePolicy policy;

  /// The year view draws small versions of the plain marks only.
  final bool year;

  @override
  Widget build(BuildContext context) {
    final recorded = <(String, List<(DayStatus, double?)>, bool)>[
      ('Period', [(DayStatus.period, null)], false),
      ('Spotting', [(DayStatus.spotting, null)], false),
      if (!year) ('Logged', [(DayStatus.normal, null)], true),
    ];
    final estimated = <(String, List<(DayStatus, double?)>, bool)>[
      if (policy.period)
        (
          'Period: darker is likelier',
          const [
            (DayStatus.predictedPeriod, 0.25),
            (DayStatus.predictedPeriod, 0.9),
            (DayStatus.predictedPeriod, 0.45),
          ],
          false,
        ),
      if (policy.fertility) ...[
        ('Fertile, most likely', [(DayStatus.fertile, null)], false),
        ('Fertile, possible', [(DayStatus.fertilePossible, null)], false),
        ('Ovulation', [(DayStatus.ovulation, null)], false),
      ],
      if (policy.phases && !year)
        ('Before a period', [(DayStatus.pms, null)], false),
    ];
    final note = AppTextStyles.footnote.copyWith(color: context.mutedColor);
    Widget group(
      String title,
      List<(String, List<(DayStatus, double?)>, bool)> entries,
    ) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: note.copyWith(
            color: context.inkColor,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.lg,
          runSpacing: AppSpacing.sm,
          children: [
            for (final (label, marks, dot) in entries)
              MergeSemantics(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CustomPaint(
                      size: Size(24.0 * marks.length + 2, 26),
                      painter: _KeyPainter(
                        marks: marks,
                        colors: PhaseColors.of(context),
                        dot: dot ? context.mutedColor : null,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Flexible(child: Text(label, style: note)),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          group('Recorded', recorded),
          const SizedBox(height: AppSpacing.lg),
          if (estimated.isNotEmpty) group('Estimated', estimated),
          if (policy.fertility) ...[
            const SizedBox(height: AppSpacing.md),
            Text('You can be fertile on days with no mark, too.', style: note),
          ],
          if (policy.explanation != null) ...[
            const SizedBox(height: AppSpacing.md),
            Text(policy.explanation!, style: note),
          ],
        ],
      ),
    );
  }
}

class _KeyPainter extends CustomPainter {
  const _KeyPainter({
    required this.marks,
    required this.colors,
    required this.dot,
  });

  final List<(DayStatus, double?)> marks;
  final PhaseColors colors;
  final Color? dot;

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width / marks.length;
    for (final (i, (status, chance)) in marks.indexed) {
      DayMarks.paint(
        canvas,
        Rect.fromLTWH(i * width, 0, width, size.height),
        status,
        colors,
        likelihood: chance,
      );
    }
    if (dot != null) {
      canvas.drawCircle(size.center(Offset.zero), 2.6, Paint()..color = dot!);
    }
  }

  @override
  bool shouldRepaint(_KeyPainter old) =>
      old.colors.brightness != colors.brightness || old.dot != dot;
}

class _CalendarLoading extends StatelessWidget {
  const _CalendarLoading();

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    label: 'Opening your calendar',
    child: const ExcludeSemantics(
      child: SkeletonShimmer(
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.md),
          child: Align(
            alignment: Alignment.topCenter,
            child: ShimmerBlock(height: 420),
          ),
        ),
      ),
    ),
  );
}

class _CalendarError extends StatelessWidget {
  const _CalendarError({required this.onRetry});

  final VoidCallback onRetry;

  // Scrollable so the message and its retry stay reachable at large text on a
  // short screen.
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: constraints.maxHeight),
        child: EmptyState(
          icon: AppIcons.calendarOff,
          title: 'Could not open your calendar',
          message:
              'Your saved cycles could not be read just now. Nothing has been '
              'lost. Try loading them again.',
          actionLabel: 'Try again',
          onAction: onRetry,
        ),
      ),
    ),
  );
}
