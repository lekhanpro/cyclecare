import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/router/app_router.dart';
import '../application/cycle_tracker_controller.dart';

/// Opens the log over whatever is on screen, on [day] (today if null).
///
/// The one way in, so every button opens and closes it the same. [section] is
/// a group of the logging catalogue ('mood', 'tests') to open at. Completes
/// when the log is closed again.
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
  if (context.mounted) {
    await context.push<void>(AppRoutes.log, extra: section);
  }
}
