import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/services/haptics.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/glass.dart';
import '../../widgets/liquid_pane.dart';
import '../../widgets/glass_button.dart';
import '../../widgets/glass_sheet.dart';
import '../../widgets/liquid_lens.dart';
import '../../widgets/motion.dart';
import '../tracking/presentation/open_log.dart';

const _mainTabs = <NavigationTab>[
  NavigationTab('main-nav-0', AppIcons.home, 'Today'),
  NavigationTab('main-nav-1', AppIcons.calendar, 'Calendar'),
  NavigationTab('main-nav-2', AppIcons.insights, 'Insights'),
  NavigationTab('main-nav-3', AppIcons.heart, 'Care'),
];

/// One place in a [CycleNavigationBar].
@immutable
class NavigationTab {
  const NavigationTab(this.id, this.icon, this.label);

  /// The key of its button.
  final String id;
  final IconData icon;
  final String label;
}

class MainShell extends ConsumerWidget {
  const MainShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final keyboardVisible = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      // Clear: the shell's route paints the backdrop behind both the branch
      // content and the floating tab bar.
      backgroundColor: Colors.transparent,
      // Resize once at the shell. Scaffold removes the consumed keyboard
      // inset from its body, keeping a nested form's save bar above the IME.
      resizeToAvoidBottomInset: true,
      // Pages run on under the tab bar, which is what the glass is for. The
      // Scaffold hands them the bar's height as bottom padding, so every page
      // ends its scroll view with `MediaQuery.paddingOf(context).bottom` and
      // docks its own bar in a SafeArea.
      extendBody: true,
      body: SizedBox.expand(
        key: const ValueKey('main-safe-content'),
        child: shell,
      ),
      bottomNavigationBar: keyboardVisible
          ? null
          : NavigationDock(
              child: CycleNavigationBar(
                selectedIndex: shell.currentIndex,
                onDestinationSelected: (index) {
                  if (shell.currentIndex != index) {
                    Haptics.scrub();
                  } else {
                    // The router only knows its own pages. "Hospital bag" or
                    // "All cycles" lie on top of them and stayed.
                    shell.route.branches[index].navigatorKey.currentState
                        ?.popUntil((route) => route.isFirst);
                  }
                  shell.goBranch(
                    index,
                    initialLocation: index == shell.currentIndex,
                  );
                },
                // The button is for today. Other days are opened from the
                // calendar, which chooses the day itself.
                onLog: () => openLog(context, ref),
              ),
            ),
    );
  }
}

