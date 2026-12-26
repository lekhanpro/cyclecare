import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../pregnancy/application/pregnancy_controller.dart';
import '../../pregnancy/application/pregnancy_lists_controller.dart';
import '../../pregnancy/domain/pregnancy_lists.dart';
import '../../pregnancy/presentation/care_widgets.dart';
import '../application/antenatal_controller.dart';
import '../domain/antenatal_schedules.dart';
import 'stage_widgets.dart';

/// Week by week checklist and questions for the schedule the person chose,
/// then the packing list. The hospital bag lines are the ones already in the
/// pregnancy lists, ticked in the same place, so nothing is kept twice.
class PregnancyChecklistScreen extends ConsumerWidget {
  const PregnancyChecklistScreen({super.key});

  static const title = 'Checklist and questions';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pregnancy = ref.watch(pregnancyProvider).valueOrNull;
    if (pregnancy == null || !pregnancy.isActive) {
      return const StageUnavailable();
    }
    final choices =
        ref.watch(antenatalChoicesProvider).valueOrNull ??
        const AntenatalChoices();
    final notifier = ref.read(antenatalChoicesProvider.notifier);
    final region = choices.region;
    final week = pregnancy.weeksPregnant;

    return GlassPageScaffold(
      title: title,
      children: [
        const StageHeader(
          scene: ArtScene.notebook,
          tone: AppTone.violet,
          intro:
              'What usually happens at each appointment, and questions you '
              'might ask. Your clinic may do things differently.',
        ),
        const SectionGap(),
        Semantics(
          header: true,
          child: Text('Whose schedule', style: careTitle(context, size: 15)),
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final r in AntenatalRegion.values)
              ItemPill(
                label: '${r.label} (${r.body})',
                tone: AppTone.violet,
                selected: region == r,
                exclusive: true,
                onTap: () => trySave(context, () => notifier.setRegion(r)),
              ),
          ],
        ),
        if (region == null) ...[
          const SectionGap(),
          const CareCard(
            title: 'Choose a schedule to see the weeks',
            lines: [
              'Each country plans antenatal care a little differently. Pick '
                  'the one your care follows.',
            ],
          ),
        ] else
          ..._schedule(
            context,
            ref,
            AntenatalSchedule.of(region),
            week,
            choices,
          ),
        const SectionGap(),
        _Packing(region: region, choices: choices),
        const SectionGap(),
        GlassGroup(
          padding: EdgeInsets.zero,
          dividerInset: AppSpacing.lg,
          children: [
            ListRow(
              title: 'Foods to avoid',
              subtitle: 'Search what to avoid, limit or cook well',
              leading: const AppSymbol('nutrition', size: 36),
              showChevron: true,
              showDivider: false,
              onTap: () => context.push('/pregnancy-foods'),
            ),
          ],
        ),
      ],
    );
  }

  List<Widget> _schedule(
    BuildContext context,
    WidgetRef ref,
    AntenatalSchedule schedule,
    int week,
    AntenatalChoices choices,
  ) {
    final next = schedule.nowOrNext(week);
    final notifier = ref.read(antenatalChoicesProvider.notifier);
    Widget contact(AntenatalContact c, {bool current = false}) => CareCard(
      key: ValueKey(c.id),
      emphasis: current ? CardEmphasis.raised : CardEmphasis.outlined,
      title: '${c.weeksLabel}: ${c.title}',
      lines: [if (c.who != null) c.who!],
      children: [
        for (final item in c.items)
          CheckRow(
            text: item.text,
            detail: item.detail,
            checked: choices.isDone(item.id),
            onTap: () => trySave(context, () => notifier.toggle(item.id)),
          ),
        if (c.questions.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          Text('Questions you could ask', style: careTitle(context, size: 14)),
          for (final q in c.questions)
            SymbolLine(symbol: 'appointment', text: q),
        ],
      ],
    );
    return [
      const SizedBox(height: AppSpacing.md),
      Text(schedule.intro, style: careBody(context, size: 13)),
      const SectionGap(),
      if (next != null) ...[
        Semantics(
          header: true,
          child: Text(
            next.contains(week) ? 'This week' : 'Coming up',
            style: careTitle(context, size: 15),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        contact(next, current: true),
      ] else
        const CareCard(
          title: 'Past the last planned appointment',
          lines: ['Your midwife or doctor will tell you what happens next.'],
        ),
      for (final c in schedule.contacts)
        if (c != next) ...[const SizedBox(height: AppSpacing.md), contact(c)],
      const SectionGap(),
      SourceLinks(sources: schedule.sources),
    ];
  }
}

class _Packing extends ConsumerWidget {
  const _Packing({required this.region, required this.choices});

  final AntenatalRegion? region;
  final AntenatalChoices choices;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lists = ref.watch(pregnancyListsProvider).valueOrNull;
    final done = lists?.done ?? const <String>{};
    final extras = region == null
        ? const <AntenatalItem>[]
        : packingExtras[region]!;
    return CareCard(
      title: 'Packing list',
      lines: const ['From the NHS hospital bag checklist.'],
      children: [
        for (final item in extras)
          CheckRow(
            text: item.text,
            detail: item.detail,
            checked: choices.isDone(item.id),
            onTap: () => trySave(
              context,
              () => ref.read(antenatalChoicesProvider.notifier).toggle(item.id),
            ),
          ),
        for (final MapEntry(key: kind, value: items)
            in hospitalBag.entries) ...[
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              const AppSymbol('hospital_bag', size: 28),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(kind.title, style: careTitle(context, size: 14)),
              ),
            ],
          ),
          for (final s in items)
            CheckRow(
              text: s.text,
              detail: s.detail,
              checked: done.contains(s.id),
              onTap: () => trySave(
                context,
                () => ref.read(pregnancyListsProvider.notifier).toggle(s.id),
              ),
            ),
        ],
      ],
    );
  }
}
