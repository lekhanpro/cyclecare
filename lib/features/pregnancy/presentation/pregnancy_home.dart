import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/router/app_router.dart';
import '../../../core/services/haptics.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/calendar_day.dart';
import '../../../widgets/widgets.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../application/movement_controller.dart';
import '../domain/pregnancy_lists.dart';
import '../domain/pregnancy_state.dart';
import '../pregnancy_content.dart';
import 'appointments_section.dart';
import 'care_widgets.dart';
import 'dating_sheet.dart';
import 'end_pregnancy_sheet.dart';
import 'help_screen.dart';
import 'pregnancy_lists_view.dart';

/// Opens "When to get help" for the person's current situation.
void openHelp(BuildContext context) => Navigator.of(
  context,
).push(MaterialPageRoute<void>(builder: (_) => const PregnancyHelpScreen()));

/// The pregnancy Home: where you are, when to get help, this week, what is
/// coming up, and the lists.
class PregnancyHome extends ConsumerWidget {
  const PregnancyHome({super.key, required this.pregnancy, this.afterHero});

  final PregnancyState pregnancy;

  /// Shown under the first cards.
  final Widget? afterHero;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _WhereYouAre(pregnancy: pregnancy),
      const SizedBox(height: AppSpacing.md),
      HelpCard(onTap: () => openHelp(context)),
      if (afterHero != null) ...[const SectionGap(), afterHero!],
      const SectionGap(),
      _WeekSection(pregnancy: pregnancy),
      if (pregnancy.showsMovement) ...[
        const SectionGap(),
        MovementCard(pregnancy: pregnancy),
      ],
      const SectionGap(),
      AppointmentsSection(
        from: pregnancy.gestationStart,
        week: pregnancy.weeksPregnant,
      ),
      const SectionGap(),
      _DailyLogCard(pregnancy: pregnancy),
      const SectionGap(),
      TodoSection(trimester: pregnancy.trimester),
      const SectionGap(),
      GlassGroup(
        title: 'Getting ready',
        dividerInset: 72,
        padding: EdgeInsets.zero,
        children: [
          ListRow(
            icon: AppIcons.inventory,
            title: 'Hospital bag',
            subtitle: 'For you, the baby and your partner',
            showDivider: false,
            showChevron: true,
            onTap: () => _open(context, const HospitalBagScreen()),
          ),
          ListRow(
            icon: AppIcons.notes,
            title: 'Birth preferences',
            subtitle: 'In your own words, to copy or show',
            showDivider: false,
            showChevron: true,
            onTap: () => _open(context, const BirthPreferencesScreen()),
          ),
          ListRow(
            key: const ValueKey('open-contraction-timer'),
            icon: AppIcons.timer,
            title: 'Contraction timer',
            subtitle: 'Timings to share with your care team',
            showDivider: false,
            showChevron: true,
            onTap: () => context.push(AppRoutes.contractions),
          ),
        ],
      ),
      const SectionGap(),
      GlassGroup(
        title: 'Your pregnancy',
        dividerInset: 72,
        padding: EdgeInsets.zero,
        children: [
          ListRow(
            key: const ValueKey('edit-pregnancy-dates'),
            icon: AppIcons.calendar,
            title: 'Change your dates',
            subtitle: pregnancy.dating == null
                ? 'From your due date'
                : 'From ${pregnancy.dating!.label.toLowerCase()}',
            showDivider: false,
            onTap: () => openPregnancyDates(context, ref),
          ),
          ListRow(
            key: const ValueKey('stop-pregnancy'),
            icon: AppIcons.pauseCircle,
            title: 'Stop pregnancy tracking',
            subtitle: 'My baby is here, it has ended, or a mistake',
            showDivider: false,
            onTap: () => openEndPregnancy(context),
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.lg),
      Text(
        'General information, not medical advice. Your midwife or doctor '
        'knows your pregnancy best.',
        style: careBody(context, size: 13),
      ),
    ],
  );

  static void _open(BuildContext context, Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
}

class _WhereYouAre extends StatelessWidget {
  const _WhereYouAre({required this.pregnancy});

  final PregnancyState pregnancy;

  @override
  Widget build(BuildContext context) {
    final due = pregnancy.dueDate;
    final size = PregnancyContent.sizeFor(pregnancy.weeksPregnant);
    return AppCard(
      emphasis: CardEmphasis.floating,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${PregnancyContent.trimesterLabel(pregnancy.trimester)} trimester',
            style: careBody(context, size: 13),
          ),
          const SizedBox(height: AppSpacing.xs),
          Semantics(
            header: true,
            child: Text(
              pregnancy.gestationLabel,
              style: AppTextStyles.heading(
                fontSize: 30,
                height: 1.15,
              ).copyWith(color: context.inkColor),
            ),
          ),
          if (due != null) ...[
            const SizedBox(height: AppSpacing.md),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadii.pill),
              child: LinearProgressIndicator(
                value: pregnancy.progress,
                minHeight: 6,
                backgroundColor: context.lineColor,
                color: context.accent.fill,
                semanticsLabel: 'Pregnancy progress',
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              '${pregnancy.dueLabel}. Estimated due date '
              '${DateFormat.yMMMd().format(due)}.',
              style: careBody(context),
            ),
          ],
          if (size != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(_sizeLine(size), style: careBody(context)),
          ],
          if (pregnancy.isBeyondRange) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              'Your due date was more than two weeks ago. You can update your '
              'dates or tell CycleCare your baby is here.',
              style: careBody(context).copyWith(color: context.inkColor),
            ),
            const SizedBox(height: AppSpacing.md),
            OutlinedButton(
              onPressed: () => openEndPregnancy(context),
              child: const Text('Update'),
            ),
          ],
        ],
      ),
    );
  }
}

