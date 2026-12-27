import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../core/services/haptics.dart';
import '../core/theme/app_motion.dart';
import '../core/theme/app_springs.dart';
import 'spring_value.dart';

/// Pages of different heights, side by side in a page that scrolls down.
///
/// A `PageView` needs one height for all of its pages. Here the height runs
/// from one page's to the next as the finger moves, so nothing is cut off and
/// no gap is left under a short page. Only the pages in sight are built, and a
/// swipe moves them as layers without building anything again.
///
/// The page changes half way through a swipe, so anything that follows [index]
/// (a row of weeks, the name of a month) stays with the finger.
class SwipePages extends StatefulWidget {
  const SwipePages({
    super.key,
    required this.index,
    required this.count,
    required this.onChanged,
    required this.builder,
    this.gap = 24,
  });

  final int index;
  final int count;
  final ValueChanged<int> onChanged;
  final IndexedWidgetBuilder builder;

  /// Space between two pages while they move. At least the page margin, so the
  /// next page comes in from the edge of the screen.
  final double gap;

  @override
  State<SwipePages> createState() => _SwipePagesState();
}

class _SwipePagesState extends State<SwipePages>
    with SingleTickerProviderStateMixin {
  late final SpringValue _position = SpringValue(
    vsync: this,
    initial: widget.index.toDouble(),
  )..addListener(_onMove);

  bool _dragging = false;
  int _from = 0;

  /// Pages built right now.
  late int _first = widget.index;
  late int _last = widget.index;

  bool get _reduced => Motion.of(context).reduced;

  @override
  void didUpdateWidget(SwipePages old) {
    super.didUpdateWidget(old);
    if (_dragging || widget.index == _position.target.round()) return;
    final target = widget.index.toDouble();
    if (_reduced) {
      _position.jumpTo(target);
    } else {
      // Far away is one page away: weeks in between are not worth a ride.
      if ((target - _position.value).abs() > 1) {
        _position.jumpTo(target - (target - _position.value).sign);
      }
      _position.animateTo(target, AppSprings.snap);
    }
    _setRange();
  }

  @override
  void dispose() {
    _position.dispose();
    super.dispose();
  }

  bool _setRange() {
    final first = _position.value.floor().clamp(0, widget.count - 1);
    final last = _position.value.ceil().clamp(0, widget.count - 1);
    if (first == _first && last == _last) return false;
    _first = first;
    _last = last;
    return true;
  }

  void _onMove() {
    if (_setRange() && mounted) setState(() {});
  }

  /// One page and its gap, measured as a drag begins: the size cannot be read
  /// between a move and the frame that shows it.
  double _pitch = 1;

  double get _way => Directionality.of(context) == TextDirection.rtl ? 1 : -1;

  void _start(DragStartDetails _) {
    _dragging = true;
    _from = widget.index;
    _pitch = (context.size?.width ?? 1) + widget.gap;
    if (!_reduced) _position.jumpTo(_position.value);
  }

  void _update(DragUpdateDetails details) {
    if (_reduced) return;
    var move = _way * details.primaryDelta! / _pitch;
    final now = _position.value;
    // It gives a little past the first and the last page, and no further.
    if ((now <= 0 && move < 0) || (now >= widget.count - 1 && move > 0)) {
      move *= 0.25;
    }
    _position.jumpTo(
      (now + move).clamp(
        (_from - 1).clamp(0, widget.count - 1) - 0.15,
        (_from + 1).clamp(0, widget.count - 1) + 0.15,
      ),
    );
    _tell(_position.value.round().clamp(0, widget.count - 1));
  }

  void _end(DragEndDetails details) {
    _dragging = false;
    final speed = _way * (details.primaryVelocity ?? 0);
    final int target;
    if (speed.abs() > 2 * kMinFlingVelocity) {
      target = _from + speed.sign.toInt();
    } else {
      target = _position.value.round();
    }
    _settle(target.clamp(0, widget.count - 1), speed / _pitch);
  }

  void _settle(int target, double speed) {
    if (_reduced) {
      _position.jumpTo(target.toDouble());
      if (_setRange()) setState(() {});
    } else {
      _position.animateTo(target.toDouble(), AppSprings.snap, velocity: speed);
    }
    _tell(target);
  }

  void _tell(int page) {
    if (page == widget.index) return;
    Haptics.scrub();
    widget.onChanged(page);
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    onHorizontalDragStart: _start,
    onHorizontalDragUpdate: _update,
    onHorizontalDragEnd: _end,
    onHorizontalDragCancel: () {
      if (!_dragging) return;
      _dragging = false;
      _settle(_position.value.round().clamp(0, widget.count - 1), 0);
    },
    child: _Pages(
      position: _position,
      gap: widget.gap,
      direction: Directionality.of(context),
      children: [
        for (var i = _first; i <= _last; i++)
          _PageSlot(
            key: ValueKey(i),
            index: i,
            child: RepaintBoundary(
              child: Builder(builder: (context) => widget.builder(context, i)),
            ),
          ),
      ],
    ),
  );
}

