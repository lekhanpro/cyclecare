import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/services/haptics.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Settings rows
//
// One layout, several behaviours: a link, a switch, a value, a stepper, a
// choice. Every settings page is built from these, so the eye never has to
// learn a second shape. The row measures itself: at large text or on a narrow
// phone the control moves under its label instead of squeezing it.
// ─────────────────────────────────────────────────────────────────────────────

/// Nominal body size, used only as a probe for the platform's text scaling.
const double _scaleProbe = 14;

/// Scale at which a trailing control stops sharing a line with its label.
/// Below this a switch and two lines of text sit together comfortably.
const double _stackedScale = 1.5;

/// Narrowest a label column may get before the control moves underneath it.
const double _minLabelWidth = 132;

/// Leading icon tile, matching the grouped lists on Home.
const double settingsLeadingTile = AppSpacing.huge;

/// Distance from the card edge to the start of the label column.
const double _labelInset = AppSpacing.lg + settingsLeadingTile + AppSpacing.md;

const EdgeInsets _rowPadding = EdgeInsets.symmetric(
  horizontal: AppSpacing.lg,
  vertical: AppSpacing.md,
);

/// True once type is scaled far enough that side-by-side rows stop working.
bool _typeIsLarge(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(_scaleProbe) / _scaleProbe >=
    _stackedScale;

/// A titled card of rows, separated by hairlines.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({
    super.key,
    required this.children,
    this.title,
    this.subtitle,
  });

  /// Left out when the page title already says it.
  final String? title;
  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadii.card);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // A settings screen is navigated by its headers, so they are announced
        // as headers and merged into one node instead of two loose strings.
        if (title != null)
          MergeSemantics(
            child: Semantics(
              header: true,
              child: SectionHeader(title: title!, subtitle: subtitle),
            ),
          ),
        AppCard(
          emphasis: CardEmphasis.outlined,
          padding: EdgeInsets.zero,
          borderRadius: radius,
          child: ClipRRect(
            borderRadius: radius,
            child: Column(
              // A block narrower than the card would sit in its middle.
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0)
                    _RowDivider(
                      // A block has no picture to line up with.
                      flush: children[i] is _Flush || children[i - 1] is _Flush,
                    ),
                  children[i],
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// What starts at the edge of the card instead of beside a picture.
abstract interface class _Flush {}

/// Hairline between rows, inset to start where the labels start.
class _RowDivider extends StatelessWidget {
  const _RowDivider({required this.flush});

  final bool flush;

  @override
  Widget build(BuildContext context) {
    return Divider(
      height: AppStrokes.hairline,
      thickness: AppStrokes.hairline,
      indent: flush ? AppSpacing.lg : _labelInset,
      color: context.lineColor,
    );
  }
}

/// The one row layout every settings page uses.
///
/// Leading tile, label column, and up to three trailing pieces: a [value]
/// string, a [control] the user operates, and an [accessory] that is always
/// small and fixed (a chevron, a spinner).
///
/// The row measures itself. When type is scaled up, or when the label column
/// would be squeezed below [_minLabelWidth] on a narrow screen, the value and
/// the control drop below the label instead of fighting it for width. Labels
/// wrap freely and are never truncated — a settings row that says
/// "Average cycle…" has failed at the only job it has.
class _RowShell extends StatelessWidget {
  const _RowShell({
    required this.title,
    this.symbol,
    this.icon,
    this.leading,
    this.subtitle,
    this.value,
    this.control,
    this.controlExtent = 0,
    this.accessory,
    this.accent,
    this.enabled = true,
    this.destructive = false,
    this.quietTitle = false,
  }) : assert(
         symbol != null || icon != null || leading != null,
         'a row needs a picture',
       );

  final String title;

  /// See [ListRow.symbol].
  final String? symbol;
  final IconData? icon;
  final Widget? leading;
  final String? subtitle;

  /// Current setting, shown as text beside or under the label.
  final String? value;

  /// Something the user operates: a switch, a stepper.
  final Widget? control;

  /// Roughly how wide [control] is, used to decide whether it still fits
  /// beside the label.
  final double controlExtent;

  /// Always beside the label, never stacked.
  final Widget? accessory;

  final Color? accent;
  final bool enabled;
  final bool destructive;

  /// For placeholder titles like "Add your name", which are prompts rather
  /// than values.
  final bool quietTitle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tone = destructive ? scheme.error : (accent ?? context.accentColor);

    final titleColor = destructive
        ? scheme.error
        : !enabled
        ? context.subtleColor
        : quietTitle
        ? context.mutedColor
        : context.inkColor;
    final bodyColor = enabled ? context.mutedColor : context.subtleColor;

    final leadingTile =
        leading ??
        (symbol == null
            ? null
            : AppSymbol(symbol!, size: settingsLeadingTile, muted: !enabled)) ??
        Container(
          width: settingsLeadingTile,
          height: settingsLeadingTile,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: tone.withValues(
              alpha: enabled ? (context.isDark ? 0.20 : 0.11) : 0.07,
            ),
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            size: AppSpacing.xl,
            color: enabled ? tone : context.subtleColor,
          ),
        );

    final valueStyle = AppTextStyles.body(
      fontSize: 14,
      height: 1.35,
    ).copyWith(color: enabled ? context.mutedColor : context.subtleColor);

    return LayoutBuilder(
      builder: (context, constraints) {
        final trailingRoom =
            (control == null ? 0 : controlExtent) +
            (accessory == null ? 0 : AppSpacing.xl + AppSpacing.sm) +
            (value == null ? 0 : AppSpacing.huge);
        final labelRoom =
            constraints.maxWidth -
            _rowPadding.horizontal -
            settingsLeadingTile -
            AppSpacing.md -
            trailingRoom;

        final stacked =
            (control != null || value != null) &&
            (_typeIsLarge(context) || labelRoom < _minLabelWidth);

        final label = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: AppTextStyles.body(
                fontSize: 16,
                height: 1.3,
                letterSpacing: -0.2,
                fontWeight: FontWeight.w600,
              ).copyWith(color: titleColor),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: AppSpacing.xxs),
              Text(
                subtitle!,
                style: AppTextStyles.body(
                  fontSize: 13,
                  height: 1.35,
                ).copyWith(color: bodyColor),
              ),
            ],
            if (stacked && value != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(value!, style: valueStyle),
            ],
          ],
        );

        final head = Row(
          children: [
            leadingTile,
            const SizedBox(width: AppSpacing.md),
            Expanded(child: label),
            if (!stacked && value != null) ...[
              const SizedBox(width: AppSpacing.sm),
              // Capped rather than flexible: a flex sibling would claim half
              // the free width from the label even when the value is one
              // word long, leaving a gap and a needlessly wrapped title.
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: constraints.maxWidth / 3),
                child: Text(
                  value!,
                  textAlign: TextAlign.end,
                  style: valueStyle,
                ),
              ),
            ],
            if (!stacked && control != null) ...[
              const SizedBox(width: AppSpacing.sm),
              control!,
            ],
            if (accessory != null) ...[
              const SizedBox(width: AppSpacing.sm),
              accessory!,
            ],
          ],
        );

        return ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppLayout.minTouchTarget,
          ),
          child: Padding(
            padding: _rowPadding,
            child: stacked && control != null
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      head,
                      Padding(
                        padding: const EdgeInsetsDirectional.only(
                          start: settingsLeadingTile + AppSpacing.md,
                          top: AppSpacing.md,
                        ),
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: control,
                        ),
                      ),
                    ],
                  )
                : head,
          ),
        );
      },
    );
  }
}

