import 'package:flutter/material.dart';

import '../../../core/services/haptics.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/phase_colors.dart';
import '../../../widgets/widgets.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Settings component kit — port-local
//
// The redesign's settings area is eight screens built from one small set of
// shapes: a breadcrumb-and-heading page top, grouped 69pt list rows, hairline
// switch rows, a sage notice, a labelled field, a choice grid, and a primary
// footer with a caption under it.
//
// These live here rather than in `lib/widgets/` on purpose. A parallel agent
// owns that directory and is adding the shared `PageHeader`, `ListRow`,
// `AppToggle`, `SegmentedTabs` and `SwitchRow` right now, so putting these
// there would collide. They are deliberately thin and named after the design's
// own classes, so integration can delete this file and swap each one for its
// shared equivalent. Every one is listed in the port report.
//
// Two rules they all follow:
//
//  • The theme styles controls. Switches are `Switch.adaptive`, buttons are
//    `PrimaryButton`, inputs are `TextField` — none of them are hand-painted
//    here, so they inherit the shared look when it lands.
//  • Rows bend before they break. The design's review frame is 390pt at 100%
//    type; at 200% a trailing control drops below its label instead of
//    squeezing it, and no label is ever truncated.
// ─────────────────────────────────────────────────────────────────────────────

/// Nominal body size, used only as a probe for the platform's text scaling.
const double _scaleProbe = 14;

/// Scale at which a trailing control stops sharing a line with its label.
const double _stackedScale = 1.5;

