import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/platform/home_widget_bridge.dart';
import '../../system/application/quick_log_filing.dart';
import '../application/home_widget_source.dart';

/// The bridge the sync pushes through. Overridden in tests.
final homeWidgetBridgeProvider =
    Provider<HomeWidgetBridge>((_) => const HomeWidgetBridge());

/// Keeps the Android home screen widgets in step with the app.
///
/// Listens to everything a widget shows and pushes a fresh snapshot a moment
/// after the last change. Identical snapshots are not pushed twice. The other
/// way round, what was tapped on the quick log while the app was away is filed
/// as soon as the records are open.
///
/// Fails closed: nothing is pushed until everything has loaded, and an app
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
  Timer? _timer;
  String? _lastPushed;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    for (final source in homeWidgetSources) {
      ref.listenManual(source, (_, __) => _schedule());
    }
    _lifecycle = AppLifecycleListener(onResume: _schedule);
    _schedule();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  void _schedule() {
    _timer?.cancel();
    _timer = Timer(widget.debounce, _push);
  }

  Future<void> _push() async {
    if (!mounted) return;
    final json = homeWidgetSnapshot(ref.read, today: widget.clock())?.encode();
    if (json == null) return;
    if (json != _lastPushed) {
      _lastPushed = json;
      await ref.read(homeWidgetBridgeProvider).update(json);
    }
    if (mounted) await ref.read(quickLogFilingProvider).sync();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
