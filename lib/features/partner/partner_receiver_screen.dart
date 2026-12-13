import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_icons.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';
import 'application/partner_live_controller.dart';
import 'data/partner_inbox_repository.dart';
import 'data/partner_sync_models.dart';
import 'domain/partner_share_code.dart';
import 'domain/partner_share_settings.dart';
import 'partner_calendar.dart';
import 'partner_flows.dart';
import 'partner_hub_screen.dart';
import 'partner_view.dart';

enum _Tab { today, calendar, connection }

/// A supporter's own read-only space. It never reads the owner's tracker.
class PartnerReceiverScreen extends ConsumerStatefulWidget {
  const PartnerReceiverScreen({super.key});
  @override
  ConsumerState<PartnerReceiverScreen> createState() =>
      _PartnerReceiverScreenState();
}

class _PartnerReceiverScreenState extends ConsumerState<PartnerReceiverScreen>
    with WidgetsBindingObserver {
  final _inbox = PartnerInboxRepository();
  List<LocalPartnerUpdate> _manual = [];
  String? _selected;
  String? _error;
  _Tab _tab = _Tab.today;
  bool _working = false;
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_load());
    _clock = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clock?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      setState(() {});
      unawaited(ref.read(partnerLiveProvider.notifier).refresh());
    }
  }

  Future<void> _load() async {
    try {
      final items = await _inbox.load();
      if (mounted) setState(() => _manual = items);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not read saved updates. Please retry.');
      }
    }
  }

  /// One box for both kinds of code: an invitation pairs a live link, an
  /// update code is kept locally.
  Future<void> _addCode({String? replaceId}) async {
    final raw = await showAppSheet<String>(
      context: context,
      title: replaceId == null ? 'Add a code' : 'Open a newer update',
      child: _CodeSheet(
        hint: replaceId == null ? 'CC1-… or CCLINK-…' : 'CC1-…',
      ),
    );
    if (raw == null || !mounted) return;
    final code = parsePairingCode(raw);
    if (code == null) {
      setState(
        () =>
            _error = const ShareCodeException(ShareCodeError.malformed).message,
      );
      return;
    }
    if (code.kind == PairingCodeKind.invite) {
      if (replaceId != null) {
        setState(
          () => _error =
              'That is an invitation, not an update. Use Add a code instead.',
        );
        return;
      }
      await _connect(code.value);
    } else {
      await _import(code.value, replaceId: replaceId);
    }
  }

  Future<void> _connect(String code) async {
    final state =
        ref.read(partnerLiveProvider).valueOrNull ?? const PartnerLiveState();
    if (!state.configured || !state.signedIn) {
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => const PartnerServerSetupScreen(),
        ),
      );
      if (!mounted) return;
    }
    final ready = ref.read(partnerLiveProvider).valueOrNull;
    if (ready?.signedIn != true) return;
    final success = await ref.read(partnerLiveProvider.notifier).accept(code);
    if (success && mounted) {
      setState(() {
        _selected = null;
        _tab = _Tab.today;
        _error = null;
      });
      showAppToast(context, message: 'Connected');
    }
  }

  Future<void> _import(String code, {String? replaceId}) async {
    setState(() {
      _working = true;
      _error = null;
    });
    try {
      final id = await _inbox.receive(code, replaceId: replaceId);
      await _load();
      if (mounted) {
        setState(() {
          _selected = 'local:$id';
          _tab = _Tab.today;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is ShareCodeException
              ? error.message
              : error is FormatException
              ? error.message
              : 'Could not keep this update. Please retry.',
        );
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _delete(LocalPartnerUpdate update) async {
    if (!await confirmAction(
      context,
      title: 'Delete saved dashboard?',
      message:
          'All received updates in this local dashboard will be removed '
          'from this device.',
      confirmLabel: 'Delete',
      destructive: true,
    )) {
      return;
    }
    try {
      await _inbox.remove(update.id);
      await _load();
      if (mounted) setState(() => _selected = null);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not delete the saved dashboard. Please retry.',
        );
      }
    }
  }

  Future<void> _choose(List<PartnerConnection> remote, String? selected) async {
    final picked = await showAppSheet<String>(
      context: context,
      title: 'Shared with me',
      child: Builder(
        builder: (sheet) => GlassGroup(
          // ListRow has no gutter of its own; the group supplies it.
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          dividerInset: 56,
          children: [
            for (final link in remote)
              ListRow(
                icon: AppIcons.hub,
                title: link.snapshot?.ownerName ?? 'Partner connection',
                subtitle: 'Live',
                showDivider: false,
                trailing: selected == 'remote:${link.id}'
                    ? Icon(AppIcons.check, color: sheet.accent.text)
                    : null,
                onTap: () => Navigator.of(sheet).pop('remote:${link.id}'),
              ),
            for (final update in _manual)
              ListRow(
                icon: AppIcons.partnerPair,
                title: update.latest.ownerName ?? 'One-off update',
                subtitle: 'Saved on this phone',
                showDivider: false,
                trailing: selected == 'local:${update.id}'
                    ? Icon(AppIcons.check, color: sheet.accent.text)
                    : null,
                onTap: () => Navigator.of(sheet).pop('local:${update.id}'),
              ),
          ],
        ),
      ),
    );
    if (picked != null && mounted) setState(() => _selected = picked);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(partnerLiveProvider);
    final state = async.valueOrNull ?? const PartnerLiveState();
    final remote = state.links
        .where((l) => l.partnerId == state.userId && state.userId != null)
        .toList();
    final ids = [
      ...remote.map((l) => 'remote:${l.id}'),
      ..._manual.map((m) => 'local:${m.id}'),
    ];
    final selected = ids.contains(_selected) ? _selected : ids.firstOrNull;
    final connection = remote
        .where((l) => 'remote:${l.id}' == selected)
        .firstOrNull;
    final local = _manual.where((l) => 'local:${l.id}' == selected).firstOrNull;
    final snapshot = connection?.snapshot ?? local?.latest;
    final expired =
        (connection?.expiredAt(DateTime.now()) ?? false) ||
        (snapshot?.isExpiredAt(DateTime.now()) ?? false);
    final revoked = connection?.revoked ?? false;
    final canHome = local != null || (connection?.consent.home ?? false);
    final canCalendar =
        local != null || (connection?.consent.calendar ?? false);

    Widget body;
    if (_tab == _Tab.connection) {
      body = _settings(state, connection, local);
    } else if (selected == null) {
      body = _empty();
    } else if (revoked || expired) {
      body = EmptyState(
        icon: AppIcons.privacy,
        title: revoked ? 'Sharing was stopped' : 'This update has expired',
        message:
            'Ask your partner for a new code or invitation. Your '
            'connection settings stay available.',
      );
    } else if ((_tab == _Tab.today && !canHome) ||
        (_tab == _Tab.calendar && !canCalendar)) {
      body = const EmptyState(
        icon: AppIcons.privacy,
        title: 'This page is not shared',
        message:
            'Your partner chooses which pages you can see. You can still '
            'manage your own connection.',
      );
    } else if (snapshot == null) {
      body = const EmptyState(
        icon: AppIcons.partnerPair,
        title: 'Waiting for a shared update',
        message:
            'You are connected. Only what your partner switches on will '
            'appear here.',
      );
    } else if (_tab == _Tab.calendar) {
      body = PartnerCalendar(snapshot: snapshot);
    } else {
      body = PartnerTodayView(
        snapshot: snapshot,
        live: connection != null,
        banner: _freshness(state, connection, local, snapshot),
      );
    }

    return GlassPageScaffold(
      title: 'Partner dashboard',
      actions: [
        IconButton(
          tooltip: 'Check for updates',
          onPressed: state.busy
              ? null
              : () async {
                  await ref.read(partnerLiveProvider.notifier).refresh();
                  await _load();
                },
          icon: const Icon(AppIcons.refresh),
        ),
        IconButton(
          key: const ValueKey('partner-add-code'),
          tooltip: 'Add a code',
          onPressed: () => _addCode(),
          icon: const Icon(AppIcons.plus),
        ),
      ],
      children: [
        SegmentedTabs<_Tab>(
          semanticLabel: 'Partner dashboard pages',
          segments: const [
            SegmentOption(
              value: _Tab.today,
              label: 'Today',
              icon: AppIcons.home,
            ),
            SegmentOption(
              value: _Tab.calendar,
              label: 'Calendar',
              icon: AppIcons.calendar,
            ),
            SegmentOption(
              value: _Tab.connection,
              label: 'Connection',
              icon: AppIcons.settings,
            ),
          ],
          value: _tab,
          onChanged: (t) => setState(() => _tab = t),
        ),
        const SizedBox(height: AppSpacing.md),
        if (ids.length > 1) ...[
          GlassGroup(
            // ListRow has no gutter of its own; the group supplies it.
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            dividerInset: 56,
            children: [
              ListRow(
                icon: AppIcons.partnerPair,
                title:
                    snapshot?.ownerName ??
                    (connection != null ? 'Partner connection' : 'Update'),
                subtitle: 'Shared with me · ${ids.length} sources',
                value: 'Change',
                showDivider: false,
                onTap: () => _choose(remote, selected),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (_error != null || state.error != null) ...[
          InfoBanner(
            icon: AppIcons.error,
            tone: AppColors.error,
            title: 'Update needs attention',
            message: _error ?? state.error!,
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (_working || state.busy) ...[
          const LinearProgressIndicator(
            semanticsLabel: 'Updating partner dashboard',
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        body,
      ],
    );
  }

  Widget _empty() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: AppSpacing.lg),
      EmptyStateView(
        icon: AppIcons.partnerPair,
        title: 'Support starts here',
        message:
            'See the cycle updates, feelings and support tips your '
            'partner chooses to share. You can never edit their records.',
        actionLabel: 'Add a code',
        actionIcon: AppIcons.plus,
        onAction: () => _addCode(),
      ),
      const SizedBox(height: AppSpacing.md),
      Text(
        'Your partner sends you an update code, or an invitation for live '
        'updates, from their Partner page.',
        textAlign: TextAlign.center,
        style: AppTextStyles.body(
          fontSize: 13,
          height: 1.45,
        ).copyWith(color: context.mutedColor),
      ),
    ],
  );

  Widget _freshness(
    PartnerLiveState state,
    PartnerConnection? connection,
    LocalPartnerUpdate? local,
    PartnerSnapshot snapshot,
  ) {
    final age = DateTime.now().difference(snapshot.createdAt);
    final old = age >= const Duration(days: 1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (old)
          const InfoBanner(
            icon: AppIcons.clock,
            message:
                'This update is over a day old. Feelings and plans may '
                'have changed.',
          ),
        if (connection != null && state.lastChecked != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Text(
              'Checked ${DateFormat('HH:mm').format(state.lastChecked!.toLocal())}',
              textAlign: TextAlign.end,
              style: AppTextStyles.body(
                fontSize: 12,
              ).copyWith(color: context.subtleColor),
            ),
          ),
      ],
    );
  }

  List<Widget> _historyRows(
    List<PartnerSnapshot> history, {
    String? linkId,
  }) => [
    for (final snapshot in history)
      ListRow(
        icon: AppIcons.clock,
        title: DateFormat('d MMM, HH:mm').format(snapshot.createdAt.toLocal()),
        subtitle: snapshot.isExpiredAt(DateTime.now())
            ? 'Expired'
            : snapshot.mood ?? snapshot.phase ?? 'Shared update',
        showDivider: false,
        enabled: !snapshot.isExpiredAt(DateTime.now()),
        onTap: snapshot.isExpiredAt(DateTime.now())
            ? null
            : () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) =>
                      PartnerHistoryScreen(snapshot: snapshot, linkId: linkId),
                ),
              ),
      ),
  ];

  Widget _settings(
    PartnerLiveState state,
    PartnerConnection? link,
    LocalPartnerUpdate? local,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (link != null) ...[
        GlassGroup(
          // ListRow has no gutter of its own; the group supplies it.
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          dividerInset: 56,
          title: 'Live connection',
          children: [
            ListRow(
              icon: link.revoked ? AppIcons.blocked : AppIcons.hub,
              title: link.revoked
                  ? 'Sharing was stopped'
                  : link.expiredAt(DateTime.now())
                  ? 'Connection expired'
                  : 'Connected',
              subtitle:
                  'Expires '
                  '${DateFormat('d MMM yyyy').format(link.expiresAt.toLocal())}',
              showDivider: false,
            ),
            ListRow(
              icon: AppIcons.eye,
              title: 'Pages shared with you',
              subtitle: [
                if (link.consent.home) 'Today',
                if (link.consent.calendar) 'Calendar',
              ].join(' · ').ifEmpty('None right now'),
              showDivider: false,
            ),
            ListRow(
              icon: AppIcons.linkOff,
              title: 'Disconnect',
              subtitle: 'Stop receiving updates from this connection',
              danger: true,
              showDivider: false,
              onTap: state.busy
                  ? null
                  : () async {
                      if (await confirmAction(
                        context,
                        title: 'Disconnect?',
                        message:
                            'Future updates stop, and saved server '
                            'data for this connection is removed.',
                        confirmLabel: 'Disconnect',
                        destructive: true,
                      )) {
                        await ref
                            .read(partnerLiveProvider.notifier)
                            .disconnect(link.id);
                      }
                    },
            ),
          ],
        ),
        const SectionGap(),
        FutureBuilder<List<PartnerSnapshot>>(
          future: ref
              .read(partnerSyncRepositoryProvider)
              .cachedHistory(link.id),
          builder: (context, result) {
            final rows = _historyRows(result.data ?? [], linkId: link.id);
            return rows.isEmpty
                ? const SizedBox.shrink()
                : GlassGroup(
                    // ListRow has no gutter of its own; the group supplies it.
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                    ),
                    dividerInset: 56,
                    title: 'Earlier updates',
                    children: rows,
                  );
          },
        ),
      ],
      if (local != null) ...[
        GlassGroup(
          // ListRow has no gutter of its own; the group supplies it.
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          dividerInset: 56,
          title: 'Saved update',
          subtitle: 'One-off updates stay on this phone and do not sync',
          children: [
            ListRow(
              icon: AppIcons.refresh,
              title: 'Open a newer update',
              showDivider: false,
              onTap: () => _addCode(replaceId: local.id),
            ),
            ListRow(
              icon: AppIcons.trash,
              title: 'Delete saved dashboard',
              danger: true,
              showDivider: false,
              onTap: () => _delete(local),
            ),
          ],
        ),
        if (local.snapshots.length > 1) ...[
          const SectionGap(),
          GlassGroup(
            // ListRow has no gutter of its own; the group supplies it.
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            dividerInset: 56,
            title: 'Earlier updates',
            children: _historyRows(local.snapshots.skip(1).toList()),
          ),
        ],
      ],
      const SectionGap(),
      GlassGroup(
        // ListRow has no gutter of its own; the group supplies it.
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        dividerInset: 56,
        title: 'This phone',
        children: [
          ListRow(
            icon: AppIcons.plus,
            title: 'Add a code',
            subtitle: 'An update code or a live invitation',
            showDivider: false,
            onTap: () => _addCode(),
          ),
          ListRow(
            icon: AppIcons.home,
            title: 'Open CycleCare on this dashboard',
            subtitle: 'For a phone used only to support someone',
            showDivider: false,
            onTap: () => _setStart(true),
          ),
          ListRow(
            icon: AppIcons.cycle,
            title: 'Open CycleCare on my own tracking',
            showDivider: false,
            onTap: () => _setStart(false),
          ),
        ],
      ),
      const SectionGap(),
      const ExpansionTile(
        title: Text('About partner access'),
        children: [
          Text(
            'You receive a read-only copy of what your partner selected. '
            'The calendar never fills in unshared periods or predicts new '
            'cycles. Feelings are from the update day, not a description '
            'of how someone must feel now. Stopping blocks server reads at '
            'once; an offline copy may remain until it expires. One-off '
            'codes are not encrypted messages; open them only from '
            'someone you trust.',
          ),
        ],
      ),
    ],
  );

  Future<void> _setStart(bool partner) async {
    try {
      await setPartnerStartRole(partner);
      if (mounted) {
        showAppToast(
          context,
          message: partner
              ? 'CycleCare will open on this dashboard'
              : 'CycleCare will open on your tracking',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not save your start preference.');
      }
    }
  }
}

extension on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}

