import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../../core/services/haptics.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../domain/body_art.dart';
import '../domain/body_places.dart';
import '../domain/pain_map.dart';
import 'body_figure.dart';

/// The body to mark. A tap marks one place. A finger that rests for a moment, or
/// moves sideways, draws over several. A quick swipe up or down still scrolls
/// the page.
class BodyCanvas extends StatefulWidget {
  const BodyCanvas({
    super.key,
    required this.side,
    required this.marks,
    required this.chosen,
    required this.height,
    required this.onTap,
    required this.onDraw,
  });

  final BodySide side;
  final Map<String, PainMark> marks;
  final Set<String> chosen;
  final double height;
  final ValueChanged<BodyPlace> onTap;

  /// Every place the finger has been over since it came down. Called once for
  /// each new one.
  final ValueChanged<Set<String>> onDraw;

  @override
  State<BodyCanvas> createState() => _BodyCanvasState();
}

class _BodyCanvasState extends State<BodyCanvas> {
  Offset? _start;
  final _drawn = <String>{};

  double get _scale => widget.height / bodyHeight;

  BodyPlace? _at(Offset point) => bodyPlaceAt(
    widget.side,
    point.dx / _scale,
    point.dy / _scale,
    // Half a finger around the small ones.
    slack: 12 / _scale,
  );

  void _begin(Offset point) {
    _start = point;
    _drawn.clear();
  }

  void _move(Offset point) {
    final start = _start;
    if (start != null) {
      if ((point - start).distance < 6) return;
      _start = null;
      _add(start);
    }
    _add(point);
  }

  void _add(Offset point) {
    final place = _at(point);
    if (place == null || !_drawn.add(place.id)) return;
    Haptics.scrub();
    widget.onDraw({..._drawn});
  }

  /// Held and let go without drawing: a slow tap.
  void _end() {
    final start = _start;
    _start = null;
    if (start != null) _tap(start);
  }

  void _tap(Offset point) {
    final place = _at(point);
    if (place == null) return;
    Haptics.selection();
    widget.onTap(place);
  }

  List<CustomPainterSemantics> _semantics(Size size) => [
    for (final place in bodyPlaces)
      if (place.side == widget.side)
        CustomPainterSemantics(
          key: ValueKey(place.id),
          rect: Rect.fromCenter(
            center: Offset(place.x, place.y) * _scale,
            width: (place.rx * 2 * _scale).clamp(48, 200),
            height: (place.ry * 2 * _scale).clamp(48, 200),
          ),
          properties: SemanticsProperties(
            button: true,
            selected: widget.marks.containsKey(place.id),
            label: place.label,
            value: widget.marks[place.id]?.label ?? 'Not marked',
            hint: widget.marks.containsKey(place.id)
                ? 'Makes it stronger, then takes it away'
                : 'Marks that it hurts here',
            textDirection: Directionality.of(context),
            onTap: () => widget.onTap(place),
          ),
        ),
  ];

  @override
  Widget build(BuildContext context) => RawGestureDetector(
    excludeFromSemantics: true,
    gestures: {
      TapGestureRecognizer:
          GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
            TapGestureRecognizer.new,
            (tap) => tap.onTapUp = (d) => _tap(d.localPosition),
          ),
      LongPressGestureRecognizer:
          GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
            () => LongPressGestureRecognizer(
              duration: const Duration(milliseconds: 160),
            ),
            (press) => press
              ..onLongPressStart = ((d) => _begin(d.localPosition))
              ..onLongPressMoveUpdate = ((d) => _move(d.localPosition))
              ..onLongPressEnd = ((_) => _end()),
          ),
      HorizontalDragGestureRecognizer:
          GestureRecognizerFactoryWithHandlers<HorizontalDragGestureRecognizer>(
            HorizontalDragGestureRecognizer.new,
            (drag) => drag
              ..dragStartBehavior = DragStartBehavior.down
              ..onStart = ((d) => _begin(d.localPosition))
              ..onUpdate = ((d) => _move(d.localPosition))
              ..onEnd = ((_) => _start = null),
          ),
    },
    child: CustomPaint(
      size: Size(bodyWidth * _scale, widget.height),
      painter: BodyPainter(
        side: widget.side,
        levels: {
          for (final entry in widget.marks.entries)
            entry.key: entry.value.strength,
        },
        chosen: widget.chosen,
        line: context.inkColor,
        dark: context.isDark,
        semantics: _semantics,
      ),
    ),
  );
}