String _sizeLine(PregnancySize size) {
  final weight = size.weightLabel;
  return 'Baby is about ${size.lengthLabel} ${size.measuredLabel}'
      '${weight == null ? '' : ', often $weight'}.';
}

class _WeekSection extends StatefulWidget {
  const _WeekSection({required this.pregnancy});

  final PregnancyState pregnancy;

  @override
  State<_WeekSection> createState() => _WeekSectionState();
}

class _WeekSectionState extends State<_WeekSection> {
  /// Null follows the current week.
  int? _selected;

  int get _current => widget.pregnancy.weeksPregnant.clamp(
    PregnancyContent.minWeek,
    PregnancyContent.maxWeek,
  );

  void _step(int by) {
    Haptics.selection();
    final next = ((_selected ?? _current) + by).clamp(
      PregnancyContent.minWeek,
      PregnancyContent.maxWeek,
    );
    setState(() => _selected = next == _current ? null : next);
  }

  @override
  Widget build(BuildContext context) {
    final week = _selected ?? _current;
    final entry = PregnancyContent.forWeek(week);
    final size = PregnancyContent.sizeFor(week);
    final early = widget.pregnancy.weeksPregnant < PregnancyContent.minWeek;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: week == _current && !early ? 'This week' : 'Week $week',
          subtitle: early && week == _current
              ? 'Weekly guides start at week 4'
              : null,
          actionLabel: _selected == null ? null : 'Back to now',
          onAction: _selected == null
              ? null
              : () => setState(() => _selected = null),
        ),
        AppCard(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.sm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ExpansionTile(
                key: ValueKey('pregnancy-week-$week'),
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(bottom: AppSpacing.md),
                title: Text('Week $week guide', style: careTitle(context)),
                subtitle: Text(
                  'Your baby, your body, and when to call',
                  style: careBody(context, size: 13),
                ),
                children: [
                  _Block(
                    title: 'Your baby',
                    body: entry.babyUpdate,
                    note: size == null
                        ? null
                        : size.weightLabel == null
                        ? 'About ${size.lengthLabel} ${size.measuredLabel}.'
                        : 'About ${size.lengthLabel} ${size.measuredLabel}. '
                              'Most weigh ${size.weightLabel}.',
                  ),
                  _Block(title: 'Your body', body: entry.bodyUpdate),
                  _Block(title: 'Worth knowing', body: entry.tip),
                  if (entry.callNote != null)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.md),
                      child: InfoBanner(
                        icon: AppIcons.medicalInfo,
                        tone: AppColors.warning,
                        title: 'When this needs a call',
                        message: entry.callNote!,
                        actionLabel: 'When to get help',
                        onAction: () => openHelp(context),
                      ),
                    ),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton(
                      style: careLinkStyle,
                      onPressed: () => showAppSheet<void>(
                        context: context,
                        title: 'Where this comes from',
                        child: const Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Weights are the 10th to 90th percentile. Your '
                              'baby can be outside them and be well. Your '
                              'care team measures growth over time.',
                            ),
                            SizedBox(height: AppSpacing.lg),
                            SourceLinks(sources: PregnancyContent.sources),
                          ],
                        ),
                      ),
                      child: const Text('Sources'),
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  IconButton(
                    tooltip: 'Previous week',
                    onPressed: week > PregnancyContent.minWeek
                        ? () => _step(-1)
                        : null,
                    icon: const Icon(AppIcons.back, size: 18),
                  ),
                  Expanded(
                    child: Text(
                      'Browse weeks',
                      textAlign: TextAlign.center,
                      style: careBody(context, size: 13),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Next week',
                    onPressed: week < PregnancyContent.maxWeek
                        ? () => _step(1)
                        : null,
                    icon: const Icon(AppIcons.forward, size: 18),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({required this.title, required this.body, this.note});

  final String title;
  final String body;
  final String? note;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.md),
    child: SizedBox(
      width: double.infinity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: careTitle(context, size: 14)),
          const SizedBox(height: AppSpacing.xs),
          Text(body, style: careBody(context)),
          if (note != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Text(note!, style: careBody(context)),
            ),
        ],
      ),
    ),
  );
}

/// Movement in words, from 16 weeks. No count, no target, no praise.
class MovementCard extends ConsumerWidget {
  const MovementCard({super.key, required this.pregnancy});

