import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/today_provider.dart';
import '../../core/services/haptics.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/fluid_selection.dart';
import '../../widgets/glass.dart';
import '../../widgets/glass_button.dart';
import '../../widgets/glass_sheet.dart';
import '../../widgets/motion.dart';
import '../tracking/application/cycle_tracker_controller.dart';

const _destinations = <_Destination>[
  _Destination(icon: AppIcons.home, label: 'Today'),
  _Destination(icon: AppIcons.calendar, label: 'Calendar'),
  _Destination(icon: AppIcons.plus, label: 'Log', isLog: true),
  _Destination(icon: AppIcons.insights, label: 'Insights'),
  _Destination(icon: AppIcons.selfCare, label: 'Care'),
];

final int _careIndex = _destinations.indexWhere((d) => d.label == 'Care');

@immutable
class _Destination {
  const _Destination({
    required this.icon,
    required this.label,
    this.isLog = false,
  });
  final IconData icon;
  final String label;
  final bool isLog;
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
          : _Dock(
              child: CycleNavigationBar(
                selectedIndex: shell.currentIndex,
                onDestinationSelected: (index) {
                  if (shell.currentIndex != index) Haptics.scrub();
                  // The tab is for today. Other days are opened from the
                  // calendar, which chooses the day itself.
                  if (_destinations[index].isLog) {
                    ref
                        .read(cycleTrackerControllerProvider.notifier)
                        .selectDate(ref.read(todayProvider));
                  }
                  shell.goBranch(
                    index,
                    initialLocation: index == shell.currentIndex,
                  );
                },
              ),
            ),
    );
  }
}

/// The tab bar's place at the bottom of the screen: a soft fade that calms what
/// passes behind it, and the way it leaves while a sheet is open.
class _Dock extends StatelessWidget {
  const _Dock({required this.child});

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
                      base.withValues(alpha: 0.72),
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

/// The floating Liquid Glass tab bar.
///
/// Five places in one capsule, with the accent kept for the one in the middle:
/// Log is what the app is opened for. The selection is a pill of accent-tinted
/// glass. Tap a tab, or slide along the bar and let go.
///
/// Labels grow with the person's text size for as long as all five fit on one
/// row. Past that the bar would cover half the page, so instead the tab being
/// touched is shown above the bar at full size, the way iOS does it. A screen
/// reader hears the same names either way.
class CycleNavigationBar extends StatefulWidget {
  const CycleNavigationBar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  @override
  State<CycleNavigationBar> createState() => _CycleNavigationBarState();
}

class _CycleNavigationBarState extends State<CycleNavigationBar> {
  static const double _barPadding = 5;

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
    final natural = <double>[];
    for (final d in _destinations) {
      final painter = TextPainter(
        text: TextSpan(text: d.label, style: _label),
        textDirection: Directionality.of(context),
      )..layout();
      natural.add(painter.width);
      painter.dispose();
    }
    List<double> at(double scale, [double gutter = 5]) => [
      for (final width in natural)
        math.max(
          AppLayout.minTouchTarget,
          (width * scale).ceilToDouble() + gutter * 2,
        ),
    ];
    double total(List<double> widths) => widths.fold(0, (a, b) => a + b);

    var scale = asked;
    var widths = at(scale);
    while (scale > 1 && total(widths) > inner) {
      scale = math.max(1, scale - 0.05);
      widths = at(scale);
    }
    if (total(widths) > inner) widths = at(scale, 1);
    final spare = (inner - total(widths)) / widths.length;
    return (scale, [for (final w in widths) w + spare]);
  }

