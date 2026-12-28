import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/providers/today_provider.dart';
import '../../core/services/haptics.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../core/utils/calendar_day.dart';
import '../../widgets/widgets.dart';
import '../pregnancy/presentation/care_widgets.dart';
import '../reminders/domain/open_only.dart';
import 'application/birth_control_controller.dart';
import 'application/method_schedule_controller.dart';
import 'domain/birth_control_method.dart';
import 'domain/method_schedule.dart';
import 'domain/pharmacist_facts.dart';
import 'presentation/dose_month.dart';

/// Birth control: is today done, what is next, and what to tell a pharmacist.
///
/// The screen records and reminds. It never says what to do about a missed
/// pill or a late change, because that depends on the product and the person;
/// it hands over the facts and the official pages instead.
class BirthControlScreen extends ConsumerWidget {
  const BirthControlScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(birthControlProvider);
    return GlassPageScaffold(
      title: 'Birth control',
      children: [
        state.when(
          skipLoadingOnReload: true,
          loading: () => const SkeletonListRows(),
          error: (_, __) => ErrorRetryView(
            noteTitle: 'Could not open birth control',
            noteMessage: 'Your check-ins are still saved. Try again.',
            retryLabel: 'Try again',
            onRetry: () => ref.invalidate(birthControlProvider),
          ),
          data: (value) => _Body(state: value),
        ),
      ],
    );
  }
}

String _date(DateTime day) => DateFormat.MMMEd().format(day);

class _Body extends ConsumerWidget {
  const _Body({required this.state});

  final BirthControlState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final method = state.method;
    if (method == BirthControlMethod.none) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'What do you use?',
            style: AppTextStyles.heading(
              fontSize: 26,
              height: 1.2,
            ).copyWith(color: context.inkColor),
          ),
          const SizedBox(height: AppSpacing.lg),
          _MethodPictures(
            onChosen: (picked) => _setMethod(context, ref, picked),
          ),
          const SizedBox(height: AppSpacing.lg),
          const _Boundary(),
        ],
      );
    }
    final scheduled = MethodSchedule.supports(method);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (method.isDailyPill)
          _TodayCard(state: state)
        else if (scheduled)
          _ScheduleCard(method: method),
        if (method.isDailyPill || scheduled) ...[
          const SizedBox(height: AppSpacing.md),
          _MissedDose(method: method),
          const SectionGap(),
        ],
        if (method.isDailyPill) ...[
          const SectionHeader(title: 'Your pills'),
          const DoseMonth(),
          const SectionGap(),
          const _PackCard(),
          const SectionGap(),
        ],
        const SectionHeader(title: 'Your method'),
        _AboutMethod(
          method: method,
          onChange: () => _chooseMethod(context, ref, method),
        ),
        const SizedBox(height: AppSpacing.lg),
        const _Boundary(),
      ],
    );
  }

  Future<void> _chooseMethod(
    BuildContext context,
    WidgetRef ref,
    BirthControlMethod current,
  ) async {
    final picked = await showAppSheet<BirthControlMethod>(
      context: context,
      title: 'Choose your method',
      child: Builder(
        builder: (sheet) => _MethodPictures(
          current: current,
          onChosen: (method) => Navigator.of(sheet).pop(method),
        ),
      ),
    );
    if (picked == null || picked == current || !context.mounted) return;
    await _setMethod(context, ref, picked);
  }

  Future<void> _setMethod(
    BuildContext context,
    WidgetRef ref,
    BirthControlMethod picked,
  ) => trySave(context, () async {
    await ref.read(birthControlProvider.notifier).setMethod(picked);
    // Progestin-only packs have no break week. Set once, still editable.
    if (picked == BirthControlMethod.progestinPill) {
      await ref
          .read(pillPackProvider.notifier)
          .setLayout(PillPackLayout.continuous);
    }
  });
}

class _Boundary extends StatelessWidget {
  const _Boundary();

  @override
  Widget build(BuildContext context) => Text(
    'Your leaflet and your clinic come first. CycleCare keeps the record on '
    'this phone and does not give treatment advice.',
    style: careBody(context, size: 13),
  );
}

/// The one urgent task on the page, so it stays near the top.
class _MissedDose extends StatelessWidget {
  const _MissedDose({required this.method});

