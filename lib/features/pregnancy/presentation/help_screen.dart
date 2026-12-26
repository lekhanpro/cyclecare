import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../health/presentation/get_help_sheet.dart';
import '../../tracking/application/life_stage_provider.dart';
import '../application/pregnancy_controller.dart';
import '../application/pregnancy_lists_controller.dart';
import '../domain/help_guidance.dart';
import 'care_widgets.dart';

/// Opens "When to get help" for the person's current situation.
void openHelp(BuildContext context) => Navigator.of(
  context,
).push(MaterialPageRoute<void>(builder: (_) => const PregnancyHelpScreen()));

/// Who the screen should speak to, from what is recorded now.
final helpAudienceProvider = Provider<HelpAudience>((ref) {
  if (ref.watch(pregnancyProvider).valueOrNull?.isActive ?? false) {
    return HelpAudience.pregnant;
  }
  final ended = ref.watch(postpartumProvider).valueOrNull;
  if (ended == null) return HelpAudience.pregnant;
  return ended.birth ? HelpAudience.afterBirth : HelpAudience.afterLoss;
});

/// "When to get help". Everything on it is bundled, so it works offline.
class PregnancyHelpScreen extends ConsumerWidget {
  const PregnancyHelpScreen({super.key, this.audience});

  /// Overrides the audience worked out from the person's records.
  final HelpAudience? audience;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final HelpAudience who = audience ?? ref.watch(helpAudienceProvider);
    final phone =
        ref.watch(pregnancyListsProvider).valueOrNull?.maternityPhone ?? '';
    return GlassPageScaffold(
      title: 'When to get help',
      children: [
        CareCard(
          title: 'Call now if you have any of these',
          lines: [HelpGuidance.whatToSay(who), HelpGuidance.emergency],
          children: [
            const SizedBox(height: AppSpacing.lg),
            if (phone.isNotEmpty)
              PrimaryButton(
                label: 'Call $phone',
                onPressed: () => openExternal(
                  context,
                  'tel:${phone.replaceAll(RegExp('[^0-9+]'), '')}',
                ),
              )
            else if (who == HelpAudience.pregnant)
              PrimaryButton(
                label: 'Save my maternity number',
                icon: AppIcons.edit,
                onPressed: () => _editPhone(context, ref, phone),
              )
            else
              PrimaryButton(
                label: 'Save a number to call',
                icon: AppIcons.edit,
                onPressed: () => _editPhone(context, ref, phone),
              ),
            if (phone.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              TextButton(
                onPressed: () => _editPhone(context, ref, phone),
                child: const Text('Change number'),
              ),
            ],
          ],
        ),
        const SectionGap(),
        GlassGroup(
          dividerInset: 0,
          children: [
            for (final sign in HelpGuidance.signsFor(who))
              MergeSemantics(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(sign.title, style: careTitle(context, size: 15)),
                      const SizedBox(height: 2),
                      Text(sign.detail, style: careBody(context, size: 13)),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SectionGap(),
        GlassGroup(
          title: 'If you need to talk',
          dividerInset: AppSpacing.lg,
          padding: EdgeInsets.zero,
          children: [
            ListRow(
              title: 'Emergency and health numbers',
              subtitle: 'For your country',
              showChevron: true,
              onTap: () => showGetHelpSheet(context),
            ),
            ListRow(
              title: 'Find a free, confidential helpline',
              subtitle: 'findahelpline.com, more than 175 countries',
              showDivider: false,
              trailing: Icon(
                AppIcons.external,
                size: 18,
                color: context.mutedColor,
              ),
              onTap: () => openExternal(context, HelpGuidance.helplineUrl),
            ),
          ],
        ),
        const SectionGap(),
        SourceLinks(
          sources: [
            ...HelpGuidance.sources,
            if (who == HelpAudience.pregnant) ...HelpGuidance.pregnancySources,
          ],
        ),
        const SectionGap(),
        Text(
          'This list is general information, not a diagnosis. It cannot '
          'include everything. If you are worried, call.',
          style: careBody(context, size: 13),
        ),
      ],
    );
  }

  Future<void> _editPhone(
    BuildContext context,
    WidgetRef ref,
    String current,
  ) async {
    final phone = await askForText(
      context,
      title: 'Number to call',
      hint: 'Phone number',
      help:
          'It is on your maternity notes or your clinic website. It stays '
          'on this phone.',
      initial: current,
      maxLines: 1,
      maxLength: 30,
      keyboardType: TextInputType.phone,
      allowEmpty: true,
    );
    if (phone == null || !context.mounted) return;
    await trySave(
      context,
      () => ref.read(pregnancyListsProvider.notifier).setMaternityPhone(phone),
    );
  }
}
