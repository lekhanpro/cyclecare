import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/platform/home_widget_bridge.dart';
import '../../../core/providers/app_settings_provider.dart';
import '../../settings/application/app_lock_controller.dart';
import '../../birth_control/application/birth_control_controller.dart';
import '../../pregnancy/application/pregnancy_controller.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../../tracking/application/life_stage_provider.dart';
import '../application/home_widget_preferences.dart';
import '../domain/home_widget_snapshot.dart';

/// The bridge the sync pushes through. Overridden in tests.
final homeWidgetBridgeProvider =
    Provider<HomeWidgetBridge>((_) => const HomeWidgetBridge());

/// Keeps the Android home screen widgets in step with the app.
///
/// Listens to the tracker, the display settings, the app lock and the widget's
/// discreet choice, and pushes a fresh [HomeWidgetSnapshot] a moment after the
/// last change. Identical snapshots are not pushed twice.
///
/// Fails closed: nothing is pushed until the tracker has loaded, and an app
/// lock or discreet preference that cannot be read counts as "discreet", so an
/// error never puts cycle words on a locked phone's home screen.
///
/// Place it anywhere above the router's content; it renders [child] unchanged.
class HomeWidgetSync extends ConsumerStatefulWidget {
  const HomeWidgetSync({
    super.key,
    required this.child,
    this.debounce = const Duration(milliseconds: 600),
    this.clock = DateTime.now,
  });

  final Widget child;
  final Duration debounce;
  final DateTime Function() clock;

  @override
  ConsumerState<HomeWidgetSync> createState() => _HomeWidgetSyncState();
}

class _HomeWidgetSyncState extends ConsumerState<HomeWidgetSync> {
  static const _builder = HomeWidgetSnapshotBuilder();

  Timer? _timer;
  String? _lastPushed;

  @override
  void initState() {
    super.initState();
    void changed(Object? _, Object? __) => _schedule();
    ref.listenManual(cycleTrackerControllerProvider, changed);
    ref.listenManual(appSettingsProvider, changed);
    ref.listenManual(lockStatusProvider, changed);
    ref.listenManual(homeWidgetDiscreetProvider, changed);
    ref.listenManual(estimatePolicyProvider, changed);
    ref.listenManual(pregnancyProvider, changed);
    ref.listenManual(postpartumProvider, changed);
    ref.listenManual(birthControlProvider, changed);
    _schedule();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _schedule() {
    _timer?.cancel();
    _timer = Timer(widget.debounce, _push);
  }

  Future<void> _push() async {
    if (!mounted) return;
    final json = _snapshotJson();
    if (json == null || json == _lastPushed) return;
    _lastPushed = json;
    await ref.read(homeWidgetBridgeProvider).update(json);
  }

  /// Null while something the snapshot depends on is still loading.
  String? _snapshotJson() {
    final tracker = ref.read(cycleTrackerControllerProvider).valueOrNull;
    if (tracker == null) return null;

    final settingsAsync = ref.read(appSettingsProvider);
    if (!settingsAsync.hasValue && !settingsAsync.hasError) return null;
    final settings = settingsAsync.valueOrNull ?? const AppSettings();

    final discreetAsync = ref.read(homeWidgetDiscreetProvider);
    final lockAsync = ref.read(lockStatusProvider);
    final bool? discreetChoice =
        discreetAsync.valueOrNull ?? (discreetAsync.hasError ? true : null);
    final bool? locked =
        lockAsync.valueOrNull?.enabled ?? (lockAsync.hasError ? true : null);
    if (discreetChoice == null || locked == null) return null;

    // estimatePolicyProvider answers "cycling" while these are still loading;
    // a countdown pushed in that moment would stay on the home screen.
    final stageKnown = ref.read(pregnancyProvider).hasValue &&
        ref.read(postpartumProvider).hasValue &&
        ref.read(birthControlProvider).hasValue;
    if (!stageKnown) return null;

    return _builder
        .build(
          periods: tracker.periods,
          preferences: tracker.preferences,
          logs: tracker.logs,
          context: tracker.context,
          today: widget.clock(),
          showFertileWindow: settings.showFertileWindow,
          showOvulation: settings.showOvulation,
          discreet: discreetChoice || locked,
          policy: ref.read(estimatePolicyProvider),
        )
        .encode();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
