import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../pregnancy/application/pregnancy_controller.dart';
import '../../pregnancy/application/pregnancy_lists_controller.dart';
import '../../pregnancy/presentation/care_widgets.dart';
import '../application/movement_diary_controller.dart';
import '../domain/movement_diary.dart';
import 'stage_widgets.dart';

/// Baby movements diary. The NHS advice comes before anything else, the
/// button is the only thing to press, and nothing is counted.
class BabyMovementsScreen extends ConsumerWidget {
  const BabyMovementsScreen({super.key});

  static const title = 'Baby movements';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Gone at once when a pregnancy ends, whatever the reason.
    if (!ref.watch(movementDiaryAvailableProvider)) {
      return const StageUnavailable(title: title);
    }
    final pregnancy = ref.watch(pregnancyProvider).valueOrNull!;
    final sessions = ref.watch(currentMovementSessionsProvider);
    final today = ref.watch(todayProvider);
    final now = ref.watch(clockProvider)();
    final pattern = MovementRules.pattern(sessions, today);
    final callNow = MovementRules.callNowFor(sessions, now);
    final phone =
        ref.watch(pregnancyListsProvider).valueOrNull?.maternityPhone ?? '';

    return GlassPageScaffold(
      title: title,
      children: [
        _Advice(phone: phone, raised: callNow),
        const SectionGap(),
        _SessionButton(onTap: () => _noteSession(context, ref)),
        const SizedBox(height: AppSpacing.sm),
        Text(MovementRules.noNumber, style: careBody(context, size: 13)),
        if (pregnancy.weeksPregnant < MovementRules.tellByWeek) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(MovementRules.by24, style: careBody(context, size: 13)),
        ],
        const SectionGap(),
        _Pattern(pattern: pattern),
        if (sessions.isNotEmpty) ...[
          const SectionGap(),
          GlassGroup(
            title: 'Sessions',
            dividerInset: 0,
            children: [
              for (final s in sessions.take(30))
                _SessionRow(
                  session: s,
                  onRemove: () => trySave(
                    context,
                    () => ref
                        .read(movementSessionsProvider.notifier)
                        .remove(s.id),
                  ),
                ),
            ],
          ),
        ],
        const SectionGap(),
        const SourceLinks(sources: MovementRules.sources),
      ],
    );
  }

  Future<void> _noteSession(BuildContext context, WidgetRef ref) async {
    final result = await showAppSheet<_SessionAnswer>(
      context: context,
      title: 'How were the movements?',
      child: const _SessionSheet(),
    );
    if (result == null || !context.mounted) return;
    await trySave(
      context,
      () => ref
          .read(movementSessionsProvider.notifier)
          .add(feel: result.feel, kinds: result.kinds, note: result.note),
    );
  }
}

class _Advice extends StatelessWidget {
  const _Advice({required this.phone, required this.raised});

  final String phone;

  /// The last session was not usual: say it again, plainly.
  final bool raised;

  @override
  Widget build(BuildContext context) => UrgentCard(
    title: raised
        ? 'Call your midwife or maternity unit now'
        : 'If movements are fewer, stop or change',
    lines: [
      if (raised) 'You noted that the movements were not usual for your baby.',
      MovementRules.callAdvice,
      MovementRules.noWait,
      MovementRules.noDoppler,
    ],
    children: [
      const SizedBox(height: AppSpacing.lg),
      if (phone.isNotEmpty)
        PrimaryButton(
          label: 'Call $phone',
          icon: AppIcons.bellRing,
          onPressed: () => openExternal(
            context,
            'tel:${phone.replaceAll(RegExp('[^0-9+]'), '')}',
          ),
        )
      else
        PrimaryButton(
          label: 'When to get help',
          icon: AppIcons.medicalInfo,
          outlined: !raised,
          onPressed: () => context.push('/pregnancy-help'),
        ),
    ],
  );
}

