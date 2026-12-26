import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_settings_provider.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../widgets/widgets.dart';
import '../application/cycle_tracker_controller.dart';
import '../application/life_stage_provider.dart';
import '../domain/cycle_glance.dart';
import 'calendar_screen.dart' show calendarEditRequestProvider;

/// Averages with the usual range beside them, and the last three cycles as one
/// dot a day.
class HomeMyCycles extends ConsumerWidget {
  const HomeMyCycles({
    super.key,
    required this.data,
    this.fertility = true,
    this.running = true,
  });

  final CycleTrackerState data;

  /// False while the person asked not to see fertile days.
  final bool fertility;

  /// False where the cycle going on is already drawn elsewhere on the page.
  final bool running;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final policy = ref.watch(estimatePolicyProvider);
    final settings = ref.watch(appSettingsSyncProvider);
    final born = data.preferences.profileBirthYear;
    final glance = CycleGlance.of(
      periods: data.periods,
      today: data.today,
      policy: policy,
      prediction: data.prediction,
      lutealLength: data.prediction?.lutealLength ?? 13,
      showFertile: fertility && settings.showFertileWindow,
      showOvulation: fertility && settings.showOvulation,
      marks: settings.showDeviationNotices,
      age: born == null ? null : data.today.year - born,
      context: data.context,
    );
    if (!glance.hasEnough) return _first(context, ref);
    final cycles = [
      for (final cycle in glance.cycles)
        if (running || !cycle.running) cycle,
    ];
    final shown = {for (final cycle in cycles) ...cycle.days};
    return Column(
      key: const ValueKey('home-my-cycles'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: 'My cycles',
          actionLabel: 'See all',
          onAction: () => context.go(AppRoutes.insights),
          padding: _headPadding(context),
        ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _averages(context, glance),
              for (final cycle in cycles)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.lg),
                  child: _CycleRow(
                    cycle: cycle,
                    longest: cycles.map((c) => c.length).reduce(math.max),
                  ),
                ),
              const SizedBox(height: AppSpacing.lg),
              _Key(shown),
            ],
          ),
        ),
      ],
    );
  }

  /// The action's own height is gap enough until the words need more.
  static EdgeInsets _headPadding(BuildContext context) => EdgeInsets.only(
    bottom: MediaQuery.textScalerOf(context).scale(10) > 13 ? 10 : 0,
  );

  Widget _averages(BuildContext context, CycleGlance glance) {
    final usual = glance.usual;
    final cycle = _Average(
      label: 'Average cycle',
      days: usual.cycle!,
      mark: usual.cycleMark,
      words: usual.cycleWords,
    );
    final period = usual.period == null
        ? null
        : _Average(
            label: 'Average period',
            days: usual.period!,
            mark: usual.periodMark,
            words: usual.periodWords,
          );
    return MediaQuery.textScalerOf(context).scale(10) > 13
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              cycle,
              if (period != null) ...[
                const SizedBox(height: AppSpacing.md),
                period,
              ],
            ],
          )
        : IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: cycle),
                if (period != null) ...[
                  const SizedBox(width: AppSpacing.md),
                  Expanded(child: period),
                ],
              ],
            ),
          );
  }

  /// Before two finished cycles there is no average, only a way to have one.
  Widget _first(BuildContext context, WidgetRef ref) => Column(
    key: const ValueKey('home-my-cycles'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SectionHeader(title: 'My cycles'),
      AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Two finished cycles give you averages here.',
              style: AppTextStyles.callout.copyWith(color: context.inkColor),
            ),
            const SizedBox(height: AppSpacing.md),
            GlassButton(
              key: const ValueKey('home-add-past'),
              label: 'Add past periods',
              icon: AppIcons.calendar,
              kind: GlassButtonKind.tonal,
              expand: true,
              onPressed: () {
                final oldest = data.periods.isEmpty
                    ? data.today
                    : data.periods
                          .map((p) => p.startDate)
                          .reduce((a, b) => a.isBefore(b) ? a : b);
                ref.read(calendarEditRequestProvider.notifier).state =
                    addCalendarDays(oldest, -28);
                context.go(AppRoutes.calendar);
              },
            ),
          ],
        ),
      ),
    ],
  );
}

class _Average extends StatelessWidget {
  const _Average({
    required this.label,
    required this.days,
    required this.mark,
    required this.words,
  });

  final String label;
  final int days;
  final UsualMark? mark;
  final String? words;

