import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/today_provider.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../../tracking/application/log_preferences_controller.dart';
import '../../tracking/domain/daily_log_validator.dart';
import '../../tracking/domain/logging_catalog_groups.dart';
import '../../widgets/application/home_widget_source.dart';
import '../../widgets/domain/home_widget_snapshot.dart' show homeWidgetDateKey;
import '../data/system_bridge.dart';
import '../domain/quick_log.dart';

/// Keeps the quick log widget and the records in step.
///
/// The records have one writer, the running app. A tap on the home screen waits
/// in a small encrypted file, and is filed here when the app is next open.
final quickLogFilingProvider = Provider<QuickLogFiling>(QuickLogFiling.new);

class QuickLogFiling {
  QuickLogFiling(this._ref);

  final Ref _ref;
  Future<void>? _running;
  (String, List<String>)? _marked;

  /// Files what is waiting, then tells the widget what to tick. Call it as
  /// often as you like: only one run at a time does anything.
  Future<void> sync() =>
      _running ??= _sync().whenComplete(() => _running = null);

  Future<void> _sync() async {
    final bridge = _ref.read(systemBridgeProvider);
    if (!bridge.supported) return;
    for (final MapEntry(key: day, value: ids)
        in (await bridge.waitingLogs()).entries) {
      await _file(bridge, day, ids);
    }
    await _mark(bridge);
  }

  Future<void> _file(SystemBridge bridge, String day, List<String> ids) async {
    final date = DateTime.tryParse(day);
    final done = <String>[];
    for (final id in ids) {
      final pick = LogPick.tryParse(id);
      try {
        if (date != null && pick != null) {
          await _ref
              .read(cycleTrackerControllerProvider.notifier)
              .patchLog(date, (log) => addPick(log, pick));
        }
      } on InvalidDailyLogException {
        // Never fits: a day that is in the future now, or one mood too many.
      } catch (_) {
        // Kept, and tried again next time.
        continue;
      }
      done.add(id);
    }
    if (done.isNotEmpty) await bridge.logsFiled(day, done);
  }

  /// The ticks say what somebody recorded, so there are none while the widgets
  /// are private.
  Future<void> _mark(SystemBridge bridge) async {
    final choice = _ref.read(widgetsPrivateProvider);
    final private = !choice.hasValue || choice.value != null;
    final today = _ref.read(todayProvider);
    final log = _ref
        .read(cycleTrackerControllerProvider)
        .valueOrNull
        ?.logFor(today);
    final day = homeWidgetDateKey(today);
    final ids = [
      if (!private)
        for (final pick in quickLogPicks(_ref.read(logFavouritesProvider)))
          if (hasPick(log, pick)) pick.id,
    ];
    if (_marked case (final wasDay, final was)
        when wasDay == day && listEquals(was, ids)) {
      return;
    }
    if (await bridge.setMarks(day, ids)) _marked = (day, ids);
  }
}
