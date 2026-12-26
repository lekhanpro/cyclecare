import 'package:flutter/material.dart';

import '../core/services/haptics.dart';
import '../core/theme/cyclecare_theme.dart';

/// A number chosen by turning a wheel, on the page itself.
///
/// A null [value] is "not answered": the wheel rests on [initial] and is drawn
/// faint, so a number nobody chose is never taken for an answer. Turning it, or
/// tapping the number in the middle, answers.
class ValueWheel extends StatefulWidget {
  const ValueWheel({
    super.key,
    required this.value,
    required this.initial,
    required this.min,
    required this.max,
    required this.onChanged,
    required this.semanticLabel,
    this.format,
    this.rows = 5,
  }) : assert(initial >= min && initial <= max),
       assert(rows % 2 == 1);

  final int? value;
  final int initial;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;
  final String semanticLabel;

  /// How a number is written and read: `(v) => '$v days'`.
  final String Function(int value)? format;

  /// How many numbers are in sight. Three where it shares the page.
  final int rows;

  @override
  State<ValueWheel> createState() => _ValueWheelState();
}

class _ValueWheelState extends State<ValueWheel> {
  late final FixedExtentScrollController _wheel = FixedExtentScrollController(
    initialItem: (widget.value ?? widget.initial) - widget.min,
  );

  /// Moving to a value set from outside is not an answer.
  bool _following = false;

  @override
  void didUpdateWidget(ValueWheel old) {
    super.didUpdateWidget(old);
    final value = widget.value;
    if (value == null || value == old.value || !_wheel.hasClients) return;
    if (_wheel.selectedItem == value - widget.min) return;
    _following = true;
    _wheel.jumpToItem(value - widget.min);
    _following = false;
  }

  @override
  void dispose() {
    _wheel.dispose();
    super.dispose();
  }

  String _write(int value) => widget.format?.call(value) ?? '$value';

  void _turned(int item) {
    if (_following) return;
    Haptics.scrub();
    widget.onChanged(widget.min + item);
  }

  void _step(int by) {
    final from = widget.value;
    final next = from == null
        ? widget.initial
        : (from + by).clamp(widget.min, widget.max);
    if (next != from) widget.onChanged(next);
  }

  void _tapped(TapUpDetails details, double extent, double height) {
    final away = ((details.localPosition.dy - height / 2) / extent).round();
    final item = (_wheel.selectedItem + away).clamp(0, widget.max - widget.min);
    if (item == _wheel.selectedItem) {
      widget.onChanged(widget.min + item);
      return;
    }
    if (Motion.of(context).reduced) {
      _wheel.jumpToItem(item);
    } else {
      _wheel.animateToItem(
        item,
        duration: AppDurations.normal,
        curve: AppCurves.out,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(26) / 26;
    final extent = 48.0 * scale.clamp(1.0, 1.6);
    final height = extent * widget.rows;
    final value = widget.value;
    final set = value != null;
    return Semantics(
      container: true,
      slider: true,
      label: widget.semanticLabel,
      value: set ? _write(value) : 'Not answered',
      increasedValue: _write(
        set ? (value + 1).clamp(widget.min, widget.max) : widget.initial,
      ),
      decreasedValue: _write(
        set ? (value - 1).clamp(widget.min, widget.max) : widget.initial,
      ),
      onIncrease: () => _step(1),
      onDecrease: () => _step(-1),
      excludeSemantics: true,
      child: SizedBox(
        height: height,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // The window in the middle, behind the numbers.
            AnimatedContainer(
              duration: Motion.of(context)(AppDurations.fast),
              height: extent,
              margin: EdgeInsets.symmetric(
                horizontal: widget.rows < 5 ? 0 : AppSpacing.xl,
              ),
              decoration: BoxDecoration(
                color: set
                    ? context.cardColor
                    : GlassTokens.well(Theme.of(context).brightness),
                borderRadius: BorderRadius.circular(AppRadii.control),
                border: Border.all(
                  color: set ? context.accent.border : Colors.transparent,
                  width: AppStrokes.selected,
                ),
              ),
            ),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) => _tapped(d, extent, height),
              child: ListWheelScrollView.useDelegate(
                controller: _wheel,
                itemExtent: extent,
                diameterRatio: 1.7,
                overAndUnderCenterOpacity: 0.36,
                physics: const FixedExtentScrollPhysics(),
                onSelectedItemChanged: _turned,
                childDelegate: ListWheelChildBuilderDelegate(
                  childCount: widget.max - widget.min + 1,
                  builder: (context, item) => Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        _write(widget.min + item),
                        style:
                            AppTextStyles.body(
                              fontSize: 26,
                              height: 1.2,
                              letterSpacing: -0.4,
                              fontWeight: FontWeight.w600,
                            ).copyWith(
                              color: set
                                  ? context.inkColor
                                  : context.mutedColor,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