/// True once type is scaled far enough that side-by-side rows stop working.
bool settingsTypeIsLarge(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(_scaleProbe) / _scaleProbe >=
    _stackedScale;

/// `.list-row` icon tile: 44pt at radius 14.
const double _iconTile = 44;

/// The design's row content inset, measured from the tile to the label.
const double _rowGap = AppSpacing.md;

// ── Colour roles ────────────────────────────────────────────────────────────

/// Which of the design's three row colourways a surface uses.
///
/// `accent` follows the user's palette; `sage` is the design's fixed care
/// colour for data and reassurance surfaces; `danger` is the destructive role.
/// Phase semantics are deliberately absent — nothing in settings represents a
/// cycle phase, and borrowing those hues here would weaken them where they do
/// mean something.
enum SettingsTone { accent, sage, danger }

extension SettingsToneColors on SettingsTone {
  Color foreground(BuildContext context) => switch (this) {
        SettingsTone.accent => context.accentColor,
        SettingsTone.sage =>
          context.isDark ? AppColors.darkSage : AppColors.sage,
        SettingsTone.danger => Theme.of(context).colorScheme.error,
      };

  /// The soft wash behind [foreground].
  Color surface(BuildContext context) => switch (this) {
        SettingsTone.accent => context.accentColor
            .withValues(alpha: context.isDark ? 0.22 : 0.12),
        SettingsTone.sage =>
          context.isDark ? AppColors.darkSageSoft : AppColors.sageSoft,
        SettingsTone.danger => Theme.of(context)
            .colorScheme
            .error
            .withValues(alpha: context.isDark ? 0.22 : 0.10),
      };
}

// ── Type roles ──────────────────────────────────────────────────────────────

/// The design's type scale for this area, in one place so eight screens cannot
/// drift apart. Sizes come from the reference specs, with the token file's
/// `productionCaptionMinimum: 11` applied to the review board's 10pt labels.
class SettingsType {
  SettingsType._();

  static TextStyle pageTitle({double fontSize = 30}) =>
      AppTextStyles.heading(fontSize: fontSize, height: 1.12, letterSpacing: -1);

  static TextStyle get pageSubtitle =>
      AppTextStyles.body(fontSize: 12, height: 1.5);

  static TextStyle get sectionLabel => AppTextStyles.body(
        fontSize: 17,
        height: 1.3,
        letterSpacing: -0.5,
        fontWeight: FontWeight.w600,
      );

  static TextStyle get rowTitle => AppTextStyles.body(
        fontSize: 14,
        height: 1.3,
        fontWeight: FontWeight.w600,
      );

  static TextStyle get rowSubtitle =>
      AppTextStyles.body(fontSize: 11, height: 1.4);

  static TextStyle get switchTitle => AppTextStyles.body(
        fontSize: 12,
        height: 1.35,
        fontWeight: FontWeight.w600,
      );

  static TextStyle get fieldLabel => AppTextStyles.body(
        fontSize: 12,
        height: 1.35,
        fontWeight: FontWeight.w600,
      );

  static TextStyle get caption =>
      AppTextStyles.body(fontSize: 11, height: 1.6);

  static TextStyle get noticeTitle => AppTextStyles.body(
        fontSize: 12,
        height: 1.5,
        fontWeight: FontWeight.w600,
      );

  static TextStyle get body => AppTextStyles.body(fontSize: 12, height: 1.7);
}

// ── Page shell ──────────────────────────────────────────────────────────────

/// The settings-area page: canvas, gutter, breadcrumb, heading, content.
///
/// `main.content.standalone` in the reference, with `pad:10px 24px 28px` and
/// the gutter tightening on a narrow phone. Scrolls as one column so the
/// heading leaves the screen with the content rather than sticking.
class SettingsPage extends StatelessWidget {
  const SettingsPage({
    super.key,
    required this.breadcrumb,
    required this.title,
    required this.children,
    this.subtitle,
    this.titleSize = 30,
    this.scrollController,
  });

  /// The muted label beside the back arrow — where the user came from.
  final String breadcrumb;
  final String title;
  final String? subtitle;
  final double titleSize;
  final List<Widget> children;
  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.canvasColor,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final gutter = AppLayout.pageGutterFor(constraints.maxWidth);

            return SingleChildScrollView(
              controller: scrollController,
              padding: EdgeInsets.fromLTRB(
                gutter,
                AppSpacing.sm,
                gutter,
                AppSpacing.xxl + MediaQuery.viewPaddingOf(context).bottom,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppLayout.maxContentWidth,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SettingsBackRow(label: breadcrumb),
                      const SizedBox(height: AppSpacing.lg),
                      SettingsHeading(
                        title: title,
                        subtitle: subtitle,
                        fontSize: titleSize,
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      ...children,
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// `.page-back`: a back arrow and the muted name of the place being left.
///
/// The arrow is 24pt inside a 48pt target rather than the board's 32×36 —
/// the touch-target floor outranks the review frame's density.
class SettingsBackRow extends StatelessWidget {
  const SettingsBackRow({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Pressable(
          onTap: () => Navigator.maybePop(context),
          scale: 0.9,
          semanticLabel: 'Back',
          semanticHint: 'Returns to $label',
          excludeChildSemantics: true,
          borderRadius: BorderRadius.circular(AppRadii.control),
          child: SizedBox.square(
            dimension: AppLayout.minTouchTarget,
            child: Center(
              child: Icon(
                AppIcons.back,
                size: AppSpacing.xxl,
                color: context.inkColor,
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text(
            label,
            style: SettingsType.pageSubtitle.copyWith(
              color: context.mutedColor,
            ),
          ),
        ),
      ],
    );
  }
}

/// `header.page-heading`: the Fraunces page title and its muted line.
class SettingsHeading extends StatelessWidget {
  const SettingsHeading({
    super.key,
    required this.title,
    this.subtitle,
    this.fontSize = 30,
  });

  final String title;
  final String? subtitle;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: SettingsType.pageTitle(fontSize: fontSize).copyWith(
              color: context.inkColor,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              subtitle!,
              style: SettingsType.pageSubtitle.copyWith(
                color: context.mutedColor,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// `div.section-label`: the quiet group heading above a run of rows.
class SettingsSectionLabel extends StatelessWidget {
  const SettingsSectionLabel(this.title, {super.key, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(
        top: AppSpacing.xl,
        bottom: AppSpacing.md,
      ),
      child: Semantics(
        header: true,
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: SettingsType.sectionLabel.copyWith(
                  color: context.inkColor,
                ),
              ),
            ),
            if (trailing != null) trailing!,
          ],
        ),
      ),
    );
  }
}

// ── Rows ────────────────────────────────────────────────────────────────────

/// `button.list-row`: soft icon tile, title, muted subtitle, and one trailing
/// slot — a value, a chevron, or a control.
///
/// About 69pt at 100% type: 12pt of padding above and below a 44pt tile, over
/// a hairline. The whole row is the target.
class SettingsListRow extends StatelessWidget {
  const SettingsListRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.value,
    this.trailing,
    this.onTap,
    this.tone = SettingsTone.accent,
    this.semanticHint,
    this.showChevron = true,
    this.last = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;

  /// Current setting, shown as muted text before the chevron.
  final String? value;

  /// Replaces the chevron: a switch, a spinner, a badge.
  final Widget? trailing;
  final VoidCallback? onTap;
  final SettingsTone tone;
  final String? semanticHint;
  final bool showChevron;

  /// Last row in a group drops its hairline, so the group does not end on a
  /// line with nothing under it.
  final bool last;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final foreground = tone.foreground(context);
    final stacked = settingsTypeIsLarge(context);

    final label = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: SettingsType.rowTitle.copyWith(
            color: tone == SettingsTone.danger
                ? foreground
                : enabled
                    ? context.inkColor
                    : context.subtleColor,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            subtitle!,
            style: SettingsType.rowSubtitle.copyWith(
              color: enabled ? context.mutedColor : context.subtleColor,
            ),
          ),
        ],
        if (stacked && value != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            value!,
            style: SettingsType.rowSubtitle.copyWith(
              color: context.inkColor,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ],
    );

    final row = Row(
      children: [
        SettingsIconTile(icon: icon, tone: tone, enabled: enabled),
        const SizedBox(width: _rowGap),
        Expanded(child: label),
        if (!stacked && value != null) ...[
          const SizedBox(width: AppSpacing.sm),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 110),
            child: Text(
              value!,
              textAlign: TextAlign.end,
              style: SettingsType.rowSubtitle.copyWith(
                color: context.mutedColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
        if (trailing != null) ...[
          const SizedBox(width: AppSpacing.sm),
          trailing!,
        ] else if (showChevron && enabled) ...[
          const SizedBox(width: AppSpacing.sm),
          Icon(
            AppIcons.forward,
            size: AppSpacing.lg,
            color: context.mutedColor,
          ),
        ],
      ],
    );

    final content = Container(
      constraints: const BoxConstraints(minHeight: AppLayout.minTouchTarget),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      decoration: last
          ? null
          : BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: context.lineColor,
                  width: AppStrokes.hairline,
                ),
              ),
            ),
      child: row,
    );

    if (!enabled) {
      return MergeSemantics(child: content);
    }

    return Pressable(
      onTap: onTap,
      scale: 0.99,
      semanticLabel: title,
      semanticValue: value,
      semanticHint: semanticHint ?? subtitle,
      excludeChildSemantics: true,
      child: content,
    );
  }
}

/// `span.icon-tile`: the row's soft 44pt tile.
class SettingsIconTile extends StatelessWidget {
  const SettingsIconTile({
    super.key,
    required this.icon,
    this.tone = SettingsTone.accent,
    this.size = _iconTile,
    this.radius = AppRadii.calendarDay,
    this.enabled = true,
    this.surface,
  });

  final IconData icon;
  final SettingsTone tone;
  final double size;
  final double radius;
  final bool enabled;

  /// Overrides the wash — the notice's tile sits on paper inside a tinted card.
  final Color? surface;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: surface ??
            (enabled
                ? tone.surface(context)
                : context.lineColor.withValues(alpha: 0.5)),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Icon(
        icon,
        size: size * 0.55,
        color: enabled ? tone.foreground(context) : context.subtleColor,
      ),
    );
  }
}

/// `div.sp-switch-row`: a label, its explanation, and a switch, over a
/// hairline. The whole row toggles.
class SettingsSwitchRow extends StatelessWidget {
  const SettingsSwitchRow({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.enabled = true,
    this.last = false,
  });

  final String title;
  final String? subtitle;
  final bool value;

  /// Null leaves the row visible but inert, for a capability this device does
  /// not have. A disabled row always explains itself in [subtitle].
  final ValueChanged<bool>? onChanged;
  final bool enabled;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final live = enabled && onChanged != null;
    final stacked = settingsTypeIsLarge(context);

    final label = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: SettingsType.switchTitle.copyWith(
            color: live ? context.inkColor : context.subtleColor,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            subtitle!,
            style: SettingsType.rowSubtitle.copyWith(
              color: live ? context.mutedColor : context.subtleColor,
            ),
          ),
        ],
      ],
    );

    void handle(bool next) {
      Haptics.selection();
      onChanged!(next);
    }

    final control = Switch.adaptive(
      value: value,
      onChanged: live ? handle : null,
    );

    final content = Container(
      constraints: const BoxConstraints(minHeight: AppLayout.minTouchTarget),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      decoration: last
          ? null
          : BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: context.lineColor,
                  width: AppStrokes.hairline,
                ),
              ),
            ),
      child: stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                label,
                const SizedBox(height: AppSpacing.sm),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: control,
                ),
              ],
            )
          : Row(
              children: [
                Expanded(child: label),
                const SizedBox(width: AppSpacing.md),
                control,
              ],
            ),
    );

    return MergeSemantics(
      child: Pressable(
        onTap: live ? () => handle(!value) : null,
        enabled: live,
        haptic: false,
        // The switch inside carries the toggle role; a second button role on
        // the same node would announce twice.
        semanticButton: false,
        scale: 0.995,
        child: content,
      ),
    );
  }
}

