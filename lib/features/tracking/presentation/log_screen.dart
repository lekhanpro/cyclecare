import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_settings_provider.dart';
import '../../../core/providers/today_provider.dart';
import '../../../core/router/app_router.dart';
import '../../../core/router/rising_screen.dart';
import '../../../core/services/haptics.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../widgets/widgets.dart';
import '../application/cycle_tracker_controller.dart';
import '../application/life_stage_provider.dart';
import '../application/log_autosave_controller.dart';
import '../application/log_preferences_controller.dart';
import '../domain/log_edit.dart';
import '../domain/logging_catalog.dart';
import '../domain/period_editing.dart';
import 'calendar_day_sheet.dart' show markedStatusProvider;
import 'log_day_page.dart';
import 'log_fields.dart';
import 'log_header.dart';
import 'log_rail.dart';
import 'log_search_sheet.dart';
import 'period_start_prompt.dart';

// ─────────────────────────────────────────────────────────────────────────────
// The log
//
// Opened over the screen in view, on one day, and saved as it is tapped. The
// header, the week and the categories stay still; the day under them scrolls,
// and a swipe sideways brings the next one. Everything that can be recorded is
// on that page, in the open.
//
// Changes go out as [LogEdit]s. The screen never holds a copy of the day, so
// nothing recorded elsewhere can be overwritten from here.
//
// Not logged is never zero. An untouched field shows nothing and is not
// counted anywhere.
// ─────────────────────────────────────────────────────────────────────────────

class LogScreen extends ConsumerStatefulWidget {
  const LogScreen({super.key, this.section});

  /// A group of the catalogue to open at.
  final String? section;

  @override
  ConsumerState<LogScreen> createState() => _LogScreenState();
}

class _LogScreenState extends ConsumerState<LogScreen> {
  late final LogAutosaveController _autosave = ref.read(
    logAutosaveProvider.notifier,
  );

  PageController? _pager;

  /// The day in view. The tracker's selected day follows it once a swipe has
  /// come to rest.
  DateTime? _day;
  DateTime _today = DateTime(1970);

  /// The section to open at, until the first page has it.
  late String? _openAt = widget.section;

  final _active = ValueNotifier<String?>(null);
  final _pages = <DateTime, GlobalKey<LogDayPageState>>{};

  /// Steps back there already were for each day when the log was opened. More
  /// than that means something was changed on this visit.
  late final Map<DateTime, int> _undoAtOpen;

  /// Questions about bleeding live in [LogAutosaveState.offers], so they
  /// outlast this screen.
  final _keptOpen = <DateTime>{};

  /// Why the last change to a field was refused, by field id.
  final _errors = <String, String>{};

  /// The last tap recorded a symptom for the first time ever: say that it can
  /// be told how strong it was.
  bool _teaching = false;

  CycleTrackerController get _tracker =>
      ref.read(cycleTrackerControllerProvider.notifier);

  @override
  void initState() {
    super.initState();
    // Read while `ref` can be, for [dispose].
    _undoAtOpen = {
      for (final MapEntry(:key, :value) in _autosave.stepsBack.entries)
        key: value.length,
    };
    // Loads before the first symptom is tapped.
    ref.read(logStrengthTaughtProvider);
  }

  @override
  void dispose() {
    // However the log was left, what was tapped is written now. Not during a
    // build.
    Future.microtask(_autosave.flush);
    _pager?.dispose();
    _active.dispose();
    super.dispose();
  }

  // ── Changes ────────────────────────────────────────────────────────────────

  void _edit(DateTime day, List<LogEdit> edits) {
    final issue = _autosave.edit(day, edits);
    final first =
        issue == null &&
        edits.any((edit) => edit.on && hasLogStrength(edit.field)) &&
        !ref.read(logStrengthTaughtProvider);
    if (first) {
      unawaited(ref.read(logStrengthTaughtProvider.notifier).done());
    }
    setState(() {
      _teaching = first;
      for (final edit in edits) {
        _errors.remove(edit.field.id);
        if (edit.field.id == 'flow') _keptOpen.remove(day);
      }
      if (issue != null &&
          (edits.first.field.kind == LogFieldKind.text ||
              edits.first.field.kind == LogFieldKind.textarea)) {
        _errors[edits.first.field.id] = logIssueText(issue);
      }
    });
    if (issue != null && _errors.isEmpty) showLogIssue(context, issue);
  }

