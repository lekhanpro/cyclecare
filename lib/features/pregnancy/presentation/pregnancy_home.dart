import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/calendar_day.dart';
import '../../../widgets/widgets.dart';
import '../../journal/domain/record_symbols.dart';
import '../../journal/presentation/symbol_fact.dart';
import '../../stages/application/movement_diary_controller.dart';
import '../../stages/stage_routes.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../../tracking/application/log_preferences_controller.dart';
import '../../tracking/domain/logging_catalog_groups.dart';
import '../application/movement_controller.dart';
import '../domain/pregnancy_lists.dart';
import '../domain/pregnancy_state.dart';
import '../domain/week_object.dart';
import '../pregnancy_content.dart';
import 'appointments_section.dart';
import 'care_widgets.dart';
import 'dating_sheet.dart';
import 'end_pregnancy_sheet.dart';
import 'help_screen.dart';
import 'pregnancy_lists_view.dart';
import 'week_guide.dart';
import 'week_object_art.dart';

export 'help_screen.dart' show openHelp;

/// The pregnancy Home: where you are, when to get help, this week, what is
/// coming up, and the lists.
class PregnancyHome extends ConsumerWidget {
  const PregnancyHome({super.key, required this.pregnancy, this.afterHero});

  final PregnancyState pregnancy;

  /// Shown under the first cards.
  final Widget? afterHero;

  bool get _nearBirth => pregnancy.weeksPregnant >= 36;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _WhereYouAre(pregnancy: pregnancy),
      const SizedBox(height: AppSpacing.md),
      // Within reach when it is needed, not at the end of a long page.
      if (_nearBirth) ...[
        GlassButton(
          key: const ValueKey('open-contraction-timer'),
          label: 'Contraction timer',
          icon: AppIcons.timer,
          expand: true,
          onPressed: () => context.push(AppRoutes.contractions),
        ),
        const SizedBox(height: AppSpacing.md),
      ],
      HelpCard(onTap: () => openHelp(context)),
      if (afterHero != null) ...[const SectionGap(), afterHero!],
      const SectionGap(),
      WeekGuide(currentWeek: pregnancy.weeksPregnant),
      if (pregnancy.showsMovement) ...[
        const SectionGap(),
        MovementCard(pregnancy: pregnancy),
      ],
      const SectionGap(),
      AppointmentsSection(
        from: pregnancy.gestationStart,
        week: pregnancy.weeksPregnant,
      ),
      const SizedBox(height: AppSpacing.md),
      GlassGroup(
        dividerInset: 72,
        padding: EdgeInsets.zero,
        children: [
          ListRow(
            key: const ValueKey('open-pregnancy-checklist'),
            symbol: 'checklist',
            title: 'Checklist and questions',
            subtitle: 'What each appointment is for, and what to ask',
            showDivider: false,
            showChevron: true,
            onTap: () => context.push(StageRoutes.pregnancyChecklist),
          ),
          ListRow(
            key: const ValueKey('open-pregnancy-foods'),
            symbol: 'foods_to_avoid',
            title: 'Foods to be careful with',
            subtitle: 'Look one up before you eat it',
            showDivider: false,
            showChevron: true,
            onTap: () => context.push(StageRoutes.pregnancyFoods),
          ),
        ],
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
            leading: const AppSymbol('hospital_bag', size: 44),
            title: 'Hospital bag',
            subtitle: 'For you, the baby and your partner',
            showDivider: false,
            showChevron: true,
            onTap: () => _open(context, const HospitalBagScreen()),
          ),
          ListRow(
            leading: const AppSymbol('birth_plan', size: 44),
            title: 'Birth preferences',
            subtitle: 'In your own words, to copy or show',
            showDivider: false,
            showChevron: true,
            onTap: () => _open(context, const BirthPreferencesScreen()),
          ),
          if (!_nearBirth)
            ListRow(
              key: const ValueKey('open-contraction-timer'),
              leading: const AppSymbol('contraction_timer', size: 44),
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
            showChevron: true,
            onTap: () => openPregnancyDates(context, ref),
          ),
          ListRow(
            key: const ValueKey('stop-pregnancy'),
            icon: AppIcons.pauseCircle,
            title: 'Stop pregnancy tracking',
            subtitle: 'My baby is here, it has ended, or a mistake',
            showDivider: false,
            showChevron: true,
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
    final roomy = MediaQuery.textScalerOf(context).scale(10) <= 13;
    final label = Text(
      '${PregnancyContent.trimesterLabel(pregnancy.trimester)} trimester',
      style: careBody(context, size: 13),
    );
    final weeks = Semantics(
      header: true,
      child: Text(
        pregnancy.gestationLabel,
        style: AppTextStyles.heading(
          fontSize: 28,
          height: 1.15,
        ).copyWith(color: context.inkColor),
      ),
    );
    return AppCard(
      emphasis: CardEmphasis.floating,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    label,
                    const SizedBox(height: AppSpacing.xs),
                    // One line beside the picture; as many as it needs without.
                    if (size != null && roomy)
                      FittedBox(fit: BoxFit.scaleDown, child: weeks)
                    else
                      weeks,
                    if (size != null) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'About ${size.lengthLabel} '
                        '${size.measuredLabel}.',
                        style: careBody(context),
                      ),
                    ],
                  ],
                ),
              ),
              if (size != null && roomy) ...[
                const SizedBox(width: AppSpacing.md),
                _SizeDisc(size: size),
              ],
            ],
          ),
          if (due != null) ...[
            const SizedBox(height: AppSpacing.lg),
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
              '${pregnancy.dueLabel}\n'
              'Estimated due date ${DateFormat.yMMMd().format(due)}',
              style: careBody(context),
            ),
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