/// A row that goes somewhere. Announced as a button, with a hint for what
/// happens on the other side.
class SettingsNavRow extends StatelessWidget {
  const SettingsNavRow({
    super.key,
    required this.title,
    required this.onTap,
    this.symbol,
    this.icon,
    this.leading,
    this.subtitle,
    this.value,
    this.hint,
    this.destructive = false,
    this.quietTitle = false,
    this.accessory,
    this.opens = true,
  });

  final String title;
  final String? symbol;
  final IconData? icon;
  final Widget? leading;
  final String? subtitle;
  final String? value;
  final String? hint;
  final VoidCallback? onTap;
  final bool destructive;
  final bool quietTitle;

  /// False for a row that acts where it is or leaves the app: an arrow means a
  /// page.
  final bool opens;

  /// Replaces the chevron: a spinner while an export is being prepared.
  final Widget? accessory;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;

    return Pressable(
      onTap: onTap,
      enabled: enabled,
      scale: 0.99,
      semanticLabel: title,
      semanticValue: value,
      semanticHint: hint ?? subtitle ?? 'Opens $title',
      excludeChildSemantics: true,
      child: _RowShell(
        symbol: symbol,
        icon: icon,
        leading: leading,
        title: title,
        subtitle: subtitle,
        value: value,
        enabled: enabled,
        destructive: destructive,
        quietTitle: quietTitle,
        accessory:
            accessory ??
            (opens
                ? Icon(
                    AppIcons.forward,
                    size: AppSpacing.lg,
                    color: context.mutedColor,
                  )
                : null),
      ),
    );
  }
}

