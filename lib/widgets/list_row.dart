import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme/cyclecare_theme.dart';
import 'app_symbol.dart';
import 'motion.dart';

// ─────────────────────────────────────────────────────────────────────────────
// List row
//
// The backbone of settings, reminders, health, learn and birth control. From
// the settings spec, which twenty other rows across the pack match exactly:
//
//   button.list-row   342x69, padding 12 0, gap 12, bottom hairline
//     span.icon-tile  44x44 disc: a symbol, or an accent glyph on an accent wash
//     span            strong 16/600  +  small 13/17.5 muted, 4 above
//     svg.forward     16x24, muted
//
// 12 + 44 + 12 + 1 is the 69 the boards show, so the height is a *result* of
// the padding and the tile rather than a number set on the box. That matters
// for the 200% text-scale case: nothing here is a fixed height, so a wrapped
// two-line title makes the row taller instead of overflowing it. The title
// and subtitle wrap; only a trailing value clips, at two lines.
//
// The row is one tap target and one semantics node. Reading a title, then a
// subtitle, then "button" as three separate nodes is how a settings list turns
// into forty swipes for a screen-reader user.
//
// An arrow means "opens a page, or a sheet of its own" and nothing else, so a row
// draws one only when it is told to. A row that picks something shows a tick instead: [ListRow.selected].
// ─────────────────────────────────────────────────────────────────────────────

/// Whether the rows beneath draw their own bottom hairline. A container that
/// draws hairlines between its rows turns them off, or every line is doubled.
class RowDividers extends InheritedWidget {
  const RowDividers({super.key, required this.visible, required super.child});

  final bool visible;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<RowDividers>()?.visible ??
      true;

  @override
  bool updateShouldNotify(RowDividers old) => old.visible != visible;
}

class ListRow extends StatelessWidget {
  const ListRow({
    super.key,
    required this.title,
    this.subtitle,
    this.symbol,
    this.icon,
    this.iconColor,
    this.iconBackground,
    this.tone,
    this.leading,
    this.trailing,
    this.value,
    this.showChevron = false,
    this.selected,
    this.onTap,
    this.onLongPress,
    this.showDivider = true,
    this.enabled = true,
    this.danger = false,
    this.semanticLabel,
    this.semanticValue,
    this.iconTileSize = 44,
    this.verticalPadding = 12,
  });

  /// DM Sans 16/600.
  final String title;

  /// DM Sans 13, muted. The design's rows use it for the current
  /// setting in words ("Understand my cycle"), not for help text.
  final String? subtitle;

  /// A picture of the thing itself, by `AppSymbol` name. Prefer it to [icon]
  /// wherever the row stands for something a person records, reads or opens.
  final String? symbol;

  /// The glyph on a soft disc, for what is only the interface. Null and with no
  /// [symbol] or [leading] the copy starts at the gutter, which is how the
  /// design's plainer rows (language, about) are drawn.
  final IconData? icon;

  /// Defaults to the active accent on its own soft wash. Pass a
  /// [PhaseSwatch]'s `text` and `surface` for a phase-coloured row.
  final Color? iconColor;
  final Color? iconBackground;

  /// The disc filled with the tone of a category, white glyph on it.
  final AppTone? tone;

  /// Replaces the disc entirely — an avatar, a pet portrait, a swatch.
  final Widget? leading;

  /// Trailing control: an [AppToggle], a badge. Takes precedence over [value].
  final Widget? trailing;

  /// Trailing value text, muted, for a row that opens a picker.
  final String? value;

  /// The arrow at the end. True only for a row that opens a page or a sheet of
  /// its own. A question, a link out of the app or a change made in place has
  /// none.
  final bool showChevron;

  /// Set on a row that is one choice of several: a tick when true, its space
  /// kept when false, and read out as selected or not.
  final bool? selected;

  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool showDivider;
  final bool enabled;

  /// Paints the title and glyph in the design's danger colour. The row still
  /// confirms before acting — this marks it, it does not arm it.
  final bool danger;

  final String? semanticLabel;
  final String? semanticValue;

  /// 44 in the specs. Exposed because the error-summary rows use 36.
  final double iconTileSize;

  final double verticalPadding;

  bool get _interactive => enabled && (onTap != null || onLongPress != null);

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final accent = context.accent;
    final muted = context.mutedColor;
    final dangerColor = isDark ? kDangerTextDark : kDangerTextLight;

    final titleColor = !enabled
        ? context.subtleColor
        : danger
        ? dangerColor
        : context.inkColor;

    final roles = tone?.of(context);
    Widget? leadingWidget = leading;
    if (leadingWidget == null && symbol != null) {
      leadingWidget = AppSymbol(
        symbol!,
        size: math.max(28, iconTileSize),
        muted: !enabled,
      );
    } else if (leadingWidget == null && icon != null) {
      leadingWidget = Container(
        width: iconTileSize,
        height: iconTileSize,
        decoration: BoxDecoration(
          color:
              iconBackground ??
              roles?.solid ??
              (danger ? dangerColor.withOpacity(0.12) : accent.surface),
          // Round like the symbols, which it may stand beside.
          shape: BoxShape.circle,
        ),
        child: Center(
          child: Icon(
            icon,
            size: iconTileSize * 0.52,
            color:
                iconColor ??
                roles?.onSolid ??
                (danger ? dangerColor : accent.onSurface),
          ),
        ),
      );
    }