// ── Surfaces ────────────────────────────────────────────────────────────────

/// `section.sp-notice.sage`: a tinted reassurance block — an icon tile on
/// paper, a short claim, and the detail under it.
class SettingsNotice extends StatelessWidget {
  const SettingsNotice({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.tone = SettingsTone.sage,
  });

  final IconData icon;
  final String title;
  final String message;
  final SettingsTone tone;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: tone.surface(context),
          // The design's notice is radius 20; `card` is the nearest rung in
          // the token vocabulary, and a one-off 20 would add a fifth radius
          // to a screen that already nests three.
          borderRadius: BorderRadius.circular(AppRadii.card),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SettingsIconTile(
              icon: icon,
              tone: tone,
              size: 35,
              radius: AppRadii.compact,
              surface: context.cardColor,
            ),
            const SizedBox(width: _rowGap),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: SettingsType.noticeTitle.copyWith(
                      color: context.inkColor,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    message,
                    style: SettingsType.caption.copyWith(
                      color: context.mutedColor,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// `section.sp-note`: a tinted explanation with no icon, for the paragraph
/// that answers a question the screen raises.
class SettingsNote extends StatelessWidget {
  const SettingsNote({
    super.key,
    required this.title,
    required this.message,
    this.tone = SettingsTone.sage,
  });

  final String title;
  final String message;
  final SettingsTone tone;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.lg,
        ),
        decoration: BoxDecoration(
          color: tone.surface(context),
          // Design: 18. `control` is the nearest existing rung.
          borderRadius: BorderRadius.circular(AppRadii.control),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: SettingsType.noticeTitle.copyWith(
                color: context.inkColor,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              message,
              style: SettingsType.caption.copyWith(color: context.mutedColor),
            ),
          ],
        ),
      ),
    );
  }
}

