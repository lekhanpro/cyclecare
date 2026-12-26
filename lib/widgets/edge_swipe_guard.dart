import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Keeps Android's edge back swipe off [child] while [active], so a drag that
/// starts near the side of the screen reaches the app.
///
/// Uses View.setSystemGestureExclusionRects through MainActivity. Android
/// honours at most 200 dp of height per edge; on a taller area the rest still
/// goes back, which is why back while editing asks before discarding as well.
/// Nothing happens on other platforms.
class EdgeSwipeGuard extends StatefulWidget {
  const EdgeSwipeGuard({super.key, required this.active, required this.child});

  final bool active;
  final Widget child;

  static const channel = MethodChannel('com.lekhanpro.cyclecare/gestures');

  @override
  State<EdgeSwipeGuard> createState() => _EdgeSwipeGuardState();
}

class _EdgeSwipeGuardState extends State<EdgeSwipeGuard> {
  /// What Android was last told, in physical pixels. Null: nothing yet.
  List<List<int>>? _sent;
  bool _scheduled = false;

  static bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  void _schedule() {
    if (!_supported || _scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (mounted) _report();
    });
  }

  void _report() {
    final box = context.findRenderObject();
    var rects = const <List<int>>[];
    if (widget.active && box is RenderBox && box.hasSize && box.attached) {
      final ratio = View.of(context).devicePixelRatio;
      final r = box.localToGlobal(Offset.zero) & box.size;
      rects = [
        [
          (r.left * ratio).floor(),
          (r.top * ratio).floor(),
          (r.right * ratio).ceil(),
          (r.bottom * ratio).ceil(),
        ],
      ];
    }
    _send(rects);
  }

  void _send(List<List<int>> rects) {
    final sent = _sent;
    if (sent != null &&
        listEquals(
          sent.expand((r) => r).toList(),
          rects.expand((r) => r).toList(),
        ) &&
        sent.length == rects.length) {
      return;
    }
    // Never told anything and nothing to keep: stay quiet.
    if (sent == null && rects.isEmpty) return;
    _sent = rects;
    EdgeSwipeGuard.channel
        .invokeMethod<void>('setExclusion', rects)
        .catchError((Object _) {});
  }

  @override
  void dispose() {
    if (_supported && (_sent?.isNotEmpty ?? false)) _send(const []);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Rebuilt on a turn of the phone or a new window size.
    MediaQuery.sizeOf(context);
    _schedule();
    return widget.child;
  }
}
