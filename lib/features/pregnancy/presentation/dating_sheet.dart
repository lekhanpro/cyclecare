import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/calendar_day.dart';
import '../../../widgets/widgets.dart';
import '../application/pregnancy_controller.dart';
import '../domain/pregnancy_state.dart';
import '../pregnancy_content.dart';
import 'care_widgets.dart';

/// Sets or edits the dates of a pregnancy. Returns true once saved.
///
/// [lastPeriod] prefills the last-period method, for example after a positive
/// test in trying-to-conceive mode.
Future<bool> openPregnancyDates(
  BuildContext context,
  WidgetRef ref, {
  DateTime? lastPeriod,
}) async {
  final current = ref.read(pregnancyProvider).valueOrNull;
  final saved = await showAppSheet<bool>(
    context: context,
    title: current?.isActive ?? false
        ? 'Change your dates'
        : 'Start pregnancy tracking',
    child: _DatingSheet(current: current, lastPeriod: lastPeriod),
  );
  if (saved == true && context.mounted) {
    showAppToast(context, message: 'Dates saved', kind: ToastKind.info);
  }
  return saved ?? false;
}

class _DatingSheet extends ConsumerStatefulWidget {
  const _DatingSheet({this.current, this.lastPeriod});

  final PregnancyState? current;
  final DateTime? lastPeriod;

  @override
  ConsumerState<_DatingSheet> createState() => _DatingSheetState();
}

class _DatingSheetState extends ConsumerState<_DatingSheet> {
  late PregnancyDating _dating;
  DateTime? _date;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final current = widget.current;
    if (current?.isActive ?? false) {
      // Dates saved before the method was recorded only have a due date.
      _dating = current!.dating ?? PregnancyDating.dueDate;
      _date = current.dating == null ? current.dueDate : current.datingDate;
    } else {
      _dating = PregnancyDating.lastPeriod;
      final period = widget.lastPeriod;
      if (period != null) {
        final range = _dating.rangeOn(ref.read(todayProvider));
        if (!period.isBefore(range.first)) _date = calendarDay(period);
      }
    }
  }

  Future<void> _pick() async {
    final today = ref.read(todayProvider);
    final (:first, :last) = _dating.rangeOn(today);
    final fallback = _dating == PregnancyDating.dueDate
        ? addCalendarDays(today, 180)
        : addCalendarDays(today, -42);
    var initial = _date ?? fallback;
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(last)) initial = last;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
      helpText: _dating.question,
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  Future<void> _save() async {
    final date = _date;
    if (date == null) return;
    setState(() => _saving = true);
    final ok = await trySave(
      context,
      () => ref
          .read(pregnancyProvider.notifier)
          .activate(_dating.dueFrom(date), dating: _dating, datingDate: date),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final date = _date;
    final preview = date == null
        ? null
        : PregnancyState(
            dueDate: _dating.dueFrom(date),
            today: ref.watch(todayProvider),
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('What do you know?', style: careTitle(context, size: 15)),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final option in PregnancyDating.values)
              SelectableChip(
                label: option.label,
                selected: option == _dating,
                onSelected: (_) => setState(() {
                  if (option == _dating) return;
                  _dating = option;
                  _date = null;
                }),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(_dating.question, style: careTitle(context, size: 15)),
        const SizedBox(height: AppSpacing.sm),
        OutlinedButton.icon(
          key: const ValueKey('pregnancy-date'),
          onPressed: _pick,
          icon: const Icon(AppIcons.calendar, size: 18),
          label: Text(
            date == null ? 'Choose a date' : DateFormat.yMMMEd().format(date),
          ),
        ),
        if (preview != null) ...[
          const SizedBox(height: AppSpacing.lg),
          AppCard(
            emphasis: CardEmphasis.tinted,
            padding: AppInsets.compactCard,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  preview.gestationLabel,
                  style: careTitle(context, size: 16),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  '${PregnancyContent.trimesterLabel(preview.trimester)} '
                  'trimester, estimated due date '
                  '${DateFormat.yMMMd().format(preview.dueDate!)}',
                  style: careBody(context, size: 13),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        Text(
          _dating == PregnancyDating.lastPeriod
              ? 'This works best with regular cycles. If a scan gives you '
                    'another date, use that one instead.'
              : 'CycleCare never changes your dates on its own. You can edit '
                    'them at any time.',
          style: careBody(context, size: 13),
        ),
        const SizedBox(height: AppSpacing.lg),
        PrimaryButton(
          label: 'Save dates',
          icon: AppIcons.check,
          loading: _saving,
          onPressed: date == null ? null : _save,
        ),
      ],
    );
  }
}
