import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_settings_provider.dart';
import '../../../core/providers/today_provider.dart';
import '../../../core/services/haptics.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../widgets/widgets.dart';
import '../application/cycle_tracker_controller.dart';
import '../application/life_stage_provider.dart';
import '../domain/cycle_models.dart';
import '../domain/life_stage.dart';
import '../domain/month_summary.dart';
import 'calendar_day_sheet.dart';
import 'calendar_year_view.dart';
import 'period_start_prompt.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Calendar
//
// The month comes first, and everything else gives way to it. A tap opens the
// day. "Edit period days" turns the same grid into something to paint on: tap a
// day, or draw across several, then save. That one gesture covers a forgotten
// period, a wrong start, a missing end and years of history.
//
// The key under the grid is drawn by the same painter as the grid.
// ─────────────────────────────────────────────────────────────────────────────

/// Set to a day to open the calendar there with period days ready to edit.
final calendarEditRequestProvider = StateProvider<DateTime?>((_) => null);

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  /// The page showing the current month, a hundred years from either end.
  static const _originPage = 1200;

  late final PageController _pages = PageController(initialPage: _originPage);
  late final DateTime _origin = () {
    final today = ref.read(todayProvider);
    return DateTime(today.year, today.month);
  }();
  late DateTime _month = _origin;
  bool _yearMode = false;
  late int _year = _origin.year;

  /// The day whose sheet is open.
  DateTime? _open;

  _PaintSession? _painting;

  @override
  void initState() {
    super.initState();
    ref.listenManual(calendarEditRequestProvider, (_, day) {
      if (day == null) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref.read(calendarEditRequestProvider.notifier).state = null;
        final data = ref.read(cycleTrackerControllerProvider).valueOrNull;
        if (data == null) return;
        _openMonth(day);
        _startPainting(data);
      });
    }, fireImmediately: true);
  }

  @override
  void dispose() {
    _pages.dispose();
    _painting?.dispose();
    super.dispose();
  }

  // ── Months ────────────────────────────────────────────────────────────────

  DateTime _monthOf(int page) =>
      DateTime(_origin.year, _origin.month + (page - _originPage));

  int _pageOf(DateTime month) =>
      _originPage +
      (month.year - _origin.year) * 12 +
      (month.month - _origin.month);

  void _goToMonth(DateTime month) {
    if (Motion.of(context).reduced) {
      _pages.jumpToPage(_pageOf(month));
    } else {
      _pages.animateToPage(
        _pageOf(month),
        duration: AppDurations.modal,
        curve: AppCurves.out,
      );
    }
  }

  /// The pager may not be on screen yet when this is called from the year view
  /// or from another tab, so it is moved once it has been laid out.
  void _openMonth(DateTime day) {
    setState(() {
      _yearMode = false;
      _month = DateTime(day.year, day.month);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_pages.hasClients) _pages.jumpToPage(_pageOf(_month));
    });
  }

  void _pageChanged(int page) {
    setState(() => _month = _monthOf(page));
    _painting?.see(_month);
  }

  void _toggleYear() {
    Haptics.selection();
    if (_yearMode) {
      _openMonth(_month);
    } else {
      setState(() {
        _yearMode = true;
        _year = _month.year;
      });
    }
  }

  // ── Days ──────────────────────────────────────────────────────────────────

  Future<void> _openDay(DateTime day) async {
    setState(() => _open = day);
    await showDaySheet(context, ref, day);
    if (mounted) setState(() => _open = null);
  }

  void _startPainting(CycleTrackerState data) {
    if (_painting != null) return;
    setState(() {
      _yearMode = false;
      _painting = _PaintSession(data.periods, today: data.today)..see(_month);
    });
  }

  void _stopPainting() {
    final session = _painting;
    setState(() => _painting = null);
    WidgetsBinding.instance.addPostFrameCallback((_) => session?.dispose());
  }

  Future<void> _savePainting() async {
    final session = _painting!;
    if (!session.changed) return _stopPainting();
    final saved = await recordPeriodDays(
      context,
      ref,
      session.days.value,
      from: session.from,
      to: session.to,
    );
    if (saved && mounted) _stopPainting();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(cycleTrackerControllerProvider);
    final weekStart = ref.watch(
      appSettingsSyncProvider.select((s) => s.weekStart),
    );
    final today = ref.watch(todayProvider);
    final painting = _painting != null;
    final onToday =
        !_yearMode && _month.year == today.year && _month.month == today.month;

    return PopScope(
      canPop: !painting && !_yearMode,
      onPopInvokedWithResult: (popped, _) {
        if (popped) return;
        painting ? _stopPainting() : _toggleYear();
      },
      child: Scaffold(
        extendBody: true,
        appBar: GlassAppBar(
          title: Text(painting ? 'Edit period days' : 'Calendar'),
          actions: [
            if (!painting) ...[
              if (!onToday)
                IconButton(
                  tooltip: 'Back to today',
                  onPressed: () {
                    Haptics.selection();
                    _yearMode ? _openMonth(today) : _goToMonth(today);
                  },
                  icon: const Icon(AppIcons.today),
                ),
              IconButton(
                key: const ValueKey('calendar-year-toggle'),
                tooltip: _yearMode ? 'Month view' : 'Year view',
                onPressed: state.hasValue ? _toggleYear : null,
                icon: Icon(
                  _yearMode ? AppIcons.calendarMonth : AppIcons.grid,
                ),
              ),
            ],
            const SizedBox(width: AppSpacing.xs),
          ],
        ),
        bottomNavigationBar: painting
            ? _PaintBar(
                session: _painting!,
                onCancel: _stopPainting,
                onSave: _savePainting,
              )
            : null,
        body: state.when(
          skipLoadingOnReload: true,
          loading: () => const _CalendarLoading(),
          error: (_, __) => _CalendarError(
            onRetry: () => ref.invalidate(cycleTrackerControllerProvider),
          ),
          data: (data) => _content(data, weekStart, today),
        ),
      ),
    );
  }

  /// Room for the month card's shadow, which the pager would otherwise cut off
  /// along a hard line.
  static const double _shadowRoom = AppSpacing.xl;

  Widget _content(CycleTrackerState data, WeekStart weekStart, DateTime today) {
    return SafeArea(
      bottom: false,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final gutter = constraints.maxWidth < 420
              ? AppSpacing.md
              : AppSpacing.xxl;
          final width = math.min(constraints.maxWidth - gutter * 2, 560.0);
          Widget inset(Widget child) =>
              Center(child: SizedBox(width: width, child: child));
          final statusFor = ref.watch(markedStatusProvider);
          final painting = _painting != null;
          return SingleChildScrollView(
            padding: EdgeInsets.only(
              top: AppSpacing.sm,
              bottom: AppSpacing.xxl + MediaQuery.paddingOf(context).bottom,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_yearMode)
                  inset(
                    CalendarYearView(
                      year: _year,
                      today: today,
                      statusFor: statusFor,
                      weekStart: weekStart,
                      onOpenMonth: (month) {
                        Haptics.selection();
                        _openMonth(month);
                      },
                      onYearChanged: (year) => setState(() => _year = year),
                    ),
                  )
                else
                  _pager(
                    data,
                    weekStart,
                    today,
                    statusFor,
                    width,
                    constraints.maxWidth,
                  ),
                if (painting)
                  inset(
                    Text(
                      'Tap a day, or draw across several. Tap again to take '
                      'one away.',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.body(
                        fontSize: 15,
                        height: 1.4,
                      ).copyWith(color: context.mutedColor),
                    ),
                  )
                else ...[
                  if (!_yearMode)
                    inset(
                      _UnderGrid(
                        summary: MonthSummary.of(
                          _month,
                          statusFor: ref.watch(dayStatusProvider),
                          hasLogFor: data.hasLogFor,
                        ),
                        empty: data.periods.isEmpty,
                        onEdit: () {
                          Haptics.selection();
                          _startPainting(data);
                        },
                      ),
                    ),
                  const SizedBox(height: AppSpacing.lg),
                  inset(
                    CalendarKey(
                      policy: ref.watch(estimatePolicyProvider),
                      year: _yearMode,
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _pager(
    CycleTrackerState data,
    WeekStart weekStart,
    DateTime today,
    DayStatus Function(DateTime) statusFor,
    double width,
    double fullWidth,
  ) {
    final side = (fullWidth - width) / 2;
    final session = _painting;
    final likelihoodFor = ref.watch(periodLikelihoodProvider);
    Widget grid(DateTime month, Set<DateTime>? painted) => CycleCalendar(
      month: month,
      today: today,
      selectedDate: _open,
      weekStart: weekStart,
      statusFor: painted == null
          ? statusFor
          : (day) => painted.contains(day)
                ? DayStatus.period
                : DayStatus.normal,
      likelihoodFor: painted == null ? likelihoodFor : null,
      hasLogFor: painted == null ? data.hasLogFor : null,
      onSelected: _openDay,
      onMonthChanged: _goToMonth,
      onTitleTap: session == null ? _toggleYear : null,
      onPaint: session?.paint,
    );
    return SizedBox(
      height: CycleCalendar.pageHeight(context, width) + _shadowRoom,
      child: PageView.builder(
        controller: _pages,
        physics: session == null
            ? const SpringPagePhysics()
            : const NeverScrollableScrollPhysics(),
        onPageChanged: _pageChanged,
        itemBuilder: (context, page) => Padding(
          padding: EdgeInsets.fromLTRB(side, 0, side, _shadowRoom),
          child: session == null
              ? grid(_monthOf(page), null)
              : ValueListenableBuilder<Set<DateTime>>(
                  valueListenable: session.days,
                  builder: (_, days, __) => grid(_monthOf(page), days),
                ),
        ),
      ),
    );
  }
}

/// Period days while they are being painted. Nothing is stored until Save.
class _PaintSession {
  _PaintSession(List<CycleEvent> periods, {required this.today})
    : _before = {
        for (final period in periods)
          ...calendarDayRange(period.startDate, period.lastRecordedDay),
      };

  final DateTime today;
  final Set<DateTime> _before;
  late final ValueNotifier<Set<DateTime>> days = ValueNotifier({..._before});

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
              builder: (context, _, __) => Row(
                children: [
                  Expanded(
                    child: GlassButton(
                      label: 'Cancel',
                      kind: GlassButtonKind.quiet,
                      expand: true,
                      onPressed: onCancel,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: GlassButton(
                      label: 'Save',
                      expand: true,
                      onPressed: session.changed ? onSave : null,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _UnderGrid extends StatelessWidget {
  const _UnderGrid({
    required this.summary,
    required this.empty,
    required this.onEdit,
  });

  final MonthSummary summary;
  final bool empty;
  final VoidCallback onEdit;

  static String _days(int count, String what) =>
      '$count $what ${count == 1 ? 'day' : 'days'}';

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GlassButton(
        key: const ValueKey('calendar-edit-periods'),
        label: empty ? 'Add period days' : 'Edit period days',
        icon: AppIcons.edit,
        kind: empty ? GlassButtonKind.primary : GlassButtonKind.tonal,
        expand: true,
        onPressed: onEdit,
      ),
      if (summary.periodDays + summary.loggedDays > 0)
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.md),
          child: Text(
            [
              if (summary.periodDays > 0)
                _days(summary.periodDays, 'recorded period'),
              if (summary.loggedDays > 0) _days(summary.loggedDays, 'logged'),
            ].join(', '),
            textAlign: TextAlign.center,
            style: AppTextStyles.footnote.copyWith(color: context.mutedColor),
          ),
        ),
    ],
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
          'Period: fuller is likelier',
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
                        dot: dot ? context.inkColor : null,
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
        before: i > 0 ? marks[i - 1].$2 : null,
        after: i < marks.length - 1 ? marks[i + 1].$2 : null,
        left: i > 0,
        right: i < marks.length - 1,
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
