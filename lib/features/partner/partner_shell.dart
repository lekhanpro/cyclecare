import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/app_settings_provider.dart';
import '../../core/providers/today_provider.dart';
import '../../core/router/app_router.dart';
import '../../core/services/haptics.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';
import '../app/main_shell.dart'
    show CycleNavigationBar, NavigationDock, NavigationTab;
import '../tracking/application/cycle_tracker_controller.dart';
import 'application/partner_live_controller.dart';
import 'application/partner_reminder.dart';
import 'application/partner_start.dart';
import 'data/partner_inbox_repository.dart';
import 'domain/partner_help.dart';
import 'domain/partner_link.dart';
import 'domain/partner_share_code.dart';
import 'domain/partner_share_settings.dart';
import 'partner_calendar.dart';
import 'partner_flows.dart';
import 'partner_join_screen.dart';
import 'partner_kit.dart';
import 'partner_view.dart';
import 'safety/sharing_safely_screen.dart';

enum _Tab {
  today('Today', AppIcons.home),
  calendar('Calendar', AppIcons.calendar),
  learn('Learn', AppIcons.book),
  us('Us', AppIcons.partnerPair);

  const _Tab(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// One dashboard this phone can show.
class _Source {
  const _Source.live(PartnerLink this.link) : local = null;
  const _Source.local(LocalPartnerUpdate this.local) : link = null;
  final PartnerLink? link;
  final LocalPartnerUpdate? local;

  String get id => link != null ? 'live:${link!.id}' : 'local:${local!.id}';
  PartnerSnapshot? get snapshot => link?.snapshot ?? local?.latest;
  String get name => snapshot?.ownerName ?? 'Your partner';
}

/// The supporter's own app: its own tabs and start screen, and no questions
/// about a cycle. It never reads this phone's tracker.
class PartnerShell extends ConsumerStatefulWidget {
  const PartnerShell({super.key});
  @override
  ConsumerState<PartnerShell> createState() => _PartnerShellState();
}

class _PartnerShellState extends ConsumerState<PartnerShell> {
  final _inbox = PartnerInboxRepository();
  List<LocalPartnerUpdate>? _saved;
  String? _selected;
  _Tab _tab = _Tab.today;

  /// The day last tapped on Today's strip, for the calendar to open on.
  DateTime? _day;

  @override
  void initState() {
    super.initState();
    unawaited(_loadSaved());
    // Opening the dashboard is the moment to look for something newer.
    unawaited(ref.read(partnerLiveProvider.notifier).sync());
  }

  Future<void> _loadSaved() async {
    List<LocalPartnerUpdate> items;
    try {
      items = await _inbox.load();
    } catch (_) {
      items = const [];
    }
    if (mounted) setState(() => _saved = items);
  }

  Future<void> _joined(String source) async {
    await _loadSaved();
    if (!mounted) return;
    setState(() {
      _selected = source;
      _tab = _Tab.today;
    });
  }

  void _enterCode() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (route) => PartnerJoinScreen(
        onJoined: (source) {
          Navigator.of(route).pop();
          _joined(source);
        },
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final live = ref.watch(partnerLiveProvider).valueOrNull;
    final saved = _saved;
    if (live == null || saved == null) {
      return const GlassPageScaffold(
        title: 'Partner',
        children: [SkeletonListRows()],
      );
    }
    final sources = [
      for (final l in live.received) _Source.live(l),
      for (final u in saved) _Source.local(u),
    ];
    if (sources.isEmpty) {
      return PartnerJoinScreen(
        onJoined: _joined,
        // Someone who chose this by mistake must be able to leave. The router
        // sends a person who already tracks on to their own Home.
        onBack: Navigator.of(context).canPop()
            ? null
            : () => context.go(AppRoutes.landing),
      );
    }
    // Something to look at comes first. Not "what has not ended": that would
    // tell a stop from a pause.
    final source =
        sources.where((s) => s.id == _selected).firstOrNull ??
        sources
            .where(
              (s) => !(s.snapshot?.isExpiredAt(DateTime.now()) ?? true),
            )
            .firstOrNull ??
        sources.first;
    final today = ref.watch(todayProvider);

    return PopScope(
      // Back leaves the other tabs before it leaves the dashboard.
      canPop: _tab == _Tab.today,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) setState(() => _tab = _Tab.today);
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: IndexedStack(
          index: _tab.index,
          children: [
            _page(_Tab.today, [_today(source, today)]),
            _page(_Tab.calendar, [_calendar(source, today)]),
            const _LearnTab(),
            _UsTab(
              source: source,
              sources: sources,
              onSelect: (id) => setState(() => _selected = id),
              onEnterCode: _enterCode,
              onSavedChanged: _loadSaved,
            ),
          ],
        ),
        extendBody: true,
        bottomNavigationBar: NavigationDock(
          child: CycleNavigationBar(
            semanticLabel: 'Partner navigation',
            tabs: [
              for (final tab in _Tab.values)
                NavigationTab('partner-tab-${tab.name}', tab.icon, tab.label),
            ],
            selectedIndex: _tab.index,
            onDestinationSelected: (i) {
              if (i != _tab.index) Haptics.scrub();
              setState(() => _tab = _Tab.values[i]);
            },
          ),
        ),
      ),
    );
  }

