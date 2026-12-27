import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/calendar_day.dart';
import '../../../widgets/widgets.dart';
import '../application/partner_space_controller.dart';
import '../domain/shared_space.dart';
import '../domain/space_catalog.dart';
import '../partner_kit.dart';
import 'space_kit.dart';

/// "Today", "Tomorrow" or "Sat 14 March", with the year when it is another one.
String spaceDayText(DateTime day, DateTime today) =>
    switch (calendarDaysBetween(today, day)) {
      0 => 'Today',
      1 => 'Tomorrow',
      _ => DateFormat(
        day.year == today.year ? 'EEE d MMMM' : 'EEE d MMMM y',
      ).format(day),
    };

Future<DateTime?> _pickDay(
  BuildContext context,
  DateTime today, [
  DateTime? now,
]) => showDatePicker(
  context: context,
  initialDate: now ?? today,
  firstDate: today,
  lastDate: DateTime(today.year + 2, 12, 31),
  helpText: 'Which day?',
);

/// Ideas for two, each with a day or without. No place, no time.
class SpacePlansScreen extends ConsumerWidget {
  const SpacePlansScreen({super.key, required this.linkId, required this.who});
  final String linkId;
  final String who;

  Future<void> _remove(BuildContext context, WidgetRef ref, String id) async {
    final done = await doInSpace(
      context,
      () => ref.read(partnerSpaceActionsProvider(linkId)).removePlan(id),
    );
    if (done && context.mounted) {
      showAppToast(
        context,
        message: 'Gone from here, and from the other phone once it is open.',
        kind: ToastKind.info,
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    return SpacePage(
      linkId: linkId,
      title: 'Plans',
      bottomBar: (context, view) => GlassButton(
        key: const ValueKey('space-add-plan'),
        label: 'Add an idea',
        icon: AppIcons.plus,
        expand: true,
        onPressed: () => showAppSheet<void>(
          context: context,
          title: 'An idea for two',
          child: _AddPlan(linkId: linkId, lines: view.lines),
        ),
      ),
      builder: (context, view) => [
        if (view.plans.isEmpty) ...[
          const PictureHeader(
            scene: ArtScene.path,
            tone: AppTone.teal,
            height: 180,
          ),
          const SizedBox(height: AppSpacing.xl),
          const SpaceQuestionText('Nothing here yet'),
          const SizedBox(height: AppSpacing.xs),
        ] else
          for (final plan in view.plans) ...[
            _PlanCard(
              plan: plan,
              who: who,
              today: today,
              onAnswer: (a) => doInSpace(
                context,
                () => ref
                    .read(partnerSpaceActionsProvider(linkId))
                    .answerPlan(plan.id, a),
              ),
              onDay: () async {
                final day = await _pickDay(context, today, plan.day);
                if (day == null || !context.mounted) return;
                await doInSpace(
                  context,
                  () => ref
                      .read(partnerSpaceActionsProvider(linkId))
                      .movePlan(plan.id, day),
                );
              },
              onRemove: () => _remove(context, ref, plan.id),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
        const PartnerText.muted(
          'Just an idea and a day. Either of you can take it away, and no '
          'reminder is set on anybody’s phone.',
        ),
      ],
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.plan,
    required this.who,
    required this.today,
    required this.onAnswer,
    required this.onDay,
    required this.onRemove,
  });
  final PlanView plan;
  final String who;
  final DateTime today;
  final ValueChanged<PlanAnswer> onAnswer;
  final VoidCallback onDay;
  final VoidCallback onRemove;

  /// Only what was said. Nothing stands here for something that was not.
  String? get _said {
    if (plan.agreed) return 'Yes from both of you';
    if (plan.theirs != null) return '${startOf(who)}: ${plan.theirs!.label}';
    if (plan.fromThem) {
      return plan.ownIdea ? 'Another day, from $who' : '${startOf(who)}’s idea';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final said = _said;
    // Beside the picture large words would have a line each.
    final stacked = MediaQuery.textScalerOf(context).scale(16) / 16 > 1.4;
    final picture = AppSymbol(plan.symbol, size: 52);
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PartnerText(plan.title, size: 17, strong: true),
        PartnerText(
          plan.day == null ? 'Some day' : spaceDayText(plan.day!, today),
        ),
        if (said != null) PartnerText.muted(said),
      ],
    );
    final about = stacked
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              picture,
              const SizedBox(height: AppSpacing.sm),
              words,
            ],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              picture,
              const SizedBox(width: AppSpacing.md),
              Expanded(child: words),
            ],
          );
    return AppCard(
      key: ValueKey('space-plan-${plan.title}'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: MergeSemantics(child: about)),
              GlassIconButton(
                icon: AppIcons.close,
                size: 36,
                iconSize: 17,
                semanticLabel: 'Take ${plan.title} away',
                onTap: onRemove,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              // Whoever spoke last has said yes; the other answers.
              if (plan.fromThem)
                for (final a in PlanAnswer.values)
                  ItemPill(
                    key: ValueKey('space-plan-${a.name}'),
                    label: a.label,
                    semanticLabel: '${a.label}, to ${plan.title}',
                    icon: switch (a) {
                      PlanAnswer.yes => AppIcons.check,
                      PlanAnswer.another => AppIcons.calendarRepeat,
                      PlanAnswer.no => AppIcons.minus,
                    },
                    exclusive: true,
                    selected: plan.mine == a,
                    onTap: () => onAnswer(a),
                  ),
              if (!plan.fromThem || plan.mine == PlanAnswer.another)
                ItemPill(
                  key: const ValueKey('space-plan-day'),
                  label: plan.day == null ? 'Pick a day' : 'Change the day',
                  icon: AppIcons.calendar,
                  onTap: onDay,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AddPlan extends ConsumerStatefulWidget {
  const _AddPlan({required this.linkId, required this.lines});
  final String linkId;
  final bool lines;

  @override
  ConsumerState<_AddPlan> createState() => _AddPlanState();
}

class _AddPlanState extends ConsumerState<_AddPlan> {
  final _words = TextEditingController();
  String? _idea;
  DateTime? _day;

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  bool get _ready =>
      _idea != null && (_idea != ownPlanIdea || _words.text.trim().isNotEmpty);

  Future<void> _save() async {
    final done = await doInSpace(
      context,
      () => ref
          .read(partnerSpaceActionsProvider(widget.linkId))
          .addPlan(_idea!, words: _words.text, day: _day),
    );
    if (done && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            for (final MapEntry(key: id, value: idea) in planIdeas.entries)
              ItemPill(
                key: ValueKey('space-idea-$id'),
                label: idea.label,
                symbol: idea.symbol,
                exclusive: true,
                selected: _idea == id,
                onTap: () => setState(() => _idea = id),
              ),
            if (widget.lines)
              ItemPill(
                key: const ValueKey('space-idea-$ownPlanIdea'),
                label: 'In your own words',
                symbol: ownPlanSymbol,
                exclusive: true,
                selected: _idea == ownPlanIdea,
                onTap: () => setState(() => _idea = ownPlanIdea),
              ),
          ],
        ),
        if (_idea == ownPlanIdea) ...[
          const SizedBox(height: AppSpacing.md),
          SpaceLineField(
            key: const ValueKey('space-plan-words'),
            controller: _words,
            label: 'What is it?',
            limit: SpaceLimits.planWords,
            onChanged: (_) => setState(() {}),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: ListRow(
                key: const ValueKey('space-new-day'),
                icon: AppIcons.calendar,
                title: _day == null ? 'Pick a day' : spaceDayText(_day!, today),
                subtitle: _day == null ? 'Or leave it open' : null,
                showDivider: false,
                onTap: () async {
                  final day = await _pickDay(context, today, _day);
                  if (day != null && mounted) setState(() => _day = day);
                },
              ),
            ),
            if (_day != null)
              GlassIconButton(
                icon: AppIcons.close,
                size: 36,
                iconSize: 17,
                semanticLabel: 'Take the day away',
                onTap: () => setState(() => _day = null),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        GlassButton(
          key: const ValueKey('space-save-plan'),
          label: 'Add',
          expand: true,
          onPressed: _ready ? _save : null,
        ),
      ],
    );
  }
}