/// A row that toggles a boolean.
///
/// The whole row is the target, not just the switch — a control at the far
/// edge of a phone is a bad target — and [MergeSemantics] folds the label,
/// the supporting line and the switch into one node, so the toggle is
/// announced with the thing it toggles instead of as a bare "on".
class SettingsSwitchRow extends StatelessWidget {
  const SettingsSwitchRow({
    super.key,
    this.symbol,
    this.icon,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.accent,
    this.enabled = true,
  });

  final String? symbol;
  final IconData? icon;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final Color? accent;
  final bool enabled;

  void _toggle() {
    Haptics.selection();
    onChanged(!value);
  }

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: SpringPressable(
        onTap: enabled ? _toggle : null,
        enabled: enabled,
        haptic: false,
        // The switch inside carries the toggle semantics; a second button
        // role on the same node would announce twice.
        semanticButton: false,
        growth: 0,
        glowColor: Colors.transparent,
        child: _RowShell(
          symbol: symbol,
          icon: icon,
          title: title,
          subtitle: subtitle,
          accent: accent,
          enabled: enabled,
          controlExtent: AppToggle.trackWidth,
          control: AppToggle(
            value: value,
            onChanged: enabled ? onChanged : null,
          ),
        ),
      ),
    );
  }
}

/// A read-only row: a label and the value it currently holds.
class SettingsValueRow extends StatelessWidget {
  const SettingsValueRow({
    super.key,
    required this.icon,
    required this.title,
    required this.value,
  });

  final IconData icon;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: _RowShell(icon: icon, title: title, value: value),
    );
  }
}

/// A row holding a bounded integer, adjusted one step at a time.
///
/// A stepper rather than a slider in a dialog: cycle length is a number people
/// know to the day, and a slider makes hitting 29 instead of 28 a game of
/// skill. Two taps, no modal, saved immediately.
class SettingsStepperRow extends StatelessWidget {
  const SettingsStepperRow({
    super.key,
    this.symbol,
    this.icon,
    required this.title,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.subtitle,
    this.accent,
  });

  final String? symbol;
  final IconData? icon;
  final String title;
  final String? subtitle;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    // The readout keeps a fixed width so the row does not shuffle as the
    // number changes, and that width grows with type so "60 days" never clips.
    final readoutWidth = math.min(
      104.0, // What a 320 point phone leaves between the buttons.
      MediaQuery.textScalerOf(context).scale(72),
    );
    final action = title.toLowerCase();