  Widget _page(_Tab tab, List<Widget> children) => RefreshIndicator(
    onRefresh: () async {
      final reached = await ref.read(partnerLiveProvider.notifier).refresh();
      if (!reached && mounted) {
        showAppToast(
          context,
          message: 'You are offline. This is the last update.',
          kind: ToastKind.info,
        );
      }
    },
    child: GlassPageScaffold(title: tab.label, children: children),
  );

  /// Null when there is something to show.
  Widget? _unavailable(_Source source) {
    final link = source.link;
    final snapshot = source.snapshot;
    return switch (link?.state) {
      PartnerLinkState.ended => const PartnerNoUpdate(),
      PartnerLinkState.requested ||
      PartnerLinkState.invited => _Waiting(link: link!),
      _ when snapshot == null || snapshot.isExpiredAt(DateTime.now()) =>
        link == null
            ? EmptyState(
                icon: AppIcons.clock,
                title: 'This snapshot has run out',
                message: 'Ask for a new one.',
                actionLabel: 'Enter a code',
                onAction: _enterCode,
              )
            : const PartnerNoUpdate(),
      _ => null,
    };
  }

  Widget _today(_Source source, DateTime today) =>
      _unavailable(source) ??
      PartnerTodayView(
        snapshot: source.snapshot!,
        today: today,
        live: source.link != null,
        updatedAt: source.link?.updatedAt,
        onDay: (day) => setState(() {
          _day = day;
          _tab = _Tab.calendar;
        }),
      );

  Widget _calendar(_Source source, DateTime today) {
    final blocked = _unavailable(source);
    if (blocked != null) return blocked;
    final snapshot = source.snapshot!;
    if (partnerEvents(snapshot.asOf(today)).isEmpty) {
      return const EmptyState(
        symbol: 'goal_track_cycle',
        title: 'No dates here',
        message: 'Dates appear when your partner shares some.',
      );
    }
    return PartnerCalendar(
      snapshot: snapshot,
      today: today,
      day: _day,
      weekStart: ref.watch(appSettingsSyncProvider.select((s) => s.weekStart)),
    );
  }
}