/// This week's picture, small. The words beside it say the length.
class _SizeDisc extends StatelessWidget {
  const _SizeDisc({required this.size});

  final PregnancySize size;

  @override
  Widget build(BuildContext context) {
    final roles = AppTone.peach.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: roles.wash,
        ),
      ),
      child: SizedBox.square(
        dimension: 84,
        child: Center(
          child: SizedBox(
            width: 60,
            child: WeekObjectArt(
              object: WeekObject.of(size),
              ink: roles.ink,
              measure: false,
            ),
          ),
        ),
      ),
    );
  }
}

/// Movement in words, from 16 weeks. No count, no target, no praise.
///
/// When to call comes first, then the diary, which is the one place to write.
/// Notes made here before there was a diary stay to be read.
class MovementCard extends ConsumerWidget {
  const MovementCard({super.key, required this.pregnancy});

  final PregnancyState pregnancy;

  /// Notes on the card itself. The rest have their own page.
  static const _shown = 3;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final start = pregnancy.gestationStart;
    final notes = _notesSince(ref, start);
    final early = pregnancy.weeksPregnant < 24;
    return CareCard(
      symbol: 'baby_kicks',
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
          onPressed: () => openHelp(context),
        ),
        if (ref.watch(movementDiaryAvailableProvider)) ...[
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton(
            key: const ValueKey('open-movement-diary'),
            onPressed: () => context.push(StageRoutes.babyMovements),
            child: const Text(
              'Open the movements diary',
              textAlign: TextAlign.center,
            ),
          ),
        ],
        if (notes.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          Text('Earlier notes', style: careTitle(context, size: 15)),
          for (final note in notes.take(_shown)) _MovementNoteRow(note),
          if (notes.length > _shown)
            ListRow(
              title: 'All ${notes.length} earlier notes',
              showDivider: false,
              showChevron: true,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => EarlierMovementNotesScreen(from: start),
                ),
              ),
            ),
        ],
      ],
    );
  }
}

/// Every note kept before the diary, newest first. Rows are built as they
/// scroll in.
class EarlierMovementNotesScreen extends ConsumerWidget {
  const EarlierMovementNotesScreen({super.key, this.from});

  /// Leaves out notes from an earlier pregnancy.
  final DateTime? from;

  @override
  Widget build(BuildContext context, WidgetRef ref) => GlassPageScaffold(
    title: 'Earlier notes',
    children: [
      for (final note in _notesSince(ref, from)) _MovementNoteRow(note),
    ],
  );
}

List<MovementNote> _notesSince(WidgetRef ref, DateTime? from) => [
  for (final n
      in ref.watch(movementNotesProvider).valueOrNull ?? const <MovementNote>[])
    if (from == null || !n.at.isBefore(from)) n,
];

class _MovementNoteRow extends ConsumerWidget {
  const _MovementNoteRow(this.note);

  final MovementNote note;

  @override
  Widget build(BuildContext context, WidgetRef ref) => NoteRow(
    when: DateFormat.MMMd().add_jm().format(note.at),
    text: note.text,
    onRemove: note.id == 'kicks'
        ? null
        : () => trySave(
            context,
            () => ref.read(movementNotesProvider.notifier).remove(note.id),
          ),
  );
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
    final hidePrivate = ref.watch(logPrivacyProvider);
    for (final log in logs) {
      if (calendarDaysBetween(log.date, today) >= 7) continue;
      // The person's own tags are private: left out while that is hidden.
      final shown = visibleLog(log, hidePrivate: hidePrivate);
      for (final String symptom in shown.symptoms) {
        counts[symptom] = (counts[symptom] ?? 0) + 1;
      }
    }
    final common = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final weights = logs.where((l) => l.weightKg != null).toList();
    String kg(double value) => '${value.toStringAsFixed(1)} kg';
    final weight = weights.firstOrNull;
    final first = weights.lastOrNull;
    return CareCard(
      title: 'How you are doing',
      lines: [
        if (common.isEmpty)
          'No symptoms logged in the last 7 days.'
        else
          'In the last 7 days',
      ],
      children: [
        if (common.isNotEmpty || weight != null)
          const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.lg,
          runSpacing: AppSpacing.md,
          children: [
            for (final MapEntry(:key, :value) in common.take(4))
              SymbolFact(
                symbol: symptomSymbol(key),
                label: key,
                detail: '$value\u00a0${value == 1 ? 'day' : 'days'}',
              ),
            if (weight != null)
              SymbolFact(
                symbol: 'weight',
                label: kg(weight.weightKg!),
                detail:
                    '${DateFormat.MMMd().format(weight.date)}'
                    '${weights.length == 1 ? '' : ', first ${kg(first!.weightKg!)}'}',
              ),
          ],
        ),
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