  final BirthControlMethod method;

  @override
  Widget build(BuildContext context) => AppCard(
    emphasis: CardEmphasis.outlined,
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
    borderColor: AppColors.warning.withValues(alpha: 0.4),
    child: ListRow(
      key: const ValueKey('missed-dose'),
      leading: AppSymbol(
        method.isDailyPill ? 'medicine_not_taken' : method.symbol,
        size: 44,
      ),
      title: method.isDailyPill ? 'I missed a pill' : 'I am late with a change',
      subtitle: 'What to tell your pharmacist',
      showDivider: false,
      showChevron: true,
      onTap: () => showAppSheet<void>(
        context: context,
        title: 'What to tell your pharmacist',
        child: _PharmacistSheet(method: method),
      ),
    ),
  );
}

/// What the method is and the rhythm it runs on, on the page.
class _AboutMethod extends StatelessWidget {
  const _AboutMethod({required this.method, required this.onChange});

  final BirthControlMethod method;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) => CareCard(
    symbol: method.symbol,
    title: method.label,
    lines: [
      method.summary,
      method.routine,
      if (method.hormoneTag == 'Hormonal')
        'Hormonal contraception changes or stops ovulation, so CycleCare does '
            'not estimate fertile days while you use it.',
    ],
    children: [
      const SizedBox(height: AppSpacing.lg),
      GlassButton(
        label: 'Change method',
        kind: GlassButtonKind.tonal,
        expand: true,
        onPressed: onChange,
      ),
    ],
  );
}

class _TodayCard extends ConsumerWidget {
  const _TodayCard({required this.state});

  final BirthControlState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final pack = ref.watch(pillPackProvider);
    final checkIns = ref.watch(birthControlCheckInsProvider);
    final recorded = checkIns[bcDateKey(today)];
    final taken = recorded ?? state.takenToday;
    final position = pack.dayOfPack(today);
    final onBreak = position != null && pack.isBreakDay(position);
    final notifier = ref.read(birthControlProvider.notifier);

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
                    Semantics(
                      header: true,
                      liveRegion: true,
                      child: Text(
                        taken
                            ? 'Taken today'
                            : recorded == false
                            ? 'Marked as missed today'
                            : onBreak
                            ? 'Break day'
                            : 'Today’s pill',
                        style: AppTextStyles.heading(
                          fontSize: 28,
                          height: 1.15,
                        ).copyWith(color: context.inkColor),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      position == null
                          ? 'Add your pack below to see which day you are on.'
                          : 'Day $position of ${pack.layout.totalDays}, week\u00a0'
                                '${pack.weekOfPack(today)}\n'
                                '${onBreak ? 'No active pill today' : 'An active pill day'}',
                      style: careBody(context),
                    ),
                  ],
                ),
              ),
              if (!careLargeText(context)) ...[
                const SizedBox(width: AppSpacing.md),
                AppSymbol(taken ? 'medicine_taken' : 'pill_pack', size: 64),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          if (taken)
            PrimaryButton(
              label: 'Undo',
              icon: AppIcons.undo,
              outlined: true,
              onPressed: () => trySave(
                context,
                () => notifier.recordDay(today, CheckInStatus.unrecorded),
              ),
            )
          else
            PrimaryButton(
              label: onBreak ? 'Mark placebo as taken' : 'Taken today',
              icon: AppIcons.check,
              outlined: onBreak,
              onPressed: () {
                Haptics.commit();
                trySave(
                  context,
                  () => notifier.recordDay(today, CheckInStatus.taken),
                );
              },
            ),
        ],
      ),
    );
  }
}

