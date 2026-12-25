import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../widgets/widgets.dart';
import '../application/cycle_tracker_controller.dart';
import 'calendar_day_sheet.dart';

/// This week at the top of Home. A tap opens the same day sheet the calendar
/// uses.
class HomeWeek extends ConsumerWidget {
  const HomeWeek({super.key, required this.data});

  final CycleTrackerState data;

  @override
  Widget build(BuildContext context, WidgetRef ref) => WeekStrip(
    today: data.today,
    statusFor: ref.watch(markedStatusProvider),
    likelihoodFor: ref.watch(periodLikelihoodProvider),
    hasLogFor: data.hasLogFor,
    onSelected: (day) => showDaySheet(context, ref, day),
  );
}