  @override
  Widget build(BuildContext context) {
    final side = MediaQuery.sizeOf(context).width < AppLayout.narrowWidth
        ? 8.0
        : 14.0;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: 'Main navigation',
      child: SafeArea(
        top: false,
        minimum: EdgeInsets.fromLTRB(side, 6, side, 12),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: LayoutBuilder(
              builder: (context, outer) {
                final (scale, widths) = _fit(
                  context,
                  outer.maxWidth - _barPadding * 2,
                );
                final asked = MediaQuery.textScalerOf(context).scale(12) / 12;
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    GlassSurface(
                      key: const ValueKey('floating-navigation-surface'),
                      tone: GlassTone.chrome,
                      elevation: GlassElevation.floating,
                      // The garden on Care moves for as long as it is open.
                      readsBackdrop: widget.selectedIndex != _careIndex,
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                      padding: const EdgeInsets.all(_barPadding),
                      child: _track(context, scale, widths, asked),
                    ),
                    if (asked > scale + 0.1)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: _height(scale) + AppSpacing.xxl,
                        child: _LargeLabel(peek: _peek),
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
    60,
    14 + _iconSize(scale) + 6 + 3 + (12 * scale * 1.25).ceilToDouble(),
  );

  Widget _track(
    BuildContext context,
    double scale,
    List<double> widths,
    double asked,
  ) {
    final small = asked > scale + 0.1;
    return SizedBox(
      height: _height(scale),
      child: FluidTrack(
        widths: widths,
        selected: widget.selectedIndex,
        onSelected: widget.onDestinationSelected,
        onScrub: small ? (index) => _peek.value = index : null,
        pill: const _SelectionPill(),
        slotBuilder: (context, i, highlighted) => Listener(
          onPointerDown: small ? (_) => _peek.value = i : null,
          onPointerUp: small ? (_) => _peek.value = null : null,
          onPointerCancel: small ? (_) => _peek.value = null : null,
          child: _NavItem(
            key: ValueKey('main-nav-$i'),
            destination: _destinations[i],
            selected: i == widget.selectedIndex,
            highlighted: highlighted,
            position: i,
            labelScale: scale,
            iconSize: _iconSize(scale),
            onTap: () => widget.onDestinationSelected(i),
          ),
        ),
      ),
    );
  }
}

/// The selection: a pill of accent-tinted glass resting in the bar.
class _SelectionPill extends StatelessWidget {
  const _SelectionPill();

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final dark = brightness == Brightness.dark;
    final plain = GlassPreferences.reduceTransparencyOf(context);
    return DecoratedBox(
      decoration: GlassDecoration(
        fill: GlassTokens.chromeSelection(context.accent.fill, brightness),
        borderRadius: BorderRadius.circular(AppRadii.pill),
        rimTop: Colors.white.withValues(alpha: dark ? 0.30 : 0.95),
        rimBottom: Colors.white.withValues(alpha: dark ? 0.06 : 0.40),
        rimWidth: plain ? 0 : 0.8,
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    super.key,
    required this.destination,
    required this.selected,
    required this.highlighted,
    required this.position,
    required this.labelScale,
    required this.iconSize,
    required this.onTap,
  });
  final _Destination destination;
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
      semanticValue: 'Tab ${position + 1} of ${_destinations.length}',
      excludeChildSemantics: true,
      borderRadius: BorderRadius.circular(AppRadii.pill),
      growth: 5,
      child: SizedBox.expand(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              height: iconSize + 6,
              child: Center(
                child: destination.isLog
                    ? _LogMark(icon: destination.icon, size: iconSize)
                    : Icon(destination.icon, size: iconSize, color: ink),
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
              style: _CycleNavigationBarState._label.copyWith(
                color: ink,
                fontWeight: highlighted ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The primary action's mark: the one solid accent shape on the bar.
class _LogMark extends StatelessWidget {
  const _LogMark({required this.icon, required this.size});

  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    final accent = context.accent;
    return DecoratedBox(
      decoration: prominentGlass(context, accent.fill),
      child: SizedBox(
        width: size * 1.8,
        height: size + 6,
        child: Icon(icon, size: size * 0.86, color: accent.onFill),
      ),
    );
  }
}

/// The touched tab at the person's own text size, above the bar.
class _LargeLabel extends StatelessWidget {
  const _LargeLabel({required this.peek});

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
                          _destinations[index].icon,
                          size: 40,
                          color: context.inkColor,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          _destinations[index].label,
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
