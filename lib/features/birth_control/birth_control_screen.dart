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
import 'application/birth_control_controller.dart';
import 'application/method_schedule_controller.dart';
import 'domain/birth_control_method.dart';
import 'domain/method_schedule.dart';
import 'domain/pharmacist_facts.dart';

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
    final hormonal = method.hormoneTag == 'Hormonal';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (method == BirthControlMethod.none)
          CareCard(
            title: 'What do you use?',
            lines: const [
              'Choose a method to get a daily check-in or the date of your '
                  'next change.',
            ],
            children: [
              const SizedBox(height: AppSpacing.lg),
              PrimaryButton(
                label: 'Choose a method',
                onPressed: () => _chooseMethod(context, ref, method),
              ),
            ],
          )
        else ...[
          if (method.isDailyPill) ...[
            _TodayCard(state: state),
            const SectionGap(),
            _PackCard(method: method),
          ] else if (MethodSchedule.supports(method))
            _ScheduleCard(method: method),
          const SectionGap(),
          GlassGroup(
            dividerInset: 72,
            padding: EdgeInsets.zero,
            children: [
              ListRow(
                icon: method.icon,
                title: method.label,
                subtitle: 'Change method',
                showDivider: false,
                onTap: () => _chooseMethod(context, ref, method),
              ),
              if (method.isDailyPill || MethodSchedule.supports(method))
                ListRow(
                  key: const ValueKey('missed-dose'),
                  icon: AppIcons.clinician,
                  title: method.isDailyPill
                      ? 'I missed a pill'
                      : 'I am late with a change',
                  subtitle: 'What to tell your pharmacist',
                  showDivider: false,
                  onTap: () => showAppSheet<void>(
                    context: context,
                    title: 'What to tell your pharmacist',
                    child: _PharmacistSheet(method: method),
                  ),
                ),
              ListRow(
                icon: AppIcons.info,
                title: 'About this method',
                showDivider: false,
                onTap: () => showAppSheet<void>(
                  context: context,
                  title: method.label,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(method.summary),
                      const SizedBox(height: AppSpacing.md),
                      Text(method.routine),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (hormonal) ...[
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Hormonal contraception changes or stops ovulation, so CycleCare '
              'does not estimate fertile days while you use it.',
              style: careBody(context, size: 13),
            ),
          ],
          if (method.isDailyPill) ...[
            const SectionGap(),
            const _HistorySection(),
          ],
        ],
        const SectionGap(),
        Text(
          'Your leaflet and your clinic come first. CycleCare keeps the record '
          'on this phone and does not give treatment advice.',
          style: careBody(context, size: 13),
        ),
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
      child: _MethodPicker(current: current),
    );
    if (picked == null || picked == current || !context.mounted) return;
    await trySave(context, () async {
      await ref.read(birthControlProvider.notifier).setMethod(picked);
      // Progestin-only packs have no break week. Set once, still editable.
      if (picked == BirthControlMethod.progestinPill) {
        await ref
            .read(pillPackProvider.notifier)
            .setLayout(PillPackLayout.continuous);
      }
    });
  }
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
                ? 'Set your pack below to see which day you are on.'
                : 'Day $position of ${pack.layout.totalDays}, week '
                      '${pack.weekOfPack(today)}. '
                      '${onBreak ? 'No active pill today.' : 'An active pill day.'}',
            style: careBody(context),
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

/// Taken, missed or nothing for one day.
Future<void> _editDay(BuildContext context, WidgetRef ref, DateTime day) async {
  final status = await showAppSheet<CheckInStatus>(
    context: context,
    title: _date(day),
    child: Builder(
      builder: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PrimaryButton(
            label: 'Taken',
            icon: AppIcons.check,
            onPressed: () => Navigator.of(sheet).pop(CheckInStatus.taken),
          ),
          const SizedBox(height: AppSpacing.sm),
          PrimaryButton(
            label: 'Missed',
            outlined: true,
            onPressed: () => Navigator.of(sheet).pop(CheckInStatus.missed),
          ),
          const SizedBox(height: AppSpacing.sm),
          PrimaryButton(
            label: 'Clear this day',
            outlined: true,
            onPressed: () => Navigator.of(sheet).pop(CheckInStatus.unrecorded),
          ),
        ],
      ),
    ),
  );
  if (status == null || !context.mounted) return;
  await trySave(
    context,
    () => ref.read(birthControlProvider.notifier).recordDay(day, status),
  );
}