/// The shape of the pack and the day it started. Its days are the dots above.
class _PackCard extends ConsumerWidget {
  const _PackCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pack = ref.watch(pillPackProvider);
    final today = ref.watch(todayProvider);
    final start = pack.packStartFor(today);
    final notifier = ref.read(pillPackProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'Your pack'),
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedSelector<PillPackLayout>(
                segments: {
                  for (final layout in PillPackLayout.values)
                    // Never broken at its spaces.
                    layout: layout.label.replaceAll(' ', '\u00a0'),
                },
                value: pack.layout,
                onChanged: (layout) =>
                    trySave(context, () => notifier.setLayout(layout)),
              ),
              const SizedBox(height: AppSpacing.sm),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                child: Text(
                  pack.layout.description,
                  style: careBody(context, size: 13),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              if (start == null) ...[
                PrimaryButton(
                  label: 'My pack started today',
                  outlined: true,
                  onPressed: () =>
                      trySave(context, () => notifier.setPackStart(today)),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              ItemPill(
                key: const ValueKey('pack-start'),
                label: start == null
                    ? 'Choose the start date'
                    : 'Started ${_date(start)}',
                icon: AppIcons.calendar,
                tone: AppTone.sage,
                semanticHint: start == null ? null : 'Changes the date',
                onTap: () => _pickStart(context, notifier, start, today),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _pickStart(
    BuildContext context,
    PillPackNotifier notifier,
    DateTime? start,
    DateTime today,
  ) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: start ?? today,
      firstDate: addCalendarDays(today, -365),
      lastDate: today,
      helpText: 'First day of your current pack',
    );
    if (picked == null || !context.mounted) return;
    await trySave(context, () => notifier.setPackStart(picked));
  }
}

/// Patch, ring, injection, implant and IUD: the next date and one button.
class _ScheduleCard extends ConsumerWidget {
  const _ScheduleCard({required this.method});

  final BirthControlMethod method;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final schedule = ref.watch(methodSchedulesProvider).valueOrNull?[method];
    final today = ref.watch(todayProvider);
    if (schedule == null) {
      return CareCard(
        title: 'When is it due?',
        lines: const [
          'Add the date you started or had it fitted, and CycleCare works out '
              'the next date.',
        ],
        children: [
          const SizedBox(height: AppSpacing.lg),
          PrimaryButton(
            label: 'Add the date',
            onPressed: () => _edit(context, null),
          ),
        ],
      );
    }
    final next = schedule.next;
    final days = calendarDaysBetween(today, next.date);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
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
                        Text(
                          next.action.title,
                          style: careBody(context, size: 13),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Semantics(
                          header: true,
                          child: Text(
                            (next.date.year == today.year
                                    ? DateFormat.MMMEd()
                                    : DateFormat.yMMMEd())
                                .format(next.date),
                            style: AppTextStyles.heading(
                              fontSize: 28,
                              height: 1.15,
                            ).copyWith(color: context.inkColor),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(dueInLabel(days), style: careBody(context)),
                      ],
                    ),
                  ),
                  if (!careLargeText(context)) ...[
                    const SizedBox(width: AppSpacing.md),
                    AppSymbol(method.symbol, size: 64),
                  ],
                ],
              ),
              if (days < 0) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'If it has not been done, check your leaflet or ask a '
                  'pharmacist what to do now.',
                  style: careBody(context).copyWith(color: context.inkColor),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              PrimaryButton(
                label: 'Done today',
                icon: AppIcons.check,
                outlined: days > 7,
                onPressed: () => _done(context, ref),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        GlassGroup(
          dividerInset: AppSpacing.lg,
          padding: EdgeInsets.zero,
          children: [
            ListRow(
              icon: AppIcons.calendar,
              title: 'Date and interval',
              subtitle:
                  '${DateFormat.yMMMd().format(schedule.start)}, '
                  '${schedule.interval.every}'
                  '${schedule.hasBreakChoice && schedule.withBreak ? ', with a break week' : ''}',
              showDivider: false,
              showChevron: true,
              onTap: () => _edit(context, schedule),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: SwitchRow(
                title: 'Remind me',
                description: reminderWords(
                  'At 9 in the morning. The message does not name '
                  'your method.',
                ),
                value: schedule.remind,
                showDivider: false,
                onChanged: (value) => _remind(context, ref, schedule, value),
              ),
            ),
          ],
        ),
        if (schedule.history.isNotEmpty)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Text(
              'Done: ${schedule.history.take(3).map(_date).join('; ')}',
              style: careBody(context, size: 13),
            ),
          ),
      ],
    );
  }

  Future<void> _done(BuildContext context, WidgetRef ref) async {
    final notifier = ref.read(methodSchedulesProvider.notifier);
    MethodSchedule? before;
    final ok = await trySave(
      context,
      () async => before = await notifier.markDone(method),
    );
    if (!ok || before == null || !context.mounted) return;
    Haptics.commit();
    showAppToast(
      context,
      message: 'Saved',
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () => notifier.save(before!),
      ),
    );
  }

  Future<void> _remind(
    BuildContext context,
    WidgetRef ref,
    MethodSchedule schedule,
    bool value,
  ) async {
    var set = true;
    final ok = await trySave(context, () async {
      set = await ref
          .read(methodSchedulesProvider.notifier)
          .save(schedule.copyWith(remind: value));
    });
    if (ok && !set && context.mounted) {
      showAppToast(
        context,
        message: 'Saved, but notifications are not allowed yet.',
        kind: ToastKind.warning,
      );
    }
  }

  Future<void> _edit(BuildContext context, MethodSchedule? existing) =>
      showAppSheet<void>(
        context: context,
        title: method.label,
        child: _ScheduleSheet(method: method, existing: existing),
      );
}

