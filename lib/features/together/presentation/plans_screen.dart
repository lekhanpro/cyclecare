import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/calendar_day.dart';
import '../../../widgets/widgets.dart';
import '../application/together_controller.dart';
import '../domain/together_records.dart';
import 'together_kit.dart';

/// "Sat 14 March", with the year when it is not the next one of its name.
String planDayText(DateTime day, DateTime today) {
  final days = calendarDaysBetween(today, day);
  return DateFormat(
    days >= 0 && days < 330 ? 'EEE d MMMM' : 'EEE d MMMM y',
  ).format(day);
}

/// "Sat 14 March, in 12 days".
String planLine(SharedPlan plan, DateTime today) {
  final day = plan.nextFrom(today);
  if (day == null) return 'No day yet';
  return [
    planDayText(day, today),
    if (!plan.isPast(today)) daysUntilText(day, today),
    if (plan.yearly) 'every year',
  ].join(', ');
}

/// Pictures to choose from for a plan or a day.
const List<(String, String)> planPictures = [
  ('party_popper', 'Party'),
  ('cake', 'Cake'),
  ('suitcase', 'Trip'),
  ('ticket', 'Ticket'),
  ('noodles', 'Food out'),
  ('picnic', 'Picnic'),
  ('beach', 'Beach'),
  ('mountain', 'Mountains'),
  ('guitar', 'Music'),
  ('flowers', 'Flowers'),
  ('sunshine', 'Sun'),
  ('snowflake', 'Winter'),
  ('film', 'Film'),
  ('candle', 'Quiet evening'),
  ('keepsake_box', 'Something to remember'),
];

/// Ideas and days they typed. Each can be taken away at once.
class PlansScreen extends ConsumerWidget {
  const PlansScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final records =
        ref.watch(togetherProvider).valueOrNull ?? const TogetherRecords();
    final today = ref.watch(todayProvider);
    final ahead = records.comingUp(today);
    final been = records.been(today);
    final controller = ref.read(togetherProvider.notifier);

    Future<void> remove(String message, Future<void> Function() change) async {
      if (await saveTogether(context, change) && context.mounted) {
        showUndoToast(
          context,
          message: message,
          onUndo: () => controller.restore(records),
        );
      }
    }

    ThingRow row(SharedPlan plan) => ThingRow(
      key: ValueKey('together-plan-${plan.id}'),
      title: plan.name,
      symbol: plan.symbol,
      line: planLine(plan, today),
      onTap: () => editPlan(context, plan),
      onRemove: () => remove('Removed', () => controller.removePlan(plan.id)),
    );

