import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';
import '../together/together.dart';
import '../tracking/application/cycle_tracker_controller.dart';
import '../reminders/domain/open_only.dart';
import 'application/partner_about_notes.dart';
import 'application/partner_live_controller.dart';
import 'application/partner_reminder.dart';
import 'application/partner_start.dart';
import 'data/partner_inbox_repository.dart';
import 'domain/partner_about.dart';
import 'domain/partner_help.dart';
import 'domain/partner_link.dart';
import 'domain/partner_share_code.dart';
import 'domain/partner_share_settings.dart';
import 'partner_about_editor.dart';
import 'partner_about_view.dart';
import 'partner_end_dialog.dart';
import 'partner_kit.dart';
import 'room/room_door.dart';
import 'room/room_page.dart';
import 'room/room_parts.dart';
import 'safety/sharing_safely_screen.dart';
import 'space/space_section.dart';

// The partner's "Us": a place for two. Everything about the connection itself is
// one row away, on [PartnerConnectionScreen].

/// One dashboard this phone can show.
class PartnerSource {
  const PartnerSource.live(PartnerLink this.link) : local = null;
  const PartnerSource.local(LocalPartnerUpdate this.local) : link = null;

  /// Nobody yet: the dashboard of somebody without a code.
  const PartnerSource.none() : link = null, local = null;
  final PartnerLink? link;
  final LocalPartnerUpdate? local;

  bool get isNone => link == null && local == null;

  String get id => link != null
      ? 'live:${link!.id}'
      : local != null
      ? 'local:${local!.id}'
      : noCodeDashboard;

  /// The newest update as it is, also when it has run out. For its name and age.
  PartnerSnapshot? get snapshot => link?.snapshot ?? local?.latest;

  /// What may be shown today: nothing once it has run out or the link has ended,
  /// and nothing about the cycle once its dates are over.
  PartnerSnapshot? current(DateTime now, DateTime today) {
    final s = snapshot;
    return s == null ||
            s.isExpiredAt(now) ||
            link?.state == PartnerLinkState.ended
        ? null
        : s.asOf(today);
  }

  String? get ownerName => snapshot?.ownerName;
  String get name => ownerName ?? 'Your partner';
}

