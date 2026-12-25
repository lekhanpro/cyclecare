import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../core/services/haptics.dart';
import '../core/theme/app_motion.dart';
import '../core/theme/app_springs.dart';
import 'spring_value.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Fluid selection
//
// The moving half of a tab bar, a segmented control or a set of page tabs: a
// pill with a spring on each edge. The edge that leads the move is quicker than
// the one that follows, so the pill stretches toward its target like a drop,
// thins a little while stretched, and settles. A second tap in mid flight bends
// it toward the new target at the speed it already has.
//
//   FluidSelection   the pill alone, for a control that lays itself out
//   FluidTrack       a row of slots with the pill, tapping and dragging
//
// The pill is laid out and painted by itself, behind its own repaint boundary.
// Moving it rebuilds nothing and never repaints the labels.
// ─────────────────────────────────────────────────────────────────────────────

/// The pill alone. A direct child of a Stack.
class FluidSelection extends StatefulWidget {
  const FluidSelection({
    super.key,
    required this.start,
    required this.width,
    required this.child,
    this.index,
    this.top = 0,
    this.bottom = 0,
    this.squash = 0.12,
  });

  /// Which slot is selected. A change of geometry without a change of index
  /// (rotation, larger text) moves the pill at once instead of sliding it.
  /// Null treats a new [start] at the same [width] as a new selection.
  final Object? index;

  /// Left edge of the selected slot, in the Stack's coordinates.
  final double start;

  /// Width of the selected slot.
  final double width;

  final double top;
  final double bottom;

  /// The decoration of the moving pill.
  final Widget child;

  /// How much the pill thins at full stretch, as a fraction of its height.
  final double squash;

  @override
  State<FluidSelection> createState() => _FluidSelectionState();
}

class _FluidSelectionState extends State<FluidSelection>
    with TickerProviderStateMixin {
  late final _Pill _pill = _Pill(
    vsync: this,
    left: widget.start,
    width: widget.width,
  );

  @override
  void didUpdateWidget(FluidSelection old) {
    super.didUpdateWidget(old);
    if (widget.start == old.start && widget.width == old.width) return;
    final moved = widget.index == null
        ? widget.width == old.width
        : widget.index != old.index;
    if (moved && !Motion.of(context).reduced) {
      _pill.settle(widget.start, widget.width);
    } else {
      _pill.jump(widget.start, widget.width);
    }
  }

  @override
  void dispose() {
    _pill.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Positioned(
    left: 0,
    right: 0,
    top: widget.top,
    bottom: widget.bottom,
    child: _PillView(pill: _pill, squash: widget.squash, child: widget.child),
  );
}

/// The springs of one pill: its two edges and how far it is lifted by a finger.
class _Pill {
  _Pill({
    required TickerProvider vsync,
    required double left,
    required double width,
  }) : left = SpringValue(vsync: vsync, initial: left, tolerance: 0.05),
       right = SpringValue(
         vsync: vsync,
         initial: left + width,
         tolerance: 0.05,
       ),
       lift = SpringValue(vsync: vsync),
       _rest = width;

  final SpringValue left;
  final SpringValue right;

  /// 0 at rest, 1 while a finger holds the pill.
  final SpringValue lift;
  double _rest;

  late final Listenable motion = Listenable.merge([left, right, lift]);

  void jump(double start, double width) {
    _rest = width;
    left.jumpTo(start);
    right.jumpTo(start + width);
  }

  void settle(double start, double width, {double? velocity}) {
    _rest = width;
    final rightward = start > left.value;
    left.animateTo(
      start,
      rightward ? AppSprings.trail : AppSprings.lead,
      velocity: velocity,
    );
    right.animateTo(
      start + width,
      rightward ? AppSprings.lead : AppSprings.trail,
      velocity: velocity,
    );
  }

  void follow(double start, double width) {
    _rest = width;
    left.animateTo(start, AppSprings.track);
    right.animateTo(start + width, AppSprings.track);
  }

  void hold(bool held, {required bool reduced}) {
    if (reduced) {
      lift.jumpTo(0);
    } else {
      lift.animateTo(
        held ? 1 : 0,
        held ? AppSprings.press : AppSprings.release,
      );
    }
  }

  /// The pill's rectangle inside [size].
  Rect rect(Size size, double squash) {
    final width = math.max(1.0, right.value - left.value);
    final stretch = _rest <= 0
        ? 0.0
        : ((width - _rest) / _rest).clamp(0.0, 1.0);
    final thin = size.height * squash * stretch / 2;
    return Rect.fromLTRB(
      left.value,
      thin,
      left.value + width,
      size.height - thin,
    ).inflate(2 * lift.value);
  }

  void dispose() {
    left.dispose();
    right.dispose();
    lift.dispose();
  }
}

class _PillView extends StatelessWidget {
  const _PillView({
    required this.pill,
    required this.squash,
    required this.child,
  });

  final _Pill pill;
  final double squash;
  final Widget child;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: _PillBox(pill: pill, squash: squash, child: child),
  );
}

