import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/app_settings_provider.dart';
import '../../core/providers/today_provider.dart';
import '../../core/router/app_router.dart';
import '../../core/services/haptics.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';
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

enum _Tab {
  today('Today', AppIcons.home),
  calendar('Calendar', AppIcons.calendar),
  learn('Learn', AppIcons.book),
  us('Us', AppIcons.heart);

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
    // Something that still works comes before something that has ended.
    final source =
        sources.where((s) => s.id == _selected).firstOrNull ??
        sources
            .where((s) => s.link?.state != PartnerLinkState.ended)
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
        bottomNavigationBar: _PartnerNavigationBar(
          selected: _tab,
          onSelected: (tab) {
            if (tab != _tab) Haptics.selection();
            setState(() => _tab = tab);
          },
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
      PartnerLinkState.ended => EmptyState(
        icon: AppIcons.linkOff,
        title: 'Not connected any more',
        message: 'To connect again you need a new code.',
        actionLabel: 'Enter a code',
        onAction: _enterCode,
      ),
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
    if (partnerEvents(snapshot).isEmpty) {
      return const EmptyState(
        icon: AppIcons.calendar,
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
    if (s.note != null) PartnerCategory.note,
  ];

  static String _label(PartnerCategory c) => switch (c) {
    PartnerCategory.help => 'What helps them',
    PartnerCategory.note => 'A message to you',
    _ => c.label,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final link = source.link;
    final local = source.local;
    final active = link?.isActive ?? false;
    final snapshot = source.snapshot;
    final current = snapshot != null && !snapshot.isExpiredAt(DateTime.now())
        ? snapshot
        : null;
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
                  icon: partnerCategoryIcon(c),
                  iconColor: partnerCategoryTone(c).of(context).ink,
                  iconBackground: partnerCategoryTone(c).of(context).surface,
                  iconTileSize: 36,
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
                  icon: s.link != null ? AppIcons.partnerPair : AppIcons.clock,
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
              icon: AppIcons.plus,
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
                  : active
                  ? 'Disconnect'
                  : 'Remove this dashboard',
              danger: true,
              showDivider: false,
              onTap: () => _remove(context, ref, link, local),
            ),
          ],
        ),
        const SectionGap(),
        PartnerGroup(
          title: 'Your own cycle',
          children: [
            ListRow(
              key: const ValueKey('partner-own-cycle'),
              icon: AppIcons.cycle,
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
                icon: AppIcons.share,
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
    if ((link == null || link.isActive) &&
        !await confirmAction(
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
                  icon: switch (reaction) {
                    PartnerReaction.thinking => AppIcons.heart,
                    PartnerReaction.proud => AppIcons.star,
                    PartnerReaction.help => AppIcons.cuddle,
                    PartnerReaction.dinner => AppIcons.nutrition,
                  },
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
          title: 'Before the estimated period',
          description:
              'Set on this phone. It says only that you asked for a reminder.',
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

/// The dashboard's own tab bar, in the same glass as the main one. Labels wrap
/// into two rows instead of shrinking when text is enlarged.
class _PartnerNavigationBar extends StatelessWidget {
  const _PartnerNavigationBar({
    required this.selected,
    required this.onSelected,
  });
  final _Tab selected;
  final ValueChanged<_Tab> onSelected;

  static const double _padding = 6;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    label: 'Partner navigation',
    child: SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(14, 6, 14, 10),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final scaler = MediaQuery.textScalerOf(context);
              final inner = constraints.maxWidth - _padding * 2;
              final widest = _widestLabel(context, scaler) + 12;
              final columns = [
                4,
                2,
                1,
              ].firstWhere((n) => widest * n <= inner, orElse: () => 1);
              final width = inner / columns;
              final height = math.max(
                58.0,
                42 + (scaler.scale(11) * 1.3).ceilToDouble(),
              );
              final brightness = Theme.of(context).brightness;
              final rows = _Tab.values.length ~/ columns;
              Widget surface(Widget child) => GlassSurface(
                key: const ValueKey('partner-navigation'),
                tone: GlassTone.chrome,
                elevation: GlassElevation.floating,
                borderRadius: BorderRadius.circular(
                  rows == 1 ? AppRadii.pill : 30,
                ),
                padding: const EdgeInsets.all(_padding),
                child: child,
              );
              final pill = GlassDecoration(
                fill: GlassTokens.chromeSelection(brightness),
                borderRadius: BorderRadius.circular(AppRadii.pill),
                rimWidth: 0,
              );
              if (rows == 1) {
                return LiquidTrack(
                  widths: List<double>.filled(columns, width),
                  height: height,
                  padding: const EdgeInsets.all(_padding),
                  selected: selected.index,
                  onSelected: (i) => onSelected(_Tab.values[i]),
                  swell: 0.03,
                  surface: surface,
                  look: LensLook(
                    pill: pill,
                    ink: GlassTokens.chromeAccentInk(
                      context.accent,
                      brightness,
                    ),
                  ),
                  slotBuilder: (context, i, highlighted) =>
                      _item(context, _Tab.values[i], highlighted),
                );
              }
              // Enlarged text wraps the tabs into rows, where nothing slides.
              return surface(
                Wrap(
                  children: [
                    for (final tab in _Tab.values)
                      SizedBox(
                        width: width,
                        height: height,
                        child: DecoratedBox(
                          decoration: tab == selected
                              ? pill
                              : const BoxDecoration(),
                          child: _item(context, tab, tab == selected),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    ),
  );

  static double _widestLabel(BuildContext context, TextScaler scaler) {
    var widest = 0.0;
    for (final tab in _Tab.values) {
      final painter = TextPainter(
        text: TextSpan(
          text: tab.label,
          style: AppTextStyles.body(fontSize: 11, fontWeight: FontWeight.w700),
        ),
        textScaler: scaler,
        textDirection: Directionality.of(context),
      )..layout();
      widest = math.max(widest, painter.width.ceilToDouble());
      painter.dispose();
    }
    return widest;
  }

  Widget _item(BuildContext context, _Tab tab, bool highlighted) {
    final on = tab == selected;
    final color = highlighted
        ? GlassTokens.chromeAccentInk(
            context.accent,
            Theme.of(context).brightness,
          )
        : context.inkColor;
    return Pressable(
      key: ValueKey('partner-tab-${tab.name}'),
      onTap: () => onSelected(tab),
      haptic: false,
      selected: on,
      inMutuallyExclusiveGroup: true,
      semanticLabel: tab.label,
      semanticValue: 'Tab ${tab.index + 1} of ${_Tab.values.length}',
      excludeChildSemantics: true,
      borderRadius: BorderRadius.circular(AppRadii.pill),
      scale: 1,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(tab.icon, size: 23, color: color),
          const SizedBox(height: 4),
          Text(
            tab.label,
            style: AppTextStyles.body(
              fontSize: 11,
              height: 1.3,
              fontWeight: FontWeight.w600,
            ).copyWith(color: color),
          ),
        ],
      ),
    );
  }
}
