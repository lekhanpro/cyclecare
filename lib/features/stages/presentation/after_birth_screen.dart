import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../pregnancy/application/postpartum_records_controller.dart';
import '../../pregnancy/presentation/care_widgets.dart';
import '../application/after_birth_controller.dart';
import '../domain/after_birth.dart';
import 'stage_widgets.dart';

/// Feeds and nappies, with timers that can be ignored, and a recovery check
/// that leads straight to help when something is worse.
class AfterBirthScreen extends ConsumerWidget {
  const AfterBirthScreen({super.key});

  static const title = 'After the birth';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(afterBirthToolsProvider)) {
      return const StageUnavailable(title: title);
    }
    final birth = ref.watch(postpartumRecordsProvider).valueOrNull?.birth;
    bool since(DateTime at) => birth == null || !at.isBefore(birth);
    final feeds = [
      for (final f
          in ref.watch(feedsProvider).valueOrNull ?? const <FeedRecord>[])
        if (since(f.start)) f,
    ];
    final nappies = [
      for (final n
          in ref.watch(nappiesProvider).valueOrNull ?? const <NappyRecord>[])
        if (since(n.at)) n,
    ];
    final checks = [
      for (final c
          in ref.watch(recoveryChecksProvider).valueOrNull ??
              const <RecoveryCheck>[])
        if (since(c.at)) c,
    ];
    final today = ref.watch(todayProvider);

    return GlassPageScaffold(
      title: title,
      children: [
        const StageHeader(
          scene: ArtScene.blanket,
          tone: AppTone.peach,
          intro:
              'Note what helps you, skip what does not. Nothing here needs '
              'to be filled in.',
        ),
        const SectionGap(),
        _Recovery(latest: checks.firstOrNull),
        const SectionGap(),
        _Feeds(feeds: feeds, today: today),
        const SectionGap(),
        _Nappies(nappies: nappies, today: today),
        const SectionGap(),
        CareCard(
          title: 'How you are feeling',
          children: [
            const BulletLines(lines: AfterBirthRules.moodSignpost),
            const SizedBox(height: AppSpacing.md),
            PrimaryButton(
              label: 'When to get help',
              icon: AppIcons.medicalInfo,
              outlined: true,
              onPressed: () => context.push('/pregnancy-help'),
            ),
          ],
        ),
        const SectionGap(),
        const SourceLinks(sources: AfterBirthRules.sources),
      ],
    );
  }
}

class _Recovery extends ConsumerWidget {
  const _Recovery({required this.latest});