/// Paste box for any partner code, returned on Open.
class _CodeSheet extends StatefulWidget {
  const _CodeSheet({required this.hint});
  final String hint;
  @override
  State<_CodeSheet> createState() => _CodeSheetState();
}

class _CodeSheetState extends State<_CodeSheet> {
  final _text = TextEditingController();
  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        'Paste the code your partner sent. An update code shows their '
        'shared update; an invitation connects live updates.',
        style: AppTextStyles.body(
          fontSize: 14,
          height: 1.45,
        ).copyWith(color: context.mutedColor),
      ),
      const SizedBox(height: AppSpacing.md),
      PartnerCodeField(
        fieldKey: const Key('partner-receiver-code'),
        controller: _text,
        hint: widget.hint,
      ),
      const SizedBox(height: AppSpacing.lg),
      PrimaryButton(
        key: const ValueKey('partner-receiver-open'),
        label: 'Open',
        onPressed: () => Navigator.pop(context, _text.text),
      ),
    ],
  );
}

/// An archive route rechecks current permissions for every provider update.
/// Historical snapshots never freeze access grants or bypass their expiry.
class PartnerHistoryScreen extends ConsumerStatefulWidget {
  const PartnerHistoryScreen({super.key, required this.snapshot, this.linkId});
  final PartnerSnapshot snapshot;
  final String? linkId;
  @override
  ConsumerState<PartnerHistoryScreen> createState() =>
      _PartnerHistoryScreenState();
}

