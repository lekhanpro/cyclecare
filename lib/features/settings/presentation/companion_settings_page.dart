import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../pet/pet_models.dart';
import '../../pet/pet_provider.dart';
import '../../pet/presentation/companion_picker.dart';

/// Everything about the companion that can be chosen. Opened from the Care tab
/// and from Settings; it is the way back after hiding it.
class CompanionSettingsPage extends ConsumerWidget {
  const CompanionSettingsPage({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(builder: (_) => const CompanionSettingsPage()),
      );

  Future<void> _save(
    BuildContext context,
    WidgetRef ref,
    Future<void> Function(CompanionNotifier pet) change,
  ) async {
    try {
      await change(ref.read(petProvider.notifier));
    } catch (_) {
      if (context.mounted) {
        showAppToast(
          context,
          message: 'Could not save. Please try again.',
          kind: ToastKind.error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(petProvider).valueOrNull;
    if (state == null) {
      return const GlassPageScaffold(
        title: 'Companion',
        children: [SkeletonListRows()],
      );
    }
    final muted = AppTextStyles.footnote.copyWith(color: context.mutedColor);
    return GlassPageScaffold(
      title: 'Companion',
      children: [
        const SectionHeader(title: 'Your companion'),
        SegmentedTabs<CompanionVisibility>(
          semanticLabel: 'Companion',
          segments: [
            for (final v in CompanionVisibility.values)
              SegmentOption(value: v, label: v.label),
          ],
          value: state.visibility,
          onChanged: (v) => _save(context, ref, (p) => p.setVisibility(v)),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(switch (state.visibility) {
          CompanionVisibility.show =>
            '${state.name} is on Care and Home, and leaves short notes.',
          CompanionVisibility.quiet =>
            '${state.name} stays on Care, without notes.',
          CompanionVisibility.hide =>
            'No companion and no garden anywhere. Care keeps the check-in, '
                'breathing and comfort ideas.',
        }, style: muted),
        const SectionGap(large: true),
        CompanionPortraits(
          selected: state.visible ? state.type : null,
          // Picking one also brings it back.
          onChanged: (t) =>
              _save(context, ref, (p) => p.saveCompanionChoice(t)),
        ),
        if (state.visible) ...[
          const SectionGap(),
          GlassGroup(
            dividerInset: 0,
            children: [
              ListRow(
                key: const ValueKey('companion-rename'),
                title: 'Name',
                value: state.name,
                showChevron: true,
                onTap: () async {
                  final name = await askCompanionName(context, state.name);
                  if (name != null && context.mounted) {
                    await _save(context, ref, (p) => p.setPetName(name));
                  }
                },
              ),
              SwitchRow(
                title: 'Notes from my records',
                description:
                    'Short lines written from what you recorded, on this '
                    'phone.',
                value: state.notesEnabled,
                onChanged: state.visibility == CompanionVisibility.quiet
                    ? null
                    : (v) => _save(context, ref, (p) => p.setNotesEnabled(v)),
              ),
            ],
          ),
          const SectionGap(),
          GlassGroup(
            children: [
              ListRow(
                leading: ExcludeSemantics(
                  child: Image.asset(
                    state.type.stillAsset,
                    width: 44,
                    height: 44,
                  ),
                ),
                title: 'Visit ${state.name}',
                showChevron: true,
                onTap: () {
                  final router = GoRouter.of(context);
                  // Pages opened on top of a route go first, or they would
                  // still cover it.
                  Navigator.of(
                    context,
                    rootNavigator: true,
                  ).popUntil((route) => route.settings is Page);
                  router.go(AppRoutes.pet);
                },
              ),
            ],
          ),
          const SectionGap(),
          const SectionHeader(title: 'Motion'),
          SegmentedTabs<CompanionMotion>(
            semanticLabel: 'Motion',
            segments: [
              for (final m in CompanionMotion.values)
                SegmentOption(value: m, label: m.label),
            ],
            value: state.motion,
            onChanged: (m) => _save(context, ref, (p) => p.setMotion(m)),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'System follows the motion setting of the app and the phone.',
            style: muted,
          ),
          const SectionGap(large: true),
          GlassButton(
            key: const ValueKey('companion-reset'),
            label: 'Reset garden view',
            kind: GlassButtonKind.quiet,
            expand: true,
            onPressed: () async {
              final yes = await confirmAction(
                context,
                title: 'Reset the garden view?',
                message:
                    'This clears found things and where they stand. Your '
                    'records and their plants stay.',
                confirmLabel: 'Reset',
              );
              if (yes && context.mounted) {
                await _save(context, ref, (p) => p.resetGardenView());
              }
            },
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            '${state.name} never sends notifications.',
            textAlign: TextAlign.center,
            style: muted,
          ),
        ],
      ],
    );
  }
}