  final RecoveryCheck? latest;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final worse = latest?.worse ?? const <RecoveryArea>[];
    final signs = AfterBirthRules.signsFor(worse);
    final now = signs.where((s) => s.now).toList();
    final soon = signs.where((s) => !s.now).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (now.isNotEmpty) ...[
          UrgentCard(
            title: 'If you have any of these, get help now',
            lines: [
              for (final s in now) s.sign,
              'Call your midwife, GP or maternity unit. If you are very '
                  'unwell, call your local emergency number.',
            ],
            children: [
              const SizedBox(height: AppSpacing.lg),
              PrimaryButton(
                label: 'When to get help',
                icon: AppIcons.medicalInfo,
                onPressed: () => context.push('/pregnancy-help'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        CareCard(
          title: 'Recovery check',
          lines: [
            latest == null
                ? 'A few questions about how your body is healing. Take it '
                      'when you like.'
                : 'Last check ${DateFormat('EEE d MMM, HH:mm').format(latest!.at)}.',
            if (soon.isNotEmpty)
              'Worth telling your midwife, health visitor or GP soon: '
                  '${soon.map((s) => s.sign.toLowerCase()).join(' ')}',
            if (latest != null && worse.isEmpty)
              'Nothing was marked worse. If anything changes, check again.',
          ],
          children: [
            const SizedBox(height: AppSpacing.lg),
            PrimaryButton(
              label: latest == null ? 'Start a check' : 'Check again',
              outlined: now.isNotEmpty,
              onPressed: () => _check(context, ref),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _check(BuildContext context, WidgetRef ref) async {
    final answers = await showAppSheet<Map<RecoveryArea, RecoveryAnswer>>(
      context: context,
      title: 'How is each part going?',
      child: const _RecoverySheet(),
    );
    if (answers == null || answers.isEmpty || !context.mounted) return;
    await trySave(
      context,
      () => ref.read(recoveryChecksProvider.notifier).add(answers),
    );
  }
}

class _RecoverySheet extends StatefulWidget {
  const _RecoverySheet();

  @override
  State<_RecoverySheet> createState() => _RecoverySheetState();
}

class _RecoverySheetState extends State<_RecoverySheet> {
  final Map<RecoveryArea, RecoveryAnswer> _answers = {};

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        'Skip anything that does not apply. Compared with the last few days:',
        style: careBody(context),
      ),
      for (final area in RecoveryArea.values) ...[
        const SizedBox(height: AppSpacing.lg),
        Row(
          children: [
            AppSymbol(area.symbol, size: 32),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(area.label, style: careTitle(context, size: 15)),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final answer in RecoveryAnswer.values)
              ItemPill(
                label: answer.label,
                tone: answer == RecoveryAnswer.worse
                    ? AppTone.clay
                    : AppTone.peach,
                selected: _answers[area] == answer,
                exclusive: true,
                semanticLabel: '${area.label}: ${answer.label}',
                onTap: () => setState(
                  () => _answers[area] == answer
                      ? _answers.remove(area)
                      : _answers[area] = answer,
                ),
              ),
          ],
        ),
      ],
      const SizedBox(height: AppSpacing.xl),
      PrimaryButton(
        label: 'Save',
        onPressed: _answers.isEmpty
            ? null
            : () => Navigator.of(context).pop({..._answers}),
      ),
    ],
  );
}

class _Feeds extends ConsumerWidget {
  const _Feeds({required this.feeds, required this.today});

  final List<FeedRecord> feeds;
  final DateTime today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(feedsProvider.notifier);
    final running = AfterBirthRules.running(feeds);
    final todays = AfterBirthRules.feedsOn(feeds, today);
    final last = AfterBirthRules.lastSide(feeds);
    final time = DateFormat.Hm();
    return CareCard(
      title: 'Feeds',
      lines: [
        AfterBirthRules.feedGuide,
        if (last != null) 'Last side noted: ${last.label.toLowerCase()}.',
      ],
      children: [
        const SizedBox(height: AppSpacing.md),
        if (running != null)
          _RunningFeed(
            feed: running,
            onStop: () => trySave(context, notifier.stop),
          )
        else ...[
          Text('Start a timer', style: careTitle(context, size: 14)),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final way in FeedWay.values)
                ItemPill(
                  label: way.label,
                  icon: AppIcons.play,
                  tone: AppTone.peach,
                  semanticLabel:
                      'Start a ${way.label.toLowerCase()} feed timer',
                  onTap: () => trySave(context, () => notifier.start(way)),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          TextButton(
            style: careLinkStyle,
            onPressed: () => _noteWithoutTimer(context, notifier),
            child: const Text('Note a feed without timing it'),
          ),
        ],
        if (todays.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          Text('Today', style: careTitle(context, size: 14)),
          for (final f in todays.take(20))
            NoteRow(
              when: time.format(f.start),
              text: [
                f.way.label,
                if (f.running)
                  'timing now'
                else if (f.minutes != null)
                  '${f.minutes} min',
              ].join(', '),
              onRemove: () => trySave(context, () => notifier.remove(f.id)),
            ),
        ],
      ],
    );
  }

  Future<void> _noteWithoutTimer(
    BuildContext context,
    FeedsNotifier notifier,
  ) async {
    final way = await showAppSheet<FeedWay>(
      context: context,
      title: 'Note a feed',
      child: Builder(
        builder: (context) => Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final w in FeedWay.values)
              ItemPill(
                label: w.label,
                tone: AppTone.peach,
                onTap: () => Navigator.of(context).pop(w),
              ),
          ],
        ),
      ),
    );
    if (way == null || !context.mounted) return;
    await trySave(context, () => notifier.note(way));
  }
}

/// The feed in progress: start time, and minutes so far, refreshed once a
/// minute while on screen. The timer stops with the widget.
class _RunningFeed extends StatefulWidget {
  const _RunningFeed({required this.feed, required this.onStop});

  final FeedRecord feed;
  final VoidCallback onStop;

  @override
  State<_RunningFeed> createState() => _RunningFeedState();
}

class _RunningFeedState extends State<_RunningFeed> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final minutes = DateTime.now().difference(widget.feed.start).inMinutes;
    return Row(
      children: [
        const AppSymbol('measurement_time', size: 40),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Semantics(
            liveRegion: true,
            child: Text(
              '${widget.feed.way.label}, since '
              '${DateFormat.Hm().format(widget.feed.start)}'
              '${minutes > 0 ? ', $minutes min' : ''}',
              style: careTitle(context, size: 15),
            ),
          ),
        ),
        PrimaryButton(
          label: 'Stop',
          icon: AppIcons.stop,
          expand: false,
          onPressed: widget.onStop,
        ),
      ],
    );
  }
}

class _Nappies extends ConsumerWidget {
  const _Nappies({required this.nappies, required this.today});

  final List<NappyRecord> nappies;
  final DateTime today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(nappiesProvider.notifier);
    final day = AfterBirthRules.nappiesOn(nappies, today);
    final latest = nappies.firstOrNull;
    return CareCard(
      title: 'Nappies',
      lines: [
        'Today so far: ${day.wet} wet, ${day.dirty} dirty.',
        if (latest != null)
          'Last one ${DateFormat.Hm().format(latest.at)}, '
              '${latest.kind.label.toLowerCase()}.',
      ],
      children: [
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final kind in NappyKind.values)
              ItemPill(
                label: kind.label,
                icon: AppIcons.plus,
                tone: AppTone.sage,
                semanticLabel: 'Add a ${kind.label.toLowerCase()} nappy',
                onTap: () => trySave(context, () => notifier.add(kind)),
              ),
          ],
        ),
        if (latest != null)
          TextButton(
            style: careLinkStyle,
            onPressed: () => trySave(context, () => notifier.remove(latest.id)),
            child: const Text('Undo the last nappy'),
          ),
        const SizedBox(height: AppSpacing.sm),
        Text(AfterBirthRules.nappyGuide, style: careBody(context, size: 13)),
      ],
    );
  }
}
