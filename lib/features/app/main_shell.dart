import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/services/haptics.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/fluid_selection.dart';
import '../../widgets/glass.dart';
import '../../widgets/motion.dart';

const _destinations = <_Destination>[
  _Destination(icon: AppIcons.home, label: 'Today'),
  _Destination(icon: AppIcons.calendar, label: 'Calendar'),
  _Destination(icon: AppIcons.plus, label: 'Log', isLog: true),
  _Destination(icon: AppIcons.insights, label: 'Insights'),
  _Destination(icon: AppIcons.petBunny, label: 'Companion'),
];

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

class MainShell extends StatelessWidget {
  const MainShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    final keyboardVisible = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      // Clear: the shell's route paints the ambient backdrop behind both the
      // branch content and the floating tab bar.
      backgroundColor: Colors.transparent,
      // Resize once at the shell. Scaffold removes the consumed keyboard
      // inset from its body, keeping a nested form's save bar above the IME.
      resizeToAvoidBottomInset: true,
      // Keep the dock in layout: a branch's save bar must never sit behind it.
      extendBody: false,
      body: SizedBox.expand(
        key: const ValueKey('main-safe-content'),
        child: shell,
      ),
      bottomNavigationBar: keyboardVisible
          ? null
          : CycleNavigationBar(
              selectedIndex: shell.currentIndex,
              onDestinationSelected: (index) {
                if (shell.currentIndex != index) Haptics.selection();
                shell.goBranch(
                  index,
                  initialLocation: index == shell.currentIndex,
                );
              },
            ),
    );
  }
}

