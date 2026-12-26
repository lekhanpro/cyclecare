import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/app_settings_provider.dart';
import '../../../core/services/haptics.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../widgets/widgets.dart';
import '../application/cycle_tracker_controller.dart';
import '../application/life_stage_provider.dart';
import '../application/log_preferences_controller.dart';
import '../domain/month_summary.dart';
import 'calendar_day_sheet.dart';
import 'calendar_entries.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Every recorded day, newest first
//
// Ten years is over three thousand days, so only the rows near the screen
// exist: the list is worked out as plain dates and each row reads its own day.
// The month on top is found from the rows that are already laid out.
// ─────────────────────────────────────────────────────────────────────────────

class CalendarListView extends ConsumerStatefulWidget {
  const CalendarListView({super.key, required this.data});

  final CycleTrackerState data;

  @override
  ConsumerState<CalendarListView> createState() => _CalendarListViewState();
}

class _CalendarListViewState extends ConsumerState<CalendarListView> {
  final _scroll = ScrollController();
  final _list = GlobalKey();

  /// The month over the list, the one coming in under it, and how far that has
  /// pushed it up. The list ends below them, so nothing has to be covered.
  final _pinned = ValueNotifier<(DateTime, DateTime?, double)?>(null);
  DayFilter _filter = DayFilter.all;

