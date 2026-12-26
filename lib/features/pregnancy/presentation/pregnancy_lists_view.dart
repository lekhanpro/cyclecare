import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../application/pregnancy_lists_controller.dart';
import '../domain/pregnancy_lists.dart';
import 'care_widgets.dart';

/// Suggested lines plus the person's own, with ticks.
class ChecklistCard extends ConsumerWidget {
  const ChecklistCard({
    super.key,
    required this.kind,
    required this.suggestions,
  });

  final PregnancyListKind kind;
  final List<ListSuggestion> suggestions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lists =
        ref.watch(pregnancyListsProvider).valueOrNull ?? const PregnancyLists();
    final notifier = ref.read(pregnancyListsProvider.notifier);
    return GlassGroup(
      dividerInset: 0,
      children: [
        for (final item in suggestions)
          CheckRow(
            key: ValueKey(item.id),
            text: item.text,
            detail: item.detail,
            checked: lists.done.contains(item.id),
            onTap: () => trySave(context, () => notifier.toggle(item.id)),
          ),
        for (final item in lists.addedTo(kind))
          CheckRow(
            key: ValueKey(item.id),
            text: item.text,
            checked: lists.done.contains(item.id),
            onTap: () => trySave(context, () => notifier.toggle(item.id)),
            onRemove: () => trySave(context, () => notifier.remove(item.id)),
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            style: careLinkStyle,
            onPressed: () async {
              final text = await askForText(
                context,
                title: 'Add to your list',
                hint: 'Something to remember',
                action: 'Add',
                maxLines: 2,
                maxLength: 200,
              );
              if (text == null || !context.mounted) return;
              await trySave(context, () => notifier.add(kind, text));
            },
            icon: const Icon(AppIcons.plus, size: 18),
            label: const Text('Add your own'),
          ),
        ),
      ],
    );
  }
}

class HospitalBagScreen extends StatelessWidget {
  const HospitalBagScreen({super.key});

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    title: 'Hospital bag',
    children: [
      Text(
        'A starting point from the NHS checklist. Ask your unit what they '
        'provide.',
        style: careBody(context),
      ),
      for (final entry in hospitalBag.entries) ...[
        const SectionGap(),
        SectionHeader(title: entry.key.title),
        ChecklistCard(kind: entry.key, suggestions: entry.value),
      ],
    ],
  );
}

class BirthPreferencesScreen extends ConsumerWidget {
  const BirthPreferencesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preferences =
        ref.watch(pregnancyListsProvider).valueOrNull?.preferences ?? const {};
    return GlassPageScaffold(
      title: 'Birth preferences',
      bottomBar: preferences.isEmpty
          ? null
          : PrimaryButton(
              label: 'Copy my preferences',
              icon: AppIcons.copy,
              onPressed: () => _copy(context, preferences),
            ),
      children: [
        Text(
          'Fill in what matters to you. Plans can change on the day, and you '
          'can change your mind at any point.',
          style: careBody(context),
        ),
        const SectionGap(),
        GlassGroup(
          dividerInset: AppSpacing.lg,
          padding: EdgeInsets.zero,
          children: [
            for (final topic in birthPreferenceTopics)
              ListRow(
                title: topic.text,
                subtitle: preferences[topic.id] ?? 'Not written yet',
                showDivider: false,
                showChevron: true,
                onTap: () async {
                  final text = await askForText(
                    context,
                    title: topic.text,
                    hint: 'In your own words',
                    initial: preferences[topic.id] ?? '',
                    allowEmpty: true,
                  );
                  if (text == null || !context.mounted) return;
                  await trySave(
                    context,
                    () => ref
                        .read(pregnancyListsProvider.notifier)
                        .setPreference(topic.id, text),
                  );
                },
              ),
          ],
        ),
      ],
    );
  }

  Future<void> _copy(
    BuildContext context,
    Map<String, String> preferences,
  ) async {
    await Clipboard.setData(
      ClipboardData(
        text: [
          'My birth preferences',
          for (final topic in birthPreferenceTopics)
            if (preferences[topic.id] case final text?) '${topic.text}: $text',
        ].join('\n\n'),
      ),
    );
    if (context.mounted) showAppToast(context, message: 'Copied');
  }
}