/// The tab bar's place at the bottom of the screen: a soft fade that calms what
/// passes behind it, and the way it leaves while a sheet is open.
class NavigationDock extends StatelessWidget {
  const NavigationDock({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final base = GlassTokens.base(Theme.of(context).brightness);
    return ValueListenableBuilder<int>(
      valueListenable: GlassSheetRoute.openSheets,
      builder: (context, sheets, dock) {
        final away = sheets > 0;
        return IgnorePointer(
          ignoring: away,
          child: ExcludeSemantics(
            excluding: away,
            child: SpringBuilder(
              value: away ? 1 : 0,
              spring: away ? AppSprings.sheetOut : AppSprings.sheetIn,
              builder: (context, t, child) => FractionalTranslation(
                translation: Offset(0, 1.2 * t),
                child: child,
              ),
              child: dock,
            ),
          ),
        );
      },
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            top: -AppSpacing.lg,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      base.withValues(alpha: 0),
                      base.withValues(alpha: 0.42),
                    ],
                  ),
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// The floating Liquid Glass tab bar, and the round Log button beside it.
///
/// Up to four places in one capsule, the same one for the app and for the partner's
/// own dashboard, which has no Log. The selection is a neutral pill that lifts into a
/// clear lens under a finger: tap a tab, or slide along the bar and let go. See
/// `liquid_lens.dart`. Log is not a place but the thing the app is opened for, so
/// it stands apart in the accent, where the thumb is, and is never selected.
///
/// Labels grow with the person's text size for as long as all four fit on one
/// row. Past that the bar would cover half the page, so instead the tab being
/// touched is shown above the bar at full size, the way iOS does it. A screen
/// reader hears the same names either way.
class CycleNavigationBar extends StatefulWidget {
  const CycleNavigationBar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    this.onLog,
    this.tabs = _mainTabs,
    this.semanticLabel = 'Main navigation',
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<NavigationTab> tabs;
  final String semanticLabel;

  /// Opens the log over the page in view. Null leaves its button out.
  final VoidCallback? onLog;

  @override
  State<CycleNavigationBar> createState() => _CycleNavigationBarState();
}

class _CycleNavigationBarState extends State<CycleNavigationBar> {
  static const double _barPadding = 5;
  static const double _gap = 8;

  static final TextStyle _label = AppTextStyles.body(
    fontSize: 12,
    height: 1.25,
    letterSpacing: -0.1,
    fontWeight: FontWeight.w600,
  );

  /// The tab a finger is on, while its label is smaller than the person asked
  /// for.
  final ValueNotifier<int?> _peek = ValueNotifier<int?>(null);

  @override
  void dispose() {
    _peek.dispose();
    super.dispose();
  }

  /// The label scale and slot widths that fit [inner].
  (double, List<double>) _fit(BuildContext context, double inner) {
    final asked = MediaQuery.textScalerOf(context).scale(12) / 12;
    var widest = 0.0;
    for (final destination in widget.tabs) {
      final painter = TextPainter(
        text: TextSpan(text: destination.label, style: _label),
        textDirection: Directionality.of(context),
      )..layout();
      widest = math.max(widest, painter.width);
      painter.dispose();
    }
    // Equal slots, so the lens keeps its size as it goes along the bar.
    final slot = inner / widget.tabs.length;
    final scale = math.min(asked, math.max(1.0, (slot - 4) / widest));
    return (scale, List<double>.filled(widget.tabs.length, slot));
  }

  @override
  Widget build(BuildContext context) {
    final side = MediaQuery.sizeOf(context).width < AppLayout.narrowWidth
        ? 8.0
        : 14.0;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: widget.semanticLabel,
      child: SafeArea(
        top: false,
        minimum: EdgeInsets.fromLTRB(side, 6, side, 12),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: LayoutBuilder(
              builder: (context, outer) {
                // The round button is as tall as the bar, unless that leaves a
                // tab too narrow to touch.
                final log = widget.onLog;
                final around = (log == null ? 0 : _gap) + _barPadding * 2;
                final button = log == null
                    ? 0.0
                    : math.min(
                        _height(1) + _barPadding * 2,
                        math.max(
                          AppLayout.minTouchTarget,
                          outer.maxWidth -
                              around -
                              AppLayout.minTouchTarget * widget.tabs.length,
                        ),
                      );
                final (scale, widths) = _fit(
                  context,
                  outer.maxWidth - button - around,
                );
                final asked = MediaQuery.textScalerOf(context).scale(12) / 12;
                final small = asked > scale + 0.1;
                return Stack(
                  key: const ValueKey('floating-navigation-surface'),
                  clipBehavior: Clip.none,
                  children: [
                    Row(
                      children: [
                        Expanded(child: _track(context, scale, widths, small)),
                        if (log != null) ...[
                          const SizedBox(width: _gap),
                          _LogButton(size: button, onTap: log),
                        ],
                      ],
                    ),
                    if (small)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: _height(scale) + AppSpacing.xxl,
                        child: _LargeLabel(peek: _peek, tabs: widget.tabs),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  double _iconSize(double scale) => 24 * math.min(scale, 1.25);

  double _height(double scale) => math.max(
    56,
    10 + _iconSize(scale) + 4 + 3 + (12 * scale * 1.25).ceilToDouble(),
  );

  Widget _track(
    BuildContext context,
    double scale,
    List<double> widths,
    bool small,
  ) {
    final brightness = Theme.of(context).brightness;
    final plain = GlassPreferences.reduceTransparencyOf(context);
    final radius = BorderRadius.circular(AppRadii.pill);
    return LiquidTrack(
      widths: widths,
      height: _height(scale),
      padding: const EdgeInsets.all(_barPadding),
      selected: widget.selectedIndex,
      onSelected: widget.onDestinationSelected,
      onScrub: small ? (i) => _peek.value = i : null,
      swell: 0.03,
      surface: (track) => GlassSurface(
        tone: GlassTone.chrome,
        elevation: GlassElevation.floating,
        borderRadius: radius,
        padding: const EdgeInsets.all(_barPadding),
        child: track,
      ),
      look: LensLook(
        ink: GlassTokens.chromeAccentInk(context.accent, brightness),
        pill: GlassDecoration(
          fill: GlassTokens.chromeSelection(brightness),
          borderRadius: radius,
          rimWidth: 0,
          stroke: plain ? context.accent.text : null,
        ),
      ),
      slotBuilder: (context, index, highlighted) {
        return Listener(
          onPointerDown: small ? (_) => _peek.value = index : null,
          // The bar can leave under a finger, as the keyboard opens.
          onPointerUp: small ? (_) => mounted ? _peek.value = null : null : null,
          onPointerCancel: small
              ? (_) => mounted ? _peek.value = null : null
              : null,
          child: _NavItem(
            key: ValueKey(widget.tabs[index].id),
            destination: widget.tabs[index],
            count: widget.tabs.length,
            selected: index == widget.selectedIndex,
            highlighted: highlighted,
            position: index,
            labelScale: scale,
            iconSize: _iconSize(scale),
            onTap: () => widget.onDestinationSelected(index),
          ),
        );
      },
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    super.key,
    required this.destination,
    required this.count,
    required this.selected,
    required this.highlighted,
    required this.position,
    required this.labelScale,
    required this.iconSize,
    required this.onTap,
  });
  final NavigationTab destination;
  final int count;
  final bool selected;

  /// Drawn as selected: it is, or the pill is being held over it.
  final bool highlighted;
  final int position;
  final double labelScale;
  final double iconSize;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = context.accent;
    final brightness = Theme.of(context).brightness;
    // Muted ink cannot hold 4.5:1 over whatever scrolls behind the bar, so the
    // tabs at rest are full ink and the selected one is told apart by its pill,
    // its weight and the accent.
    final ink = highlighted
        ? GlassTokens.chromeAccentInk(accent, brightness)
        : context.inkColor;

    return SpringPressable(
      onTap: onTap,
      haptic: false,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      semanticLabel: destination.label,
      semanticValue: 'Tab ${position + 1} of $count',
      excludeChildSemantics: true,
      borderRadius: BorderRadius.circular(AppRadii.pill),
      // The lens answers the finger. The icons stay where they are.
      growth: 0,
      glowColor: Colors.transparent,
      child: SizedBox.expand(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              height: iconSize + 4,
              child: Center(
                child: Icon(destination.icon, size: iconSize, color: ink),
              ),
            ),
            const SizedBox(height: 3),
            Text(
              destination.label,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.visible,
              textAlign: TextAlign.center,
              textScaler: TextScaler.linear(labelScale),
              style: _CycleNavigationBarState._label.copyWith(color: ink),
            ),
          ],
        ),
      ),
    );
  }
}

/// Log, beside the bar: the one solid accent shape down here.
class _LogButton extends StatelessWidget {
  const _LogButton({required this.size, required this.onTap});

  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = context.accent;
    return SpringPressable(
      key: const ValueKey('main-nav-log'),
      onTap: onTap,
      semanticLabel: 'Log',
      semanticHint: 'Opens over this page',
      excludeChildSemantics: true,
      borderRadius: BorderRadius.circular(AppRadii.pill),
      growth: 8,
      child: LiquidPane(
        decoration: prominentGlass(context, accent.fill),
        child: SizedBox.square(
          dimension: size,
          child: Icon(AppIcons.plus, size: 28, color: accent.onFill),
        ),
      ),
    );
  }
}

/// The touched tab at the person's own text size, above the bar.
class _LargeLabel extends StatelessWidget {
  const _LargeLabel({required this.peek, required this.tabs});

  final List<NavigationTab> tabs;

  final ValueNotifier<int?> peek;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: Center(
        child: ValueListenableBuilder<int?>(
          valueListenable: peek,
          builder: (context, index, _) => AnimatedSwitcher(
            duration: Motion.of(context)(AppDurations.press),
            child: index == null
                ? const SizedBox.shrink()
                : GlassPanel(
                    key: ValueKey<int>(index),
                    material: GlassMaterial.thick,
                    elevation: GlassElevation.floating,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xxl,
                      vertical: AppSpacing.lg,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          tabs[index].icon,
                          size: 40,
                          color: context.inkColor,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          tabs[index].label,
                          style: AppTextStyles.headline.copyWith(
                            color: context.inkColor,
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ),
      ),
    ),
  );
}