/// The floating Liquid Glass tab bar.
///
/// A blurred chrome capsule with a lit rim and a soft shadow. The selection is
/// a glass "lens" — an accent-tinted pill that slides between items — and the
/// Log item carries its own accent disc so the primary action reads at a
/// glance. Under reduced motion the lens moves instantly.
///
/// Layout follows the actual safe width and text size, not a device name. Full
/// labels remain available; enlarged text gets rows instead of smaller type,
/// and in rows each item carries its own highlight instead of the lens.
class CycleNavigationBar extends StatelessWidget {
  const CycleNavigationBar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  static const double _barPadding = 6;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        explicitChildNodes: true,
        label: 'Main navigation',
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(14, 6, 14, 10),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: LayoutBuilder(
                builder: (context, outer) {
                  final scaler = MediaQuery.textScalerOf(context);
                  final inner = outer.maxWidth - _barPadding * 2;
                  final widths = [
                    for (final d in _destinations)
                      _minimumItemWidth(context, d, scaler),
                  ];
                  final total = widths.reduce((a, b) => a + b);
                  final singleRow = total <= inner;
                  return GlassSurface(
                    key: const ValueKey('floating-navigation-surface'),
                    tone: GlassTone.chrome,
                    elevation: GlassElevation.floating,
                    borderRadius: BorderRadius.circular(
                      singleRow ? AppRadii.pill : 30,
                    ),
                    padding: const EdgeInsets.all(_barPadding),
                    child: singleRow
                        ? _singleRow(context, scaler, widths, inner)
                        : _rows(context, scaler, widths, inner),
                  );
                },
              ),
            ),
          ),
        ),
      );

  double _rowHeight(TextScaler scaler) =>
      // 10 padding + 26 glyph + 4 gap + the label line, rounded up: a
      // fractional line height otherwise overflows by a sub-pixel at 200%.
      math.max(58.0, 42 + (scaler.scale(11) * 1.3).ceilToDouble());

  Widget _item(int index, {required bool ownHighlight}) => _NavItem(
        key: ValueKey('main-nav-$index'),
        destination: _destinations[index],
        selected: selectedIndex == index,
        position: index,
        ownHighlight: ownHighlight,
        onTap: () => onDestinationSelected(index),
      );

  Widget _singleRow(
    BuildContext context,
    TextScaler scaler,
    List<double> widths,
    double inner,
  ) {
    final extra = (inner - widths.reduce((a, b) => a + b)) / widths.length;
    final slots = [for (final w in widths) w + extra];
    var lensStart = 0.0;
    for (var i = 0; i < selectedIndex && i < slots.length; i++) {
      lensStart += slots[i];
    }
    final hasSelection =
        selectedIndex >= 0 && selectedIndex < _destinations.length;
    return SizedBox(
      height: _rowHeight(scaler),
      child: Stack(
        children: [
          // The lens is liquid: it stretches toward the tab it is moving to
          // and settles on a spring (instantly under reduced motion).
          if (hasSelection)
            FluidSelection(
              start: Directionality.of(context) == TextDirection.rtl
                  ? slots.fold<double>(0, (a, b) => a + b) -
                      lensStart -
                      slots[selectedIndex]
                  : lensStart,
              width: slots[selectedIndex],
              child: const _Lens(),
            ),
          Row(
            children: [
              for (var i = 0; i < _destinations.length; i++)
                SizedBox(width: slots[i], child: _item(i, ownHighlight: false)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _rows(
    BuildContext context,
    TextScaler scaler,
    List<double> widths,
    double inner,
  ) {
    final maxWidth = widths.reduce(math.max);
    final columns = (inner / maxWidth).floor().clamp(1, 5);
    const gap = 4.0;
    final width = (inner - gap * (columns - 1)) / columns;
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: gap,
      runSpacing: gap,
      children: [
        for (var i = 0; i < _destinations.length; i++)
          SizedBox(
            width: width,
            height: _rowHeight(scaler),
            child: _item(i, ownHighlight: true),
          ),
      ],
    );
  }

  double _minimumItemWidth(
    BuildContext context,
    _Destination d,
    TextScaler scaler,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: d.label,
        style: AppTextStyles.body(fontSize: 11, fontWeight: FontWeight.w700),
      ),
      textScaler: scaler,
      textDirection: Directionality.of(context),
    )..layout();
    final result = math.max(
      AppLayout.minTouchTarget,
      painter.width.ceilToDouble() + 12,
    );
    painter.dispose();
    return result;
  }
}

/// The sliding selection: an accent-tinted glass pill with a lit rim.
class _Lens extends StatelessWidget {
  const _Lens();

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: _lensDecoration(context),
      );
}

Decoration _lensDecoration(BuildContext context) {
  final dark = context.isDark;
  final plain = GlassPreferences.reduceTransparencyOf(context);
  // A drop of accent-tinted glass resting in the bar: brighter rim and an
  // inner glow so it reads as a lens on the pane, not a flat highlight.
  return GlassDecoration.of(
    context,
    material: GlassMaterial.thin,
    borderRadius: BorderRadius.circular(AppRadii.pill),
    tint: context.accent.fill.withValues(alpha: dark ? 0.28 : 0.13),
  ).copyWith(
    rimTop: Colors.white.withValues(alpha: dark ? 0.42 : 1),
    rimBottom: Colors.white.withValues(alpha: dark ? 0.10 : 0.55),
    glow: plain ? 0 : (dark ? 0.16 : 0.85),
    sheen: plain ? 0 : (dark ? 0.08 : 0.28),
  );
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    super.key,
    required this.destination,
    required this.selected,
    required this.position,
    required this.ownHighlight,
    required this.onTap,
  });
  final _Destination destination;
  final bool selected;
  final int position;

  /// True where the item paints its own selection (wrapped rows) instead of
  /// sitting over the sliding lens.
  final bool ownHighlight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    final accent = context.accent;
    final color = selected ? accent.text : context.mutedColor;

    final Widget glyph = destination.isLog
        // The primary action: the accent capsule disc, in every state.
        ? Container(
            width: 34,
            height: 26,
            decoration: ShapeDecoration(
              shape: const StadiumBorder(),
              color: accent.fill,
            ),
            child: Center(
              child: Icon(destination.icon, size: 18, color: accent.onFill),
            ),
          )
        : Icon(destination.icon, size: 23, color: color);

    return Pressable(
      onTap: onTap,
      haptic: false,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      semanticLabel: destination.label,
      semanticValue: 'Tab ${position + 1} of ${_destinations.length}',
      excludeChildSemantics: true,
      borderRadius: BorderRadius.circular(AppRadii.pill),
      // iOS 26 tab press: the item swells and the pane lights under the
      // finger, rather than shrinking away from it.
      scale: 1.07,
      bloom: true,
      child: AnimatedContainer(
        duration: motion(AppDurations.fast),
        curve: AppCurves.out,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
        decoration: ownHighlight && selected
            ? _lensDecoration(context)
            : const BoxDecoration(),
        child: SizedBox.expand(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              glyph,
              const SizedBox(height: 4),
              Text(
                destination.label,
                textAlign: TextAlign.center,
                style: AppTextStyles.body(
                  fontSize: 11,
                  height: 1.3,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ).copyWith(color: color),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
