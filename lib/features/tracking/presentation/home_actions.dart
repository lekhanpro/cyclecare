import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_settings_provider.dart';
import '../../../core/providers/today_provider.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../widgets/widgets.dart';
import '../../birth_control/application/birth_control_controller.dart';
import '../application/cycle_tracker_controller.dart';
import '../application/life_stage_provider.dart';
import '../application/log_preferences_controller.dart';
import '../domain/life_stage.dart';
import 'calendar_screen.dart' show calendarEditRequestProvider;
import 'home_care.dart';
import 'home_status.dart';
import 'open_log.dart';
import 'period_start_prompt.dart';

/// The few things to do about the chosen day, each in one tap.
///
/// The first disc is the period, and its word says what a tap does: log a start,
/// count today, end it, or open the days to edit. Where the period asks a
/// question, its other answers are the pills underneath.
class HomeActions extends ConsumerWidget {
  const HomeActions({
    super.key,
    required this.data,
    required this.day,
    this.status,
  });

  final CycleTrackerState data;

  /// The day on the page. Another day than today is recorded on that day.
  final DateTime day;

  /// Null where a period cannot be started from here: in pregnancy bleeding is
  /// a reason to get help, not a period.
  final HomeStatus? status;

  /// Wide enough for "Symptoms" on one line at any text size.
  static const double _discWidth = 90;

  bool get _today => isSameDate(day, data.today);

  Future<void> _choose(
    BuildContext context,
    WidgetRef ref, {
    required String title,
  }) async {
    final day = await askPeriodDay(context, today: data.today, title: title);
    if (day != null && context.mounted) {
      await recordPeriodStart(context, ref, day);
    }
  }

