import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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
  var change = await controller.startPeriod(date);
  if (!context.mounted) return change.changed;
  final nearby = change.nearby;
  if (change.outcome == PeriodOutcome.needsDecision && nearby != null) {
    final decision = await showAppSheet<PeriodDecision>(
      context: context,
      title: 'Is this the same period?',
      child: Builder(
        builder: (sheet) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'You recorded a period starting ${shortDate(nearby.startDate)}.',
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
    if (decision == null || !context.mounted) return false;
    change = await controller.startPeriod(date, decision: decision);
    if (!context.mounted) return change.changed;
  }
  showPeriodChangeToast(context, controller, change);
  return change.changed;
}

/// Says what changed, with an undo when something did.
void showPeriodChangeToast(
  BuildContext context,
  CycleTrackerController controller,
  PeriodChange change,
) => showAppToast(
  context,
  message: change.message,
  kind: change.changed ? ToastKind.success : ToastKind.info,
  action: change.changed
      ? SnackBarAction(
          label: 'Undo',
          onPressed: () => controller.undoPeriodChange(change),
        )
      : null,
);

/// Asks what bleeding logged on a day means for the recorded periods.
void showPeriodOfferToast(
  BuildContext context,
  CycleTrackerController controller,
  PeriodOffer offer,
) {
  final start = offer.kind == PeriodOfferKind.start;
  showAppToast(
    context,
    message: start
        ? 'Saved. Is this the start of a period?'
        : 'Saved. This day is still part of a recorded period.',
    kind: ToastKind.info,
    duration: const Duration(seconds: 8),
    action: SnackBarAction(
      label: start ? 'Start period' : 'Remove day',
      onPressed: () => start
          ? controller.startPeriod(
              offer.date,
              decision: PeriodDecision.newPeriod,
            )
          : controller.setPeriodDay(offer.date, false),
    ),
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
  try {
    return await recordPeriodStart(context, ref, today);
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
