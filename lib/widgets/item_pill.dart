import 'package:flutter/material.dart';

import '../core/services/haptics.dart';
import '../core/theme/cyclecare_theme.dart';
import 'level_icon.dart';
import 'motion.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Choices with a picture
//
//   ItemPill    an icon in a soft disc and a word. A category is a card of these,
//               wrapped, with every option in sight. Nothing to open first.
//   ItemDisc    a round picture with its word under it, for the few most likely
//               choices and for actions.
//
// Choosing never changes a size, so nothing on the page moves under a finger. It
// is shown by an edge and a tick, never by colour alone.
// ─────────────────────────────────────────────────────────────────────────────

class ItemPill extends StatelessWidget {
  const ItemPill({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.tone = AppTone.neutral,
    this.selected = false,
    this.level,
    this.strength = 0,
    this.exclusive = false,
    this.semanticLabel,
    this.semanticHint,
    this.onLongPress,
  });

  final String label;
  final IconData? icon;
  final AppTone tone;
  final bool selected;

  /// Null shows it disabled.
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// 0 to 1: fills [icon] from the bottom to show an amount.
  final double? level;

  /// 1 to 3 of three dots under the word, for how strong something is. 0 is not
  /// said and shows none.
  final int strength;

  /// True where only one of the set can be chosen.
  final bool exclusive;
  final String? semanticLabel;
  final String? semanticHint;

  @override
  Widget build(BuildContext context) {
    final roles = tone.of(context);
    final radius = BorderRadius.circular(AppRadii.pill);
    final glyph = icon;
    return SpringPressable(
      onTap: onTap == null
          ? null
          : () {
              Haptics.selection();
              onTap!();
            },
      onLongPress: onLongPress,
      enabled: onTap != null,
      haptic: false,
      selected: selected,
      semanticLabel: semanticLabel ?? label,
      semanticValue: switch (strength) {
        1 => 'Light',
        2 => 'Medium',
        3 => 'Strong',
        _ => null,
      },
      semanticHint: semanticHint,
      excludeChildSemantics: true,
      inMutuallyExclusiveGroup: exclusive,
      growth: 4,
      borderRadius: radius,
      glowColor: roles.solid.withValues(alpha: 0.16),
      glowInset: 4,
      // Drawn 40 high in the middle of a 48 point target.
      child: Align(
        widthFactor: 1,
        heightFactor: 1,
        child: AnimatedContainer(
          duration: Motion.of(context)(AppDurations.fast),
          curve: AppCurves.out,
          constraints: const BoxConstraints(minHeight: 40),
          padding: EdgeInsetsDirectional.fromSTEB(
            glyph == null ? 14 : 5,
            5,
            12,
            5,
          ),
          decoration: BoxDecoration(
            color: selected
                ? roles.surface
                : roles.surface.withValues(
                    alpha: Theme.of(context).brightness == Brightness.dark
                        ? 0.42
                        : 0.55,
                  ),
            borderRadius: radius,
            border: Border.all(
              color: selected ? roles.border : Colors.transparent,
              width: 1.5,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (glyph != null) ...[
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: selected ? roles.solid : roles.surface,
                    shape: BoxShape.circle,
                  ),
                  child: SizedBox.square(
                    dimension: 28,
                    child: Center(
                      child: level != null && !selected
                          ? LevelIcon(
                              icon: glyph,
                              level: level!,
                              size: 17,
                              color: roles.ink,
                            )
                          : Icon(
                              selected ? AppIcons.check : glyph,
                              size: 17,
                              color: selected ? roles.onSolid : roles.ink,
                            ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Text(
                      label,
                      style: AppTextStyles.body(
                        fontSize: 15,
                        height: 1.2,
                        fontWeight: FontWeight.w500,
                      ).copyWith(color: context.inkColor),
                    ),
                    // Under the word, so saying more never moves the next pill.
                    if (strength > 0)
                      PositionedDirectional(
                        start: 1,
                        bottom: -7,
                        child: Row(
                          children: [
                            for (var i = 0; i < 3; i++)
                              Padding(
                                padding: const EdgeInsetsDirectional.only(
                                  end: 3,
                                ),
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: i < strength
                                        ? roles.ink
                                        : roles.ink.withValues(alpha: 0.24),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const SizedBox.square(dimension: 5),
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ItemDisc extends StatelessWidget {
  const ItemDisc({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.tone = AppTone.neutral,
    this.selected = false,
    this.solid = false,
    this.diameter = 56,
    this.width = 76,
    this.semanticLabel,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final AppTone tone;
  final bool selected;

  /// Filled at full strength: the one action a row is there for.
  final bool solid;
  final double diameter;

  /// Room for the word. Grows with the person's text size.
  final double width;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final roles = tone.of(context);
    final filled = solid || selected;
    final scale = MediaQuery.textScalerOf(context).scale(13) / 13;
    return SpringPressable(
      onTap: onTap,
      enabled: onTap != null,
      selected: selected,
      semanticLabel: semanticLabel ?? label,
      excludeChildSemantics: true,
      growth: 6,
      borderRadius: BorderRadius.circular(AppRadii.control),
      glowColor: Colors.transparent,
      child: SizedBox(
        width: width * scale.clamp(1.0, 1.6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                AnimatedContainer(
                  duration: Motion.of(context)(AppDurations.fast),
                  curve: AppCurves.out,
                  width: diameter,
                  height: diameter,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: filled ? roles.solid : roles.surface,
                  ),
                  child: Icon(
                    icon,
                    size: diameter * 0.44,
                    color: filled ? roles.onSolid : roles.ink,
                  ),
                ),
                if (selected)
                  Positioned(
                    right: -2,
                    top: -2,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: context.cardColor,
                        shape: BoxShape.circle,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(2),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: context.inkColor,
                            shape: BoxShape.circle,
                          ),
                          child: SizedBox.square(
                            dimension: 16,
                            child: Icon(
                              AppIcons.check,
                              size: 11,
                              color: context.cardColor,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 7),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.body(
                fontSize: 13,
                height: 1.2,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ).copyWith(color: context.inkColor),
            ),
          ],
        ),
      ),
    );
  }
}
