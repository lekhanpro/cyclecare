import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../widgets/widgets.dart';
import '../application/cycle_tracker_controller.dart';
import 'home_status.dart';
import 'period_start_prompt.dart';

/// The one thing to do about a period right now, in one tap.
class HomeActions extends ConsumerWidget {
  const HomeActions({super.key, required this.data, required this.status});

  final CycleTrackerState data;
  final HomeStatus status;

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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = data.today;
    final active = data.activePeriod;

    Widget started({required bool lead, bool icon = true}) => GlassButton(
      key: const ValueKey('home-period-started'),
      label: 'Period started',
      icon: icon ? AppIcons.period : null,
      expand: true,
      kind: lead ? GlassButtonKind.primary : GlassButtonKind.tonal,
      semanticHint: 'Records a period starting today',
      onPressed: () => recordPeriodStart(context, ref, today),
    );
    Widget earlier({required bool quiet}) => GlassButton(
      key: const ValueKey('home-period-earlier'),
      label: quiet ? 'It started earlier' : 'Earlier day',
      kind: quiet ? GlassButtonKind.quiet : GlassButtonKind.glass,
      compact: quiet,
      expand: !quiet,
      onPressed: () => _choose(context, ref, title: 'When did it start?'),
    );

    if (active != null) {
      if (active.endRecorded) return const SizedBox.shrink();
      final lastDay = active.recordedToday
          ? today
          : addCalendarDays(today, -1);
      final ended = GlassButton(
        key: const ValueKey('home-period-ended'),
        label: active.recordedToday ? 'Today was the last day' : 'It has ended',
        expand: true,
        kind: active.recordedToday
            ? GlassButtonKind.glass
            : GlassButtonKind.tonal,
        semanticHint: 'Records ${shortDate(lastDay)} as the last day',
        onPressed: () => recordPeriodEnd(context, ref, lastDay),
      );
      if (active.recordedToday) {
        // On day one nobody needs to be asked about the end.
        return active.day == 1 ? const SizedBox.shrink() : ended;
      }
      return _Pair(
        GlassButton(
          key: const ValueKey('home-period-continues'),
          label: 'Still going',
          icon: AppIcons.period,
          expand: true,
          semanticHint: 'Records today as a period day',
          onPressed: () => recordPeriodDay(context, ref, today, on: true),
        ),
        ended,
      );
    }

    switch (status.moment) {
      case HomeMoment.empty:
        return GlassButton(
          key: const ValueKey('home-first-period'),
          label: 'Choose the day',
          icon: AppIcons.calendar,
          expand: true,
          onPressed: () => _choose(
            context,
            ref,
            title: 'First day of your last period',
          ),
        );
      case HomeMoment.due || HomeMoment.late:
        final answered =
            data.context.notYetOn != null &&
            isSameDate(data.context.notYetOn!, today);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (answered)
              started(lead: true)
            else
              _Pair(
                started(lead: true, icon: false),
                GlassButton(
                  key: const ValueKey('home-not-yet'),
                  label: 'Not yet',
                  expand: true,
                  kind: GlassButtonKind.glass,
                  onPressed: () async {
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
              ),
            earlier(quiet: true),
          ],
        );
      case HomeMoment.period || HomeMoment.ahead || HomeMoment.countOnly:
        return _Pair(
          started(lead: false, icon: false),
          earlier(quiet: false),
        );
    }
  }
}

/// Two equal buttons, stacked where they would no longer fit on one line.
class _Pair extends StatelessWidget {
  const _Pair(this.first, this.second);

  final Widget first;
  final Widget second;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
      return constraints.maxWidth < 310 * scale
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [first, const SizedBox(height: AppSpacing.sm), second],
            )
          : Row(
              children: [
                Expanded(child: first),
                const SizedBox(width: AppSpacing.md),
                Expanded(child: second),
              ],
            );
    },
  );
}