String dueInLabel(int days) => switch (days) {
  0 => 'Due today',
  1 => 'Due tomorrow',
  -1 => 'Was due yesterday',
  < 0 => 'Was due ${-days} days ago',
  < 60 => 'In $days days',
  < 730 => 'In about ${(days / 30.4).round()} months',
  _ => 'In about ${(days / 365.25).round()} years',
};

class _ScheduleSheet extends ConsumerStatefulWidget {
  const _ScheduleSheet({required this.method, this.existing});

  final BirthControlMethod method;
  final MethodSchedule? existing;

  @override
  ConsumerState<_ScheduleSheet> createState() => _ScheduleSheetState();
}

class _ScheduleSheetState extends ConsumerState<_ScheduleSheet> {
  late final _options = MethodSchedule.optionsFor(widget.method);
  late DateTime? _start = widget.existing?.start;

  /// Never guessed: the right interval depends on the product.
  late MethodInterval? _interval =
      widget.existing?.interval ??
      (_options.length == 1 ? _options.first : null);
  late bool _break = widget.existing?.withBreak ?? true;

  bool get _cyclic =>
      widget.method == BirthControlMethod.patch ||
      widget.method == BirthControlMethod.ring;

  Future<void> _pick() async {
    final today = ref.read(todayProvider);
    final picked = await showDatePicker(
      context: context,
      initialDate: _start ?? today,
      firstDate: DateTime(today.year - 15),
      lastDate: today,
      helpText: _question,
    );
    if (picked != null && mounted) setState(() => _start = picked);
  }

  String get _question => switch (widget.method) {
    BirthControlMethod.patch => 'First patch of this cycle',
    BirthControlMethod.ring => 'Day this ring went in',
    BirthControlMethod.injection => 'Your last injection',
    _ => 'Day it was fitted',
  };

  Future<void> _save() async {
    final next = MethodSchedule(
      method: widget.method,
      start: calendarDay(_start!),
      interval: _interval!,
      withBreak: _break,
      remind: widget.existing?.remind ?? false,
      history: widget.existing?.history ?? const [],
      doneThrough: widget.existing?.start == _start
          ? widget.existing?.doneThrough
          : null,
    );
    // Entering an earlier start means the changes since then were made.
    final caughtUp = _cyclic && widget.existing?.start != _start
        ? next.caughtUpTo(ref.read(todayProvider))
        : next;
    final ok = await trySave(
      context,
      () => ref.read(methodSchedulesProvider.notifier).save(caughtUp),
    );
    if (ok && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(_question, style: careTitle(context, size: 15)),
      const SizedBox(height: AppSpacing.sm),
      OutlinedButton.icon(
        onPressed: _pick,
        icon: const Icon(AppIcons.calendar, size: 18),
        label: Text(
          _start == null
              ? 'Choose a date'
              : DateFormat.yMMMEd().format(_start!),
        ),
      ),
      if (_options.length > 1) ...[
        const SizedBox(height: AppSpacing.lg),
        Text(
          _cyclic ? 'How long it stays in' : 'How long it lasts',
          style: careTitle(context, size: 15),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Your leaflet or clinic says which.',
          style: careBody(context, size: 13),
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final option in _options)
              SelectableChip(
                label: option.label,
                selected: option == _interval,
                onSelected: (_) => setState(() => _interval = option),
              ),
          ],
        ),
      ],
      if (_cyclic) ...[
        const SizedBox(height: AppSpacing.sm),
        SwitchRow(
          title: 'I take a break week',
          value: _break,
          showDivider: false,
          onChanged: (value) => setState(() => _break = value),
        ),
      ],
      const SizedBox(height: AppSpacing.lg),
      PrimaryButton(
        label: 'Save',
        onPressed: _start == null || _interval == null ? null : _save,
      ),
    ],
  );
}

