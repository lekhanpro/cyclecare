import 'package:flutter/material.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Log tiles
//
// Icon-over-label tiles for the one-tap answers on the log. A grid of tiles is
// faster to scan than a wrap of text chips, because the eye finds the picture
// before it reads the word.
//
// Selected is shown three ways at once: an accent fill, an accent border, and
// a check badge in the corner. The fill alone would fail anyone who cannot
// tell the accent from the card, and the badge is what a glance shows.
// An unselected tile always means "not logged", never "no".
// ─────────────────────────────────────────────────────────────────────────────

/// Foreground and soft background for a catalogue group's `tone`.
class LogTone {
  const LogTone({required this.foreground, required this.background});

  final Color foreground;
  final Color background;
}

/// Resolves the catalogue's tone names ('sage', 'peach', 'violet', or null for
/// the palette accent) to contrast-checked colours.
LogTone logToneFor(BuildContext context, String? tone) {
  final phases = PhaseColors.of(context);
  switch (tone) {
    case 'sage':
      return LogTone(
        foreground: phases.follicular.text,
        background: phases.follicular.surface,
      );
    case 'violet':
      return LogTone(
        foreground: phases.ovulation.text,
        background: phases.ovulation.surface,
      );
    case 'peach':
      final dark = context.isDark;
      final background = dark ? AppColors.darkPeach : AppColors.peach;
      return LogTone(
        foreground: AppContrast.readable(
          AppPalette.peach.seed,
          surface: background,
          isDark: dark,
        ),
        background: background,
      );
    default:
      final accent = context.accent;
      return LogTone(foreground: accent.text, background: accent.surface);
  }
}

/// A grid of equal tiles. [columns] is the design's count at phone width; it
/// drops as the text grows or the width shrinks so labels never clip.
class LogTileGrid extends StatelessWidget {
  const LogTileGrid({
    super.key,
    required this.children,
    required this.columns,
    this.minTileWidth = 56,
  });

  final List<Widget> children;
  final int columns;
  final double minTileWidth;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = AppSpacing.sm;
        var count = columns;
        if (scale > 1.3) count -= 1;
        if (scale > 1.7) count -= 1;
        final minWidth = minTileWidth * scale.clamp(1.0, 1.6);
        final fit = ((constraints.maxWidth + gap) / (minWidth + gap)).floor();
        if (fit < count) count = fit;
        if (count < 2) count = 2;
        final width = ((constraints.maxWidth - gap * (count - 1)) / count)
            .floorToDouble();
        return Column(
          children: [
            for (var i = 0; i < children.length; i += count) ...[
              if (i > 0) const SizedBox(height: gap),
              // A two-line label makes its whole row taller, not only its tile.
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (
                      var j = i;
                      j < i + count && j < children.length;
                      j++
                    ) ...[
                      if (j > i) const SizedBox(width: gap),
                      SizedBox(width: width, child: children[j]),
                    ],
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class LogTile extends StatelessWidget {
  const LogTile({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.onLongPress,
    this.semanticHint,
  });

  /// Null for a scale step, which shows only its number.
  final IconData? icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final String? semanticHint;

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    final accent = context.accent;
    final radius = BorderRadius.circular(AppRadii.calendarDay);
    final compact = icon == null;

    return Pressable(
      onTap: onTap,
      onLongPress: onLongPress,
      selected: selected,
      semanticLabel: label,
      semanticHint:
          semanticHint ?? (selected ? 'Tap to clear' : 'Tap to record'),
      excludeChildSemantics: true,
      scale: 0.95,
      borderRadius: radius,
      child: AnimatedContainer(
        duration: motion(AppDurations.fast),
        curve: AppCurves.out,
        constraints: BoxConstraints(
          minHeight: compact ? AppLayout.minTouchTarget : 70,
        ),
        padding: EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: compact ? AppSpacing.sm : AppSpacing.md,
        ),
        decoration: BoxDecoration(
          color: selected ? accent.surface : context.canvasColor,
          borderRadius: radius,
          border: Border.all(
            color: selected ? accent.fill : context.lineColor,
            width: selected ? AppStrokes.selected : AppStrokes.hairline,
          ),
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 22, color: accent.text),
                    const SizedBox(height: 6),
                  ],
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style:
                        AppTextStyles.body(
                          fontSize: compact ? 14 : 11,
                          height: 1.2,
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ).copyWith(
                          color: selected ? accent.onSurface : context.inkColor,
                        ),
                  ),
                ],
              ),
            ),
            if (selected)
              PositionedDirectional(
                top: compact ? -AppSpacing.xs : -AppSpacing.xxs,
                end: compact ? -AppSpacing.xxs : 0,
                child: Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color: accent.fill,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(AppIcons.check, size: 10, color: accent.onFill),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// An option as a word. Drawn with an edge, because it sits on a card where a
/// clear glass chip has nothing behind it to show against.
class LogChip extends StatelessWidget {
  const LogChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.exclusive = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  /// True where only one of the set can be selected.
  final bool exclusive;

  @override
  Widget build(BuildContext context) {
    final accent = context.accent;
    final radius = BorderRadius.circular(AppRadii.pill);
    final ink = selected ? accent.onSurface : context.inkColor;
    final icon = selected ? AppIcons.check : this.icon;
    return Pressable(
      onTap: onTap,
      selected: selected,
      inMutuallyExclusiveGroup: exclusive,
      semanticLabel: label,
      semanticHint: selected ? 'Tap to clear' : 'Tap to record',
      excludeChildSemantics: true,
      borderRadius: radius,
      child: AnimatedContainer(
        duration: Motion.of(context)(AppDurations.fast),
        curve: AppCurves.out,
        constraints: const BoxConstraints(minHeight: AppLayout.minTouchTarget),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: selected ? accent.surface : context.canvasColor,
          borderRadius: radius,
          border: Border.all(
            color: selected ? accent.fill : context.lineColor,
            width: selected ? AppStrokes.selected : AppStrokes.hairline,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 15, color: ink),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                label,
                style: AppTextStyles.body(
                  fontSize: 14,
                  height: 1.3,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ).copyWith(color: ink),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A quiet action in words, lined up with the text around it.
class LogLink extends StatelessWidget {
  const LogLink({super.key, required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Not a TextButton: at 200% text on a narrow phone its label wrapped
    // inside a box that clipped the first letters.
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.compact),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppLayout.minTouchTarget,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 6,
              vertical: AppSpacing.xs,
            ),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              widthFactor: 1,
              heightFactor: 1,
              child: Text(
                label,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