class PartnerUsTab extends ConsumerWidget {
  const PartnerUsTab({
    super.key,
    required this.source,
    required this.sources,
    required this.today,
    required this.onConnection,
  });
  final PartnerSource source;
  final List<PartnerSource> sources;
  final DateTime today;
  final VoidCallback onConnection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final link = source.link;
    final now = DateTime.now();
    final current = source.current(now, today);
    final pairing = link?.isPairing ?? false;
    final own =
        ref.watch(partnerAboutNotesProvider).valueOrNull?[source.id] ??
        const <AboutLine, String>{};
    final shared = current?.about ?? const <AboutLine, String>{};
    // Without a dashboard's name, none: a one-off that ran out says no more.
    final name = current?.ownerName;
    Widget wall(Widget child, {double gap = AppSpacing.xxl}) =>
        Padding(padding: EdgeInsets.fromLTRB(16, gap, 16, 0), child: child);
    return RoomSurface(
      room: 'us',
      light: TogetherTable.light,
      builder: (context, _) => RoomScroll(
        roomHeight: 420,
        builder: (context, scroll) => [
          TogetherTable(
            title: name == null ? 'You two' : 'You and $name',
            scroll: scroll,
          ),
          TogetherSection(name: name ?? ''),
          // Each connection, also while it is quiet: the space says the same
          // sentence for every kind of silence.
          for (final s in sources)
            if (s.link case final link? when !link.isPairing)
              wall(
                SpaceSection(
                  key: ValueKey('partner-space-${link.id}'),
                  linkId: link.id,
                  name: s.current(now, today)?.ownerName ?? '',
                ),
                gap: 32,
              ),
          // Without an update everything about the link goes, so that a pause, a
          // hold and a stop leave the same page.
          if (link != null &&
              link.isActive &&
              current != null &&
              link.reactionsAllowed)
            wall(_SendThought(link: link)),
          if (!pairing)
            wall(
              AboutPane(
                name: name,
                shared: shared,
                own: own,
                onWrite: () => _write(context, ref, own, shared),
              ),
            ),
          wall(
            PartnerGroup(
              children: [
                ListRow(
                  key: const ValueKey('partner-us-connection'),
                  symbol: 'connect_code',
                  title: 'Connection',
                  subtitle: 'Codes, a reminder, sharing safely',
                  showDivider: false,
                  showChevron: true,
                  onTap: onConnection,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _write(
    BuildContext context,
    WidgetRef ref,
    Map<AboutLine, String> own,
    Map<AboutLine, String> shared,
  ) async {
    final lines = await AboutEditorScreen.open(
      context,
      lines: own,
      owner: false,
      known: shared.keys.toSet(),
    );
    if (lines == null || !context.mounted) return;
    try {
      // A note under a line they have since shared stays, only not shown.
      await ref.read(partnerAboutNotesProvider.notifier).save(source.id, {
        for (final MapEntry(:key, :value) in own.entries)
          if (shared.containsKey(key)) key: value,
        ...lines,
      });
    } catch (_) {
      if (context.mounted) {
        showAppToast(
          context,
          message: 'That could not be saved. Try again.',
          kind: ToastKind.error,
        );
      }
    }
  }
}

/// Everything about the connection: what is shared, the reminder, the safety
/// number, codes, the other dashboards, one's own cycle, and the way out.
class PartnerConnectionScreen extends ConsumerWidget {
  const PartnerConnectionScreen({
    super.key,
    required this.source,
    required this.sources,
    required this.today,
    required this.onSelect,
    required this.onEnterCode,
    required this.onSavedChanged,
  });
  final PartnerSource source;
  final List<PartnerSource> sources;
  final DateTime today;
  final ValueChanged<String> onSelect;
  final VoidCallback onEnterCode;
  final Future<void> Function() onSavedChanged;

  /// Names only what is there. What is missing is never mentioned.
  static List<PartnerCategory> _shared(PartnerSnapshot s) => [
    if (s.phase != null || s.part != null || s.cycleDay != null)
      PartnerCategory.phase,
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
    PartnerCategory.about => 'The small things',
    _ => c.label,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The link as it is now: an update may arrive while this page is open.
    final live = ref.watch(partnerLiveProvider).valueOrNull?.received;
    final at = source.link == null
        ? source
        : live
                  ?.where((l) => l.id == source.link!.id)
                  .map(PartnerSource.live)
                  .firstOrNull ??
              source;
    final link = at.link;
    final current = at.current(DateTime.now(), today);
    final active = (link?.isActive ?? false) && current != null;
    final onboarded =
        ref
            .watch(cycleTrackerControllerProvider)
            .valueOrNull
            ?.preferences
            .onboardingCompleted ??
        false;
    final shared = current == null
        ? const <PartnerCategory>[]
        : _shared(current);
    final who = current?.ownerName ?? 'Your partner';
    Widget wall(Widget child, {double gap = AppSpacing.xl}) => Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, gap, 16, 0),
          child: SizedBox(width: double.infinity, child: child),
        ),
      ),
    );
    return RoomSurface(
      builder: (context, _) => Scaffold(
        backgroundColor: Colors.transparent,
        body: RoomScroll(
          builder: (context, _) => [
            const RoomTopBar(title: 'Connection'),
            const SizedBox(height: AppSpacing.md),
            if (roomIsRoomy(context)) const RoomDoor(height: 190, rail: true),
            wall(
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    RoomHeading(
                      link?.isPairing ?? false
                          ? 'Waiting for approval'
                          : at.isNone
                          ? 'Have a partner code?'
                          : current == null
                          ? 'No update right now'
                          : '$who shares these',
                    ),
                    if (at.isNone)
                      const RoomText.muted(
                        'It opens what they share with you.',
                      ),
                    if (current != null) ...[
                      const SizedBox(height: 2),
                      RoomText.muted(
                        link == null
                            ? 'From a snapshot, '
                                  '${partnerWhen(current.createdAt, DateTime.now())}. '
                                  'It does not update.'
                            : 'Updated '
                                  '${partnerWhen(link.updatedAt ?? current.createdAt, DateTime.now())}. '
                                  '$who chooses, and can change it any time.',
                      ),
                    ],
                  ],
                ),
              ),
              gap: 28,
            ),
            if (shared.isNotEmpty)
              wall(
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    for (final c in shared)
                      PartnerWord(
                        symbol: partnerCategorySymbol(c),
                        text: _label(c),
                      ),
                  ],
                ),
                gap: AppSpacing.lg,
              ),
            // Whatever dates there are, so that a row that goes says nothing.
            if (active) wall(const _ReminderGroup(), gap: AppSpacing.xxl),
            if (sources.length > 1)
              wall(
                PartnerGroup(
                  title: 'Whose page?',
                  children: [
                    for (final s in sources)
                      ListRow(
                        symbol: s.link != null ? 'partner' : null,
                        icon: AppIcons.clock,
                        // Without an update no name either, whatever ended it.
                        title: s.link == null
                            ? s.name
                            : s.current(DateTime.now(), today)?.ownerName ??
                                  'Your partner',
                        subtitle: s.link != null ? 'By code' : 'Snapshot',
                        showDivider: false,
                        selected: s.id == source.id,
                        onTap: () {
                          onSelect(s.id);
                          Navigator.of(context).pop();
                        },
                      ),
                  ],
                ),
                gap: AppSpacing.xxl,
              ),
            wall(
              PartnerGroup(
                title: 'Codes',
                children: [
                  if (active && link!.safetyNumber != null)
                    ListRow(
                      icon: AppIcons.shield,
                      title: 'Safety number',
                      subtitle:
                          '${groupedSafetyNumber(link.safetyNumber!)}. '
                          'Read it out. It should match.',
                      showDivider: false,
                    ),
                  ListRow(
                    key: const ValueKey('partner-another-code'),
                    symbol: 'connect_code',
                    title: at.isNone ? 'Enter a code' : 'Enter another code',
                    showDivider: false,
                    showChevron: true,
                    onTap: () {
                      Navigator.of(context).pop();
                      onEnterCode();
                    },
                  ),
                ],
              ),
              gap: AppSpacing.xxl,
            ),
            wall(const SharingSafelyRow()),
            wall(
              PartnerGroup(
                children: [
                  ListRow(
                    key: const ValueKey('partner-own-cycle'),
                    symbol: 'goal_track_cycle',
                    title: onboarded
                        ? 'Switch to my cycle'
                        : 'Track my own cycle too',
                    subtitle: 'This page stays',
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
            ),
            if (!at.isNone)
              wall(
                PartnerGroup(
                  children: [
                    ListRow(
                      key: const ValueKey('partner-disconnect'),
                      icon: link == null ? AppIcons.trash : AppIcons.linkOff,
                      title: link == null
                          ? 'Delete this snapshot'
                          : 'Disconnect',
                      danger: true,
                      showDivider: false,
                      onTap: () => _remove(context, ref, at),
                    ),
                  ],
                ),
              ),
            if (!at.isNone)
              wall(
                RoomText.muted(
                  link == null
                      ? 'This snapshot is kept on this phone only.'
                      : 'Your partner decides what is here and can change it at '
                            'any time. A copy of the last update stays on this '
                            'phone until the next one replaces it.',
                  size: 14,
                ),
              ),
          ],
        ),
      ),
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
    PartnerSource at,
  ) async {
    final link = at.link;
    final notes = ref.read(partnerAboutNotesProvider.notifier);
    final navigator = Navigator.of(context);
    if (link == null) {
      if (!await confirmAction(
        context,
        title: 'Delete this snapshot?',
        message: 'It is removed from this phone, with what you wrote about it.',
      )) {
        return;
      }
      await PartnerInboxRepository().remove(at.local!.id);
      await notes.forget(at.id);
      navigator.pop();
      await onSavedChanged();
      return;
    }
    final clear = await askToEnd(
      context,
      ref,
      title: 'Disconnect?',
      message:
          'You stop seeing their updates. To connect again you need a new code.',
      confirmLabel: 'Disconnect',
    );
    if (clear == null) return;
    if (clear && context.mounted) await clearTogether(context, ref);
    // Notes first: they go with the dashboard, and the page with the link.
    await notes.forget(at.id);
    final live = ref.read(partnerLiveProvider.notifier);
    navigator.pop();
    await live.disconnect(link.id);
  }
}

class _SendThought extends ConsumerStatefulWidget {
  const _SendThought({required this.link});
  final PartnerLink link;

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
          description: reminderWords(
            'Set on this phone. It says only that you asked for a reminder, '
            'and needs an update from the last two weeks.',
          ),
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
