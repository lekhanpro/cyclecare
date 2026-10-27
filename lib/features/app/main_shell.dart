import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/services/haptics.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/motion.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Primary navigation
//
// Hand-built rather than Material's NavigationBar, for two reasons that both
// show up in a screenshot:
//
//  1. Material animates the selected destination by sliding a pill-shaped
//     indicator behind the icon. With five destinations on a 390dp screen the
//     pill is wider than the gap between labels, so it reads as a highlight
//     smeared across the bar. The treatment here moves contrast into the icon
//     and label themselves and keeps the indicator to a small dot.
//  2. Material's bar is a flat band separated by a hairline. Every app this is
//     measured against floats the bar: a lifted surface with the page scrolling
//     *under* it. That lift is what makes the chrome feel like a layer rather
//     than the bottom of the page.
//
// The label row is never hidden. Icon-only tabs are a recognition problem
// rather than a space problem, and `onlyShowSelected` makes the bar's height
// change as you navigate, which is motion with no meaning.
// ─────────────────────────────────────────────────────────────────────────────

const _destinations = <_Destination>[
  _Destination(
    icon: Icons.favorite_border_rounded,
    selectedIcon: Icons.favorite_rounded,
    label: 'Home',
  ),
  _Destination(
    icon: Icons.calendar_month_outlined,
    selectedIcon: Icons.calendar_month_rounded,
    label: 'Calendar',
  ),
  _Destination(
    icon: Icons.add_circle_outline_rounded,
    selectedIcon: Icons.add_circle_rounded,
    label: 'Log',
  ),
  _Destination(
    icon: Icons.insights_outlined,
    selectedIcon: Icons.insights_rounded,
    label: 'Insights',
  ),
  _Destination(
    icon: Icons.pets_outlined,
    selectedIcon: Icons.pets_rounded,
    label: 'Pet',
  ),
];

@immutable
class _Destination {
  const _Destination({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

class MainShell extends StatelessWidget {
  const MainShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // The hero bleeds under the status bar, which is a *top* concern and is
      // handled by the page not wrapping itself in a SafeArea.
      //
      // extendBody stays false. Setting it true pushes every branch's body to
      // full height, and the Log branch has its own Scaffold with a docked save
      // bar — that bar then lands underneath this one. Content scrolling behind
      // a translucent bar would be the nicer effect, but it requires every
      // scroll view in the app to reserve the bar's height, and getting that
      // wrong hides the last row of a form rather than merely looking flat.
      body: shell,
      bottomNavigationBar: _NavBar(shell: shell),
    );
  }
}

class _NavBar extends StatelessWidget {
  const _NavBar({required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final compact = MediaQuery.sizeOf(context).width < AppLayout.narrowWidth;

    return Semantics(
      container: true,
      label: 'Primary navigation',
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: dark ? AppColors.darkSurface : AppColors.white,
          // Lifted upward: the offset is negative so the shadow falls on the
          // content scrolling beneath the bar rather than off-screen.
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(dark ? 0.34 : 0.06),
              blurRadius: 24,
              offset: const Offset(0, -6),
            ),
          ],
          border: Border(
            top: BorderSide(
              color: context.lineColor.withOpacity(dark ? 0.70 : 0.55),
              width: AppStrokes.hairline,
            ),
          ),
        ),
        child: Padding(
          // The home-gesture inset is honoured here rather than by a SafeArea
          // so the bar's own fill still reaches the bottom of the window.
          padding: EdgeInsets.only(bottom: bottom),
          child: SizedBox(
            height: compact
                ? AppLayout.compactNavigationBarHeight
                : AppLayout.navigationBarHeight,
            child: Row(
              children: [
                for (var index = 0; index < _destinations.length; index++)
                  Expanded(
                    child: _NavItem(
                      destination: _destinations[index],
                      selected: shell.currentIndex == index,
                      onTap: () {
                        if (shell.currentIndex != index) Haptics.selection();
                        shell.goBranch(
                          index,
                          initialLocation: index == shell.currentIndex,
                        );
                      },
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

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final _Destination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    final accent = context.accentColor;
    final color = selected ? accent : context.mutedColor;

    return Pressable(
      onTap: onTap,
      haptic: false,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      semanticLabel: destination.label,
      excludeChildSemantics: true,
      scale: 0.92,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // The icon lifts 1dp and swaps to its filled variant on selection.
          // Small, but it is the difference between a bar that responds to a
          // tap and one that merely recolours.
          AnimatedSlide(
            duration: motion(AppDurations.fast),
            curve: AppCurves.out,
            offset: Offset(0, selected ? -0.06 : 0),
            child: Icon(
              selected ? destination.selectedIcon : destination.icon,
              size: 25,
              color: color,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            destination.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: color,
                ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          // Active indicator: a dot, not a pill. At five destinations a pill
          // is wider than the space between labels.
          AnimatedContainer(
            duration: motion(AppDurations.fast),
            curve: AppCurves.out,
            height: 3,
            width: selected ? 16 : 0,
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(AppRadii.pill),
            ),
          ),
        ],
      ),
    );
  }
}
