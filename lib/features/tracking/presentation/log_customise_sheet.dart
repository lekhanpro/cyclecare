import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../application/log_layout_controller.dart';
import '../application/log_preferences_controller.dart';
import '../domain/logging_catalog.dart';
import 'log_fields.dart';
import 'log_tiles.dart';

/// Opens "Customise logging": show or hide each category and drag them into
/// the order you use. Changes save as they are made.
Future<void> showLogCustomiseSheet(BuildContext context) => showAppSheet<void>(
  context: context,
  title: 'Customise the log',
  child: const LogCustomisePanel(),
);

/// The sheet's content. Public so it can be tested on its own.
class LogCustomisePanel extends ConsumerWidget {
  const LogCustomisePanel({super.key});

  Future<void> _apply(
    BuildContext context,
    Future<bool> Function() change,
  ) async {
    final ok = await change();
    if (!ok && context.mounted) {
      showAppToast(
        context,
        message: 'Could not save that change. Your layout is unchanged.',
        kind: ToastKind.error,
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final layout = ref.watch(logLayoutProvider);
    final notifier = ref.read(logLayoutProvider.notifier);
    final suggested = ref.watch(suggestedLogGroupsProvider);
    final groups = layout.ordered(suggested);
    final visible = groups.where((g) => !layout.isHidden(g.id)).length;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Drag sections into your order and switch off the ones you never '
          'use. Nothing is deleted: a hidden section still shows on days you '
          'recorded something in it.',
          style: AppTextStyles.body(
            fontSize: 14,
            height: 1.45,
          ).copyWith(color: context.mutedColor),
        ),
        const SizedBox(height: AppSpacing.lg),
        GlassPanel(
          padding: EdgeInsets.zero,
          borderRadius: BorderRadius.circular(AppRadii.card),
          clipBehavior: Clip.antiAlias,
          child: ReorderableListView.builder(
            key: const ValueKey('log-customise-list'),
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            itemCount: groups.length,
            proxyDecorator: (child, _, animation) => Material(
              type: MaterialType.transparency,
              child: ScaleTransition(
                scale: Tween<double>(begin: 1, end: 1.02).animate(animation),
                child: GlassPanel(
                  padding: EdgeInsets.zero,
                  elevation: GlassElevation.floating,
                  borderRadius: BorderRadius.circular(AppRadii.control),
                  child: child,
                ),
              ),
            ),
            onReorder: (from, to) =>
                _apply(context, () => notifier.reorder(from, to, suggested)),
            itemBuilder: (context, index) {
              final group = groups[index];
              final hidden = layout.isHidden(group.id);
              final lastVisible = !hidden && visible <= 1;
              return _CustomiseRow(
                key: ValueKey('log-customise-${group.id}'),
                index: index,
                group: group,
                hidden: hidden,
                showDivider: index > 0,
                onShow: lastVisible
                    ? null
                    : (show) => _apply(
                        context,
                        () => notifier.setHidden(group.id, !show),
                      ),
              );
            },
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'At least one section stays on.',
          style: AppTextStyles.body(
            fontSize: 12,
          ).copyWith(color: context.subtleColor),
        ),
        const SizedBox(height: AppSpacing.lg),
        PrimaryButton(
          key: const ValueKey('log-customise-reset'),
          label: 'Restore standard layout',
          icon: AppIcons.restore,
          outlined: true,
          onPressed: layout.isStandard
              ? null
              : () => _apply(context, notifier.reset),
        ),
      ],
    );
  }
}

class _CustomiseRow extends StatelessWidget {
  const _CustomiseRow({
    super.key,
    required this.index,
    required this.group,
    required this.hidden,
    required this.showDivider,
    required this.onShow,
  });

  final int index;
  final LogGroup group;
  final bool hidden;
  final bool showDivider;

  /// Null while this is the last visible group, which cannot be hidden.
  final ValueChanged<bool>? onShow;

  @override
  Widget build(BuildContext context) {
    final tone = logToneFor(context, group.tone);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: showDivider
            ? Border(
                top: BorderSide(
                  color: context.lineColor,
                  width: AppStrokes.hairline,
                ),
              )
            : null,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.xs,
          AppSpacing.sm,
          AppSpacing.md,
          AppSpacing.sm,
        ),
        child: Row(
          children: [
            ReorderableDragStartListener(
              index: index,
              child: Semantics(
                label: 'Reorder ${logGroupTitle(group)}',
                hint: 'Drag to move',
                child: SizedBox.square(
                  dimension: AppLayout.minTouchTarget,
                  child: Icon(
                    AppIcons.list,
                    size: 18,
                    color: context.mutedColor,
                  ),
                ),
              ),
            ),
            AnimatedOpacity(
              opacity: hidden ? 0.5 : 1,
              duration: Motion.of(context)(AppDurations.fast),
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: tone.background,
                  borderRadius: BorderRadius.circular(AppRadii.compact),
                ),
                child: Icon(
                  AppIcons.named(group.icon),
                  size: 18,
                  color: tone.foreground,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                logGroupTitle(group),
                style:
                    AppTextStyles.body(
                      fontSize: 15,
                      height: 1.3,
                      fontWeight: FontWeight.w500,
                    ).copyWith(
                      color: hidden ? context.mutedColor : context.inkColor,
                    ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            AppToggle(
              key: ValueKey('log-customise-toggle-${group.id}'),
              value: !hidden,
              semanticLabel: 'Show ${logGroupTitle(group)}',
              onChanged: onShow,
            ),
          ],
        ),
      ),
    );
  }
}