class _SessionButton extends StatelessWidget {
  const _SessionButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tone = AppTone.violet.of(context);
    return Pressable(
      onTap: onTap,
      semanticLabel: 'Note a movements session',
      semanticHint: 'Asks how the movements felt',
      child: Container(
        constraints: const BoxConstraints(minHeight: 132),
        padding: const EdgeInsets.all(AppSpacing.xl),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadii.hero),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: tone.wash,
          ),
        ),
        child: Row(
          children: [
            const AppSymbol('baby_kicks', size: 64),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('I am feeling for movements', style: careTitle(context)),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Note how it felt, whenever you like.',
                    style: careBody(context),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Pattern extends StatelessWidget {
  const _Pattern({required this.pattern});

  final MovementPattern pattern;

  @override
  Widget build(BuildContext context) => CareCard(
    title: 'What is usual for your baby',
    lines: [
      if (pattern.isEmpty)
        'Sessions you note as usual will build a picture of your baby’s own '
            'pattern over time.'
      else ...[
        if (pattern.whenLine != null) pattern.whenLine!,
        if (pattern.kindLine != null) pattern.kindLine!,
        if (pattern.isEarly) 'A few more sessions will make this clearer.',
        'From the last ${pattern.days} days. Useful to describe when you call.',
      ],
    ],
  );
}

class _SessionRow extends StatelessWidget {
  const _SessionRow({required this.session, required this.onRemove});

  final MovementSession session;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final when = DateFormat('EEE d MMM, HH:mm').format(session.at);
    final words = [
      session.feel.label,
      if (session.kinds.isNotEmpty)
        session.kinds.map((k) => k.label.toLowerCase()).join(', '),
      if (session.note.isNotEmpty) session.note,
    ].join('. ');
    return Row(
      children: [
        AppSymbol(
          session.feel == MovementFeel.usual ? 'baby_kicks' : 'help_now',
          size: 32,
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: NoteRow(when: when, text: words, onRemove: onRemove),
        ),
      ],
    );
  }
}

typedef _SessionAnswer = ({
  MovementFeel feel,
  Set<MovementKind> kinds,
  String note,
});

class _SessionSheet extends StatefulWidget {
  const _SessionSheet();

  @override
  State<_SessionSheet> createState() => _SessionSheetState();
}

class _SessionSheetState extends State<_SessionSheet> {
  MovementFeel? _feel;
  final Set<MovementKind> _kinds = {};
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        'Compared with what is usual for your baby',
        style: careBody(context),
      ),
      const SizedBox(height: AppSpacing.md),
      Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: [
          for (final f in MovementFeel.values)
            ItemPill(
              label: f.label,
              symbol: f == MovementFeel.usual ? 'baby_kicks' : 'not_sure',
              tone: f.callNow ? AppTone.clay : AppTone.violet,
              selected: _feel == f,
              exclusive: true,
              onTap: () => setState(() => _feel = f),
            ),
        ],
      ),
      if (_feel?.callNow ?? false) ...[
        const SizedBox(height: AppSpacing.lg),
        const UrgentCard(
          title: 'Call your midwife or maternity unit now',
          lines: [MovementRules.noWait, MovementRules.noDoppler],
        ),
      ],
      const SizedBox(height: AppSpacing.lg),
      Text('What you felt, if you want to say', style: careBody(context)),
      const SizedBox(height: AppSpacing.md),
      Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: [
          for (final k in MovementKind.values)
            ItemPill(
              label: k.label,
              tone: AppTone.violet,
              selected: _kinds.contains(k),
              onTap: () => setState(
                () => _kinds.contains(k) ? _kinds.remove(k) : _kinds.add(k),
              ),
            ),
        ],
      ),
      const SizedBox(height: AppSpacing.lg),
      TextField(
        controller: _note,
        maxLength: 200,
        decoration: const InputDecoration(labelText: 'A note, optional'),
      ),
      const SizedBox(height: AppSpacing.md),
      PrimaryButton(
        label: 'Save',
        onPressed: _feel == null
            ? null
            : () => Navigator.of(context).pop<_SessionAnswer>((
                feel: _feel!,
                kinds: {..._kinds},
                note: _note.text,
              )),
      ),
    ],
  );
}