  @override
  Widget build(BuildContext context) {
    final good = mark == UsualMark.usual;
    final tone = switch (mark) {
      UsualMark.usual => AppTone.sage,
      UsualMark.notYet => AppTone.neutral,
      _ => AppTone.honey,
    }.of(context);
    return MergeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: GlassTokens.well(Theme.of(context).brightness),
          borderRadius: BorderRadius.circular(AppRadii.control),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: AppTextStyles.footnote.copyWith(
                  color: context.mutedColor,
                ),
              ),
              Text.rich(
                TextSpan(
                  text: '$days',
                  children: [
                    TextSpan(
                      text: ' days',
                      style: AppTextStyles.body(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                      ).copyWith(color: context.mutedColor),
                    ),
                  ],
                ),
                style: AppTextStyles.heading(
                  fontSize: 30,
                  height: 1.25,
                  letterSpacing: -0.8,
                ).copyWith(color: context.inkColor),
              ),
              if (mark != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      good
                          ? AppIcons.checkCircle
                          : mark == UsualMark.notYet
                          ? AppIcons.hourglass
                          : AppIcons.info,
                      size: 17,
                      color: tone.ink,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        words!,
                        style: AppTextStyles.caption.copyWith(
                          color: context.inkColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _CycleRow extends StatelessWidget {
  const _CycleRow({required this.cycle, required this.longest});

  final GlanceCycle cycle;
  final int longest;

  @override
  Widget build(BuildContext context) {
    final end = addCalendarDays(cycle.start, cycle.length - 1);
    final title = cycle.running
        ? 'Now, day ${cycle.length}'
        : '${cycle.length} days';
    final dates = cycle.running
        ? 'Since ${shortDate(cycle.start)}'
        : '${shortDate(cycle.start)} to ${shortDate(end)}';
    final bled = cycle.days.where((d) => d == GlanceDay.period).length;
    final egg = cycle.days.indexOf(GlanceDay.ovulation) + 1;
    return Semantics(
      label:
          '$title. $dates. Period $bled ${bled == 1 ? 'day' : 'days'}'
          '${egg > 0 ? '. Ovulation around day $egg, estimated' : ''}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              Text(
                title,
                style: AppTextStyles.body(
                  fontSize: 15,
                  height: 1.3,
                  fontWeight: FontWeight.w600,
                ).copyWith(color: context.inkColor),
              ),
              Text(
                dates,
                style: AppTextStyles.footnote.copyWith(
                  color: context.mutedColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          CustomPaint(
            size: const Size(double.infinity, 10),
            painter: CycleDotsPainter(
              days: cycle.days,
              across: longest.clamp(28, 90),
              colors: PhaseColors.of(context),
              plain: context.mutedColor.withValues(alpha: 0.28),
            ),
          ),
        ],
      ),
    );
  }
}

/// One dot for each day. Recorded days are solid; the estimated fertile days
/// are rings, so the two are told apart without colour.
class CycleDotsPainter extends CustomPainter {
  const CycleDotsPainter({
    required this.days,
    required this.across,
    required this.colors,
    required this.plain,
  });

  final List<GlanceDay> days;

  /// Days the full width stands for, the same in every row.
  final int across;
  final PhaseColors colors;
  final Color plain;

  @override
  void paint(Canvas canvas, Size size) {
    final pitch = math.min(size.width / across, 13.0);
    final r = math.min(pitch * 0.38, 4.6);
    for (final (i, day) in days.take(across).indexed) {
      paintDay(canvas, Offset(pitch * (i + 0.5), size.height / 2), r, day);
    }
  }

  void paintDay(Canvas canvas, Offset at, double r, GlanceDay day) {
    switch (day) {
      case GlanceDay.period:
        canvas.drawCircle(at, r, Paint()..color = colors.period.fill);
      case GlanceDay.plain:
        canvas.drawCircle(at, r * 0.82, Paint()..color = plain);
      case GlanceDay.fertile:
        canvas.drawCircle(
          at,
          r - 0.8,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..color = colors.fertile.fill,
        );
      case GlanceDay.ovulation:
        canvas.drawCircle(at, r * 1.12, Paint()..color = colors.ovulation.fill);
    }
  }

  @override
  bool shouldRepaint(CycleDotsPainter old) =>
      old.days != days ||
      old.across != across ||
      old.plain != plain ||
      old.colors.brightness != colors.brightness;
}

class _Key extends StatelessWidget {
  const _Key(this.shown);
  final Set<GlanceDay> shown;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Wrap(
      spacing: AppSpacing.lg,
      runSpacing: AppSpacing.xs,
      children: [
        for (final (day, label) in const [
          (GlanceDay.period, 'Period'),
          (GlanceDay.fertile, 'Fertile est.'),
          (GlanceDay.ovulation, 'Ovulation est.'),
        ])
          if (shown.contains(day))
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CustomPaint(
                  size: const Size(12, 12),
                  painter: CycleDotsPainter(
                    days: [day],
                    across: 1,
                    colors: PhaseColors.of(context),
                    plain: context.mutedColor,
                  ),
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    label,
                    style: AppTextStyles.caption.copyWith(
                      color: context.mutedColor,
                    ),
                  ),
                ),
              ],
            ),
      ],
    ),
  );
}