/// `div.sp-data-art`: the 140pt circle that opens the export and delete
/// screens, with a small bordered badge on its lower edge.
class SettingsDataArt extends StatelessWidget {
  const SettingsDataArt({
    super.key,
    required this.icon,
    required this.badge,
    this.tone = SettingsTone.sage,
    this.badgeTone,
    this.semanticLabel,
  });

  final IconData icon;
  final IconData badge;
  final SettingsTone tone;
  final SettingsTone? badgeTone;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final badgeRole = badgeTone ?? tone;

    return Semantics(
      label: semanticLabel,
      image: true,
      child: ExcludeSemantics(
        child: SizedBox(
          width: 140,
          height: 140,
          child: Stack(
            children: [
              Container(
                width: 140,
                height: 140,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: tone.surface(context),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: 62,
                  color: tone.foreground(context),
                ),
              ),
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: badgeRole.surface(context),
                    shape: BoxShape.circle,
                    border: Border.all(color: context.canvasColor, width: 4),
                  ),
                  child: Icon(
                    badge,
                    size: AppSpacing.xl,
                    color: badgeRole.foreground(context),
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

/// `div.sp-security-hero`: the tinted panel that states what the app lock is
/// for before any control appears.
class SettingsHero extends StatelessWidget {
  const SettingsHero({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.tone = SettingsTone.accent,
  });

  final IconData icon;
  final String title;
  final String message;
  final SettingsTone tone;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xl,
          vertical: AppSpacing.xxl,
        ),
        decoration: BoxDecoration(
          color: tone.surface(context),
          borderRadius: BorderRadius.circular(AppRadii.sheet),
        ),
        child: Column(
          children: [
            Icon(icon, size: 43, color: tone.foreground(context)),
            const SizedBox(height: AppSpacing.lg),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTextStyles.heading(
                fontSize: 28,
                height: 1.15,
                letterSpacing: -0.5,
              ).copyWith(color: context.inkColor),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              message,
              textAlign: TextAlign.center,
              style: SettingsType.caption.copyWith(color: context.mutedColor),
            ),
          ],
        ),
      ),
    );
  }
}