class _SlotData extends ContainerBoxParentData<RenderBox> {
  int index = 0;
}

class _PageSlot extends ParentDataWidget<_SlotData> {
  const _PageSlot({super.key, required this.index, required super.child});

  final int index;

  @override
  void applyParentData(RenderObject renderObject) {
    final data = renderObject.parentData! as _SlotData;
    if (data.index == index) return;
    data.index = index;
    renderObject.parent?.markNeedsLayout();
  }

  @override
  Type get debugTypicalAncestorWidgetClass => _Pages;
}

class _Pages extends MultiChildRenderObjectWidget {
  const _Pages({
    required this.position,
    required this.gap,
    required this.direction,
    required super.children,
  });

  final SpringValue position;
  final double gap;
  final TextDirection direction;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderPages(position, gap, direction);

  @override
  void updateRenderObject(BuildContext context, _RenderPages renderObject) {
    renderObject
      ..position = position
      ..gap = gap
      ..direction = direction;
  }
}

class _RenderPages extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _SlotData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _SlotData> {
  _RenderPages(this._position, this._gap, this._direction);

  SpringValue _position;
  set position(SpringValue value) {
    if (value == _position) return;
    if (attached) {
      _position.removeListener(_moved);
      value.addListener(_moved);
    }
    _position = value;
    markNeedsLayout();
  }

  double _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  TextDirection _direction;
  set direction(TextDirection value) {
    if (value == _direction) return;
    _direction = value;
    markNeedsLayout();
  }

  // Layout and not only paint: the height follows the finger too. The pages
  // keep their constraints, so none of them is laid out again.
  void _moved() => markNeedsLayout();

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _position.addListener(_moved);
  }

  @override
  void detach() {
    _position.removeListener(_moved);
    super.detach();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _SlotData) child.parentData = _SlotData();
  }

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    final page = BoxConstraints.tightFor(width: width);
    final pitch = width + _gap;
    final way = _direction == TextDirection.rtl ? -1 : 1;
    var height = 0.0;
    var weights = 0.0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final data = child.parentData! as _SlotData;
      child.layout(page, parentUsesSize: true);
      final away = data.index - _position.value;
      data.offset = Offset(away * pitch * way, 0);
      final weight = (1 - away.abs()).clamp(0.0, 1.0);
      height += child.size.height * weight;
      weights += weight;
    }
    size = constraints.constrain(
      Size(width, weights == 0 ? 0 : height / weights),
    );
  }

  double _tallest(double Function(RenderBox child) of) {
    var tallest = 0.0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final height = of(child);
      if (height > tallest) tallest = height;
    }
    return tallest;
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      _tallest((child) => child.getMinIntrinsicHeight(width));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _tallest((child) => child.getMaxIntrinsicHeight(width));

  @override
  void paint(PaintingContext context, Offset offset) {
    if (firstChild == lastChild) {
      layer = null;
      defaultPaint(context, offset);
      return;
    }
    // Wider than the page on purpose: a page leaves by the screen's edge. The
    // foot is cut, or the taller page would lie over what comes next.
    layer = context.pushClipRect(
      needsCompositing,
      offset,
      Rect.fromLTRB(-size.width, -40, size.width * 2, size.height),
      defaultPaint,
      oldLayer: layer as ClipRectLayer?,
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