  void _edit(BuildContext context, WidgetRef ref) {
    ref.read(calendarEditRequestProvider.notifier).state = day;
    context.go(AppRoutes.calendar);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final future = day.isAfter(data.today);
    final (period, answers) = status == null
        ? (null, const <Widget>[])
        : _period(context, ref);
    final goal = _byGoal(context, ref);
    final discs = [
      ?period,
      ItemDisc(
        width: _discWidth,
        key: const ValueKey('home-symptoms'),
        symbol: 'symptoms',
        label: 'Symptoms',
        tone: AppTone.violet,
        onTap: () => openLog(context, ref, day: day, section: 'symptoms'),
      ),
      // Four fit side by side. Where the goal brings two of its own, moods are in
      // the log card below.
      if (goal.length < 2)
        ItemDisc(
          width: _discWidth,
          key: const ValueKey('home-mood'),
          symbol: 'mood',
          label: 'Mood',
          tone: AppTone.peach,
          onTap: () => openLog(context, ref, day: day, section: 'mood'),
        ),
      ...goal,
    ];
    final large = MediaQuery.textScalerOf(context).scale(10) > 13;
    final row = large
        ? Wrap(
            alignment: WrapAlignment.spaceEvenly,
            runSpacing: AppSpacing.lg,
            children: discs,
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final disc in discs) Expanded(child: Center(child: disc)),
            ],
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (future)
          // Nothing can be recorded for a day that has not come.
          ExcludeSemantics(
            child: IgnorePointer(child: Opacity(opacity: 0.35, child: row)),
          )
        else
          row,
        if (answers.isNotEmpty && !future) ...[
          const SizedBox(height: AppSpacing.md),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: answers,
          ),
        ],
      ],
    );
  }

  (Widget, List<Widget>) _period(BuildContext context, WidgetRef ref) {
    final today = data.today;
    Widget disc(
      String key,
      String label,
      VoidCallback onTap, {
      required String says,
      String symbol = 'period',
    }) => ItemDisc(
      width: _discWidth,
      key: ValueKey(key),
      symbol: symbol,
      label: label,
      tone: AppTone.rose,
      solid: true,
      semanticLabel: '$label. $says',
      onTap: onTap,
    );
    Widget edit() => disc(
      'home-period-edit',
      'Edit period',
      () => _edit(context, ref),
      says: 'Opens the period days in the calendar',
      symbol: 'goal_track_cycle',
    );

    if (!_today) {
      return (
        data.periodFor(day) != null
            ? edit()
            : disc(
                'home-period-day',
                'Add period',
                () => recordPeriodDay(context, ref, day, on: true),
                says: 'Records ${shortDate(day)} as a period day',
              ),
        const [],
      );
    }

    final active = data.activePeriod;
    if (active != null) {
      // On day one nobody needs to be asked about the end.
      if (active.endRecorded || (active.recordedToday && active.day == 1)) {
        return (edit(), const []);
      }
      if (active.recordedToday) {
        return (
          disc(
            'home-period-ended',
            'Ends today',
            () => recordPeriodEnd(context, ref, today),
            says: 'Records today as the last day',
            symbol: 'period_ended',
          ),
          const [],
        );
      }
      final last = addCalendarDays(today, -1);
      return (
        disc(
          'home-period-continues',
          'Still going',
          () => recordPeriodDay(context, ref, today, on: true),
          says: 'Records today as a period day',
        ),
        [
          ItemPill(
            key: const ValueKey('home-period-ended'),
            label: 'It has ended',
            symbol: 'period_ended',
            tone: AppTone.rose,
            semanticHint: 'Records ${shortDate(last)} as the last day',
            onTap: () => recordPeriodEnd(context, ref, last),
          ),
        ],
      );
    }

    if (status!.moment == HomeMoment.empty) {
      return (
        disc(
          'home-first-period',
          'Add period',
          () => _choose(context, ref, title: 'First day of your last period'),
          says: 'Asks for the first day of your last period',
        ),
        const [],
      );
    }

    final started = disc(
      'home-period-started',
      'Log period',
      () => recordPeriodStart(context, ref, today),
      says: 'Records a period starting today',
    );
    if (status!.moment != HomeMoment.due && status!.moment != HomeMoment.late) {
      return (started, const []);
    }
    final answered =
        data.context.notYetOn != null &&
        isSameDate(data.context.notYetOn!, today);
    return (
      started,
      [
        if (!answered)
          ItemPill(
            key: const ValueKey('home-not-yet'),
            label: 'Not yet',
            symbol: 'late_period',
            onTap: () async {
              await ref
                  .read(cycleTrackerControllerProvider.notifier)
                  .confirmNoPeriodYet();
              if (!context.mounted) return;
              showAppToast(
                context,
                message: 'Noted. Your estimate allows for it.',
                kind: ToastKind.info,
              );
            },
          ),
        ItemPill(
          key: const ValueKey('home-period-earlier'),
          label: 'It started earlier',
          symbol: 'goal_track_cycle',
          tone: AppTone.rose,
          onTap: () => _choose(context, ref, title: 'When did it start?'),
        ),
      ],
    );
  }

  /// One or two more, by what the person is here for.
  List<Widget> _byGoal(BuildContext context, WidgetRef ref) {
    final stage = ref.watch(estimatePolicyProvider.select((p) => p.stage));
    if (stage == LifeStage.tryingToConceive) {
      return [
        ItemDisc(
          width: _discWidth,
          key: const ValueKey('home-temperature'),
          symbol: 'temperature',
          label: 'Temp',
          semanticLabel: 'Temperature',
          tone: AppTone.teal,
          onTap: () => openLog(context, ref, day: day, section: 'body'),
        ),
        if (!ref.watch(logPrivacyProvider))
          ItemDisc(
            width: _discWidth,
            key: const ValueKey('home-sex'),
            symbol: 'intimacy_partnered',
            label: 'Sex',
            tone: AppTone.magenta,
            onTap: () => openLog(context, ref, day: day, section: 'intimacy'),
          ),
      ];
    }
    final pill = HomeCareCard.pills.contains(
      ref.watch(birthControlProvider.select((s) => s.valueOrNull?.method)),
    );
    if (pill && _today) {
      final taken =
          ref.watch(
            birthControlCheckInsProvider.select(
              (all) => all[bcDateKey(ref.read(todayProvider))],
            ),
          ) ==
          true;
      final pack = ref.watch(pillPackProvider);
      final position = pack.dayOfPack(data.today);
      final pause = position != null && pack.isBreakDay(position);
      return [
        ItemDisc(
          width: _discWidth,
          key: const ValueKey('home-pill'),
          symbol: 'pill_pack',
          label: taken
              ? 'Pill taken'
              : pause
              ? 'Pill break'
              : 'Take pill',
          semanticLabel: taken
              ? 'Pill taken today. Removes the mark'
              : pause
              ? 'Break day in your pack. Marks a pill as taken'
              : 'Pill not marked yet. Marks today’s as taken',
          tone: AppTone.sage,
          selected: taken,
          onTap: () => markPill(context, ref, !taken),
        ),
      ];
    }
    return [
      ItemDisc(
        width: _discWidth,
        key: const ValueKey('home-water'),
        symbol: 'water',
        label: 'Water',
        semanticLabel: _today ? 'Water. Adds a glass' : 'Water',
        tone: AppTone.blue,
        onTap: _today
            ? () => addWater(
                context,
                ref,
                // A glass: 250 ml, or 8 oz.
                ref.read(appSettingsSyncProvider).units.volume.quickAdds[1],
              )
            : () => openLog(context, ref, day: day, section: 'rest'),
      ),
    ];
  }
}
