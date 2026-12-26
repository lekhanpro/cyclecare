import 'package:flutter/material.dart';

import '../core/services/haptics.dart';
import '../core/theme/cyclecare_theme.dart';
import 'fitting_text.dart';
import 'glass.dart';
import 'motion.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Big choices
//
//   PictureChoice   a white card with a picture in the middle and a few words
//                   under it. For a handful of answers that matter.
//   PictureGrid     cards side by side, equally tall, one under another once the
//                   text is large or the phone is narrow.
//
// A chosen card keeps its size: a line in the accent and a tick say so.
// ─────────────────────────────────────────────────────────────────────────────

class PictureChoice extends StatelessWidget {
  const PictureChoice({
    super.key,
    required this.title,
    required this.onTap,
    required this.icon,
    this.subtitle,
    this.tone = AppTone.neutral,
    this.selected = false,
    this.exclusive = true,
    this.wide = false,
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final AppTone tone;
  final bool selected;
  final VoidCallback? onTap;

  /// False when several cards may be chosen together.
  final bool exclusive;

  /// The picture beside the words, for a card that has a row to itself.
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final accent = context.accent;
    final radius = BorderRadius.circular(AppRadii.card);
    final titleStyle = AppTextStyles.body(
      fontSize: 15,
      height: 1.25,
      letterSpacing: -0.2,
      fontWeight: FontWeight.w600,
    ).copyWith(color: context.inkColor);
    // Beside a picture there is less of the card left for the words.
    final width = _CellWidth.of(context);
    final room = width == null
        ? null
        : width -
              (wide
                  ? AppSpacing.md * 3 + 48 + AppSpacing.xxl
                  : AppSpacing.lg * 2);
    final words = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: wide
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      children: [
        Text(
          title,
          textAlign: wide ? TextAlign.start : TextAlign.center,
          style: titleStyle,
          textScaler: room == null
              ? null
              : TextScaler.linear(
                  fittingTextScale(
                    context,
                    labels: [title],
                    style: titleStyle,
                    maxWidth: room,
                  ),
                ),
        ),
        if (subtitle != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xxs),
            child: Text(
              subtitle!,
              textAlign: wide ? TextAlign.start : TextAlign.center,
              style: AppTextStyles.body(
                fontSize: 13,
                height: 1.35,
              ).copyWith(color: context.mutedColor),
            ),
          ),
      ],
    );
    return SpringPressable(
      onTap: onTap == null
          ? null
          : () {
              Haptics.selection();
              onTap!();
            },
      enabled: onTap != null,
      haptic: false,
      selected: selected,
      inMutuallyExclusiveGroup: exclusive,
      semanticLabel: subtitle == null ? title : '$title. $subtitle',
      excludeChildSemantics: true,
      growth: -4,
      borderRadius: radius,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          GlassPanel(
            borderRadius: radius,
            padding: EdgeInsets.all(wide ? AppSpacing.md : AppSpacing.lg),
            child: wide
                ? Row(
                    children: [
                      PictureDisc(icon: icon, tone: tone, size: 48),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(child: words),
                      // Room for the tick.
                      const SizedBox(width: AppSpacing.xxl),
                    ],
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      PictureDisc(icon: icon, tone: tone),
                      const SizedBox(height: AppSpacing.md),
                      words,
                    ],
                  ),
          ),
          // Over the card and not its border, so nothing moves on a tap.
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: selected ? 1 : 0,
                duration: Motion.of(context)(AppDurations.fast),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: radius,
                    border: Border.all(color: accent.border, width: 2),
                  ),
                  child: Align(
                    alignment: wide
                        ? AlignmentDirectional.centerEnd
                        : AlignmentDirectional.topEnd,
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: accent.fill,
                          shape: BoxShape.circle,
                        ),
                        child: SizedBox.square(
                          dimension: 24,
                          child: Icon(
                            AppIcons.check,
                            size: 15,
                            color: accent.onFill,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// An icon in two soft rings of its tone.
class PictureDisc extends StatelessWidget {
  const PictureDisc({
    super.key,
    required this.icon,
    this.tone = AppTone.neutral,
    this.size = 68,
  });

  final IconData icon;
  final AppTone tone;
  final double size;

  @override
  Widget build(BuildContext context) {
    final roles = tone.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(shape: BoxShape.circle, color: roles.wash.last),
      child: Padding(
        padding: EdgeInsets.all(size * 0.13),
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [roles.surface, roles.wash.first],
            ),
          ),
          child: SizedBox.square(
            dimension: size * 0.74,
            child: Icon(icon, size: size * 0.40, color: roles.ink),
          ),
        ),
      ),
    );
  }
}

class PictureGrid extends StatelessWidget {
  const PictureGrid({
    super.key,
    required this.children,
    this.columns = 2,
    this.gap = AppSpacing.md,
  });

  final List<Widget> children;

  /// Fewer once a column would be too narrow for its words.
  final int columns;
  final double gap;

  static const double _narrowest = 132;

  /// How wide one of [columns] is at [width], and how many there are.
  static (int, double) fit(
    BuildContext context,
    double width, {
    int columns = 2,
    double gap = AppSpacing.md,
  }) {
    final scale = MediaQuery.textScalerOf(context).scale(15) / 15;
    final least = _narrowest * (scale > 1.3 ? scale : 1);
    final fitting = ((width + gap) / (least + gap)).floor().clamp(1, columns);
    return (fitting, (width - gap * (fitting - 1)) / fitting);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final (across, cell) = fit(
        context,
        constraints.maxWidth,
        columns: columns,
        gap: gap,
      );
      return _CellWidth(
        width: cell,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < children.length; i += across) ...[
              if (i > 0) SizedBox(height: gap),
              if (across == 1)
                children[i]
              else
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var j = i; j < i + across; j++) ...[
                        if (j > i) SizedBox(width: gap),
                        Expanded(
                          child: j < children.length
                              ? children[j]
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ],
        ),
      );
    },
  );
}

/// How wide a card is, for words that must not break. A `LayoutBuilder` in the
/// card could not say how tall it wants to be, and the cards of a row are made
/// equally tall.
class _CellWidth extends InheritedWidget {
  const _CellWidth({required this.width, required super.child});

  final double width;

  static double? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_CellWidth>()?.width;

  @override
  bool updateShouldNotify(_CellWidth old) => old.width != width;
}
