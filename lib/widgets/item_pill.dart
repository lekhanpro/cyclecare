import 'package:flutter/material.dart';

import '../core/services/haptics.dart';
import '../core/theme/cyclecare_theme.dart';
import 'app_symbol.dart';
import 'glass.dart';
import 'glass_button.dart';
import 'level_icon.dart';
import 'liquid_pane.dart';
import 'motion.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Choices with a picture
//
//   ItemPill    a symbol and a word. A category is a card of these,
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
    this.symbol,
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

  /// A picture of the thing itself, by `AppSymbol` name. Prefer it to [icon]
  /// wherever the pill stands for something a person records.
  final String? symbol;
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
      glowInset: 2,
      // Drawn 44 high in the middle of a 48 point target.
      child: Align(
        widthFactor: 1,
        heightFactor: 1,
        child: _Ticked(
          on: selected && symbol != null,
          tone: tone,
          size: 17,
          child: AnimatedContainer(
            duration: Motion.of(context)(AppDurations.fast),
            curve: AppCurves.out,
            constraints: const BoxConstraints(minHeight: 44),
            padding: EdgeInsetsDirectional.fromSTEB(
              glyph == null && symbol == null ? 14 : 5,
              5,
              12,
              5,
            ),
            // Painted, not refracting: it lies on a card that already is, and a
            // page shows dozens.
            decoration: GlassDecoration(
              fill: selected
                  ? roles.surface
                  : roles.surface.withValues(
                      alpha: Theme.of(context).brightness == Brightness.dark
                          ? 0.42
                          : 0.55,
                    ),
              borderRadius: radius,
              stroke: selected ? roles.border : null,
              rimWidth: selected ? 1.5 : 1,
              rimTop: Colors.white.withValues(
                alpha: context.isDark ? 0.26 : 0.95,
              ),
              rimBottom: Colors.white.withValues(
                alpha: context.isDark ? 0.06 : 0.35,
              ),
              sheen: context.isDark ? 0.05 : 0.22,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (symbol != null) ...[
                  // The picture stays when it is chosen, and nothing covers it: it is
                  // what was chosen.
                  AppSymbol(symbol!, size: 34, muted: onTap == null),
                  const SizedBox(width: 8),
                ] else if (glyph != null) ...[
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
      ),
    );
  }
}

class ItemDisc extends StatelessWidget {
  const ItemDisc({
    super.key,
    required this.label,
    required this.onTap,
    this.symbol,
    this.icon,
    this.tone = AppTone.neutral,
    this.selected = false,
    this.solid = false,
    this.diameter = 56,
    this.width = 76,
    this.semanticLabel,
  });

  /// See [ItemPill.symbol].
  final String? symbol;
  final IconData? icon;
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
            _Ticked(
              on: selected,
              tone: tone,
              size: 20,
              child: symbol != null
                  // A symbol brings its own disc; the glass is a dome over it.
                  ? DecoratedBox(
                      position: DecorationPosition.foreground,
                      decoration: GlassDecoration(
                        fill: Colors.transparent,
                        shape: BoxShape.circle,
                        stroke: filled ? roles.border : null,
                        rimWidth: filled ? 2 : 1.2,
                        rimTop: Colors.white.withValues(
                          alpha: context.isDark ? 0.45 : 1,
                        ),
                        rimBottom: Colors.white.withValues(
                          alpha: context.isDark ? 0.08 : 0.4,
                        ),
                      ),
                      child: SizedBox.square(
                        dimension: diameter,
                        child: Center(
                          child: AppSymbol(
                            symbol!,
                            size: diameter - (filled ? 8 : 0),
                          ),
                        ),
                      ),
                    )
                  : LiquidBox(
                      width: diameter,
                      height: diameter,
                      alignment: Alignment.center,
                      decoration: filled
                          ? prominentGlass(
                              context,
                              roles.solid,
                              shape: BoxShape.circle,
                            )
                          : tonedGlass(
                              context,
                              tone,
                              BorderRadius.zero,
                              shape: BoxShape.circle,
                            ),
                      child: Icon(
                        icon,
                        size: diameter * 0.44,
                        color: filled ? roles.onSolid : roles.ink,
                      ),
                    ),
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

/// [child] with a tick at its corner once it is chosen.
class _Ticked extends StatelessWidget {
  const _Ticked({
    required this.on,
    required this.tone,
    required this.size,
    required this.child,
  });

  final bool on;
  final AppTone tone;
  final double size;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      child,
      if (on)
        PositionedDirectional(
          end: -size * 0.12,
          top: -size * 0.24,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: tone.of(context).symbolLine,
              shape: BoxShape.circle,
              border: Border.all(color: context.cardColor, width: 1.5),
            ),
            child: Icon(
              AppIcons.check,
              size: size * 0.62,
              color: tone.of(context).symbolPaper,
            ),
          ),
        ),
    ],
  );
}
