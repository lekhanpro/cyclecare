import 'package:flutter/material.dart';

import '../core/theme/app_accents.dart';
import '../core/theme/app_tokens.dart';
import '../core/theme/phase_colors.dart';
import 'glass.dart';

/// How far an [AppCard] sits above the ambient backdrop.
///
/// Every level is a frosted glass panel (no per-card blur — see `glass.dart`);
/// they differ in how heavy the glass is and how much shadow it casts.
enum CardEmphasis {
  /// The workhorse: regular glass with a soft resting shadow.
  raised,

  /// Quiet grouping: thin glass, no shadow.
  outlined,

  /// The accent's soft wash as glass, for low-emphasis grouping.
  tinted,

  /// Lifted. Thick glass with a wider shadow, for the one or two surfaces on a
  /// screen that must read as sitting above the page — a primary stat, the
  /// focused card.
  ///
  /// Deliberately not the default: if every card is elevated, none is.
  floating,
}

/// The app's content card: a Liquid Glass panel.
///
/// The public constructor is unchanged from the paper design, so every call
/// site migrates by itself. A caller's [color] becomes the glass tint (see
/// `GlassTokens.tintedFill` for how a colour stays legible as glass), and
/// [borderColor] replaces the lit rim with a uniform hairline.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.emphasis = CardEmphasis.raised,
    this.color,
    this.borderRadius,
    this.onTap,
    this.onLongPress,
    this.borderColor,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final CardEmphasis emphasis;
  final Color? color;
  final BorderRadius? borderRadius;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final (material, elevation) = switch (emphasis) {
      CardEmphasis.raised => (GlassMaterial.regular, GlassElevation.resting),
      CardEmphasis.outlined => (GlassMaterial.thin, GlassElevation.none),
      CardEmphasis.tinted => (GlassMaterial.regular, GlassElevation.none),
      CardEmphasis.floating => (GlassMaterial.thick, GlassElevation.raised),
    };
    final tint = color ??
        (emphasis == CardEmphasis.tinted ? context.accent.surface : null);

    return GlassPanel(
      material: material,
      elevation: elevation,
      padding: padding ?? AppInsets.card,
      margin: margin,
      borderRadius: borderRadius ?? BorderRadius.circular(AppRadii.card),
      tint: tint,
      borderColor: borderColor,
      onTap: onTap,
      onLongPress: onLongPress,
      child: child,
    );
  }
}

/// A phase-tinted glass card with a non-colour leading marker.
class PhaseCard extends StatelessWidget {
  const PhaseCard({
    super.key,
    required this.child,
    required this.swatch,
    this.padding,
    this.margin,
    this.onTap,
  });

  final Widget child;
  final PhaseSwatch swatch;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadii.card);

    return GlassPanel(
      margin: margin,
      onTap: onTap,
      padding: EdgeInsets.zero,
      tint: swatch.surface,
      borderColor: swatch.border,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 5),
            child: Padding(
              padding: padding ?? const EdgeInsets.all(AppSpacing.lg),
              child: child,
            ),
          ),
          PositionedDirectional(
            start: 0,
            top: 0,
            bottom: 0,
            width: 5,
            child: ColoredBox(color: swatch.fill),
          ),
        ],
      ),
    );
  }
}