class _PartnerHistoryScreenState extends ConsumerState<PartnerHistoryScreen>
    with WidgetsBindingObserver {
  Timer? _expiry;
  DateTime? _scheduledExpiry;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _expiry?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) setState(() {});
  }

  void _schedule(DateTime expires) {
    if (_scheduledExpiry == expires) return;
    _scheduledExpiry = expires;
    _expiry?.cancel();
    final wait = expires.difference(DateTime.now());
    if (wait > Duration.zero) {
      _expiry = Timer(wait, () {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(partnerLiveProvider).valueOrNull;
    final link = state?.links.where((l) => l.id == widget.linkId).firstOrNull;
    var expires = widget.snapshot.expiresAt;
    if (link != null && link.expiresAt.isBefore(expires)) {
      expires = link.expiresAt;
    }
    _schedule(expires);
    final blocked =
        widget.snapshot.isExpiredAt(DateTime.now()) ||
        (widget.linkId != null &&
            (link == null ||
                link.revoked ||
                link.expiredAt(DateTime.now()) ||
                !link.consent.home ||
                !link.consent.automaticUpdates ||
                state?.userId == null ||
                link.partnerId != state?.userId));
    final selected = widget.linkId == null
        ? widget.snapshot
        : link?.consent.filter(widget.snapshot);
    return GlassPageScaffold(
      title: 'Earlier update',
      children: [
        if (blocked || selected == null)
          const EmptyState(
            icon: AppIcons.privacy,
            title: 'This update is no longer available',
            message:
                'It has expired or your partner changed access. Return '
                'to your dashboard for current settings.',
          )
        else
          PartnerTodayView(snapshot: selected),
      ],
    );
  }
}