    Widget? trailingWidget = trailing;
    if (trailingWidget == null && value != null) {
      trailingWidget = Text(
        value!,
        textAlign: TextAlign.end,
        style: AppTextStyles.body(
          fontSize: 14,
          height: 1.35,
        ).copyWith(color: muted),
      );
    }

    final picked = selected;

    final row = Padding(
      padding: EdgeInsets.symmetric(vertical: verticalPadding),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
          final stackTrailing =
              trailingWidget != null &&
              (constraints.maxWidth < 280 ||
                  (scale > 1.3 && constraints.maxWidth < 420));
          // Large text on a narrow phone: the icon goes above the words, so
          // a title is not broken inside a word.
          final stackLeading =
              leadingWidget != null &&
              scale > 1.3 &&
              constraints.maxWidth < 320;
          return Row(
            children: [
              if (leadingWidget != null && !stackLeading) ...[
                leadingWidget,
                const SizedBox(width: AppSpacing.md),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (stackLeading) ...[
                      leadingWidget,
                      const SizedBox(height: AppSpacing.sm),
                    ],
                    Text(
                      title,
                      style: AppTextStyles.body(
                        fontSize: 16,
                        height: 1.3,
                        letterSpacing: -0.2,
                        fontWeight: FontWeight.w600,
                      ).copyWith(color: titleColor),
                    ),
                    if (subtitle != null)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.xs),
                        child: Text(
                          subtitle!,
                          style: AppTextStyles.body(
                            fontSize: 13,
                            height: 1.35,
                          ).copyWith(color: muted),
                        ),
                      ),
                    if (stackTrailing) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: trailingWidget,
                      ),
                    ],
                  ],
                ),
              ),
              if (trailingWidget != null && !stackTrailing) ...[
                const SizedBox(width: AppSpacing.md),
                if (trailing == null && value != null)
                  // Capped, not flexible: an equal share would squeeze the
                  // title into half a row beside a short value.
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: constraints.maxWidth * .4,
                    ),
                    child: trailingWidget,
                  )
                else
                  trailingWidget,
              ],
              if (picked != null) ...[
                const SizedBox(width: AppSpacing.sm),
                SizedBox.square(
                  dimension: 22,
                  child: picked
                      ? Icon(AppIcons.check, size: 22, color: accent.text)
                      : null,
                ),
              ],
              if (showChevron) ...[
                const SizedBox(width: AppSpacing.sm),
                Icon(
                  AppIcons.forward,
                  size: 16,
                  color: enabled ? muted : context.subtleColor,
                ),
              ],
            ],
          );
        },
      ),
    );

    final bordered = DecoratedBox(
      decoration: BoxDecoration(
        border: showDivider && RowDividers.of(context)
            ? Border(
                bottom: BorderSide(
                  color: context.lineColor,
                  width: AppStrokes.hairline,
                ),
              )
            : null,
      ),
      child: row,
    );

    if (!_interactive) {
      // A row that does nothing is still content, so its text stays readable
      // to assistive technology — it simply is not announced as a button.
      return Semantics(
        container: true,
        label: semanticLabel,
        value: semanticValue,
        enabled: enabled,
        child: bordered,
      );
    }

    return Pressable(
      onTap: onTap,
      onLongPress: onLongPress,
      scale: 0.99,
      haptic: false,
      enabled: enabled,
      semanticLabel:
          semanticLabel ?? [title, if (subtitle != null) subtitle!].join(', '),
      semanticValue: semanticValue ?? value,
      selected: picked,
      inMutuallyExclusiveGroup: picked != null,
      excludeChildSemantics: true,
      child: bordered,
    );
  }
}

/// A small count or status badge for a [ListRow]'s trailing slot.
///
/// Carries a word or a number, never colour alone: a red dot that means
/// "three unread" is not readable to a colour-blind user or a screen reader.
class ListRowBadge extends StatelessWidget {
  const ListRowBadge({
    super.key,
    required this.label,
    this.color,
    this.background,
  });

  final String label;
  final Color? color;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final accent = context.accent;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: background ?? accent.surface,
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Text(
        label,
        style: AppTextStyles.body(
          fontSize: 12,
          height: 1.3,
          fontWeight: FontWeight.w600,
        ).copyWith(color: color ?? accent.onSurface),
      ),
    );
  }
}

/// The design's `.section-label`: a 17/600 heading above a group of rows,
/// with an optional trailing action.
///
/// Distinct from [SectionHeader] in `app_display.dart`, which is the older
/// card-level header still used by 21 screens.
class ListSectionLabel extends StatelessWidget {
  const ListSectionLabel({
    super.key,
    required this.label,
    this.action,
    this.topSpacing = 22,
    this.bottomSpacing = 12,
  });

  final String label;
  final Widget? action;
  final double topSpacing;
  final double bottomSpacing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: topSpacing, bottom: bottomSpacing),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Text(
              label,
              style: AppTextStyles.body(
                fontSize: 17,
                height: 1.3,
                letterSpacing: -0.5,
                fontWeight: FontWeight.w600,
              ).copyWith(color: context.inkColor),
            ),
          ),
          if (action != null) action!,
        ],
      ),
    );
  }
}