  /// Days, newest first, with a heading before each month but the first, whose
  /// name is already over the list.
  late List<_Item> _items = _build();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_pin);
    _pinSoon();
  }

  @override
  void didUpdateWidget(CalendarListView old) {
    super.didUpdateWidget(old);
    if (!identical(old.data.logs, widget.data.logs) ||
        !identical(old.data.periods, widget.data.periods)) {
      _items = _build();
      _counts.clear();
      _pinSoon();
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    _pinned.dispose();
    super.dispose();
  }

  List<_Item> _build() {
    final days = {
      for (final log in widget.data.logs)
        if (_filter.keeps(log) && !log.date.isAfter(widget.data.today))
          calendarDay(log.date),
      if (_filter == DayFilter.all || _filter == DayFilter.period)
        for (final period in widget.data.periods)
          ...calendarDayRange(period.startDate, period.lastRecordedDay),
    }.toList()..sort((a, b) => b.compareTo(a));
    final items = <_Item>[];
    for (final day in days) {
      if (items.isNotEmpty &&
          (items.last.day.month != day.month ||
              items.last.day.year != day.year)) {
        items.add(_Item(DateTime(day.year, day.month), heading: true));
      }
      items.add(_Item(day));
    }
    return items;
  }

  final _counts = <DateTime, String>{};

  Widget _heading(DateTime day) {
    final month = DateTime(day.year, day.month);
    return _MonthHeading(
      month: month,
      count: _counts[month] ??= () {
        final summary = MonthSummary.of(
          month,
          statusFor: ref.read(dayStatusProvider),
          hasLogFor: widget.data.hasLogFor,
        );
        final period = summary.periodDays;
        return [
          if (period > 0) '$period period ${period == 1 ? 'day' : 'days'}',
          if (summary.loggedDays > 0) '${summary.loggedDays} logged',
        ].join(', ');
      }(),
    );
  }

  void _choose(DayFilter filter) {
    if (filter == _filter) return;
    setState(() {
      _filter = filter;
      _items = _build();
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _pinSoon();
  }

  void _pinSoon() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) _pin();
  });

  void _pin() {
    final list = _list.currentContext?.findRenderObject();
    if (list is! RenderSliverMultiBoxAdaptor || _items.isEmpty) {
      _pinned.value = null;
      return;
    }
    final top = list.constraints.scrollOffset;
    final height = _MonthHeading.heightOf(context);
    var month = _items.first.day;
    DateTime? next;
    var push = 0.0;
    for (
      var child = list.firstChild;
      child != null;
      child = list.childAfter(child)
    ) {
      final index = list.indexOf(child);
      if (index >= _items.length) break;
      final y = list.childScrollOffset(child)! - top;
      if (y >= 0) break;
      final item = _items[index];
      if (item.heading && y > -height) {
        // Half gone under the edge: the other half shows up here.
        next = item.day;
        push = -y;
        break;
      }
      month = item.day;
    }
    _pinned.value = (DateTime(month.year, month.month), next, push);
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final bottom = MediaQuery.paddingOf(context).bottom + AppSpacing.xxl;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          container: true,
          explicitChildNodes: true,
          label: 'Show',
          child: Wrap(
            spacing: 6,
            runSpacing: AppSpacing.xs,
            children: [
              for (final filter in DayFilter.values)
                _FilterChip(
                  filter: filter,
                  selected: filter == _filter,
                  onTap: () => _choose(filter),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Expanded(
          child: items.isEmpty
              ? SingleChildScrollView(
                  padding: EdgeInsets.only(
                    top: AppSpacing.xxxl,
                    bottom: bottom,
                  ),
                  child: Text(
                    _filter == DayFilter.all
                        ? 'Days you log show here.'
                        : 'Nothing logged here yet.',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.body(
                      fontSize: 15,
                    ).copyWith(color: context.mutedColor),
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ClipRect(
                      child: SizedBox(
                        height: _MonthHeading.heightOf(context),
                        child: ValueListenableBuilder(
                          valueListenable: _pinned,
                          builder: (context, pinned, _) => pinned == null
                              ? _heading(items.first.day)
                              : Stack(
                                  children: [
                                    for (final (month, y) in [
                                      (pinned.$1, 0.0),
                                      if (pinned.$2 case final next?)
                                        (next, _MonthHeading.heightOf(context)),
                                    ])
                                      Transform.translate(
                                        offset: Offset(0, y - pinned.$3),
                                        child: _heading(month),
                                      ),
                                  ],
                                ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: CustomScrollView(
                        key: const ValueKey('calendar-list'),
                        controller: _scroll,
                        slivers: [
                          SliverList.builder(
                            key: _list,
                            itemCount: items.length,
                            itemBuilder: (context, i) => items[i].heading
                                ? _heading(items[i].day)
                                : _DayRow(
                                    key: ValueKey(items[i].day),
                                    day: items[i].day,
                                    data: widget.data,
                                    filter: _filter,
                                  ),
                          ),
                          SliverPadding(
                            padding: EdgeInsets.only(bottom: bottom),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _Item {
  const _Item(this.day, {this.heading = false});
  final DateTime day;
  final bool heading;
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.filter,
    required this.selected,
    required this.onTap,
  });

  final DayFilter filter;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final roles = switch (filter) {
      DayFilter.period => AppTone.rose,
      DayFilter.symptoms => AppTone.violet,
      DayFilter.mood => AppTone.peach,
      DayFilter.all || DayFilter.notes => AppTone.neutral,
    }.of(context);
    final radius = BorderRadius.circular(AppRadii.pill);
    return SpringPressable(
      key: ValueKey('calendar-filter-${filter.name}'),
      onTap: () {
        Haptics.selection();
        onTap();
      },
      haptic: false,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      semanticLabel: filter.label,
      excludeChildSemantics: true,
      growth: 4,
      borderRadius: radius,
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Container(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 36),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: selected
                ? roles.surface
                : GlassTokens.well(Theme.of(context).brightness),
            borderRadius: radius,
            border: Border.all(
              color: selected ? roles.border : Colors.transparent,
              width: 1.5,
            ),
          ),
          child: Text(
            filter.label,
            textAlign: TextAlign.center,
            style: AppTextStyles.body(
              fontSize: 14,
              height: 1.2,
              fontWeight: FontWeight.w600,
            ).copyWith(color: context.inkColor),
          ),
        ),
      ),
    );
  }
}

class _MonthHeading extends StatelessWidget {
  const _MonthHeading({required this.month, required this.count});

  final DateTime month;

  /// Period and logged days, whatever the filter.
  final String count;

  static double heightOf(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(17) * 1.3 + AppSpacing.md * 2;

  @override
  Widget build(BuildContext context) => Container(
    height: heightOf(context),
    alignment: AlignmentDirectional.centerStart,
    child: Row(
      children: [
        Flexible(
          child: Semantics(
            header: true,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                monthLabel(month),
                maxLines: 1,
                style: AppTextStyles.heading(
                  fontSize: 17,
                  letterSpacing: -0.2,
                ).copyWith(color: context.inkColor),
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        // Large text needs the line for the month's name.
        if (MediaQuery.textScalerOf(context).scale(10) <= 13)
          Expanded(
            child: Text(
              count,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: AppTextStyles.footnote.copyWith(color: context.mutedColor),
            ),
          ),
      ],
    ),
  );
}

class _DayRow extends ConsumerWidget {
  const _DayRow({
    super.key,
    required this.day,
    required this.data,
    required this.filter,
  });

  final DateTime day;
  final CycleTrackerState data;
  final DayFilter filter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hidePrivate = ref.watch(logPrivacyProvider);
    final units = ref.watch(appSettingsSyncProvider.select((s) => s.units));
    final log = data.logFor(day);
    final period = data.periodFor(day);
    final lines = [
      if (log != null)
        ...dayLines(
          log,
          filter: filter,
          units: units,
          hidePrivate: hidePrivate,
        ),
    ];
    if (period != null &&
        (filter == DayFilter.all || filter == DayFilter.period)) {
      final number = calendarDaysBetween(period.startDate, day) + 1;
      final flow = lines.indexWhere((line) => line.tone == AppTone.rose);
      final text = 'Period day $number';
      flow < 0
          ? lines.insert(0, (tone: AppTone.rose, text: text))
          : lines[flow] = (
              tone: AppTone.rose,
              text: '$text, ${lines[flow].text.toLowerCase()}',
            );
    }
    final words = AppTextStyles.body(
      fontSize: 15,
      height: 1.35,
    ).copyWith(color: context.inkColor);
    final scale = MediaQuery.textScalerOf(context).scale(10) / 10;
    final radius = BorderRadius.circular(AppRadii.control + 4);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: SpringPressable(
        onTap: () => showDaySheet(context, ref, day),
        growth: -4,
        semanticLabel: [
          DateFormat.yMMMMEEEEd().format(day),
          for (final line in lines) line.text,
        ].join('. '),
        semanticHint: 'Opens this day',
        excludeChildSemantics: true,
        borderRadius: radius,
        child: DecoratedBox(
          decoration: GlassDecoration.of(
            context,
            material: GlassMaterial.thick,
            borderRadius: radius,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 46 * scale.clamp(1.0, 1.6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${day.day}',
                        style: AppTextStyles.heading(fontSize: 22, height: 1.1)
                            .copyWith(
                              color: day == data.today
                                  ? context.accent.text
                                  : context.inkColor,
                            ),
                      ),
                      Text(
                        DateFormat.E().format(day),
                        style: AppTextStyles.footnote.copyWith(
                          color: context.mutedColor,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Wrap(
                    spacing: AppSpacing.md,
                    runSpacing: AppSpacing.xs,
                    children: [
                      for (final line in lines)
                        Text.rich(
                          TextSpan(
                            children: [
                              WidgetSpan(
                                alignment: PlaceholderAlignment.middle,
                                child: Container(
                                  width: 9,
                                  height: 9,
                                  margin: const EdgeInsetsDirectional.only(
                                    end: 7,
                                  ),
                                  decoration: BoxDecoration(
                                    color: line.tone.of(context).solid,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                              TextSpan(text: line.text),
                            ],
                          ),
                          // A long note is read in full on its day.
                          maxLines: line.text.startsWith('“') ? 3 : null,
                          overflow: line.text.startsWith('“')
                              ? TextOverflow.ellipsis
                              : null,
                          style: words,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
