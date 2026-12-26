import 'package:flutter/material.dart';

import '../../../core/theme/cyclecare_theme.dart';

/// A piece of somebody's home screen, for showing an icon or a widget where it
/// will be. Painted, with colours a page of ours never has, so that the glass on
/// it has something to let through.
class HomeStage extends StatelessWidget {
  const HomeStage({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final (sky, sun, sea) = dark
        ? (
            const [Color(0xFF2B2A4C), Color(0xFF5A3F63), Color(0xFF8A5263)],
            const Color(0x99D98A7A),
            const Color(0xB3283A5E),
          )
        : (
            const [Color(0xFFB9C8EE), Color(0xFFE6C3DC), Color(0xFFF6C9B4)],
            const Color(0xE6FFE3B8),
            const Color(0xB38FB4DE),
          );
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadii.card),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: sky,
          ),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(0.8, -0.7),
              radius: 0.9,
              colors: [sun, sun.withValues(alpha: 0)],
            ),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(-0.9, 1.1),
                radius: 1,
                colors: [sea, sea.withValues(alpha: 0)],
              ),
            ),
            child: Padding(
              padding: padding ?? const EdgeInsets.all(AppSpacing.xl),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