  void _undo(DateTime day) {
    Haptics.selection();
    setState(_errors.clear);
    _autosave.undo(day);
  }

  void _onBleeding(LogBleedingEvent event) {
    final change = event.change;
    if (change != null) showPeriodChangeToast(context, _tracker, change);
  }

  /// Writes what is waiting once the page has gone from the router's own
  /// record. A save makes the router look at its pages again, and one it had not
  /// yet noted as closed would open again.
  void _flushAfterClosing() {
    final autosave = _autosave;
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => Future.microtask(autosave.flush),
    );
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _close() {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.maybePop();
    } else {
      GoRouter.maybeOf(context)?.go(AppRoutes.home);
    }
  }

  // ── Days ───────────────────────────────────────────────────────────────────

  int _pageOf(DateTime day) => calendarDaysBetween(day, _today);

  void _show(DateTime day) {
    if (day == _day) return;
    unawaited(_autosave.flush());
    setState(() {
      _day = day;
      _teaching = false;
      _errors.clear();
    });
    _active.value = null;
  }

  /// Turns to [day]: the next page slides in, a day further off is just there.
  void _goTo(DateTime day) {
    if (day.isAfter(_today)) return;
    final before = _day;
    _show(day);
    unawaited(_tracker.selectDate(day));
    final pager = _pager;
    if (pager == null || !pager.hasClients) return;
    final page = _pageOf(day);
    if (before != null &&
        calendarDaysBetween(before, day).abs() == 1 &&
        !Motion.of(context).reduced) {
      unawaited(
        pager.animateToPage(
          page,
          duration: const Duration(milliseconds: 340),
          curve: AppCurves.out,
        ),
      );
    } else {
      pager.jumpToPage(page);
    }
  }

  void _onPage(int page) {
    final day = addCalendarDays(_today, -page);
    if (day == _day) return;
    Haptics.scrub();
    _show(day);
  }

  Future<void> _pickDay() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(_today.year - 60),
      lastDate: _today,
      helpText: 'Which day?',
    );
    if (picked != null && mounted) _goTo(dateOnly(picked));
  }

  LogDayPageState? get _page => _pages[_day]?.currentState;

  Future<void> _search() async {
    final day = _day;
    if (day == null) return;
    final field = await showLogSearchSheet(context, day);
    if (field != null && mounted) unawaited(_page?.jumpToField(field));
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    ref.listen(logAutosaveProvider.select((s) => s.event), (_, event) {
      if (event != null) _onBleeding(event);
    });
    final state = ref.watch(cycleTrackerControllerProvider);
    final data = state.valueOrNull;
    return PopScope(
      onPopInvokedWithResult: (popped, _) {
        if (popped) _flushAfterClosing();
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        // The page runs on under the pill, and is told how tall it is.
        extendBody: true,
        bottomNavigationBar: data == null || _day == null
            ? null
            : _Shelf(
                undoAtOpen: _undoAtOpen,
                day: _day!,
                hint: _teaching
                    ? 'Tap again for light, medium or strong.'
                    : null,
                onUndo: _undo,
                onDone: _close,
              ),
        body: SafeArea(
          bottom: false,
          child: data != null
              ? _log(data)
              : state.hasError
              ? _aside(
                  EmptyStateView(
                    icon: AppIcons.warning,
                    title: 'Could not open your log',
                    message: 'Nothing was changed. Try again in a moment.',
                    actionLabel: 'Try again',
                    actionIcon: AppIcons.undo,
                    onAction: () =>
                        ref.invalidate(cycleTrackerControllerProvider),
                  ),
                )
              : _aside(
                  const SkeletonListRows(
                    count: 6,
                    semanticLabel: 'Loading your log',
                  ),
                ),
        ),
      ),
    );
  }

  static double _side(double width) => width > AppLayout.maxContentWidth
      ? (width - AppLayout.maxContentWidth) / 2 + AppSpacing.xxl
      : width < AppLayout.narrowWidth
      ? AppSpacing.md
      : AppSpacing.lg;

  /// Loading, or a failure to load: still a screen that can be closed.
  Widget _aside(Widget child) => ListView(
    padding: const EdgeInsets.all(AppSpacing.lg),
    children: [
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: GlassIconButton(
          key: const ValueKey('log-close'),
          icon: AppIcons.close,
          semanticLabel: 'Close the log',
          onTap: _close,
        ),
      ),
      const SizedBox(height: AppSpacing.xxl),
      child,
    ],
  );

  Widget _log(CycleTrackerState data) {
    _today = ref.watch(todayProvider);
    final selected = dateOnly(data.selectedDate);
    // A day that has not happened has nothing to observe.
    final wanted = selected.isAfter(_today) ? _today : selected;
    final day = _day ??= wanted;
    final pager = _pager ??= PageController(initialPage: _pageOf(day));
    // At midnight the tracker's selected day follows today. The log stays on
    // the day being filled in: later taps belong to it, not to a new, empty
    // day.
    ref.listen(todayProvider, (before, now) {
      _rolledOver = before != null && _day == before ? (before, now) : null;
    });
    ref.listen(
      cycleTrackerControllerProvider.select((s) => s.valueOrNull?.selectedDate),
      (_, next) {
        // Chosen somewhere else: a widget, a reminder.
        if (next == null) return;
        final day = dateOnly(next).isAfter(_today) ? _today : dateOnly(next);
        final rolled = _rolledOver;
        _rolledOver = null;
        if (rolled != null && rolled.$2 == day && rolled.$1 == _day) return;
        if (day != _day && !_swiping) _goTo(day);
      },
    );
    // Midnight moves every day one page further.
    if (pager.hasClients &&
        !pager.position.isScrollingNotifier.value &&
        pager.page?.round() != _pageOf(day)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && pager.hasClients) pager.jumpToPage(_pageOf(_day!));
      });
    }
    final autosave = ref.watch(logAutosaveProvider);
    final stage = ref.watch(estimatePolicyProvider.select((p) => p.stage));
    final groups = watchLogDayGroups(ref, autosave.view(day, data.logFor(day)));
    final sections = groups.sections;

    return LayoutBuilder(
      builder: (context, constraints) {
        final side = _side(constraints.maxWidth);
        // In a short window, or over a keyboard, the week gives its place to
        // the page. The arrows and the date still change the day.
        final roomy = constraints.maxHeight >= 520;
        return Column(
          children: [
            RisingScreenHandle(
              child: Column(
                children: [
                  const _Grabber(),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: side),
                    child: LogHeader(
                      day: day,
                      today: _today,
                      cycleDay: logCycleDay(data, day, stage),
                      status: autosave.failed
                          ? LogSaveStatus.failed
                          : autosave.isPending(day)
                          ? LogSaveStatus.saving
                          : autosave.saved.contains(day)
                          ? LogSaveStatus.saved
                          : LogSaveStatus.idle,
                      onClose: _close,
                      onStep: (step) => _goTo(addCalendarDays(day, step)),
                      onPickDay: _pickDay,
                      onSearch: _search,
                    ),
                  ),
                  if (roomy)
                    Padding(
                      padding: EdgeInsets.fromLTRB(side, 6, side, 0),
                      child: LogWeekStrip(
                        selected: day,
                        today: _today,
                        weekStart: ref.watch(
                          appSettingsSyncProvider.select((s) => s.weekStart),
                        ),
                        // The marks the calendar and Home use: no fertile days
                        // while late, no hidden ovulation day.
                        statusFor: ref.watch(markedStatusProvider),
                        hasLogFor: data.hasLogFor,
                        onSelected: _goTo,
                      ),
                    ),
                  LogRail(
                    items: sections,
                    active: _active,
                    padding: side,
                    onSelected: (id) => _page?.jumpTo(id),
                  ),
                ],
              ),
            ),
            Expanded(
              child: NotificationListener<ScrollNotification>(
                onNotification: _onPagerScroll,
                child: PageView.builder(
                  key: const ValueKey('log-days'),
                  controller: pager,
                  // Earlier days lie to the left, as on a calendar.
                  reverse: true,
                  onPageChanged: _onPage,
                  itemCount: _pageOf(DateTime(_today.year - 60)) + 1,
                  itemBuilder: (context, page) =>
                      _dayPage(data, addCalendarDays(_today, -page), side),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  bool _swiping = false;

  /// The day in view when today moved on, and the new today, until the
  /// tracker's selected day has followed.
  (DateTime, DateTime)? _rolledOver;

  bool _onPagerScroll(ScrollNotification note) {
    if (note.depth != 0 || note.metrics.axis != Axis.horizontal) return false;
    if (note is ScrollStartNotification) {
      _swiping = true;
    } else if (note is ScrollEndNotification) {
      _swiping = false;
      final day = _day;
      final selected = ref
          .read(cycleTrackerControllerProvider)
          .valueOrNull
          ?.selectedDate;
      if (day != null && selected != null && dateOnly(selected) != day) {
        unawaited(_tracker.selectDate(day));
      }
      // A swipe that went back again finds its page where it was left.
      _page?.markSection();
    }
    return false;
  }

  Widget _dayPage(CycleTrackerState data, DateTime day, double side) {
    final openAt = day == _day ? _openAt : null;
    if (openAt != null) _openAt = null;
    return LogDayPage(
      key: _pages[day] ??= GlobalKey(debugLabel: 'log-day-$day'),
      day: day,
      data: data,
      side: side,
      active: day == _day ? _active : _idle,
      offer: ref.read(logAutosaveProvider).offers[day],
      keptOpen: _keptOpen.contains(day),
      errors: day == _day ? _errors : const {},
      openAt: openAt,
      onEdit: (edits) => _edit(day, edits),
      onOfferAnswered: () => _autosave.settleOffer(day),
      onKeepOpen: () => setState(() => _keptOpen.add(day)),
      onDeleted: () => _autosave.settleOffer(day),
    );
  }

  /// For a page on its way in or out, which does not move the rail.
  static final _idle = ValueNotifier<String?>(null);
}

class _Grabber extends StatelessWidget {
  const _Grabber();

  @override
  Widget build(BuildContext context) => Container(
    width: 38,
    height: 5,
    margin: const EdgeInsets.only(top: 8, bottom: 2),
    decoration: BoxDecoration(
      color: context.inkColor.withValues(alpha: 0.2),
      borderRadius: BorderRadius.circular(AppRadii.pill),
    ),
  );
}

/// "Done", and the way back from the last change, once there is one. Everything
/// is saved already: this only closes the log.
class _Shelf extends ConsumerWidget {
  const _Shelf({
    required this.undoAtOpen,
    required this.day,
    required this.hint,
    required this.onUndo,
    required this.onDone,
  });

  final Map<DateTime, int> undoAtOpen;
  final DateTime day;

  /// Something worth knowing about the last tap.
  final String? hint;
  final ValueChanged<DateTime> onUndo;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final autosave = ref.watch(logAutosaveProvider);
    bool changed(DateTime day) =>
        (autosave.undo[day]?.length ?? 0) > (undoAtOpen[day] ?? 0);
    final up =
        MediaQuery.viewInsetsOf(context).bottom == 0 &&
        autosave.undo.keys.any(changed);
    final canUndo = changed(day);
    return IgnorePointer(
      ignoring: !up,
      child: ExcludeSemantics(
        excluding: !up,
        child: SpringBuilder(
          value: up ? 0 : 1,
          spring: up ? AppSprings.sheetIn : AppSprings.sheetOut,
          builder: (context, t, child) => t >= 1
              // Keeps its height, so the page under it never moves.
              ? Visibility(
                  visible: false,
                  maintainSize: true,
                  maintainState: true,
                  maintainAnimation: true,
                  child: child!,
                )
              : FractionalTranslation(
                  translation: Offset(0, 1.3 * t),
                  child: child,
                ),
          child: SafeArea(
            top: false,
            minimum: const EdgeInsets.only(bottom: AppSpacing.md),
            child: Align(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.sm,
                    AppSpacing.lg,
                    0,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (hint != null) _Hint(hint!),
                      Row(
                        children: [
                          if (canUndo) ...[
                            GlassIconButton(
                              key: const ValueKey('log-undo'),
                              icon: AppIcons.undo,
                              semanticLabel: 'Undo last change',
                              size: AppLayout.buttonHeight,
                              blur: true,
                              onTap: () => onUndo(day),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                          ],
                          Expanded(
                            child: GlassButton(
                              key: const ValueKey('log-done'),
                              label: 'Done',
                              expand: true,
                              onPressed: onDone,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
    child: Semantics(
      liveRegion: true,
      child: GlassSurface(
        key: const ValueKey('log-strength-hint'),
        tone: GlassTone.chrome,
        // The pill under it stands out enough; the page is not read again.
        readsBackdrop: false,
        borderRadius: BorderRadius.circular(AppRadii.control),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: AppTextStyles.body(
            fontSize: 14,
            height: 1.3,
            fontWeight: FontWeight.w500,
          ).copyWith(color: context.inkColor),
        ),
      ),
    ),
  );
}
