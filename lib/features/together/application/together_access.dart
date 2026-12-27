import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/today_provider.dart';
import '../../stages/application/first_period_controller.dart';
import '../../tracking/application/cycle_tracker_controller.dart';

/// Whether Together exists on this phone.
///
/// It does not in first period mode, nor where the recorded birth year says
/// under 18. This is the only thing Together ever asks the rest of the app, and
/// it changes nothing about any card. Until both answers are known it is closed.
final togetherOpenProvider = Provider<bool>((ref) {
  final mode = ref.watch(firstPeriodModeProvider);
  final tracker = ref.watch(cycleTrackerControllerProvider);
  if (mode.valueOrNull == null || tracker.valueOrNull == null) return false;
  if (mode.valueOrNull!.on) return false;
  final born = tracker.valueOrNull!.preferences.profileBirthYear;
  return born == null || ref.watch(todayProvider).year - born >= 18;
});