    return _RowShell(
      symbol: symbol,
      icon: icon,
      title: title,
      subtitle: subtitle,
      accent: accent,
      controlExtent: AppLayout.minTouchTarget * 2 + readoutWidth,
      control: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _StepButton(
            icon: AppIcons.minus,
            label: 'Decrease $action',
            onTap: value > min ? () => onChanged(value - 1) : null,
          ),
          SizedBox(
            width: readoutWidth,
            child: Semantics(
              liveRegion: true,
              label: '$title, $value days',
              child: ExcludeSemantics(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        '$value',
                        style: text.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: context.inkColor,
                        ),
                      ),
                      Text(
                        value == 1 ? ' day' : ' days',
                        style: text.labelSmall?.copyWith(
                          color: context.mutedColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          _StepButton(
            icon: AppIcons.plus,
            label: 'Increase $action',
            onTap: value < max ? () => onChanged(value + 1) : null,
          ),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final live = onTap != null;
    final radius = BorderRadius.circular(AppRadii.pill);

    return Pressable(
      onTap: onTap == null
          ? null
          : () {
              Haptics.selection();
              onTap!();
            },
      enabled: live,
      haptic: false,
      scale: 0.9,
      semanticLabel: label,
      excludeChildSemantics: true,
      borderRadius: radius,
      child: Container(
        width: AppLayout.minTouchTarget,
        height: AppLayout.minTouchTarget,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: context.lineColor.withValues(alpha: live ? 0.6 : 0.28),
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          size: AppSpacing.xl,
          color: live ? context.inkColor : context.subtleColor,
        ),
      ),
    );
  }
}

/// A labelled slot for controls that are not rows — a chip wrap, the palette
/// picker.
class SettingsBlockRow extends StatelessWidget implements _Flush {
  const SettingsBlockRow({
    super.key,
    required this.label,
    required this.child,
    this.description,
  });

  final String label;
  final Widget child;
  final String? description;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: text.labelMedium?.copyWith(color: context.mutedColor),
          ),
          const SizedBox(height: AppSpacing.md),
          child,
          if (description != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              description!,
              style: text.bodySmall?.copyWith(color: context.mutedColor),
            ),
          ],
        ],
      ),
    );
  }
}

/// A small set of mutually exclusive options.
///
/// A segmented track while it fits, a chip wrap once it does not. The segmented
/// control is a fixed 48dp tall with single-line labels, so at large type
/// "Saturday" would be shortened to "S…" — a chip carries its own height and
/// wraps instead.
class SettingsChoiceRow<T> extends StatelessWidget implements _Flush {
  const SettingsChoiceRow({
    super.key,
    required this.label,
    required this.segments,
    required this.value,
    required this.onChanged,
    this.description,
  });

  final String label;
  final Map<T, String> segments;
  final T value;
  final ValueChanged<T> onChanged;

  /// Optional line under the control, for a choice whose options need saying.
  final String? description;

  @override
  Widget build(BuildContext context) {
    return SettingsBlockRow(
      label: label,
      description: description,
      child: _typeIsLarge(context)
          ? Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final entry in segments.entries)
                  SelectableChip(
                    label: entry.value,
                    selected: entry.key == value,
                    onSelected: (_) {
                      if (entry.key == value) return;
                      onChanged(entry.key);
                    },
                  ),
              ],
            )
          : SegmentedSelector<T>(
              segments: segments,
              value: value,
              onChanged: onChanged,
            ),
    );
  }
}

/// Runs one settings write and says so if it did not stick.
Future<bool> saveSetting(
  BuildContext context,
  Future<void> Function() write,
) async {
  try {
    await write();
    return true;
  } catch (_) {
    if (context.mounted) {
      showAppToast(
        context,
        message: 'Could not save that. Try again.',
        kind: ToastKind.error,
      );
    }
    return false;
  }
}