/// The profile avatar: an initial on a soft accent disc, with an optional
/// badge. Falls back to a person icon when there is no name yet.
class SettingsAvatar extends StatelessWidget {
  const SettingsAvatar({
    super.key,
    required this.name,
    this.size = 49,
    this.badge,
  });

  final String name;
  final double size;
  final IconData? badge;

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    final accent = context.accentColor;

    final disc = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: accent.withValues(alpha: context.isDark ? 0.24 : 0.13),
        shape: BoxShape.circle,
      ),
      child: trimmed.isEmpty
          ? Icon(AppIcons.person, size: size * 0.45, color: accent)
          : Text(
              trimmed.substring(0, 1).toUpperCase(),
              style: AppTextStyles.heading(
                fontSize: size * 0.44,
                height: 1,
                letterSpacing: 0,
              ).copyWith(color: accent),
            ),
    );

    if (badge == null) return disc;

    final badgeSize = size * 0.32;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          disc,
          Positioned(
            right: -badgeSize * 0.1,
            bottom: -badgeSize * 0.1,
            child: Container(
              width: badgeSize,
              height: badgeSize,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: SettingsTone.sage.surface(context),
                shape: BoxShape.circle,
                border: Border.all(color: context.canvasColor, width: 3),
              ),
              child: Icon(
                badge,
                size: badgeSize * 0.52,
                color: SettingsTone.sage.foreground(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Form parts ──────────────────────────────────────────────────────────────

/// `label.sp-field`: a bold label, a control, and an optional helper line.
class SettingsField extends StatelessWidget {
  const SettingsField({
    super.key,
    required this.label,
    required this.child,
    this.helper,
  });

  final String label;
  final Widget child;
  final String? helper;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: SettingsType.fieldLabel.copyWith(color: context.inkColor),
        ),
        const SizedBox(height: AppSpacing.sm),
        child,
        if (helper != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            helper!,
            style: SettingsType.caption.copyWith(color: context.mutedColor),
          ),
        ],
      ],
    );
  }
}

