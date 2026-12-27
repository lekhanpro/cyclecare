import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../application/contraction_controller.dart';
import '../application/pregnancy_controller.dart';
import '../domain/contraction.dart';
import 'care_widgets.dart';
import 'help_screen.dart';

/// Times contractions and keeps a local record to show a care team.
///
/// Every number is a record of what was tapped. The screen never says when to
/// go in or whether labour has started; that advice belongs to the person's
/// midwife or maternity team (see [ContractionCopy]).
class ContractionTimerScreen extends ConsumerStatefulWidget {
  const ContractionTimerScreen({super.key});

  @override
  ConsumerState<ContractionTimerScreen> createState() =>
      _ContractionTimerScreenState();
}

class _ContractionTimerScreenState
    extends ConsumerState<ContractionTimerScreen> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // One repaint a second keeps the running duration and "since last" live.
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  /// Timings of an earlier pregnancy are not part of this one.
  DateTime? get _from =>
      ref.read(pregnancyProvider).valueOrNull?.gestationStart;

  Future<void> _toggle() async {
    HapticFeedback.mediumImpact();
    try {
      await ref
          .read(contractionControllerProvider.notifier)
          .toggle(from: _from);
    } catch (_) {
      if (mounted) {
        showAppToast(
          context,
          message: 'Could not save that timing. Try again.',
          kind: ToastKind.error,
        );
      }
    }
  }

  Future<void> _reset() async {
    final confirmed = await showAppSheet<bool>(
      context: context,
      title: 'Clear all timings?',
      child: Builder(
        builder: (sheet) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Every recorded contraction is removed from this phone. This '
              'cannot be undone.',
              style: AppTextStyles.body(
                fontSize: 15,
                height: 1.45,
              ).copyWith(color: sheet.mutedColor),
            ),
            const SizedBox(height: AppSpacing.xl),
            PrimaryButton(
              label: 'Clear timings',
              destructive: true,
              icon: AppIcons.trash,
              onPressed: () => Navigator.of(sheet).pop(true),
            ),
            const SizedBox(height: AppSpacing.sm),
            PrimaryButton(
              label: 'Keep them',
              outlined: true,
              onPressed: () => Navigator.of(sheet).pop(false),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true && mounted) {
      await trySave(
        context,
        () =>
            ref.read(contractionControllerProvider.notifier).reset(from: _from),
        failure: 'Could not clear your timings. They are unchanged.',
      );
    }
  }

  Future<void> _delete(String id) async {
    await trySave(
      context,
      () => ref.read(contractionControllerProvider.notifier).delete(id),
      failure: 'Could not delete that timing. Try again.',
    );
  }

  Future<void> _copy(List<Contraction> items) async {
    final time = DateFormat.Hms();
    final lines = [
      'Contraction timings (CycleCare)',
      for (final c in items.reversed)
        '${DateFormat.yMMMd().format(c.start)} ${time.format(c.start)}'
            '${c.duration == null ? ' (in progress)' : ' · lasted ${formatContractionDuration(c.duration!)}'}',
    ];
    await Clipboard.setData(ClipboardData(text: lines.join('\n')));
    if (mounted) showAppToast(context, message: 'Timings copied');
  }

  @override
  Widget build(BuildContext context) {
    final from = ref.watch(
      pregnancyProvider.select((p) => p.valueOrNull?.gestationStart),
    );
    final saved = ref.watch(contractionControllerProvider);
    final async = saved.whenData((state) => state.from(from));
    final earlier = saved.valueOrNull?.before(from) ?? const <Contraction>[];
    final now = ref.watch(contractionClockProvider)();
    return GlassPageScaffold(
      title: 'Contraction timer',
      actions: [
        if ((async.valueOrNull?.contractions.isNotEmpty ?? false)) ...[
          IconButton(
            tooltip: 'Copy timings',
            icon: const Icon(AppIcons.copy),
            onPressed: () => _copy(async.value!.contractions),
          ),
          IconButton(
            tooltip: 'Clear all timings',
            icon: const Icon(AppIcons.trash),
            onPressed: _reset,
          ),
        ],
      ],
      children: [
        async.when(
          loading: () => const SkeletonListRows(),
          error: (_, __) => ErrorRetryView(
            noteTitle: 'Could not open your timings',
            noteMessage: 'Nothing was changed. Try again.',
            retryLabel: 'Try again',
            onRetry: () => ref.invalidate(contractionControllerProvider),
          ),
          data: (state) => _Body(
            state: state,
            now: now,
            onToggle: _toggle,
            onDelete: _delete,
          ),
        ),
        // Only a way to them: after a loss nobody should meet them by chance.
        if (earlier.isNotEmpty) ...[
          const SectionGap(),
          GlassGroup(
            padding: EdgeInsets.zero,
            children: [
              ListRow(
                key: const ValueKey('earlier-timings'),
                title: 'Earlier timings',
                subtitle: 'From before this pregnancy',
                showDivider: false,
                showChevron: true,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => _EarlierTimings(
                      from: from!,
                      onCopy: _copy,
                      onDelete: _delete,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// What was timed before this pregnancy, to read, copy or delete.
class _EarlierTimings extends ConsumerWidget {
  const _EarlierTimings({
    required this.from,
    required this.onCopy,
    required this.onDelete,
  });

  final DateTime from;
  final ValueChanged<List<Contraction>> onCopy;
  final ValueChanged<String> onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items =
        ref.watch(contractionControllerProvider).valueOrNull?.before(from) ??
        const <Contraction>[];
    return GlassPageScaffold(
      title: 'Earlier timings',
      actions: [
        if (items.isNotEmpty)
          IconButton(
            tooltip: 'Copy timings',
            icon: const Icon(AppIcons.copy),
            onPressed: () => onCopy(items),
          ),
      ],
      children: [
        if (items.isEmpty)
          Text('Nothing here now.', style: careBody(context))
        else
          _Recorded(items: items, onDelete: onDelete, over: true),
      ],
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({
    required this.state,
    required this.now,
    required this.onToggle,
    required this.onDelete,
  });

  final ContractionTimerState state;
  final DateTime now;
  final VoidCallback onToggle;
  final ValueChanged<String> onDelete;

  @override
  Widget build(BuildContext context) {
    final active = state.active;
    final stats = state.statsAt(now);
    final last = state.contractions.isEmpty ? null : state.contractions.first;
    final sinceLast = active == null && last != null
        ? now.difference(last.end ?? last.start)
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          ContractionCopy.intro,
          style: AppTextStyles.body(
            fontSize: 15,
            height: 1.45,
          ).copyWith(color: context.mutedColor),
        ),
        if (state.storedByNewerVersion) ...[
          const SizedBox(height: AppSpacing.md),
          const InfoBanner(
            icon: AppIcons.warning,
            message:
                'These timings were saved by a newer version of '
                'CycleCare. They are shown but cannot be changed here.',
          ),
        ],
        const SectionGap(),
        Center(
          child: _TimerButton(
            active: active,
            now: now,
            onTap: state.storedByNewerVersion ? null : onToggle,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          active != null
              ? 'Tap when it ends'
              : sinceLast != null && sinceLast < contractionSessionGap
              ? '${formatContractionDuration(sinceLast)} since the last one'
              : last != null
              ? 'Last one ${DateFormat.MMMd().add_jm().format(last.start)}'
              : 'Tap when a contraction starts',
          textAlign: TextAlign.center,
          style: AppTextStyles.body(
            fontSize: 15,
            fontWeight: FontWeight.w500,
          ).copyWith(color: context.mutedColor),
        ),
        const SectionGap(),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: StatTile(
                  label: 'In the last hour',
                  value: '${stats.count}',
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: StatTile(
                  label: 'Average length',
                  value: stats.averageDuration == null
                      ? '-'
                      : formatContractionDuration(stats.averageDuration!),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: StatTile(
                  label: 'Average gap',
                  value: stats.averageInterval == null
                      ? '-'
                      : formatContractionDuration(stats.averageInterval!),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        CareCard(
          symbol: 'help_now',
          title: 'Call straight away if',
          children: [
            const SizedBox(height: AppSpacing.xs),
            for (final reason in ContractionCopy.callNow)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Text(
                  reason,
                  style: careBody(context).copyWith(color: context.inkColor),
                ),
              ),
            const SizedBox(height: AppSpacing.md),
            Text(ContractionCopy.callForAdvice, style: careBody(context)),
            const SizedBox(height: AppSpacing.lg),
            PrimaryButton(
              label: 'When to get help',
              outlined: true,
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const PregnancyHelpScreen(),
                ),
              ),
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                style: careLinkStyle,
                onPressed: () =>
                    openExternal(context, ContractionCopy.sourceUrl),
                child: const Text('Source: NHS, signs of labour'),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        const InfoBanner(
          icon: AppIcons.clinician,
          message:
              '${ContractionCopy.careTeam}\n\n${ContractionCopy.disclaimer}',
        ),
        if (state.contractions.isNotEmpty) ...[
          const SectionGap(),
          _Recorded(
            items: state.contractions,
            onDelete: state.storedByNewerVersion ? null : onDelete,
          ),
        ],
      ],
    );
  }
}

class _Recorded extends StatelessWidget {
  const _Recorded({
    required this.items,
    required this.onDelete,
    this.over = false,
  });

  /// Newest first.
  final List<Contraction> items;
  final ValueChanged<String>? onDelete;

  /// Long past, so one without an end is not still going on.
  final bool over;

  @override
  Widget build(BuildContext context) => GlassGroup(
    title: 'Recorded',
    dividerInset: AppSpacing.lg,
    padding: EdgeInsets.zero,
    children: [
      for (final (i, item) in items.indexed)
        _HistoryRow(
          contraction: item,
          previous: i + 1 < items.length ? items[i + 1] : null,
          over: over,
          onDelete: onDelete == null ? null : () => onDelete!(item.id),
        ),
    ],
  );
}

class _TimerButton extends StatelessWidget {
  const _TimerButton({required this.active, required this.now, this.onTap});
  final Contraction? active;
  final DateTime now;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final accent = context.accent;
    final running = active != null;
    final elapsed = running ? now.difference(active!.start) : null;
    final motion = Motion.of(context);
    return Pressable(
      key: const ValueKey('contraction-toggle'),
      onTap: onTap,
      haptic: false,
      borderRadius: BorderRadius.circular(100),
      semanticLabel: running ? 'Contraction ending' : 'Contraction starting',
      semanticValue: running
          ? 'Running for ${formatContractionDuration(elapsed!)}'
          : null,
      excludeChildSemantics: true,
      child: AnimatedContainer(
        duration: motion(AppDurations.normal),
        curve: AppCurves.out,
        width: 200,
        height: 200,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: running ? accent.fill : null,
          gradient: running
              ? null
              : RadialGradient(
                  center: const Alignment(-0.3, -0.4),
                  colors: [
                    Color.lerp(accent.surface, Colors.white, 0.5)!,
                    accent.surface,
                  ],
                ),
          border: Border.all(color: accent.border, width: 1.2),
          boxShadow: [
            BoxShadow(
              color: accent.fill.withValues(alpha: running ? 0.35 : 0.16),
              blurRadius: 32,
              spreadRadius: -4,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                running ? AppIcons.stop : AppIcons.timer,
                size: 30,
                color: running ? accent.onFill : accent.text,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                running ? _clock(elapsed!) : 'Start',
                style: AppTextStyles.heading(fontSize: running ? 34 : 26)
                    .copyWith(
                      color: running ? accent.onFill : accent.text,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
              ),
              if (running)
                Text(
                  'Stop',
                  style: AppTextStyles.body(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ).copyWith(color: accent.onFill),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

String _clock(Duration d) {
  final s = d.inSeconds < 0 ? 0 : d.inSeconds;
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({
    required this.contraction,
    required this.previous,
    required this.over,
    required this.onDelete,
  });

  final Contraction contraction;
  final Contraction? previous;
  final bool over;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final gap = previous == null
        ? null
        : contraction.start.difference(previous!.start);
    final duration = contraction.duration;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.xs,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  DateFormat.MMMd().add_jms().format(contraction.start),
                  style: AppTextStyles.body(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ).copyWith(color: context.inkColor),
                ),
                Text(
                  [
                    duration == null
                        ? (over ? 'End not recorded' : 'In progress')
                        : 'Lasted ${formatContractionDuration(duration)}',
                    // A long gap is a new session, not a measurement.
                    if (gap != null && gap < contractionSessionGap)
                      '${formatContractionDuration(gap)} after the previous',
                  ].join('  ·  '),
                  style: AppTextStyles.body(
                    fontSize: 13,
                  ).copyWith(color: context.mutedColor),
                ),
              ],
            ),
          ),
          if (onDelete != null)
            IconButton(
              tooltip: 'Delete this timing',
              icon: Icon(AppIcons.trash, size: 18, color: context.mutedColor),
              onPressed: onDelete,
            ),
        ],
      ),
    );
  }
}
