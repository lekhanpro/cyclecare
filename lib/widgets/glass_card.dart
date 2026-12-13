import 'package:flutter/material.dart';

import '../core/theme/cyclecare_theme.dart';
import 'glass.dart';

/// A frosted glass card. Now a thin delegate over [GlassPanel].
///
/// It used to run its own `BackdropFilter`; in the Liquid Glass system content
/// cards never blur (one offscreen pass per card is too expensive in a list,
/// and over the soft ambient backdrop a blur is invisible anyway), so [blur]
/// and [opacity] are accepted for compatibility and ignored. Floating chrome
/// that genuinely needs a blur uses `GlassSurface`.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.borderRadius,
    this.blur = 18,
    this.opacity,
    this.tint,
    this.onTap,
    this.showBorder = true,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final BorderRadius? borderRadius;

  /// Ignored — see the class comment.
  final double blur;

  /// Ignored — see the class comment.
  final double? opacity;

  /// Optional colour wash over the glass — usually a phase colour.
  final Color? tint;

  final VoidCallback? onTap;

  /// False drops the lit rim.
  final bool showBorder;

  @override
  Widget build(BuildContext context) => GlassPanel(
        padding: padding ?? AppInsets.card,
        margin: margin,
        borderRadius: borderRadius ?? BorderRadius.circular(AppRadii.card),
        tint: tint,
        borderColor: showBorder ? null : Colors.transparent,
        onTap: onTap,
        child: child,
      );
}

/// Full-bleed phase-tinted gradient. Kept for screens that paint a phase
/// field of their own over the ambient backdrop; translucent so the backdrop
/// still shows through.
class PhaseBackdrop extends StatelessWidget {
  const PhaseBackdrop({
    super.key,
    required this.colors,
    required this.child,
  });

  final List<Color> colors;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            colors.first.withValues(alpha: isDark ? 0.18 : 0.45),
            colors.last.withValues(alpha: isDark ? 0.08 : 0.20),
          ],
        ),
      ),
      child: child,
    );
  }
}
