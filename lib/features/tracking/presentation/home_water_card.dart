import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_settings_provider.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../application/cycle_tracker_controller.dart';
import '../domain/hydration.dart';

/// Today's water, with one-tap amounts and an undo.
///
/// Adds go straight into today's `DailyLog.waterMl`, leaving every other field
/// as it was. With no goal set the card shows only what was logged; a goal is
/// the person's own number from Settings, never a recommendation.
class HomeWaterCard extends ConsumerStatefulWidget {
  const HomeWaterCard({super.key, required this.today});

  final DateTime today;

  @override
  ConsumerState<HomeWaterCard> createState() => _HomeWaterCardState();
}

class _HomeWaterCardState extends ConsumerState<HomeWaterCard> {
  bool _saving = false;

  Future<void> _add(int ml) async {
    if (_saving) return;
    final controller = ref.read(cycleTrackerControllerProvider.notifier);
    final tracker = ref.read(cycleTrackerControllerProvider).valueOrNull;
    if (tracker == null) return;
    final edit = WaterEdit.add(tracker.logFor(widget.today), widget.today, ml);
    if (edit.isNoOp) {
      showAppToast(
        context,
        message: 'Today already holds the most water a day can record',
        kind: ToastKind.info,
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await controller.saveLog(edit.log);
      if (!mounted) return;
      showAppToast(
        context,
        message: 'Added ${formatWaterMl(edit.appliedMl)}',
        action: SnackBarAction(label: 'Undo', onPressed: () => _undo(edit)),
      );
    } catch (_) {
      if (mounted) {
        showAppToast(
          context,
          message: 'Could not save. Today’s log is unchanged.',
          kind: ToastKind.error,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _undo(WaterEdit edit) async {
    final controller = ref.read(cycleTrackerControllerProvider.notifier);
    final current = ref
        .read(cycleTrackerControllerProvider)
        .valueOrNull
        ?.logFor(widget.today);
    if (current == null) return;
    try {
      if (edit.undoLeavesEmptyLog(current)) {
        await controller.deleteLog(widget.today);
      } else {
        await controller.saveLog(edit.undo(current));
      }
    } catch (_) {
      if (mounted) {
        showAppToast(
          context,
          message: 'Could not undo. Edit water in today’s log instead.',
          kind: ToastKind.error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final goal = ref.watch(appSettingsSyncProvider).hydrationGoalMl;
    final log = ref.watch(
      cycleTrackerControllerProvider.select(
        (s) => s.valueOrNull?.logFor(widget.today),
      ),
    );
    final progress = hydrationProgress(log, goalMl: goal);
    final accent = context.accent;
    final motion = Motion.of(context);
    return AppCard(
      key: const ValueKey('home-water-card'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            label: progress.semanticsLabel,
            liveRegion: true,
            excludeSemantics: true,
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: accent.surface,
                    borderRadius: BorderRadius.circular(AppRadii.compact + 2),
                  ),
                  child: Icon(AppIcons.water, size: 19, color: accent.text),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Water today',
                        style: AppTextStyles.body(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ).copyWith(color: context.inkColor),
                      ),
                      Text(
                        progress.summary,
                        style: AppTextStyles.body(
                          fontSize: 12,
                        ).copyWith(color: context.mutedColor),
                      ),
                    ],
                  ),
                ),
                if (progress.goalReached)
                  Icon(AppIcons.checkCircle, size: 20, color: accent.text),
              ],
            ),
          ),
          if (progress.hasGoal) ...[
            const SizedBox(height: AppSpacing.md),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadii.pill),
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: progress.fraction ?? 0),
                duration: motion(AppDurations.normal),
                curve: AppCurves.out,
                builder: (context, value, _) => LinearProgressIndicator(
                  value: value,
                  minHeight: 6,
                  backgroundColor: accent.surface,
                  color: accent.fill,
                ),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final ml in hydrationQuickAddMl)
                _AddButton(
                  label: '+${formatWaterMl(ml)}',
                  onTap: _saving ? null : () => _add(ml),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final accent = context.accent;
    return Pressable(
      onTap: onTap,
      semanticLabel: 'Add ${label.substring(1)} of water',
      excludeChildSemantics: true,
      borderRadius: BorderRadius.circular(AppRadii.pill),
      child: GlassPanel(
        material: GlassMaterial.thin,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.sm + 2,
        ),
        child: Text(
          label,
          style: AppTextStyles.body(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ).copyWith(color: accent.text),
        ),
      ),
    );
  }
}