class _Waiting extends ConsumerWidget {
  const _Waiting({required this.link});
  final PartnerLink link;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AppCard(
    padding: const EdgeInsets.all(AppSpacing.xl),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            'Waiting for approval',
            style: AppTextStyles.heading(
              fontSize: 26,
            ).copyWith(color: context.inkColor),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        const PartnerText.muted(
          'Your partner has to say yes in their app. This page opens by itself '
          'when they do.',
          size: 15,
        ),
        if (link.safetyNumber case final number?) ...[
          const SizedBox(height: AppSpacing.xl),
          Text(
            groupedSafetyNumber(number),
            key: const ValueKey('partner-safety-number'),
            semanticsLabel: number.split('').join(' '),
            style: AppTextStyles.body(
              fontSize: 26,
              fontWeight: FontWeight.w600,
              letterSpacing: 2,
            ).copyWith(color: context.inkColor),
          ),
          const SizedBox(height: AppSpacing.xs),
          const PartnerText.muted(
            'If they ask, read them this number. It shows that nobody is in '
            'between.',
            size: 13,
          ),
        ],
        const SizedBox(height: AppSpacing.xl),
        PrimaryButton(
          key: const ValueKey('partner-cancel-request'),
          label: 'Cancel',
          outlined: true,
          onPressed: () =>
              ref.read(partnerLiveProvider.notifier).disconnect(link.id),
        ),
      ],
    ),
  );
}

class _LearnTab extends StatelessWidget {
  const _LearnTab();

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    title: _Tab.learn.label,
    children: [
      for (final (i, (title, ids)) in partnerReadingList.indexed) ...[
        SectionHeader(title: title),
        Builder(
          builder: (context) {
            final articles = [for (final id in ids) ?articleById(id)];
            final scale = MediaQuery.textScalerOf(context).scale(15) / 15;
            return Rail(
              height: 168 * scale.clamp(1.0, 1.7),
              bleed: AppLayout.pageGutterFor(MediaQuery.sizeOf(context).width),
              semanticLabel: title,
              itemCount: articles.length,
              itemBuilder: (context, at) => PictureCard(
                key: ValueKey('partner-article-${articles[at].id}'),
                title: articles[at].title,
                eyebrow: '${articles[at].readMinutes} min',
                symbol: articles[at].symbol,
                tone: _tones[i % _tones.length],
                width: 150,
                onTap: () => openPartnerArticle(context, articles[at]),
              ),
            );
          },
        ),
        const SectionGap(large: true),
      ],
    ],
  );

  static const _tones = [
    AppTone.rose,
    AppTone.sage,
    AppTone.violet,
    AppTone.clay,
  ];
}

class _UsTab extends ConsumerWidget {
  const _UsTab({
    required this.source,
    required this.sources,
    required this.onSelect,
    required this.onEnterCode,
    required this.onSavedChanged,
  });
  final _Source source;
  final List<_Source> sources;
  final ValueChanged<String> onSelect;
  final VoidCallback onEnterCode;
  final Future<void> Function() onSavedChanged;

  /// Names only what is there. What is missing is never mentioned.
  static List<PartnerCategory> _shared(PartnerSnapshot s) => [
    if (s.phase != null || s.cycleDay != null) PartnerCategory.phase,
    if (s.nextPeriod != null) PartnerCategory.periodEstimate,
    if (s.periods?.isNotEmpty ?? false) PartnerCategory.history,
    if (s.helps != null) PartnerCategory.help,
    if (s.supportTip != null) PartnerCategory.tips,
    if (s.mood != null) PartnerCategory.mood,
    if (s.symptoms != null) PartnerCategory.symptoms,
    if (s.painLevel != null) PartnerCategory.pain,
    if (s.fertileStart != null) PartnerCategory.fertileWindow,
    if (s.ovulation != null) PartnerCategory.ovulation,
    if (s.pmsStart != null) PartnerCategory.pms,
    if (s.about != null) PartnerCategory.about,
    if (s.note != null) PartnerCategory.note,
  ];

