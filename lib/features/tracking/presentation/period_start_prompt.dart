import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../widgets/widgets.dart';
import '../application/cycle_tracker_controller.dart';
import '../domain/period_editing.dart';

/// Query value the "Period started" launcher shortcut and home-screen widget
/// open Home with (`/home?action=period-start`, see launch_routes.dart).
const String kPeriodStartAction = 'period-start';

/// Handles `?action=period-start` once Home is showing.
///
/// A shortcut tap can be accidental, so nothing is recorded until the person
/// confirms in a sheet. A period already recorded for today is reported rather
/// than duplicated. The action is then removed from the location, so going
/// back to Home later never asks again.
class PeriodStartActionHandler extends ConsumerStatefulWidget {
  const PeriodStartActionHandler({
    super.key,
    required this.action,
    required this.child,
  });

  final String? action;
  final Widget child;

  @override
  ConsumerState<PeriodStartActionHandler> createState() =>
      _PeriodStartActionHandlerState();
}

class _PeriodStartActionHandlerState
    extends ConsumerState<PeriodStartActionHandler> {
  bool _handled = false;

  @override
  void initState() {
    super.initState();
    _maybeHandle();
  }

  @override
  void didUpdateWidget(PeriodStartActionHandler oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.action != oldWidget.action) {
      _handled = false;
      _maybeHandle();
    }
  }

  void _maybeHandle() {
    if (_handled || widget.action != kPeriodStartAction) return;
    _handled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await confirmPeriodStartToday(context, ref);
      if (mounted) context.go(AppRoutes.home);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Records a period start on [date], asking when it may be the last period
/// still going, and offers an undo. Returns true when something was saved.
Future<bool> recordPeriodStart(
  BuildContext context,
  WidgetRef ref,
  DateTime date,
) async {
  final controller = ref.read(cycleTrackerControllerProvider.notifier);
  return _recordPeriod(
    context,
    controller,
    (decision) => controller.startPeriod(date, decision: decision),
  );
}

/// Bleeding came at a time that may or may not be a new period: asks over the
/// page in view, and records the start on a yes. True or false once answered,
/// null when the sheet was put away.
Future<bool?> askPeriodStart(
  BuildContext context,
  WidgetRef ref,
  DateTime day,
) async {
  final yes = await showAppSheet<bool>(
    context: context,
    title: 'Is this a period?',
    child: Builder(
      builder: (sheet) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Your bleeding is saved. If this is a period, your dates will '
            'be worked out from this day.',
            style: AppTextStyles.body(
              fontSize: 15,
              height: 1.45,
            ).copyWith(color: sheet.mutedColor),
          ),
          const SizedBox(height: AppSpacing.xl),
          PrimaryButton(
            label: 'Yes, a period',
            onPressed: () => Navigator.of(sheet).pop(true),
          ),
          const SizedBox(height: AppSpacing.sm),
          PrimaryButton(
            label: 'No, just bleeding',
            outlined: true,
            onPressed: () => Navigator.of(sheet).pop(false),
          ),
        ],
      ),
    ),
  );
  if (yes == true && context.mounted) {
    await recordPeriodStart(context, ref, day);
  }
  return yes;
}

/// Turns one day into a period day or back, with an undo.
Future<bool> recordPeriodDay(
  BuildContext context,
  WidgetRef ref,
  DateTime date, {
  required bool on,
}) async {
  final controller = ref.read(cycleTrackerControllerProvider.notifier);
  return _recordPeriod(
    context,
    controller,
    (decision) => controller.setPeriodDay(date, on, decision: decision),
  );
}

/// Records [date] as the last day of the period, with an undo.
Future<bool> recordPeriodEnd(
  BuildContext context,
  WidgetRef ref,
  DateTime date,
) async {
  final controller = ref.read(cycleTrackerControllerProvider.notifier);
  return _recordPeriod(context, controller, (_) => controller.endPeriod(date));
}

/// Applies a calendar painting session, [added] and [removed] days between
/// [from] and [to], to the periods stored when it is written, with an undo.
Future<bool> recordPeriodDays(
  BuildContext context,
  WidgetRef ref, {
  required Set<DateTime> added,
  required Set<DateTime> removed,
  required DateTime from,
  required DateTime to,
}) async {
  final controller = ref.read(cycleTrackerControllerProvider.notifier);
  return _recordPeriod(
    context,
    controller,
    (decision) => controller.paintPeriodDays(
      added: added,
      removed: removed,
      from: from,
      to: to,
      decision: decision,
    ),
  );
}