class _PillBox extends SingleChildRenderObjectWidget {
  const _PillBox({
    required this.pill,
    required this.squash,
    required super.child,
  });

  final _Pill pill;
  final double squash;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderPill(pill, squash);

  @override
  void updateRenderObject(BuildContext context, _RenderPill render) =>
      render.squash = squash;
}

/// Lays its child out in the pill's current rectangle. It fills its slot, so a
/// moving pill never asks its parent to lay out again.
class _RenderPill extends RenderShiftedBox {
  _RenderPill(this._pill, this._squash) : super(null);

  final _Pill _pill;
  double _squash;

  set squash(double value) {
    if (_squash == value) return;
    _squash = value;
    markNeedsLayout();
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _pill.motion.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _pill.motion.removeListener(markNeedsLayout);
    super.detach();
  }

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) return;
    final rect = _pill.rect(size, _squash);
    child.layout(BoxConstraints.tight(rect.size));
    (child.parentData! as BoxParentData).offset = rect.topLeft;
  }
}

/// Builds the content of one slot. [highlighted] is true for the selected slot,
/// and while a finger drags the pill, for the slot under it.
typedef FluidSlotBuilder =
    Widget Function(BuildContext context, int index, bool highlighted);

/// A row of slots with a fluid pill under the selected one.
///
/// Slots handle their own taps, so each keeps its own semantics. Dragging
/// anywhere along the track picks the pill up; letting go selects the slot it
/// was heading for.
class FluidTrack extends StatefulWidget {
  const FluidTrack({
    super.key,
    required this.widths,
    required this.selected,
    required this.onSelected,
    required this.pill,
    required this.slotBuilder,
    this.squash = 0.12,
    this.onScrub,
  });

  /// Slot widths in reading order.
  final List<double> widths;

  /// Outside the range of [widths] hides the pill.
  final int selected;

  /// Called when a drag ends on another slot. Null disables dragging.
  final ValueChanged<int>? onSelected;

  final Widget pill;
  final FluidSlotBuilder slotBuilder;
  final double squash;

  /// The slot under a dragging finger, and null when the drag ends.
  final ValueChanged<int?>? onScrub;

  @override
  State<FluidTrack> createState() => _FluidTrackState();
}

class _FluidTrackState extends State<FluidTrack> with TickerProviderStateMixin {
  late final _Pill _pill = _Pill(vsync: this, left: 0, width: 0);
  final ValueNotifier<int?> _scrub = ValueNotifier<int?>(null);
  TextDirection _direction = TextDirection.ltr;
  bool _placed = false;

  /// Where the dragging finger is, in the track's coordinates.
  double _finger = 0;

  bool get _reduced => Motion.of(context).reduced;
  bool get _hasSelection =>
      widget.selected >= 0 && widget.selected < widget.widths.length;

  /// Left edge of slot [index] on screen, whichever way the text runs.
  double _start(int index) {
    var before = 0.0;
    for (var i = 0; i < index; i++) {
      before += widget.widths[i];
    }
    if (_direction == TextDirection.ltr) return before;
    final total = widget.widths.fold<double>(0, (a, b) => a + b);
    return total - before - widget.widths[index];
  }

