import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../widgets/widgets.dart';
import '../application/cycle_tracker_controller.dart';
import '../domain/cycle_models.dart';
import 'calendar_day_sheet.dart';
import 'home_day.dart';

/// How a day is marked on Home: the calendar's marks, without fertile days
/// while the person asked for a rest from them.
DayStatus Function(DateTime day) homeStatusFor(
  WidgetRef ref, {
  required bool quiet,
}) {
  final marked = ref.watch(markedStatusProvider);
  if (!quiet) return marked;
  return (day) => switch (marked(day)) {
    DayStatus.fertile ||
    DayStatus.fertilePossible ||
    DayStatus.ovulation => DayStatus.normal,
    final status => status,
  };
}

/// The days at the top of Home. The one in the middle is the one the page is
/// about.
class HomeWeek extends ConsumerWidget {
  const HomeWeek({
    super.key,
    required this.data,
    required this.day,
    required this.bleed,
    this.quiet = false,
  });

  final CycleTrackerState data;
  final HomeDay day;
  final double bleed;

  /// The person asked not to see fertile days for now.
  final bool quiet;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statusFor = homeStatusFor(ref, quiet: quiet);
    final likelihoodFor = ref.watch(periodLikelihoodProvider);
    return ValueListenableBuilder(
      valueListenable: day.looking,
      builder: (context, looking, _) => WeekStrip(
        today: data.today,
        selected: looking,
        statusFor: statusFor,
        likelihoodFor: likelihoodFor,
        hasLogFor: data.hasLogFor,
        bleed: bleed,
        onSelected: day.look,
      ),
    );
  }
}