/// `button.sp-choice`: one option in a choice grid — optional icon, label, and
/// a check when selected. Selection is never signalled by colour alone.
class SettingsChoice extends StatelessWidget {
  const SettingsChoice({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    final accent = context.accentColor;

    return Pressable(
      onTap: onTap,
      selected: selected,
      scale: 0.97,
      semanticLabel: label,
      excludeChildSemantics: true,
      inMutuallyExclusiveGroup: true,
      borderRadius: BorderRadius.circular(AppRadii.calendarDay),
      child: AnimatedContainer(
        duration: motion(AppDurations.fast),
        curve: AppCurves.out,
        constraints: const BoxConstraints(
          minHeight: AppLayout.minTouchTarget,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: selected
              ? accent.withValues(alpha: context.isDark ? 0.22 : 0.12)
              : context.cardColor,
          borderRadius: BorderRadius.circular(AppRadii.calendarDay),
          border: Border.all(
            color: selected ? accent : context.lineColor,
            width: selected ? AppStrokes.selected : AppStrokes.hairline,
          ),
        ),
        child: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, size: AppSpacing.xl, color: accent),
              const SizedBox(width: AppSpacing.sm),
            ],
            Expanded(
              child: Text(
                label,
                style: SettingsType.rowSubtitle.copyWith(
                  fontSize: 12,
                  color: selected ? context.inkColor : context.mutedColor,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
            if (selected) ...[
              const SizedBox(width: AppSpacing.xs),
              Icon(AppIcons.check, size: AppSpacing.lg, color: accent),
            ],
          ],
        ),
      ),
    );
  }
}

/// `div.sp-choices`: a two-column choice grid that becomes one column when
/// type or a narrow screen leaves no room for two.
class SettingsChoiceGrid extends StatelessWidget {
  const SettingsChoiceGrid({
    super.key,
    required this.children,
    this.columns = 2,
  });

  final List<Widget> children;
  final int columns;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final effective =
            settingsTypeIsLarge(context) || constraints.maxWidth < 300
                ? 1
                : columns;
        const gap = AppSpacing.sm;
        final width = effective == 1
            ? constraints.maxWidth
            : (constraints.maxWidth - gap * (effective - 1)) / effective;

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final child in children)
              SizedBox(width: width, child: child),
          ],
        );
      },
    );
  }
}

/// `div.sp-form-footer`: the primary action and the line that sets
/// expectations under it.
class SettingsFormFooter extends StatelessWidget {
  const SettingsFormFooter({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.caption,
    this.loading = false,
    this.destructive = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final String? caption;
  final bool loading;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PrimaryButton(
          label: label,
          icon: icon,
          loading: loading,
          destructive: destructive,
          onPressed: onPressed,
        ),
        if (caption != null) ...[
          const SizedBox(height: AppSpacing.md),
          Text(
            caption!,
            textAlign: TextAlign.center,
            style: SettingsType.caption.copyWith(color: context.mutedColor),
          ),
        ],
      ],
    );
  }
}

/// `button.text-button.full`: a quiet full-width action, optionally the
/// destructive one.
class SettingsTextButton extends StatelessWidget {
  const SettingsTextButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.danger = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tone = onPressed == null
        ? context.subtleColor
        : danger
            ? scheme.error
            : context.accentColor;

