import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/services/haptics.dart';
import '../core/theme/cyclecare_theme.dart';
import 'fitting_text.dart';
import 'glass.dart';
import 'liquid_lens.dart';
import 'motion.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Segmented control
//
// A recessed well with a raised glass thumb under the selected option. Under a
// finger the thumb lifts into a clear lens (see liquid_lens.dart), follows it,
// ticks as it crosses each option, and settles on the one you let go over.
//
// Selection is carried by the thumb, weight and contrast, not by colour alone.
// Each segment is announced as one of a mutually exclusive group.
// ─────────────────────────────────────────────────────────────────────────────

/// One option in a [SegmentedTabs].
@immutable
class SegmentOption<T> {
  const SegmentOption({
    required this.value,
    required this.label,
    this.icon,
    this.semanticLabel,
  });

  final T value;
  final String label;

  /// Optional leading glyph. The design's own control is text-only; a few
  /// screens (log categories) pair an icon with the word.
  final IconData? icon;

  /// Where the visible label is abbreviated and the spoken one should not be.
  final String? semanticLabel;
}

/// The segmented control by its design-system name.
typedef DragSegmented<T> = SegmentedTabs<T>;

class SegmentedTabs<T> extends StatelessWidget {
  const SegmentedTabs({
    super.key,
    required this.segments,
    required this.value,
    required this.onChanged,
    this.semanticLabel,
    this.height = 40,
  });

  /// Gap between the well's edge and the thumb.
  static const double trackPadding = 4;

  final List<SegmentOption<T>> segments;
  final T value;

  /// Null disables the whole control, which still renders its current value.
  final ValueChanged<T>? onChanged;

  final String? semanticLabel;
  final double height;

  @override
  Widget build(BuildContext context) {
    final enabled = onChanged != null;
    final selectedIndex = segments.indexWhere((s) => s.value == value);
    final brightness = Theme.of(context).brightness;

    return Semantics(
      container: true,
      label: semanticLabel,
      child: Container(
        constraints: BoxConstraints(minHeight: height < 48 ? 48 : height),
        decoration: ShapeDecoration(
          color: GlassTokens.well(brightness),
          shape: StadiumBorder(
            side: BorderSide(
              color: GlassTokens.separator(brightness),
              width: 0.5,
            ),
          ),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final count = segments.length;
            final segmentWidth = count == 0
                ? 0.0
                : (constraints.maxWidth - trackPadding * 2) / count;

            final scale = fittingTextScale(
              context,
              labels: [for (final s in segments) s.label],
              style: _Segment.labelStyle,
              maxWidth:
                  segmentWidth -
                  _Segment.gutter * 2 -
                  (segments.any((s) => s.icon != null) ? 21 : 0),
            );
            // A label that needs two lines gets them; the lens is as tall as the
            // tallest option.
            final labelHeight = _labelHeight(context, scale, segmentWidth);
            return MediaQuery.withClampedTextScaling(
              maxScaleFactor: scale,
              child: LiquidTrack(
                widths: List<double>.filled(count, segmentWidth),
                height: math.max(40, labelHeight + 18),
                padding: const EdgeInsets.all(trackPadding),
                selected: selectedIndex,
                onSelected: enabled
                    ? (i) => onChanged!(segments[i].value)
                    : null,
                look: LensLook(
                  pill: glassThumbDecoration(context),
                  ink: context.accent.text,
                ),
                slotBuilder: (context, i, highlighted) => _Segment<T>(
                  segment: segments[i],
                  position: '${i + 1} of $count',
                  selected: segments[i].value == value,
                  highlighted: highlighted,
                  enabled: enabled,
                  onTap: () {
                    if (segments[i].value == value) return;
                    Haptics.selection();
                    onChanged!(segments[i].value);
                  },
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  double _labelHeight(BuildContext context, double scale, double width) {
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textAlign: TextAlign.center,
      textScaler: TextScaler.linear(scale),
    );
    var tallest = 0.0;
    for (final s in segments) {
      final room = width - _Segment.gutter * 2 - (s.icon == null ? 0 : 21);
      painter
        ..text = TextSpan(text: s.label, style: _Segment.labelStyle)
        ..layout(maxWidth: math.max(1, room));
      tallest = math.max(tallest, painter.height);
    }
    painter.dispose();
    return tallest;
  }
}

class _Segment<T> extends StatelessWidget {
  const _Segment({
    required this.segment,
    required this.position,
    required this.selected,
    required this.highlighted,
    required this.enabled,
    required this.onTap,
  });

  final SegmentOption<T> segment;
  final String position;
  final bool selected;

  /// Drawn as selected: it is, or a finger is holding the thumb over it.
  final bool highlighted;
  final bool enabled;
  final VoidCallback onTap;

  static const double gutter = AppSpacing.sm;
  static TextStyle get labelStyle => AppTextStyles.body(
    fontSize: 14,
    height: 1.3,
    letterSpacing: -0.1,
    fontWeight: FontWeight.w600,
  );

  @override
  Widget build(BuildContext context) {
    final accent = context.accent;
    final color = !enabled
        ? context.subtleColor
        : highlighted
        ? accent.text
        : context.inkColor;

    return SpringPressable(
      onTap: enabled ? onTap : null,
      enabled: enabled,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      semanticLabel: segment.semanticLabel ?? segment.label,
      semanticValue: position,
      excludeChildSemantics: true,
      haptic: false,
      growth: 0,
      glowColor: Colors.transparent,
      borderRadius: BorderRadius.circular(AppRadii.pill),
      minimumSize: const Size(0, 40),
      child: Center(
        heightFactor: 1,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: gutter, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (segment.icon != null) ...[
                Icon(segment.icon, size: 15, color: color),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(
                  segment.label,
                  textAlign: TextAlign.center,
                  style: labelStyle.copyWith(
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
