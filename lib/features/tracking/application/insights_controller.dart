import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/today_provider.dart';
import '../../health/application/health_controller.dart';
import '../../health/domain/pain_history.dart';
import '../domain/insights_summary.dart';
import '../domain/logging_catalog_groups.dart';
import 'cycle_tracker_controller.dart';
import 'log_preferences_controller.dart';

/// Everything Insights shows, worked out once per change to the records.
///
/// Years of records take longer than a frame, so the work is cut into pieces
/// and frames are drawn between them. While it runs again after a change, the
/// previous answer stays on screen.
///
/// While private sections are hidden, the person's own tags are left out of
/// every lane, row, detail and finding.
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
  final hidePrivate = ref.watch(logPrivacyProvider);
  final today = ref.watch(todayProvider);
  final pain = ref.watch(painHistoryProvider);
  final relief = summariseRelief(ref.watch(painEntriesProvider));
  return buildInsightsSummary(
    periods: periods,
    logs: visibleLogs(logs, hidePrivate: hidePrivate),
    preferences: preferences,
    today: today,
    pain: pain,
    relief: relief,
    context: context,
    pause: () => Future<void>.delayed(Duration.zero),
  );
});
