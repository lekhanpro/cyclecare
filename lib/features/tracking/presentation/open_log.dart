import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/router/app_router.dart';
import '../application/cycle_tracker_controller.dart';
import '../application/log_autosave_controller.dart';
import '../domain/period_editing.dart';
import 'period_start_prompt.dart';

/// Opens the log over whatever is on screen, on [day] (today if null).
///
/// The one way in, so every button opens and closes it the same. [section] is
/// a group of the logging catalogue ('mood', 'tests') to open at. Completes
/// when the log is closed again.
///
/// Bleeding tapped just before closing is written after the log has gone. If
/// that leaves a new question about a period start, it is asked over the page
/// underneath. Put away unanswered, it waits in the log for that day.
Future<void> openLog(
  BuildContext context,
  WidgetRef ref, {
  DateTime? day,
  String? section,
}) async {
  try {
    await ref
        .read(cycleTrackerControllerProvider.notifier)
        .selectDate(day ?? ref.read(todayProvider));
  } catch (_) {
    // The log says so itself, and offers to try again.
  }
  if (!context.mounted) return;
  final autosave = ref.read(logAutosaveProvider.notifier);
  final askedBefore = ref.read(logAutosaveProvider).offers;
  await context.push<void>(AppRoutes.log, extra: section);
  // The log writes what is waiting once the router has let it go.
  await WidgetsBinding.instance.endOfFrame;
  await autosave.flush();
  if (!context.mounted) return;
  final offers = ref.read(logAutosaveProvider).offers;
  for (final MapEntry(key: day, value: offer) in offers.entries.toList()) {
    if (identical(askedBefore[day], offer) ||
        offer.kind != PeriodOfferKind.start) {
      continue;
    }
    final answer = await askPeriodStart(context, ref, day);
    if (answer != null) autosave.settleOffer(day);
    if (!context.mounted) return;
  }
}