class _PackCard extends ConsumerWidget {
  const _PackCard({required this.method});

  final BirthControlMethod method;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pack = ref.watch(pillPackProvider);
    final today = ref.watch(todayProvider);
    final checkIns = ref.watch(birthControlCheckInsProvider);
    final start = pack.packStartFor(today);
    final notifier = ref.read(pillPackProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: 'Your pack',
          subtitle: start == null ? null : 'Started ${_date(start)}',
          actionLabel: start == null ? null : 'Change',
          onAction: start == null
              ? null
              : () => _pickStart(context, notifier, start, today),
        ),
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedSelector<PillPackLayout>(
                segments: {
                  for (final layout in PillPackLayout.values)
                    layout: layout.label,
                },
                value: pack.layout,
                onChanged: (layout) =>
                    trySave(context, () => notifier.setLayout(layout)),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(pack.layout.description, style: careBody(context, size: 13)),
              const SizedBox(height: AppSpacing.md),
              if (start == null) ...[
                PrimaryButton(
                  label: 'My pack started today',
                  onPressed: () =>
                      trySave(context, () => notifier.setPackStart(today)),
                ),
                const SizedBox(height: AppSpacing.sm),
                PrimaryButton(
                  label: 'Choose the start date',
                  outlined: true,
                  onPressed: () => _pickStart(context, notifier, null, today),
                ),
              ] else ...[
                for (var row = 0; row < pack.layout.totalDays; row += 7)
                  Row(
                    children: [
                      for (var i = row; i < row + 7; i++)
                        Expanded(
                          child: i < pack.layout.totalDays
                              ? _PackDay(
                                  slot: i + 1,
                                  day: addCalendarDays(start, i),
                                  today: today,
                                  isBreak: pack.isBreakDay(i + 1),
                                  taken:
                                      checkIns[bcDateKey(
                                        addCalendarDays(start, i),
                                      )],
                                  onTap: () => _editDay(
                                    context,
                                    ref,
                                    addCalendarDays(start, i),
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                    ],
                  ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Tick: taken. Cross: missed. Dashed: break or placebo day.',
                  style: careBody(context, size: 12),
                ),
              ],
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

class _PackDay extends StatelessWidget {
  const _PackDay({
    required this.slot,
    required this.day,
    required this.today,
    required this.isBreak,
    required this.taken,
    required this.onTap,
  });

  final int slot;
  final DateTime day;
  final DateTime today;
  final bool isBreak;
  final bool? taken;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final offset = calendarDaysBetween(today, day);
    final isToday = offset == 0;
    final future = offset > 0;
    final color = future ? context.mutedColor : context.inkColor;
    return Semantics(
      button: !future,
      label: [
        'Day $slot, ${_date(day)}',
        if (isToday) 'today',
        if (isBreak) 'break or placebo day' else 'active pill day',
        switch (taken) {
          true => 'taken',
          false => 'missed',
          null => future ? 'to come' : 'not recorded',
        },
      ].join(', '),
      excludeSemantics: true,
      onTap: future ? null : onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: future ? null : onTap,
        child: SizedBox(
          height: AppLayout.minTouchTarget,
          child: Center(
            child: Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: ShapeDecoration(
                color: taken == true ? context.accent.surface : null,
                shape: CircleBorder(
                  side: BorderSide(
                    color: isToday
                        ? context.accent.fill
                        : isBreak
                        ? Colors.transparent
                        : context.lineColor,
                    width: isToday ? 2 : 1,
                  ),
                ),
              ),
              child: CustomPaint(
                foregroundPainter: isBreak && !isToday
                    ? _DashedRing(context.mutedColor)
                    : null,
                child: SizedBox.square(
                  dimension: 34,
                  child: Center(
                    child: taken == null
                        ? FittedBox(
                            child: Text(
                              '$slot',
                              style: AppTextStyles.body(
                                fontSize: 13,
                              ).copyWith(color: color),
                            ),
                          )
                        : Icon(
                            taken! ? AppIcons.check : AppIcons.close,
                            size: 16,
                            color: taken!
                                ? context.accent.text
                                : context.inkColor,
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedRing extends CustomPainter {
  const _DashedRing(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = color;
    const dashes = 12;
    const step = 2 * 3.141592653589793 / dashes;
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc(
        (Offset.zero & size).deflate(0.5),
        i * step,
        step * 0.55,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_DashedRing old) => old.color != color;
}

class _HistorySection extends ConsumerWidget {
  const _HistorySection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final checkIns = ref.watch(birthControlCheckInsProvider);
    final stats = ref.watch(birthControlAdherenceProvider);
    return AppCard(
      emphasis: CardEmphasis.outlined,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: Text('History', style: careTitle(context)),
        subtitle: Text(
          stats.hasData
              ? 'Last ${stats.windowDays} days: ${stats.takenInWindow} taken, '
                    '${stats.missedInWindow} missed'
              : 'Nothing recorded in the last ${stats.windowDays} days',
          style: careBody(context, size: 13),
        ),
        children: [
          for (var i = 0; i < 14; i++)
            Builder(
              builder: (context) {
                final day = addCalendarDays(today, -i);
                return ListRow(
                  title: i == 0 ? 'Today' : _date(day),
                  value: switch (checkIns[bcDateKey(day)]) {
                    true => 'Taken',
                    false => 'Missed',
                    null => 'Not recorded',
                  },
                  showDivider: false,
                  onTap: () => _editDay(context, ref, day),
                );
              },
            ),
          if (checkIns.isNotEmpty)
            TextButton(
              onPressed: () async {
                final confirmed = await confirmAction(
                  context,
                  title: 'Clear check-in history?',
                  message:
                      'Every recorded day is removed from this phone. Your '
                      'method and pack stay.',
                  confirmLabel: 'Clear',
                );
                if (!confirmed || !context.mounted) return;
                await trySave(context, () async {
                  await ref
                      .read(birthControlProvider.notifier)
                      .recordDay(today, CheckInStatus.unrecorded);
                  await ref
                      .read(birthControlCheckInsProvider.notifier)
                      .clearAll();
                });
              },
              child: const Text('Clear history'),
            ),
        ],
      ),
    );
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
              Text(next.action.title, style: careBody(context, size: 13)),
              const SizedBox(height: AppSpacing.xs),
              Semantics(
                header: true,
                child: Text(
                  DateFormat.yMMMEd().format(next.date),
                  style: AppTextStyles.heading(
                    fontSize: 28,
                    height: 1.15,
                  ).copyWith(color: context.inkColor),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(dueInLabel(days), style: careBody(context)),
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
              icon: AppIcons.edit,
              title: 'Date and interval',
              subtitle:
                  '${DateFormat.yMMMd().format(schedule.start)}, '
                  '${schedule.interval.every}'
                  '${schedule.hasBreakChoice && schedule.withBreak ? ', with a break week' : ''}',
              showDivider: false,
              onTap: () => _edit(context, schedule),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: SwitchRow(
                title: 'Remind me',
                description:
                    'At 9 in the morning. The message does not name '
                    'your method.',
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

class _MethodPicker extends StatelessWidget {
  const _MethodPicker({required this.current});

  final BirthControlMethod current;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final entry in BirthControlMethod.grouped.entries) ...[
        ListSectionLabel(label: entry.key.label, topSpacing: AppSpacing.md),
        for (final method in entry.value)
          Semantics(
            selected: method == current,
            child: ListRow(
              icon: method.icon,
              title: method.label,
              subtitle: method == BirthControlMethod.none
                  ? null
                  : '${method.hormoneTag}, ${method.cadence.toLowerCase()}',
              trailing: method == current
                  ? Icon(AppIcons.check, size: 20, color: context.accent.text)
                  : const SizedBox.shrink(),
              showDivider: false,
              onTap: () => Navigator.of(context).pop(method),
            ),
          ),
      ],
    ],
  );
}