    return Pressable(
      onTap: onPressed,
      enabled: onPressed != null,
      scale: 0.98,
      semanticLabel: label,
      excludeChildSemantics: true,
      borderRadius: BorderRadius.circular(AppRadii.control),
      child: Container(
        constraints: const BoxConstraints(
          minHeight: AppLayout.minTouchTarget,
        ),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: AppSpacing.lg, color: tone),
              const SizedBox(width: AppSpacing.sm),
            ],
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: SettingsType.switchTitle.copyWith(color: tone),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// `p.sp-caption`: a centred muted line that qualifies what is above it.
class SettingsCaption extends StatelessWidget {
  const SettingsCaption(this.text, {super.key, this.align = TextAlign.center});

  final String text;
  final TextAlign align;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      child: Text(
        text,
        textAlign: align,
        style: SettingsType.caption.copyWith(color: context.mutedColor),
      ),
    );
  }
}

/// `input[type=checkbox]` with the design's own tick, so the deliberate
/// friction on the delete screen is a real, labelled control.
class SettingsCheckbox extends StatelessWidget {
  const SettingsCheckbox({
    super.key,
    required this.value,
    required this.onChanged,
    required this.label,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final String label;

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    final accent = context.accentColor;

    return MergeSemantics(
      child: Semantics(
        checked: value,
        label: label,
        child: ExcludeSemantics(
          child: Pressable(
            onTap: () => onChanged(!value),
            semanticButton: false,
            borderRadius: BorderRadius.circular(AppRadii.compact),
            child: Container(
              constraints: const BoxConstraints(
                minHeight: AppLayout.minTouchTarget,
              ),
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  AnimatedContainer(
                    duration: motion(AppDurations.fast),
                    curve: AppCurves.out,
                    width: 22,
                    height: 22,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: value ? accent : context.cardColor,
                      borderRadius: BorderRadius.circular(
                        AppRadii.connected + 2,
                      ),
                      border: Border.all(
                        color: value ? accent : context.lineColor,
                        width: value
                            ? AppStrokes.selected
                            : AppStrokes.hairline,
                      ),
                    ),
                    child: value
                        ? Icon(
                            AppIcons.check,
                            size: AppSpacing.lg,
                            color: Theme.of(context).colorScheme.onPrimary,
                          )
                        : null,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      label,
                      style: SettingsType.caption.copyWith(
                        color: context.inkColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A bulleted list — `ul.sp-clear-list`, the "before you decide" block.
class SettingsBulletList extends StatelessWidget {
  const SettingsBulletList({super.key, required this.items});

  final List<String> items;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Container(
                  width: 4,
                  height: 4,
                  decoration: BoxDecoration(
                    color: context.mutedColor,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  items[i],
                  style: SettingsType.body.copyWith(color: context.mutedColor),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

// ── Navigation ──────────────────────────────────────────────────────────────

/// Pushes a settings detail page above the shell, with the app's own detail
/// transition and reduced-motion behaviour.
///
/// These pages are pushed rather than routed because `core/router/app_router`
/// is shared by every feature being ported in parallel. Promoting them to real
/// routes is an integration step, noted in the port report.
Route<T> settingsPageRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    pageBuilder: (_, __, ___) => page,
    transitionDuration: AppDurations.navigation,
    reverseTransitionDuration: AppDurations.exit,
    transitionsBuilder: (context, animation, secondary, child) {
      final motion = Motion.of(context);
      final eased = CurvedAnimation(
        parent: animation,
        curve: AppCurves.out,
        reverseCurve: AppCurves.out,
      );

      if (motion.reduced) {
        return FadeTransition(opacity: eased, child: child);
      }

      return FadeTransition(
        opacity: Tween<double>(begin: 0.18, end: 1).animate(eased),
        child: SlideTransition(
          position: Tween<Offset>(
            begin: Offset(motion.offset(0.04), 0),
            end: Offset.zero,
          ).animate(eased),
          child: child,
        ),
      );
    },
  );
}

/// Opens [page] and returns its result.
Future<T?> openSettingsPage<T>(BuildContext context, Widget page) {
  return Navigator.of(context).push<T>(settingsPageRoute<T>(page));
}