/// Runs an edit, asks if it needs an answer, and says what changed.
Future<bool> _recordPeriod(
  BuildContext context,
  CycleTrackerController controller,
  Future<PeriodChange> Function(PeriodDecision? decision) edit,
) async {
  try {
    var change = await edit(null);
    if (!context.mounted) return change.changed;
    final nearby = change.nearby;
    if (change.outcome == PeriodOutcome.needsDecision && nearby != null) {
      final decision = await _askSamePeriod(context, nearby.startDate);
      if (decision == null || !context.mounted) return false;
      change = await edit(decision);
      if (!context.mounted) return change.changed;
    }
    showPeriodChangeToast(context, controller, change);
    return change.changed;
  } catch (_) {
    if (context.mounted) {
      showAppToast(
        context,
        message: 'Could not save. Your records are unchanged.',
        kind: ToastKind.error,
      );
    }
    return false;
  }
}

Future<PeriodDecision?> _askSamePeriod(BuildContext context, DateTime start) =>
    showAppSheet<PeriodDecision>(
      context: context,
      title: 'Is this the same period?',
      child: Builder(
        builder: (sheet) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'You recorded a period starting ${shortDate(start)}.',
              style: AppTextStyles.body(
                fontSize: 15,
                height: 1.45,
              ).copyWith(color: sheet.mutedColor),
            ),
            const SizedBox(height: AppSpacing.xl),
            PrimaryButton(
              label: 'Same period',
              onPressed: () =>
                  Navigator.of(sheet).pop(PeriodDecision.samePeriod),
            ),
            const SizedBox(height: AppSpacing.sm),
            PrimaryButton(
              label: 'A new period',
              outlined: true,
              onPressed: () =>
                  Navigator.of(sheet).pop(PeriodDecision.newPeriod),
            ),
          ],
        ),
      ),
    );

/// Says what changed, with an undo when something did.
void showPeriodChangeToast(
  BuildContext context,
  CycleTrackerController controller,
  PeriodChange change,
) {
  if (!change.changed) {
    showAppToast(context, message: change.message, kind: ToastKind.info);
    return;
  }
  showUndoToast(
    context,
    message: change.message,
    onUndo: () => controller.undoPeriodChange(change),
  );
}

/// Asks which day a period started. The last week is one tap; anything older
/// opens a date picker. Null when closed.
Future<DateTime?> askPeriodDay(
  BuildContext context, {
  required DateTime today,
  required String title,
}) async {
  final picked = await showAppSheet<Object>(
    context: context,
    title: title,
    child: Builder(
      builder: (sheet) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var ago = 0; ago < 6; ago++)
            () {
              final day = addCalendarDays(today, -ago);
              final date = DateFormat.MMMEd().format(day);
              return ListRow(
                title: switch (ago) {
                  0 => 'Today',
                  1 => 'Yesterday',
                  _ => date,
                },
                value: ago < 2 ? date : null,
                verticalPadding: 6,
                onTap: () => Navigator.of(sheet).pop(day),
              );
            }(),
          ListRow(
            title: 'Another date',
            icon: AppIcons.calendar,
            iconTileSize: 36,
            verticalPadding: 6,
            showDivider: false,
            onTap: () => Navigator.of(sheet).pop(true),
          ),
        ],
      ),
    ),
  );
  if (picked is DateTime) return picked;
  if (picked != true || !context.mounted) return null;
  return showDatePicker(
    context: context,
    initialDate: today,
    firstDate: DateTime(1970),
    lastDate: today,
    helpText: title,
  );
}

/// Asks whether a period started today and records it on confirmation.
/// Returns true when a period start was saved.
Future<bool> confirmPeriodStartToday(
  BuildContext context,
  WidgetRef ref,
) async {
  final tracker = await ref.read(cycleTrackerControllerProvider.future);
  if (!context.mounted) return false;
  final today = tracker.today;
  final current = tracker.periodFor(today);
  if (current != null) {
    showAppToast(
      context,
      message: dateOnly(current.startDate) == today
          ? 'A period starting today is already recorded'
          : 'Today is already inside a recorded period',
      kind: ToastKind.info,
    );
    return false;
  }
  final confirmed = await showAppSheet<bool>(
    context: context,
    title: 'Period started today?',
    child: Builder(
      builder: (sheet) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'This records a period starting today. You can add the end day or '
            'change the start later in the calendar.',
            style: AppTextStyles.body(
              fontSize: 15,
              height: 1.45,
            ).copyWith(color: sheet.mutedColor),
          ),
          const SizedBox(height: AppSpacing.xl),
          PrimaryButton(
            label: 'Record period start',
            icon: AppIcons.period,
            onPressed: () => Navigator.of(sheet).pop(true),
          ),
          const SizedBox(height: AppSpacing.sm),
          PrimaryButton(
            label: 'Not now',
            outlined: true,
            onPressed: () => Navigator.of(sheet).pop(false),
          ),
        ],
      ),
    ),
  );
  if (confirmed != true || !context.mounted) return false;
  return recordPeriodStart(context, ref, today);
}