class _PharmacistSheet extends ConsumerWidget {
  const _PharmacistSheet({required this.method});

  final BirthControlMethod method;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final facts = pharmacistFacts(
      method: method,
      pack: ref.watch(pillPackProvider),
      checkIns: ref.watch(birthControlCheckInsProvider),
      today: ref.watch(todayProvider),
      formatDate: _date,
      schedule: ref.watch(methodSchedulesProvider).valueOrNull?[method],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Read the leaflet for your product first. If it is unclear, a '
          'pharmacist can usually help the same day.',
          style: careBody(context, size: 15).copyWith(color: context.inkColor),
        ),
        const SizedBox(height: AppSpacing.lg),
        AppCard(
          emphasis: CardEmphasis.tinted,
          padding: AppInsets.compactCard,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (label, value) in facts)
                MergeSemantics(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.xs,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label, style: careBody(context, size: 12)),
                        Text(
                          value,
                          style: careBody(
                            context,
                          ).copyWith(color: context.inkColor),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        PrimaryButton(
          label: 'Copy these facts',
          icon: AppIcons.copy,
          onPressed: () async {
            await Clipboard.setData(
              ClipboardData(
                text: facts.map((f) => '${f.$1}: ${f.$2}').join('\n'),
              ),
            );
            if (context.mounted) showAppToast(context, message: 'Copied');
          },
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          'Also tell them the brand, what time you noticed, whether you have '
          'been sick or had diarrhoea, and if you had sex without a condom in '
          'the last 5 days.',
          style: careBody(context),
        ),
        const SizedBox(height: AppSpacing.lg),
        SourceLinks(
          title: 'Official guidance',
          sources: [...missedDoseLinks(method), emergencyContraceptionLink],
        ),
      ],
    );
  }
}

/// Every method as a picture, one card for each kind.
class _MethodPictures extends StatelessWidget {
  const _MethodPictures({required this.onChosen, this.current});

  final ValueChanged<BirthControlMethod> onChosen;

  /// Null while nothing is chosen, and then there is nothing to stop using.
  final BirthControlMethod? current;

  Widget _picture(
    BuildContext context,
    BirthControlMethod method, {
    required bool wide,
  }) {
    final key = ValueKey('method-${method.name}');
    final spoken =
        '${method.label}. ${method.hormoneTag}, '
        '${method.cadence.toLowerCase()}';
    // Under a round picture the longest names would break in the middle.
    if (MediaQuery.textScalerOf(context).scale(10) > 12) {
      return ItemPill(
        key: key,
        symbol: method.symbol,
        label: method.label,
        tone: AppTone.sage,
        selected: method == current,
        exclusive: true,
        semanticLabel: spoken,
        onTap: () => onChosen(method),
      );
    }
    return ItemDisc(
      key: key,
      symbol: method.symbol,
      label: method.label,
      tone: AppTone.sage,
      selected: method == current,
      width: wide ? 96 : 79,
      semanticLabel: spoken,
      onTap: () => onChosen(method),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final entry in BirthControlMethod.grouped.entries)
        if (entry.key != MethodGroup.unset) ...[
          AppCard(
            emphasis: current == null
                ? CardEmphasis.raised
                : CardEmphasis.outlined,
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.md,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                  ),
                  child: Semantics(
                    header: true,
                    child: Text(
                      entry.key.label,
                      style: careTitle(context, size: 15),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  runSpacing: AppSpacing.sm,
                  children: [
                    for (final method in entry.value)
                      _picture(
                        context,
                        method,
                        // Four fit in a row. Fewer get room for their names.
                        wide: entry.value.length < 4,
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
      if (current != null)
        GlassButton(
          label: 'Stop tracking a method',
          kind: GlassButtonKind.tonal,
          expand: true,
          onPressed: () => onChosen(BirthControlMethod.none),
        ),
    ],
  );
}
