import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';
import '../settings/data_restore_screen.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Landing
//
// The first screen asks one thing: why are you here? Tracking and supporting
// someone are two equal cards, because a partner sent here by a code should
// never have to answer questions about a period they do not have. Moving from
// another phone is the third way in, kept quieter because it is rarer.
// ─────────────────────────────────────────────────────────────────────────────

class LandingScreen extends StatelessWidget {
  const LandingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PhaseBackdrop(
        colors: AppColors.menstrualGradient,
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final gutter = AppLayout.pageGutterFor(constraints.maxWidth);
              return SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  horizontal: gutter,
                  vertical: AppSpacing.xl,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    // A viewport shorter than the padding must not produce a
                    // negative minimum.
                    minHeight: (constraints.maxHeight - AppSpacing.xl * 2)
                        .clamp(0, double.infinity),
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Reveal(child: Center(child: _BrandMark())),
                          const SizedBox(height: AppSpacing.xl),
                          Reveal(
                            index: 1,
                            child: Semantics(
                              header: true,
                              child: Text(
                                'Welcome to CycleCare',
                                textAlign: TextAlign.center,
                                style: AppTextStyles.heading(
                                  fontSize: 32,
                                  height: 1.15,
                                ).copyWith(color: context.inkColor),
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Reveal(
                            index: 2,
                            child: Text(
                              'What brings you here?',
                              textAlign: TextAlign.center,
                              style: AppTextStyles.body(
                                fontSize: 17,
                                height: 1.4,
                              ).copyWith(color: context.mutedColor),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xxl),
                          Reveal(
                            index: 3,
                            child: _Choice(
                              icon: AppIcons.cycle,
                              title: 'Track my cycle',
                              subtitle: 'Periods, symptoms and what comes next',
                              // `go`: setup replaces this screen.
                              onTap: () => context.go(AppRoutes.onboarding),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Reveal(
                            index: 4,
                            child: _Choice(
                              icon: AppIcons.partnerPair,
                              title: 'I have a partner code',
                              subtitle: 'See what someone chose to share',
                              onTap: () =>
                                  context.go(AppRoutes.partnerDashboard),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          Reveal(
                            index: 5,
                            child: Center(
                              child: TextButton.icon(
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => const DataRestoreScreen(),
                                  ),
                                ),
                                icon: const Icon(AppIcons.restore, size: 20),
                                label: const Text('Restore a backup'),
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xl),
                          Reveal(
                            index: 6,
                            child: Text(
                              'No account and no ads. What you log stays on '
                              'this phone unless you share it.',
                              textAlign: TextAlign.center,
                              style: AppTextStyles.body(
                                fontSize: 13,
                                height: 1.45,
                              ).copyWith(color: context.mutedColor),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// One of the two ways in. Same size, same weight.
class _Choice extends StatelessWidget {
  const _Choice({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = context.accent;
    final radius = BorderRadius.circular(AppRadii.card);
    return Pressable(
      onTap: onTap,
      semanticLabel: '$title. $subtitle',
      excludeChildSemantics: true,
      borderRadius: radius,
      child: GlassCard(
        padding: const EdgeInsets.all(AppSpacing.xl),
        borderRadius: radius,
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: accent.surface,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 28, color: accent.onSurface),
            ),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTextStyles.body(
                      fontSize: 18,
                      height: 1.3,
                      fontWeight: FontWeight.w600,
                    ).copyWith(color: context.inkColor),
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    subtitle,
                    style: AppTextStyles.body(
                      fontSize: 14,
                      height: 1.4,
                    ).copyWith(color: context.mutedColor),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Icon(
              AppIcons.forward,
              size: AppSpacing.xl,
              color: context.mutedColor,
            ),
          ],
        ),
      ),
    );
  }
}

/// The app mark. Decorative: the heading below already names the app.
class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    final swatch = PhaseColors.of(context).period;
    return ExcludeSemantics(
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.xl),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: swatch.gradient,
          ),
          borderRadius: BorderRadius.circular(AppRadii.sheet),
          boxShadow: [
            BoxShadow(
              color: swatch.fill.withValues(alpha: context.isDark ? 0.36 : 0.28),
              blurRadius: AppSpacing.xxl,
              offset: const Offset(0, AppSpacing.sm),
            ),
          ],
        ),
        child: Icon(
          AppIcons.heart,
          size: AppSpacing.xxxl,
          color: swatch.onFill,
        ),
      ),
    );
  }
}
