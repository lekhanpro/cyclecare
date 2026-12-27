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
import '../together/together.dart' show togetherOpenProvider;
import 'application/partner_about_notes.dart';
import 'application/partner_live_controller.dart';
import 'data/partner_inbox_repository.dart';
import 'domain/partner_help.dart';
import 'domain/partner_link.dart';
import 'partner_calendar.dart';
import 'partner_flows.dart';
import 'partner_join_screen.dart';
import 'partner_kit.dart';
import 'partner_today.dart';
import 'partner_topics_screen.dart';
import 'partner_us.dart';
import 'partner_view.dart';
import 'room/room_page.dart';

enum _Tab {
  today('Today', AppIcons.home),
  calendar('Calendar', AppIcons.calendar),
  learn('Learn', AppIcons.book),
  us('Us', AppIcons.partnerPair);

  const _Tab(this.label, this.icon);
  final String label;
  final IconData icon;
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
    // What was written down before there was a code comes along.
    unawaited(
      ref
          .read(partnerAboutNotesProvider.notifier)
          .bring(source)
          .catchError((_) {}),
    );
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
      for (final l in live.received) PartnerSource.live(l),
      for (final u in saved) PartnerSource.local(u),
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
    _sources = sources;
    final today = ref.watch(todayProvider);
    // Something to look at comes first. Not "what has not ended": that would
    // tell a stop from a pause.
    final source =
        sources.where((s) => s.id == _selected).firstOrNull ??
        sources
            .where((s) => s.current(DateTime.now(), today) != null)
            .firstOrNull ??
        sources.first;

    return PopScope(
      // Back leaves the other tabs before it leaves the dashboard.
      canPop: _tab == _Tab.today,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) setState(() => _tab = _Tab.today);
      },
      child: RoomSurface(builder: (context, _) => Scaffold(
        backgroundColor: Colors.transparent,
        body: IndexedStack(
          index: _tab.index,
          children: [
            _today(source, today),
            _page(_Tab.calendar, [_calendar(source, today)]),
            const _LearnTab(),
            PartnerUsTab(
              title: _Tab.us.label,
              source: source,
              sources: sources,
              today: today,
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
      )),
    );
  }

  Widget _page(_Tab tab, List<Widget> children) => RefreshIndicator(
    onRefresh: _refresh,
    child: GlassPageScaffold(title: tab.label, children: children),
  );

  /// Null when there is something to show. One look for every kind of silence:
  /// paused, held, stopped, run out and offline.
  Widget? _unavailable(PartnerSource source, DateTime today) {
    final link = source.link;
    if (link?.isPairing ?? false) return _Waiting(link: link!);
    if (source.current(DateTime.now(), today) != null) return null;
    return link == null
        ? EmptyState(
            icon: AppIcons.clock,
            title: 'This snapshot has run out',
            message: 'Ask for a new one.',
            actionLabel: 'Enter a code',
            onAction: _enterCode,
          )
        : const PartnerNoUpdate();
  }

  void _openUs() => setState(() => _tab = _Tab.us);

  Widget _today(PartnerSource source, DateTime today) {
    final current = source.current(DateTime.now(), today);
    final link = source.link;
    return PartnerTodayRoom(
      news: link?.isPairing ?? false
          ? PartnerNews.pairing
          : current != null
          ? PartnerNews.update
          : link == null
          ? PartnerNews.runOut
          : PartnerNews.quiet,
      snapshot: link?.isPairing ?? false ? null : current,
      live: link != null,
      updatedAt: link?.updatedAt,
      about:
          ref.watch(partnerAboutNotesProvider).valueOrNull?[source.id] ??
          const {},
      onCalendar: (day) => setState(() {
        _day = day;
        _tab = _Tab.calendar;
      }),
      onTogether: ref.watch(togetherOpenProvider) ? _openUs : null,
      onConnection: () => _openConnection(source, today),
      onCode: _enterCode,
      onRefresh: _refresh,
      pairing: link == null ? null : _Waiting(link: link),
    );
  }

  List<PartnerSource> _sources = const [];

  void _openConnection(PartnerSource source, DateTime today) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PartnerConnectionScreen(
            source: source,
            sources: _sources,
            today: today,
            onSelect: (id) => setState(() => _selected = id),
            onEnterCode: _enterCode,
            onSavedChanged: _loadSaved,
          ),
        ),
      );

  Future<void> _refresh() async {
    final reached = await ref.read(partnerLiveProvider.notifier).refresh();
    if (!reached && mounted) {
      showAppToast(
        context,
        message: 'You are offline. This is the last update.',
        kind: ToastKind.info,
      );
    }
  }

  Widget _calendar(PartnerSource source, DateTime today) {
    final blocked = _unavailable(source, today);
    if (blocked != null) return blocked;
    final snapshot = source.current(DateTime.now(), today)!;
    if (partnerEvents(snapshot).isEmpty) {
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
      const PartnerTopicGrid(),
      const SectionGap(large: true),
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
