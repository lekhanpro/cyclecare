import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/today_provider.dart';
import '../../health/application/health_controller.dart';
import '../../health/domain/pain_history.dart';
import '../domain/insights_summary.dart';
import 'cycle_tracker_controller.dart';

/// Everything Insights shows, worked out once per change to the records.
///
/// Years of records take longer than a frame, so the work is cut into pieces
/// and frames are drawn between them. While it runs again after a change, the
/// previous answer stays on screen.
final insightsProvider = FutureProvider<InsightsSummary>((ref) async {
  // Selecting a day also publishes a tracker state; it changes nothing here.
  final (:periods, :logs, :preferences, :context) = await ref.watch(
    cycleTrackerControllerProvider.selectAsync(
      (tracker) => (
        periods: tracker.periods,
        logs: tracker.logs,
        preferences: tracker.preferences,
        context: tracker.context,
      ),
    ),
  );
  final today = ref.watch(todayProvider);
  final pain = ref.watch(painHistoryProvider);
  final relief = summariseRelief(ref.watch(painEntriesProvider));
  return buildInsightsSummary(
    periods: periods,
    logs: logs,
    preferences: preferences,
    today: today,
    pain: pain,
    relief: relief,
    context: context,
    pause: () => Future<void>.delayed(Duration.zero),
  );
});
