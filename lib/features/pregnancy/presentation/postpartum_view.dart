import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/calendar_day.dart';
import '../../../widgets/widgets.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../../tracking/application/life_stage_provider.dart';
import '../../tracking/domain/life_stage.dart';
import '../application/postpartum_records_controller.dart';
import 'appointments_section.dart';
import 'care_widgets.dart';
import 'help_screen.dart';
import '../../stages/application/after_birth_controller.dart';
import '../../stages/stage_routes.dart';

/// The weeks and months after a birth.
///
/// Wording from the NHS pages on the body after birth, sex and contraception
/// after birth, postnatal depression, and the CDC maternal warning signs, read
/// December 2026. The mood note is free text on purpose: no score, no scale.
class PostpartumView extends ConsumerWidget {
  const PostpartumView({super.key, this.afterHero});

  /// Shown under the first cards.
  final Widget? afterHero;

  static const List<(String, String)> sources = [
    (
      'Your body after the birth (NHS)',
      'https://www.nhs.uk/pregnancy/labour-and-birth/after-the-birth/your-body/',
    ),
    (
      'Sex and contraception after birth (NHS)',
      'https://www.nhs.uk/baby/support-and-services/sex-and-contraception-after-birth/',
    ),
    (
      'Postnatal depression (NHS)',
      'https://www.nhs.uk/mental-health/conditions/post-natal-depression/overview/',
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final records =
        ref.watch(postpartumRecordsProvider).valueOrNull ??
        const PostpartumRecords();
    final since =
        records.birth ??
        ref.watch(postpartumProvider).valueOrNull?.since ??
        today;
    final notifier = ref.read(postpartumRecordsProvider.notifier);
    final days = calendarDaysBetween(since, today);
    // A period logged from Home or the calendar counts too.
    final logged = [
      for (final p
          in ref.watch(cycleTrackerControllerProvider).valueOrNull?.periods ??
              const [])
        if (calendarDaysBetween(since, p.startDate) > 0)
          p.startDate as DateTime,
    ]..sort();
    final firstPeriod = logged.isEmpty ? null : logged.first;
    final policy = ref.watch(estimatePolicyProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          emphasis: CardEmphasis.floating,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  sinceBirthLabel(days),
                  style: AppTextStyles.heading(
                    fontSize: 28,
                    height: 1.15,
                  ).copyWith(color: context.inkColor),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                policy.stage == LifeStage.postpartum
                    ? 'Period estimates stay off until your periods return.'
                    : policy.period
                    ? 'Your periods are back, so estimates are on again. The '
                          'first few may be well off.'
                    : policy.explanation ?? 'Your periods are back.',
                style: careBody(context),
              ),
              const SizedBox(height: AppSpacing.lg),
              PrimaryButton(
                label: 'Write how you feel',
                icon: AppIcons.edit,
                onPressed: () => _addMood(context, notifier),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        HelpCard(afterBirth: true, onTap: () => openHelp(context)),
        if (afterHero != null) ...[const SectionGap(), afterHero!],
        const SectionGap(),
        if (ref.watch(afterBirthToolsProvider)) ...[
          const GoCard([
            (
              'bottle_feeding',
              'Feeds and nappies',
              'And how your recovery is going',
              StageRoutes.afterBirth,
            ),
          ]),
          const SizedBox(height: AppSpacing.md),
        ],
        CareCard(
          symbol: 'mood',
          title: 'How you feel',
          lines: [
            if (days <= 14)
              'Feeling tearful or low in the first two weeks is common and '
                  'usually passes.'
            else
              'Low mood that lasts longer than two weeks after birth, or gets '
                  'worse, can be treated. It can start any time in the first '
                  'year.',
            'Talk to your midwife or doctor if it is hard to cope. Partners '
                'can need help too.',
          ],
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                style: careLinkStyle,
                onPressed: () => openHelp(context),
                child: const Text('Get help now'),
              ),
            ),
            for (final note in records.moodNotes.take(3))
              NoteRow(
                when: DateFormat.MMMd().add_jm().format(note.at),
                text: note.text,
                onRemove: () =>
                    trySave(context, () => notifier.removeNote(note.id)),
              ),
          ],
        ),
        const SectionGap(),
        CareCard(
          symbol: 'bleeding',
          title: 'Bleeding',
          lines: const [
            'It is often heavy at first, then turns brownish and slows over a '
                'few weeks. It can be heavier while you feed.',
          ],
          children: [
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final amount in BleedingAmount.values)
                  ItemPill(
                    symbol: amount.symbol,
                    label: amount.label,
                    tone: AppTone.rose,
                    exclusive: true,
                    selected:
                        records.bleedingNotes.isNotEmpty &&
                        records.bleedingNotes.first.bleeding == amount &&
                        calendarDaysBetween(
                              records.bleedingNotes.first.at,
                              today,
                            ) ==
                            0,
                    onTap: () => _addBleeding(context, notifier, amount),
                  ),
              ],
            ),
            for (final note in records.bleedingNotes.take(3))
              NoteRow(
                when: DateFormat.MMMd().add_jm().format(note.at),
                text: note.bleeding!.label,
                onRemove: () =>
                    trySave(context, () => notifier.removeNote(note.id)),
              ),
          ],
        ),
        const SectionGap(),
        CareCard(
          symbol: 'period',
          title: 'First period',
          lines: [
            if (firstPeriod == null)
              'Bleeding that stopped and then came back like a period may be '
                  'your first one. Feeding often delays it.'
            else
              'Recorded on ${DateFormat.yMMMd().format(firstPeriod)}. The '
                  'first few cycles can be uneven.',
          ],
          children: [
            if (firstPeriod == null) ...[
              const SizedBox(height: AppSpacing.md),
              OutlinedButton(
                key: const ValueKey('first-period'),
                onPressed: () => _firstPeriod(context, ref, since, today),
                child: const Text('My period is back'),
              ),
            ],
          ],
        ),
        const SectionGap(),
        CareCard(
          symbol: 'contraception',
          title: 'Contraception',
          lines: const [
            'You can get pregnant from 3 weeks after birth, even before a '
                'period and while breastfeeding.',
            'Ask which methods suit you now. It can depend on how you feed '
                'and your health.',
          ],
          children: [
            const SizedBox(height: AppSpacing.md),
            OutlinedButton(
              onPressed: () => context.push(AppRoutes.birthControl),
              child: const Text('Open birth control'),
            ),
          ],
        ),
        const SectionGap(),
        CareCard(
          symbol: 'breastfeeding',
          title: 'Feeding',
          children: [
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final type in FeedingType.values)
                  ItemPill(
                    label: type.label,
                    symbol: feedingSymbol(type),
                    tone: AppTone.peach,
                    exclusive: true,
                    selected: records.feeding == type,
                    onTap: () =>
                        trySave(context, () => notifier.setFeeding(type)),
                  ),
              ],
            ),
          ],
        ),
        const SectionGap(),
        AppointmentsSection(from: since),
        const SectionGap(),
        const SourceLinks(sources: sources),
        const SectionGap(),
        if (records.closed)
          OutlinedButton(
            onPressed: () => trySave(context, notifier.reopen),
            child: const Text('Show this on Home again'),
          )
        else
          OutlinedButton(
            onPressed: () async {
              final ok = await trySave(context, notifier.close);
              if (ok && context.mounted) {
                showAppToast(
                  context,
                  message:
                      'Home is back to your cycle. This page stays in '
                      'Settings, under After birth.',
                  kind: ToastKind.info,
                );
              }
            },
            child: const Text('Take this off Home'),
          ),
      ],
    );
  }

  Future<void> _addMood(
    BuildContext context,
    PostpartumRecordsNotifier notifier,
  ) async {
    final text = await askForText(
      context,
      title: 'How are you feeling?',
      hint: 'In your own words',
      help:
          'Only you can see this. If you ever think about harming yourself '
          'or your baby, please get help now.',
    );
    if (text == null || !context.mounted) return;
    await trySave(context, () => notifier.addMood(text));
  }

  Future<void> _addBleeding(
    BuildContext context,
    PostpartumRecordsNotifier notifier,
    BleedingAmount amount,
  ) async {
    final ok = await trySave(context, () => notifier.addBleeding(amount));
    if (ok && amount.needsCall && context.mounted) {
      await showAppSheet<void>(
        context: context,
        title: 'This may need a call',
        child: Builder(
          builder: (sheet) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Soaking a pad in an hour, clots larger than an egg, or '
                'feeling faint or your heart racing need help straight away.',
                style: careBody(sheet, size: 15),
              ),
              const SizedBox(height: AppSpacing.lg),
              PrimaryButton(
                label: 'When to get help',
                onPressed: () {
                  Navigator.of(sheet).pop();
                  openHelp(context);
                },
              ),
            ],
          ),
        ),
      );
    }
  }

  Future<void> _firstPeriod(
    BuildContext context,
    WidgetRef ref,
    DateTime since,
    DateTime today,
  ) async {
    final first = addCalendarDays(since, 1);
    final day = await showDatePicker(
      context: context,
      initialDate: today,
      firstDate: first.isAfter(today) ? today : first,
      lastDate: today,
      helpText: 'First day of your period',
    );
    if (day == null || !context.mounted) return;
    await trySave(
      context,
      () =>
          ref.read(cycleTrackerControllerProvider.notifier).logPeriodStart(day),
    );
  }
}

/// "3 days since the birth", "6 weeks since the birth".
String sinceBirthLabel(int days) {
  if (days <= 0) return 'Born today';
  if (days < 14) return '$days ${days == 1 ? 'day' : 'days'} since the birth';
  if (days < 7 * 16) return '${days ~/ 7} weeks since the birth';
  return '${days ~/ 30} months since the birth';
}

/// The picture of a way of feeding. "Both" has none of its own: either of
/// the two drawings would say only half of it.
String? feedingSymbol(FeedingType type) => switch (type) {
  FeedingType.breast => 'breastfeeding',
  FeedingType.formula => 'bottle_feeding',
  FeedingType.mixed => null,
  FeedingType.other => 'care_other',
};