  final PregnancyState pregnancy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final start = pregnancy.gestationStart;
    final notes = [
      for (final n
          in ref.watch(movementNotesProvider).valueOrNull ??
              const <MovementNote>[])
        if (start == null || !n.at.isBefore(start)) n,
    ];
    final early = pregnancy.weeksPregnant < 24;
    return CareCard(
      title: 'Your baby’s movements',
      lines: [
        if (early)
          'Most people first feel movement between 16 and 24 weeks. If you '
              'have felt nothing by 24 weeks, tell your midwife.'
        else
          'There is no set number that is normal. What matters is your '
              'baby’s own pattern.',
        if (!early)
          'If you feel less than usual, or the pattern changes, call your '
              'maternity unit straight away. Do not wait until tomorrow.',
      ],
      children: [
        const SizedBox(height: AppSpacing.lg),
        PrimaryButton(
          key: const ValueKey('movement-different'),
          label: early ? 'I am worried' : 'Movement feels different',
          icon: AppIcons.bellRing,
          onPressed: () => openHelp(context),
        ),
        const SizedBox(height: AppSpacing.sm),
        OutlinedButton(
          onPressed: () => _add(context, ref),
          child: const Text('Add a note'),
        ),
        for (final note in notes.take(3))
          NoteRow(
            when: DateFormat.MMMd().add_jm().format(note.at),
            text: note.text,
            onRemove: note.id == 'kicks'
                ? null
                : () => trySave(
                    context,
                    () => ref
                        .read(movementNotesProvider.notifier)
                        .remove(note.id),
                  ),
          ),
      ],
    );
  }

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final text = await askForText(
      context,
      title: 'Movement note',
      hint: 'Often busy after dinner',
      help:
          'What is usual for your baby. If today feels different, call '
          'first and write later.',
    );
    if (text == null || !context.mounted) return;
    await trySave(
      context,
      () => ref.read(movementNotesProvider.notifier).add(text),
    );
  }
}

/// Symptoms and weight come from the daily log, so there is one record.
class _DailyLogCard extends ConsumerWidget {
  const _DailyLogCard({required this.pregnancy});

  final PregnancyState pregnancy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tracker = ref.watch(cycleTrackerControllerProvider).valueOrNull;
    final start = pregnancy.gestationStart;
    final today = pregnancy.today;
    final logs = [
      for (final l in tracker?.logs ?? const [])
        if (start != null &&
            !calendarDay(l.date).isBefore(start) &&
            !calendarDay(l.date).isAfter(today))
          l,
    ]..sort((a, b) => b.date.compareTo(a.date));
    final counts = <String, int>{};
    for (final log in logs) {
      if (calendarDaysBetween(log.date, today) >= 7) continue;
      for (final String symptom in log.symptoms) {
        counts[symptom] = (counts[symptom] ?? 0) + 1;
      }
    }
    final common = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final weights = logs.where((l) => l.weightKg != null).toList();
    String kg(double value) => '${value.toStringAsFixed(1)} kg';
    return CareCard(
      title: 'How you are doing',
      lines: [
        common.isEmpty
            ? 'No symptoms logged in the last 7 days.'
            : 'Last 7 days: ${common.take(4).map((e) => '${e.key} (${e.value} ${e.value == 1 ? 'day' : 'days'})').join(', ')}.',
        if (weights.isNotEmpty)
          weights.length == 1
              ? 'Weight: ${kg(weights.first.weightKg!)} on '
                    '${DateFormat.MMMd().format(weights.first.date)}.'
              : 'Weight: ${kg(weights.first.weightKg!)} on '
                    '${DateFormat.MMMd().format(weights.first.date)}. First '
                    'in this pregnancy: ${kg(weights.last.weightKg!)}.',
      ],
      children: [
        const SizedBox(height: AppSpacing.lg),
        OutlinedButton.icon(
          onPressed: () => openTodayLog(context, ref),
          icon: const Icon(AppIcons.plus, size: 18),
          label: const Text('Log symptoms or weight'),
        ),
      ],
    );
  }
}

/// This trimester's suggestions, with the others one tap away.
class TodoSection extends StatefulWidget {
  const TodoSection({super.key, required this.trimester});

  final int trimester;

  @override
  State<TodoSection> createState() => _TodoSectionState();
}

class _TodoSectionState extends State<TodoSection> {
  int? _shown;

  @override
  Widget build(BuildContext context) {
    final shown = _shown ?? widget.trimester;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'To do'),
        SegmentedSelector<int>(
          segments: const {1: '1st', 2: '2nd', 3: '3rd'},
          value: shown,
          onChanged: (value) => setState(() => _shown = value),
        ),
        const SizedBox(height: AppSpacing.sm),
        ChecklistCard(
          kind: PregnancyListKind.todo,
          suggestions: [
            for (final item in pregnancyTodos)
              if (item.trimester == shown) item,
          ],
        ),
      ],
    );
  }
}