  static String _label(PartnerCategory c) => switch (c) {
    PartnerCategory.help => 'What helps them',
    PartnerCategory.note => 'A message to you',
    PartnerCategory.about => 'About them',
    _ => c.label,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final link = source.link;
    final local = source.local;
    final snapshot = source.snapshot;
    final current = snapshot != null && !snapshot.isExpiredAt(DateTime.now())
        ? snapshot
        : null;
    // Without an update everything about the link goes, so that a pause, a hold
    // and a stop leave the same page.
    final active = (link?.isActive ?? false) && current != null;
    final shared = current == null
        ? const <PartnerCategory>[]
        : _shared(current);
    final onboarded =
        ref
            .watch(cycleTrackerControllerProvider)
            .valueOrNull
            ?.preferences
            .onboardingCompleted ??
        false;
    return GlassPageScaffold(
      title: _Tab.us.label,
      children: [
        if (active && link!.reactionsAllowed) ...[
          _SendThought(link: link, name: source.name),
          const SectionGap(),
        ],
        if (shared.isNotEmpty) ...[
          PartnerGroup(
            title: 'Shared with you now',
            children: [
              for (final c in shared)
                ListRow(
                  symbol: partnerCategorySymbol(c),
                  title: _label(c),
                  showDivider: false,
                  verticalPadding: AppSpacing.sm,
                ),
            ],
          ),
          const SectionGap(),
        ],
        if (active) ...[const _ReminderGroup(), const SectionGap()],
        if (sources.length > 1) ...[
          PartnerGroup(
            title: 'Dashboards',
            children: [
              for (final s in sources)
                ListRow(
                  symbol: s.link != null ? 'partner' : null,
                  icon: AppIcons.clock,
                  title: s.name,
                  subtitle: s.link != null ? 'Connected' : 'Snapshot',
                  showDivider: false,
                  selected: s.id == source.id,
                  onTap: () => onSelect(s.id),
                ),
            ],
          ),
          const SectionGap(),
        ],
        PartnerGroup(
          title: 'Connection',
          children: [
            if (active && link!.safetyNumber != null)
              ListRow(
                icon: AppIcons.shield,
                title: 'Safety number',
                subtitle: groupedSafetyNumber(link.safetyNumber!),
                showDivider: false,
              ),
            ListRow(
              symbol: 'connect_code',
              title: 'Enter another code',
              showDivider: false,
              showChevron: true,
              onTap: onEnterCode,
            ),
            ListRow(
              key: const ValueKey('partner-disconnect'),
              icon: link == null ? AppIcons.trash : AppIcons.linkOff,
              title: link == null
                  ? 'Delete this snapshot'
                  : 'Disconnect',
              danger: true,
              showDivider: false,
              onTap: () => _remove(context, ref, link, local),
            ),
          ],
        ),
        const SectionGap(),
        const SharingSafelyRow(),
        const SectionGap(),
        PartnerGroup(
          title: 'Your own cycle',
          children: [
            ListRow(
              key: const ValueKey('partner-own-cycle'),
              symbol: 'goal_track_cycle',
              title: onboarded
                  ? 'Switch to my cycle'
                  : 'Track my own cycle too',
              subtitle: 'This dashboard stays',
              showDivider: false,
              showChevron: true,
              onTap: () => _ownCycle(context, onboarded: onboarded),
            ),
            if (onboarded)
              ListRow(
                symbol: 'partner',
                title: 'Share mine with my partner',
                showDivider: false,
                showChevron: true,
                onTap: () => context.push(AppRoutes.partner),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        PartnerText.muted(
          link == null
              ? 'This snapshot is kept on this phone only.'
              : 'Your partner decides what is here and can change it at any '
                    'time. A copy of the last update stays on this phone until '
                    'the next one replaces it.',
          size: 13,
        ),
      ],
    );
  }

  Future<void> _ownCycle(
    BuildContext context, {
    required bool onboarded,
  }) async {
    if (!onboarded) {
      // The start screen changes only once setup is finished, so leaving it
      // half way still opens this dashboard next time.
      unawaited(context.push(AppRoutes.onboarding));
      return;
    }
    await setPartnerStart(partner: false);
    if (context.mounted) context.go(AppRoutes.home);
  }

  Future<void> _remove(
    BuildContext context,
    WidgetRef ref,
    PartnerLink? link,
    LocalPartnerUpdate? local,
  ) async {
    if (!await confirmAction(
          context,
          title: link == null ? 'Delete this snapshot?' : 'Disconnect?',
          message: link == null
              ? 'It is removed from this phone.'
              : 'You stop seeing their updates. To connect again you need a '
                    'new code.',
          confirmLabel: link == null ? 'Delete' : 'Disconnect',
        )) {
      return;
    }
    if (link != null) {
      await ref.read(partnerLiveProvider.notifier).disconnect(link.id);
    } else {
      await PartnerInboxRepository().remove(local!.id);
      await onSavedChanged();
    }
  }
}

class _SendThought extends ConsumerStatefulWidget {
  const _SendThought({required this.link, required this.name});
  final PartnerLink link;
  final String name;

  @override
  ConsumerState<_SendThought> createState() => _SendThoughtState();
}

class _SendThoughtState extends ConsumerState<_SendThought> {
  PartnerReaction? _sending;

  Future<void> _send(PartnerReaction reaction) async {
    setState(() => _sending = reaction);
    final result = await ref
        .read(partnerLiveProvider.notifier)
        .react(widget.link.id, reaction);
    if (!mounted) return;
    setState(() => _sending = null);
    showAppToast(
      context,
      message: switch (result) {
        ReactionResult.sent => 'Sent',
        ReactionResult.queued => 'It will be sent when you are online',
        ReactionResult.refused => 'That is enough for today',
      },
      kind: result == ReactionResult.sent ? ToastKind.success : ToastKind.info,
    );
  }

  @override
  Widget build(BuildContext context) {
    final last = widget.link.reaction;
    final at = widget.link.reactionAt;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: const PartnerText('Send a thought', size: 17, strong: true),
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final reaction in PartnerReaction.values)
                ItemPill(
                  key: ValueKey('partner-react-${reaction.name}'),
                  label: reaction.label,
                  symbol: partnerReactionSymbol(reaction),
                  tone: AppTone.magenta,
                  selected: _sending == reaction,
                  onTap: () {
                    if (_sending == null) _send(reaction);
                  },
                ),
            ],
          ),
          if (last != null && at != null) ...[
            const SizedBox(height: AppSpacing.md),
            PartnerText.muted(
              'Sent “${last.label}”, ${partnerWhen(at, DateTime.now())}',
              size: 13,
            ),
          ],
        ],
      ),
    );
  }
}