  int _slotAt(double x) {
    for (var i = 0; i < widget.widths.length; i++) {
      final start = _start(i);
      if (x >= start && x < start + widget.widths[i]) return i;
    }
    final fromLeft = x < 0 == (_direction == TextDirection.ltr);
    return fromLeft ? 0 : widget.widths.length - 1;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final direction = Directionality.of(context);
    if (!_placed || direction != _direction) {
      _direction = direction;
      _placed = true;
      if (_hasSelection) {
        _pill.jump(_start(widget.selected), widget.widths[widget.selected]);
      }
    }
  }

  @override
  void didUpdateWidget(FluidTrack old) {
    super.didUpdateWidget(old);
    if (!_hasSelection || _scrub.value != null) return;
    final start = _start(widget.selected);
    final width = widget.widths[widget.selected];
    final hadSelection = old.selected >= 0 && old.selected < old.widths.length;
    if (widget.selected != old.selected && hadSelection && !_reduced) {
      _pill.settle(start, width);
    } else if (widget.selected != old.selected ||
        !_sameWidths(old.widths, widget.widths)) {
      _pill.jump(start, width);
    }
  }

  static bool _sameWidths(List<double> a, List<double> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  void _hover(double x) {
    _finger = x;
    final slot = _slotAt(x);
    if (_scrub.value != slot) {
      if (_scrub.value != null || slot != widget.selected) {
        Haptics.scrub();
      }
      _scrub.value = slot;
      widget.onScrub?.call(slot);
    }
    if (_reduced) {
      _pill.jump(_start(slot), widget.widths[slot]);
      return;
    }
    final width = widget.widths[slot];
    final total = widget.widths.fold<double>(0, (a, b) => a + b);
    _pill.follow((x - width / 2).clamp(0.0, total - width), width);
  }

  void _dragStart(DragStartDetails details) {
    _pill.hold(true, reduced: _reduced);
    _hover(details.localPosition.dx);
  }

  void _dragUpdate(DragUpdateDetails details) =>
      _hover(details.localPosition.dx);

  void _dragEnd(DragEndDetails details) {
    final speed = details.velocity.pixelsPerSecond.dx;
    // Where the flick was heading, not only where it stopped.
    _finish(_slotAt(_finger + speed * 0.05), speed.clamp(-2400.0, 2400.0));
  }

  void _finish(int slot, double speed) {
    _pill.hold(false, reduced: _reduced);
    _scrub.value = null;
    widget.onScrub?.call(null);
    void rest(int index, {double? velocity}) {
      if (_reduced) {
        _pill.jump(_start(index), widget.widths[index]);
      } else {
        _pill.settle(_start(index), widget.widths[index], velocity: velocity);
      }
    }

    rest(slot, velocity: speed);
    if (slot == widget.selected) return;
    widget.onSelected?.call(slot);
    // If the owner kept its old value, the pill goes back to it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _hasSelection && _scrub.value == null) {
        if (widget.selected != slot) rest(widget.selected);
      }
    });
  }

  @override
  void dispose() {
    _pill.dispose();
    _scrub.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final draggable = widget.onSelected != null && _hasSelection;
    return RawGestureDetector(
      excludeFromSemantics: true,
      gestures: <Type, GestureRecognizerFactory>{
        if (draggable)
          HorizontalDragGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<
                HorizontalDragGestureRecognizer
              >(
                HorizontalDragGestureRecognizer.new,
                (recognizer) => recognizer
                  ..onStart = _dragStart
                  ..onUpdate = _dragUpdate
                  ..onEnd = _dragEnd
                  ..onCancel = () {
                    if (_scrub.value != null) _finish(widget.selected, 0);
                  },
              ),
      },
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (_hasSelection)
            Positioned.fill(
              child: _PillView(
                pill: _pill,
                squash: widget.squash,
                child: widget.pill,
              ),
            ),
          ValueListenableBuilder<int?>(
            valueListenable: _scrub,
            builder: (context, scrub, _) => Row(
              children: [
                for (var i = 0; i < widget.widths.length; i++)
                  SizedBox(
                    width: widget.widths[i],
                    child: widget.slotBuilder(
                      context,
                      i,
                      i == (scrub ?? widget.selected),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
