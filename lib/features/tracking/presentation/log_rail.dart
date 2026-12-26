import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/services/haptics.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';

/// One stop on the rail: a category of the log.
@immutable
class LogRailItem {
  const LogRailItem({
    required this.id,
    required this.label,
    required this.tone,
    this.recorded = false,
  });

  final String id;
  final String label;
  final AppTone tone;

  /// Something is recorded in it.
  final bool recorded;

  @override
  bool operator ==(Object other) =>
      other is LogRailItem &&
      other.id == id &&
      other.label == label &&
      other.tone == tone &&
      other.recorded == recorded;

  @override
  int get hashCode => Object.hash(id, label, tone, recorded);
}

/// The categories of a long page, always in reach.
///
/// Tapping one scrolls there; scrolling the page moves the mark. The mark is a
/// notifier so that following a scroll rebuilds this row and nothing else.
class LogRail extends StatefulWidget {
  const LogRail({
    super.key,
    required this.items,
    required this.active,
    required this.onSelected,
    required this.padding,
  });

  final List<LogRailItem> items;
  final ValueListenable<String?> active;
  final ValueChanged<String> onSelected;

  /// The page margin the row runs through on both sides.
  final double padding;

  @override
  State<LogRail> createState() => _LogRailState();
}

class _LogRailState extends State<LogRail> {
  final _scroll = ScrollController();
  final _keys = <String, GlobalKey>{};

  @override
  void initState() {
    super.initState();
    widget.active.addListener(_follow);
  }

  @override
  void didUpdateWidget(LogRail old) {
    super.didUpdateWidget(old);
    if (old.active != widget.active) {
      old.active.removeListener(_follow);
      widget.active.addListener(_follow);
    }
  }

  @override
  void dispose() {
    widget.active.removeListener(_follow);
    _scroll.dispose();
    super.dispose();
  }

  /// Keeps the marked category near the middle.
  void _follow() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final target = _keys[widget.active.value]?.currentContext;
      if (target == null) return;
      Scrollable.ensureVisible(
        target,
        alignment: 0.5,
        duration: Motion.of(context)(AppDurations.normal),
        curve: AppCurves.out,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.6);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: 'Categories',
      child: SizedBox(
        height: (scale.scale(15) * 1.25 + 24).clamp(48, 80),
        // Few enough to build at once, which lets the mark be followed.
        child: SingleChildScrollView(
          key: const ValueKey('log-rail'),
          controller: _scroll,
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: widget.padding - 4),
          child: ValueListenableBuilder<String?>(
            valueListenable: widget.active,
            builder: (context, marked, _) {
              // At rest at the top, before anything was scrolled.
              final active = marked ?? widget.items.firstOrNull?.id;
              return Row(
                children: [
                  for (final item in widget.items)
                    KeyedSubtree(
                      key: _keys[item.id] ??= GlobalKey(
                        debugLabel: 'log-rail-${item.id}',
                      ),
                      child: _Stop(
                        key: ValueKey('log-rail-${item.id}'),
                        item: item,
                        scaler: scale,
                        active: item.id == active,
                        onTap: () {
                          Haptics.selection();
                          widget.onSelected(item.id);
                        },
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Stop extends StatelessWidget {
  const _Stop({
    super.key,
    required this.item,
    required this.scaler,
    required this.active,
    required this.onTap,
  });

  final LogRailItem item;
  final TextScaler scaler;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final roles = item.tone.of(context);
    final radius = BorderRadius.circular(AppRadii.pill);
    return SpringPressable(
      onTap: onTap,
      haptic: false,
      growth: 4,
      selected: active,
      semanticLabel: item.label,
      semanticValue: item.recorded ? 'Something recorded' : null,
      semanticHint: 'Tap to go there',
      excludeChildSemantics: true,
      borderRadius: radius,
      child: Center(
        widthFactor: 1,
        child: AnimatedContainer(
          duration: Motion.of(context)(AppDurations.fast),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: active ? roles.surface : roles.surface.withValues(alpha: 0),
            borderRadius: radius,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (item.recorded) ...[
                DecoratedBox(
                  key: ValueKey('log-rail-dot-${item.id}'),
                  decoration: BoxDecoration(
                    color: roles.border,
                    shape: BoxShape.circle,
                  ),
                  child: const SizedBox.square(dimension: 7),
                ),
                const SizedBox(width: 6),
              ],
              Text(
                item.label,
                textScaler: scaler,
                style: AppTextStyles.body(
                  fontSize: 15,
                  height: 1.25,
                  letterSpacing: -0.1,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                ).copyWith(color: active ? roles.ink : context.mutedColor),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
