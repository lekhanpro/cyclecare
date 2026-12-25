import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../onboarding/companion_choice.dart';
import '../../onboarding/companion_picker.dart';
import '../../pet/pet_provider.dart';
import 'settings_rows.dart';

class CompanionSettingsPage extends ConsumerWidget {
  const CompanionSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(companionEnabledProvider).valueOrNull ?? true;
    final pet = ref.watch(petProvider).valueOrNull;

    return GlassPageScaffold(
      title: 'Companion',
      children: [
        Text(
          'Your companion',
          style: AppTextStyles.heading(
            fontSize: 24,
          ).copyWith(color: context.inkColor),
        ),
        const SizedBox(height: AppSpacing.md),
        CompanionPicker(
          selected: enabled ? pet?.type : null,
          none: !enabled,
          onChanged: (type) => saveSetting(
            context,
            () => saveCompanionChoice(ref.read, type),
          ),
        ),
        if (enabled) ...[
          const SectionGap(),
          SettingsGroup(
            children: [
              SettingsNavRow(
                icon: AppIcons.paw,
                title: 'Visit ${pet?.name ?? 'your companion'}',
                onTap: () => context.go(AppRoutes.pet),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
