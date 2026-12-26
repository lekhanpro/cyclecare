import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../tracking/application/cycle_tracker_controller.dart';
import '../../tracking/application/life_stage_provider.dart';
import '../../tracking/application/log_preferences_controller.dart';
import '../domain/cycle_quiet.dart';
import '../domain/pattern_finder.dart';

/// Above this many logs the finder runs on another isolate, so a long
/// history never holds up a frame. Below it the work takes a few
/// milliseconds and an isolate would cost more than it saves.
const int patternsIsolateFrom = 120;

/// What goes together in the person's own records. Null while the records
/// load. Custom tags count only while "Hide private" is off, and cycle
/// position never in pregnancy or after a pregnancy ends, until periods
/// return.
final patternsProvider = FutureProvider<PatternReport?>((ref) async {
  final tracker = ref.watch(cycleTrackerControllerProvider).valueOrNull;
  if (tracker == null) return null;
  final input = PatternInput(
    logs: tracker.logs,
    periods: tracker.periods,
    includePrivate: !ref.watch(logPrivacyProvider),
    includeCycle: !cyclesAreQuiet(ref.watch(estimatePolicyProvider)),
  );
  return ref.watch(patternsRunnerProvider)(input);
});

/// Runs the finder: on another isolate for a long history. Replaceable in
/// widget tests, whose fake clock never lets an isolate answer.
final patternsRunnerProvider =
    Provider<Future<PatternReport> Function(PatternInput)>(
      (_) =>
          (input) async => input.logs.length < patternsIsolateFrom
          ? findPatternsFor(input)
          : compute(findPatternsFor, input, debugLabel: 'patterns'),
    );