    return GlassPageScaffold(
      title: 'Our plans',
      bottomBar: GlassButton(
        key: const ValueKey('together-add-plan'),
        label: 'Add a plan or a day',
        icon: AppIcons.plus,
        expand: true,
        onPressed: () => editPlan(context),
      ),
      children: [
        if (records.plans.isEmpty) ...[
          const PictureHeader(
            scene: ArtScene.dayMarked,
            tone: AppTone.teal,
            height: 180,
          ),
          const SizedBox(height: AppSpacing.xl),
          Text(
            'Nothing here yet.',
            style: AppTextStyles.title2.copyWith(color: context.inkColor),
          ),
          const SizedBox(height: AppSpacing.xs),
          const SmallPrint(
            'A walk you keep meaning to take, a visit, a day you like to mark. '
            'Just a name, and a day if it has one.',
          ),
          const SectionGap(large: true),
        ],
        if (ahead.isNotEmpty) ...[
          GlassGroup(
            title: 'Coming up',
            children: [for (final p in ahead) row(p)],
          ),
          const SectionGap(large: true),
        ],
        if (records.ideas.isNotEmpty) ...[
          GlassGroup(
            title: 'One of these days',
            children: [for (final p in records.ideas) row(p)],
          ),
          const SectionGap(large: true),
        ],
        if (been.isNotEmpty) ...[
          GlassGroup(title: 'Been', children: [for (final p in been) row(p)]),
          const SectionGap(large: true),
        ],
        GlassGroup(
          title: 'Together since',
          children: [
            ThingRow(
              key: const ValueKey('together-since'),
              symbol: 'both_of_them',
              title: records.since == null
                  ? 'Add the day'
                  : lengthSince(records.since!, today),
              line: records.since == null
                  ? 'Only if you want to. Nothing asks for it.'
                  : 'Since ${DateFormat('d MMMM y').format(records.since!)}',
              onTap: () => _pickSince(context, ref, records.since, today),
              onRemove: records.since == null
                  ? null
                  : () => remove('Removed', () => controller.setSince(null)),
              removeLabel: 'Remove the day',
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        const SmallPrint('Kept on this phone only. No reminder is set.'),
      ],
    );
  }

  Future<void> _pickSince(
    BuildContext context,
    WidgetRef ref,
    DateTime? now,
    DateTime today,
  ) async {
    final day = await showDatePicker(
      context: context,
      initialDate: now ?? today,
      firstDate: DateTime(today.year - 80),
      lastDate: today,
      helpText: 'Together since',
    );
    if (day == null || !context.mounted) return;
    await saveTogether(
      context,
      () => ref.read(togetherProvider.notifier).setSince(day),
    );
  }
}

/// Opens the sheet for a new plan, or for [plan].
Future<void> editPlan(BuildContext context, [SharedPlan? plan]) =>
    showAppSheet<void>(
      context: context,
      title: plan == null ? 'A plan or a day' : 'Change it',
      child: _EditPlan(plan: plan),
    );

class _EditPlan extends ConsumerStatefulWidget {
  const _EditPlan({this.plan});
  final SharedPlan? plan;

  @override
  ConsumerState<_EditPlan> createState() => _EditPlanState();
}

class _EditPlanState extends ConsumerState<_EditPlan> {
  late final _name = TextEditingController(text: widget.plan?.name);
  late String _symbol = widget.plan?.symbol ?? planPictures.first.$1;
  late DateTime? _day = widget.plan?.day;
  late bool _yearly = widget.plan?.yearly ?? false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final today = ref.read(todayProvider);
    final first = DateTime(today.year - 80);
    final day = await showDatePicker(
      context: context,
      initialDate: _day ?? addCalendarDays(today, 7),
      firstDate: first,
      lastDate: DateTime(today.year + 10, 12, 31),
      helpText: 'Which day?',
    );
    if (day != null && mounted) setState(() => _day = day);
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) return;
    final saved = await saveTogether(
      context,
      () => ref
          .read(togetherProvider.notifier)
          .savePlan(
            id: widget.plan?.id,
            name: _name.text,
            symbol: _symbol,
            day: _day,
            yearly: _yearly,
          ),
    );
    if (saved && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    // A picture that came from an idea stays among the choices.
    final pictures = [
      if (planPictures.every((p) => p.$1 != _symbol) && AppSymbol.has(_symbol))
        (_symbol, 'The one it has'),
      ...planPictures,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LineField(
          controller: _name,
          label: 'What is it?',
          limit: planNameLimit,
          autofocus: widget.plan == null,
        ),
        const SizedBox(height: AppSpacing.lg),
        LayoutBuilder(
          builder: (context, box) {
            final across = (box.maxWidth / 66).floor().clamp(3, 8);
            return Wrap(
              runSpacing: AppSpacing.sm,
              children: [
                for (final (symbol, name) in pictures)
                  SizedBox(
                    width: (box.maxWidth / across).floorToDouble(),
                    child: Center(
                      child: _PictureDot(
                        symbol: symbol,
                        name: name,
                        selected: symbol == _symbol,
                        onTap: () => setState(() => _symbol = symbol),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: ListRow(
                key: const ValueKey('together-plan-day'),
                icon: AppIcons.calendar,
                title: _day == null ? 'Pick a day' : planDayText(_day!, today),
                subtitle: _day == null
                    ? 'Or leave it open for now'
                    : !_yearly && _day!.isBefore(today)
                    ? null
                    : daysUntilText(
                        SharedPlan(
                          id: '',
                          name: '',
                          symbol: '',
                          day: _day,
                          yearly: _yearly,
                        ).nextFrom(today)!,
                        today,
                      ),
                showDivider: false,
                onTap: _pick,
              ),
            ),
            if (_day != null)
              GlassIconButton(
                icon: AppIcons.close,
                size: 36,
                iconSize: 17,
                semanticLabel: 'Take the day away',
                onTap: () => setState(() {
                  _day = null;
                  _yearly = false;
                }),
              ),
          ],
        ),
        SwitchRow(
          title: 'Every year',
          description: _day == null ? 'Once it has a day' : null,
          value: _yearly,
          onChanged: _day == null ? null : (v) => setState(() => _yearly = v),
        ),
        const SizedBox(height: AppSpacing.lg),
        ListenableBuilder(
          listenable: _name,
          builder: (context, _) => GlassButton(
            key: const ValueKey('together-save-plan'),
            label: 'Save',
            expand: true,
            onPressed: _name.text.trim().isEmpty ? null : _save,
          ),
        ),
      ],
    );
  }
}

/// One picture to choose, with a ring once it is chosen.
class _PictureDot extends StatelessWidget {
  const _PictureDot({
    required this.symbol,
    required this.name,
    required this.selected,
    required this.onTap,
  });

  final String symbol;
  final String name;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SpringPressable(
    onTap: onTap,
    selected: selected,
    inMutuallyExclusiveGroup: true,
    semanticLabel: name,
    excludeChildSemantics: true,
    growth: 4,
    borderRadius: BorderRadius.circular(AppRadii.pill),
    child: Container(
      width: 60,
      height: 60,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? context.accent.border : Colors.transparent,
          width: 2.5,
        ),
      ),
      child: AppSymbol(symbol, size: 50),
    ),
  );
}