class _ReminderGroup extends ConsumerWidget {
  const _ReminderGroup();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings =
        ref.watch(partnerReminderProvider).valueOrNull ??
        const PartnerReminderSettings();
    Future<void> save(PartnerReminderSettings next) async {
      if (next.enabled &&
          !settings.enabled &&
          !await ref.read(partnerRemindersProvider).allow()) {
        if (context.mounted) {
          showAppToast(
            context,
            message: 'Allow notifications for CycleCare in system settings.',
            kind: ToastKind.info,
          );
        }
        return;
      }
      await ref.read(partnerReminderProvider.notifier).save(next);
      await ref.read(partnerLiveProvider.notifier).rescheduleReminders();
    }

    return PartnerGroup(
      title: 'Reminder',
      children: [
        SwitchRow(
          key: const ValueKey('partner-reminder'),
          symbol: 'period_coming',
          title: 'Before the estimated period',
          description:
              'Set on this phone. It says only that you asked for a reminder, '
              'and needs an update from the last two weeks.',
          value: settings.enabled,
          showDivider: false,
          onChanged: (on) => save(settings.copyWith(enabled: on)),
        ),
        if (settings.enabled)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
            child: SegmentedTabs<int>(
              semanticLabel: 'Days before',
              segments: const [
                SegmentOption(value: 1, label: '1 day'),
                SegmentOption(value: 2, label: '2 days'),
                SegmentOption(value: 5, label: '5 days'),
              ],
              value: settings.daysBefore,
              onChanged: (days) => save(settings.copyWith(daysBefore: days)),
            ),
          ),
      ],
    );
  }
}
