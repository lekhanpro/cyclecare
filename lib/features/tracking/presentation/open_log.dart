import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/router/app_router.dart';
import '../application/cycle_tracker_controller.dart';

/// The catalogue group the log should show first. The log takes it and sets it
/// back to null.
final logGroupRequestProvider = StateProvider<String?>((_) => null);

/// Opens the log over whatever is on screen, on [day] (today if null), at
/// [group] if one is named.
///
/// The one way in, so every button opens and closes it the same.
void openLog(
  BuildContext context,
  WidgetRef ref, {
  DateTime? day,
  String? group,
}) {
  ref
      .read(cycleTrackerControllerProvider.notifier)
      .selectDate(day ?? ref.read(todayProvider));
  ref.read(logGroupRequestProvider.notifier).state = group;
  context.go(AppRoutes.log);
}
