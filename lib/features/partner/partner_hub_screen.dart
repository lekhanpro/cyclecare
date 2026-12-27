import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/today_provider.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';
import '../together/together.dart' show TogetherPaths, togetherOpenProvider;
import 'application/partner_live_controller.dart';
import 'application/partner_policy.dart';
import 'application/partner_providers.dart';
import 'application/partner_share_settings_controller.dart';
import 'domain/partner_code.dart';
import 'domain/partner_link.dart';
import 'domain/partner_share_settings.dart';
import 'partner_choose_screen.dart';
import 'partner_end_dialog.dart';
import 'partner_flows.dart';
import 'partner_kit.dart';
import 'partner_share_toggles.dart';
import 'space/space_section.dart';
import 'safety/owner_check.dart';
import 'safety/review_card.dart';
import 'safety/sharing_safely_screen.dart';

/// The owner's side of partner sharing: one page that is always about the next
/// step. Nothing connected, a code to send, somebody asking, or connected.
class PartnerHubScreen extends ConsumerWidget {
  const PartnerHubScreen({super.key});

  Future<bool?> _choose(BuildContext context, PartnerChoosePurpose purpose) =>
      Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => PartnerChooseScreen(purpose: purpose),
        ),
      );

  /// Somebody linked already has their choices on this page. Without a link they
  /// are made here, each time: a code holds what was chosen for it.
  Future<void> _sendSnapshot(
    BuildContext context,
    WidgetRef ref, {
    required bool chosen,
  }) async {
    if (!chosen) {
      final agreed = await _choose(context, PartnerChoosePurpose.sendSnapshot);
      if (agreed != true) return;
    }
    // Choosing has just asked. A code made without it leaves the phone too.
    if (!context.mounted) return;
    if (chosen && !await confirmOwner(context, ref)) return;
    if (context.mounted) await showPartnerShareSheet(context, ref);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(partnerShareSettingsProvider).valueOrNull;
    final live = ref.watch(partnerLiveProvider).valueOrNull;
    if (settings == null || live == null) {
      return const GlassPageScaffold(
        title: 'Partner',
        children: [SkeletonListRows()],
      );
    }
    final controller = ref.read(partnerLiveProvider.notifier);
    final sharing = live.sharing;
    final connected = sharing.where((l) => l.isActive).toList();
    final pairing = sharing.where((l) => l.isPairing).toList();
    final held = ref.watch(partnerHeldProvider);
    final received =
        live.received.isNotEmpty ||
        (ref.watch(partnerHasSnapshotProvider).valueOrNull ?? false);
    Future<void> openReceived() async {
      await context.push(AppRoutes.partnerDashboard);
      if (context.mounted) ref.invalidate(partnerHasSnapshotProvider);
    }

    return RefreshIndicator(
      onRefresh: controller.refresh,
      child: GlassPageScaffold(
        title: 'Partner',
        children: [
          if (live.error != null) ...[
            InfoBanner(
              icon: AppIcons.info,
              tone: AppColors.warning,
              message: live.error!,
              onDismiss: controller.clearError,
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
          if (live.stopping) ...[
            const InfoBanner(
              icon: AppIcons.clock,
              message:
                  'Sharing has stopped on this phone. The server will be told '
                  'as soon as you are online.',
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
          if (held && settings.isSetUp) ...[
            _HeldCard(connected: connected.isNotEmpty),
            const SizedBox(height: AppSpacing.lg),
          ],
          const PartnerReviewCard(),
          for (final link in pairing) ...[
            link.state == PartnerLinkState.requested
                ? _RequestCard(link: link, busy: live.busy)
                : _CodeCard(link: link, busy: live.busy),
            const SizedBox(height: AppSpacing.lg),
          ],
          for (final link in connected) ...[
            _ConnectedCard(link: link, settings: settings, held: held),
            const SizedBox(height: AppSpacing.lg),
            SpaceSection(
              key: ValueKey('partner-space-${link.id}'),
              linkId: link.id,
              name: link.name,
            ),
            const SectionGap(large: true),
          ],
          if (sharing.isEmpty) ...[
            _Doors(
              live: live,
              received: received,
              onReceived: openReceived,
              onShare: () => live.available
                  ? _choose(context, PartnerChoosePurpose.createCode)
                  : _sendSnapshot(context, ref, chosen: false),
            ),
            const SectionGap(large: true),
          ],
          if (ref.watch(togetherOpenProvider)) ...[
            TogetherLine(
              key: const ValueKey('partner-hub-together'),
              title: 'Together',
              text: 'Works on one phone. No code needed.',
              onTap: () => context.push(
                TogetherPaths.home,
                extra: connected.length == 1 ? connected.single.name : null,
              ),
            ),
            const SectionGap(large: true),
          ],
          if (connected.isNotEmpty) ...[
            _WhatTheySee(settings: settings),
            const SectionGap(large: true),
          ],
          if (sharing.isNotEmpty) ...[
            PartnerGroup(
              title: 'Someone else',
              children: [
                if (live.available && connected.isNotEmpty && pairing.isEmpty)
                  ListRow(
                    symbol: 'partner',
                    title: 'Connect someone else',
                    subtitle: 'They see the same things',
                    showDivider: false,
                    showChevron: true,
                    onTap: () =>
                        _choose(context, PartnerChoosePurpose.createCode),
                  ),
                ListRow(
                  key: const ValueKey('partner-open-receiver'),
                  symbol: 'connect_code',
                  title: received ? 'Shared with you' : 'I have a code',
                  showDivider: false,
                  showChevron: true,
                  onTap: openReceived,
                ),
              ],
            ),
            const SectionGap(large: true),
          ],
          if (live.available) ...[
            PartnerGroup(
              title: 'Without a connection',
              children: [
                ListRow(
                  key: const ValueKey('partner-send-snapshot'),
                  icon: AppIcons.share,
                  title: 'Send a one-off snapshot',
                  subtitle: settings.lastSharedAt == null || sharing.isNotEmpty
                      ? 'A long code. It does not update.'
                      : 'Last sent '
                            '${partnerWhen(settings.lastSharedAt!, ref.read(clockProvider)())}',
                  showDivider: false,
                  showChevron: true,
                  onTap: () =>
                      _sendSnapshot(context, ref, chosen: sharing.isNotEmpty),
                ),
              ],
            ),
            const SectionGap(),
          ],
          const SharingSafelyRow(),
        ],
      ),
    );
  }
}

/// Two equal ways in, for somebody with nobody linked.
class _Doors extends StatelessWidget {
  const _Doors({
    required this.live,
    required this.received,
    required this.onReceived,
    required this.onShare,
  });
  final PartnerLiveState live;

  /// Something from a partner is here already: a connection or a snapshot.
  final bool received;
  final VoidCallback onReceived;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Semantics(
        header: true,
        child: Text(
          'Share with your partner',
          style: AppTextStyles.heading(
            fontSize: 28,
            height: 1.2,
          ).copyWith(color: context.inkColor),
        ),
      ),
      const SizedBox(height: AppSpacing.lg),
      ChoiceGrid(
        children: [
          PictureCard(
            key: const ValueKey('partner-start'),
            title: 'Share mine',
            eyebrow: 'You choose what',
            symbol: 'partner',
            tone: AppTone.magenta,
            onTap: live.busy ? null : onShare,
          ),
          PictureCard(
            key: const ValueKey('partner-open-receiver'),
            title: received ? 'Shared with you' : 'I have a code',
            eyebrow: received ? 'Open it' : 'From your partner',
            symbol: 'connect_code',
            tone: AppTone.violet,
            onTap: onReceived,
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.md),
      PartnerText.muted(
        live.available
            ? 'They get their own dashboard. You can pause or stop at any time.'
            : 'It is sent as a code. It shows today as it is now and does not '
                  'update.',
      ),
    ],
  );
}

/// The code, large enough to read across a table, until it is used.
class _CodeCard extends ConsumerStatefulWidget {
  const _CodeCard({required this.link, required this.busy});
  final PartnerLink link;
  final bool busy;

  @override
  ConsumerState<_CodeCard> createState() => _CodeCardState();
}

class _CodeCardState extends ConsumerState<_CodeCard> {
  Timer? _minute;

  @override
  void initState() {
    super.initState();
    _minute = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _minute?.cancel();
    super.dispose();
  }

  static String remaining(Duration left) {
    if (left <= Duration.zero) return 'This code has run out.';
    final hours = left.inHours;
    final minutes = left.inMinutes % 60;
    return 'Works once. '
        '${hours > 0 ? '$hours h $minutes min' : '${minutes + 1} min'} left.';
  }

  @override
  Widget build(BuildContext context) {
    final controller = ref.read(partnerLiveProvider.notifier);
    final link = widget.link;
    final code = link.code;
    if (code == null) {
      return AppCard(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const PartnerText('Someone is using your code', strong: true),
            const SizedBox(height: AppSpacing.xs),
            const PartnerText.muted('Setting up a private connection.'),
            const SizedBox(height: AppSpacing.lg),
            PrimaryButton(
              label: 'Cancel',
              outlined: true,
              onPressed: () => controller.disconnect(link.id),
            ),
          ],
        ),
      );
    }
    final left =
        link.codeExpiresAt?.difference(ref.read(clockProvider)()) ??
        Duration.zero;
    final usable = left > Duration.zero;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: const PartnerText(
              'Your partner code',
              strong: true,
              align: TextAlign.center,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Semantics(
            // Read out letter by letter, not as a word.
            label:
                '${code.substring(0, 4).split('').join(' ')}, '
                '${code.substring(4).split('').join(' ')}',
            excludeSemantics: true,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                formatPairingCode(code),
                key: const ValueKey('partner-code'),
                style:
                    AppTextStyles.body(
                      fontSize: 40,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 3,
                    ).copyWith(
                      color: usable ? context.inkColor : context.mutedColor,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          PartnerText.muted(remaining(left), align: TextAlign.center),
          const SizedBox(height: AppSpacing.xl),
          if (usable) ...[
            PrimaryButton(
              key: const ValueKey('partner-code-send'),
              label: 'Send',
              icon: AppIcons.share,
              onPressed: () => sendPairingCode(context, code),
            ),
            const SizedBox(height: AppSpacing.sm),
            PrimaryButton(
              key: const ValueKey('partner-code-copy'),
              label: 'Copy',
              icon: AppIcons.copy,
              outlined: true,
              onPressed: () async {
                await Clipboard.setData(
                  ClipboardData(text: formatPairingCode(code)),
                );
                if (context.mounted) showAppToast(context, message: 'Copied');
              },
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          Wrap(
            alignment: WrapAlignment.center,
            children: [
              TextButton(
                key: const ValueKey('partner-code-new'),
                onPressed: widget.busy
                    ? null
                    : () async {
                        if (await confirmOwner(context, ref)) {
                          await controller.createCode();
                        }
                      },
                child: const Text('New code'),
              ),
              TextButton(
                key: const ValueKey('partner-code-cancel'),
                onPressed: () => controller.disconnect(link.id),
                child: const Text('Cancel'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          const PartnerText.muted(
            'You approve them before they see anything.',
            size: 13,
            align: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _RequestCard extends ConsumerWidget {
  const _RequestCard({required this.link, required this.busy});
  final PartnerLink link;
  final bool busy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(partnerLiveProvider.notifier);
    final who = link.name.isEmpty ? 'Someone' : link.name;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            liveRegion: true,
            child: Text(
              '$who wants to connect',
              style: AppTextStyles.heading(
                fontSize: 24,
              ).copyWith(color: context.inkColor),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          const PartnerText.muted('Did you send them your code?', size: 15),
          if (link.safetyNumber case final number?) ...[
            const SizedBox(height: AppSpacing.lg),
            _SafetyNumber(
              number: number,
              text:
                  'Extra check, if you want it: their phone should show the '
                  'same number. If it does not, choose Not me.',
            ),
          ],
          const SizedBox(height: AppSpacing.xl),
          PrimaryButton(
            key: const ValueKey('partner-approve'),
            label: 'Approve',
            loading: busy,
            onPressed: link.keysReady
                ? () async {
                    if (await confirmOwner(context, ref)) {
                      await controller.answer(link.id, approve: true);
                    }
                  }
                : null,
          ),
          const SizedBox(height: AppSpacing.sm),
          PrimaryButton(
            key: const ValueKey('partner-decline'),
            label: 'Not me',
            outlined: true,
            onPressed: busy
                ? null
                : () => controller.answer(link.id, approve: false),
          ),
        ],
      ),
    );
  }
}

class _SafetyNumber extends StatelessWidget {
  const _SafetyNumber({required this.number, required this.text});
  final String number;
  final String text;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          groupedSafetyNumber(number),
          semanticsLabel: number.split('').join(' '),
          style: AppTextStyles.body(
            fontSize: 22,
            height: 1.3,
            fontWeight: FontWeight.w600,
            letterSpacing: 2,
          ).copyWith(color: context.inkColor),
        ),
        const SizedBox(height: AppSpacing.xs),
        PartnerText.muted(text, size: 13),
      ],
    ),
  );
}

class _ConnectedCard extends ConsumerWidget {
  const _ConnectedCard({
    required this.link,
    required this.settings,
    required this.held,
  });
  final PartnerLink link;
  final PartnerShareSettings settings;
  final bool held;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.read(clockProvider)();
    final paused = settings.paused || held;
    final who = link.name.isEmpty ? 'Your partner' : link.name;
    final reaction = link.reaction;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const AppSymbol('partner', size: 48),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      who,
                      key: const ValueKey('partner-connected-name'),
                      style: AppTextStyles.heading(
                        fontSize: 22,
                      ).copyWith(color: context.inkColor),
                    ),
                    PartnerText.muted(
                      paused
                          ? 'Paused. They see “No update right now”.'
                          : link.lastSentAt == null
                          ? 'Connected. The first update is on its way.'
                          : 'Last update sent '
                                '${partnerWhen(link.lastSentAt!, now)}',
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (reaction != null && link.reactionAt != null) ...[
            const SizedBox(height: AppSpacing.lg),
            MergeSemantics(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppSymbol(partnerReactionSymbol(reaction), size: 32),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        PartnerText(reaction.label, strong: true),
                        PartnerText.muted(
                          partnerWhen(link.reactionAt!, now),
                          size: 13,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          ChoiceGrid(
            gap: AppSpacing.sm,
            children: [
              GlassButton(
                key: const ValueKey('partner-pause'),
                label: settings.paused ? 'Resume' : 'Pause',
                icon: settings.paused ? AppIcons.play : AppIcons.pause,
                kind: GlassButtonKind.tonal,
                expand: true,
                onPressed: () async {
                  // Pausing is always one tap. Resuming shares again.
                  if (settings.paused && !await confirmOwner(context, ref)) {
                    return;
                  }
                  if (!context.mounted) return;
                  await savePartnerChoice(
                    context,
                    () => ref
                        .read(partnerShareSettingsProvider.notifier)
                        .setPaused(!settings.paused),
                  );
                },
              ),
              GlassButton(
                key: const ValueKey('partner-stop'),
                label: 'Stop',
                icon: AppIcons.linkOff,
                kind: GlassButtonKind.quiet,
                expand: true,
                onPressed: () => _stop(context, ref, who),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          const PartnerText.muted(
            'They are not told. They may notice.',
            size: 13,
            align: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Future<void> _stop(BuildContext context, WidgetRef ref, String who) async {
    final clear = await askToEnd(
      context,
      ref,
      title: 'Stop sharing?',
      message:
          '$who sees “No update right now”, as with a pause. They may notice. '
          'To share again you make a new code.',
      confirmLabel: 'Stop sharing',
    );
    if (clear == null) return;
    if (clear && context.mounted) await clearTogether(context, ref);
    final live = ref.read(partnerLiveProvider.notifier);
    final only =
        (ref.read(partnerLiveProvider).valueOrNull?.sharing.length ?? 0) <= 1;
    final told = only
        ? await live.stopSharing()
        : await live.disconnect(link.id);
    if (context.mounted && told) {
      showAppToast(context, message: 'Sharing stopped');
    }
  }
}

/// Runs one change to what is shared and says so if it did not stick.
Future<void> savePartnerChoice(
  BuildContext context,
  Future<void> Function() change,
) async {
  try {
    await change();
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

/// Everything they see, changed in place. Each switch acts at once.
class _WhatTheySee extends ConsumerWidget {
  const _WhatTheySee({required this.settings});
  final PartnerShareSettings settings;

  Future<String?> _write(BuildContext context) => showAppSheet<String>(
    context: context,
    title: 'Your message',
    child: _MessageForm(text: settings.note),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(partnerShareSettingsProvider.notifier);
    Future<void> change(PartnerShareSettings next) async {
      if (sharesMore(settings, next) &&
          !await confirmOwner(context, ref, recent: true)) {
        return;
      }
      if (!context.mounted) return;
      // A message is switched on by writing one.
      if (next.categories.contains(PartnerCategory.note) &&
          !settings.categories.contains(PartnerCategory.note) &&
          settings.note.isEmpty) {
        final text = await _write(context);
        if (text == null || text.trim().isEmpty || !context.mounted) return;
        next = next.copyWith(note: text);
      }
      await savePartnerChoice(context, () => notifier.revise(next));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PartnerGroup(
          title: 'What they see',
          children: [
            ListRow(
              key: const ValueKey('partner-preview'),
              icon: AppIcons.eye,
              title: 'Look at it as they do',
              showDivider: false,
              showChevron: true,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const PartnerPreviewScreen(),
                ),
              ),
            ),
          ],
        ),
        const SectionGap(),
        PartnerShareToggles(
          settings: settings,
          onChanged: change,
          note: ListRow(
            key: const ValueKey('partner-edit-note'),
            icon: AppIcons.edit,
            iconTileSize: 40,
            title: settings.note.isEmpty ? 'Write a message' : settings.note,
            showDivider: false,
            showChevron: true,
            verticalPadding: 0,
            onTap: () async {
              final text = await _write(context);
              if (text == null || !context.mounted) return;
              await savePartnerChoice(context, () => notifier.setNote(text));
            },
          ),
        ),
        const SectionGap(),
        PartnerGroup(
          title: 'From them to you',
          children: [
            SwitchRow(
              key: const ValueKey('partner-reactions'),
              symbol: 'in_love',
              title: 'Let them send a thought',
              description: 'A few fixed phrases, such as “Thinking of you”.',
              value: settings.reactions,
              showDivider: false,
              onChanged: (v) =>
                  savePartnerChoice(context, () => notifier.setReactions(v)),
            ),
          ],
        ),
        const SectionGap(),
        const PartnerNeverShared(),
      ],
    );
  }
}

class _MessageForm extends StatefulWidget {
  const _MessageForm({required this.text});
  final String text;

  @override
  State<_MessageForm> createState() => _MessageFormState();
}

class _MessageFormState extends State<_MessageForm> {
  late final _text = TextEditingController(text: widget.text);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        key: const ValueKey('partner-note-text'),
        controller: _text,
        autofocus: true,
        maxLength: PartnerShareSettings.maxNoteLength,
        minLines: 2,
        maxLines: 5,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(hintText: 'Quiet evening tonight?'),
      ),
      const SizedBox(height: AppSpacing.md),
      PrimaryButton(
        key: const ValueKey('partner-note-save'),
        label: 'Save',
        onPressed: () => Navigator.of(context).pop(_text.text),
      ),
    ],
  );
}

/// Life has changed since the owner agreed to share. Says what would happen
/// next in plain words and lets them decide.
class _HeldCard extends ConsumerWidget {
  const _HeldCard({required this.connected});
  final bool connected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final policy = ref.watch(partnerPolicyProvider);
    if (policy == null) return const SizedBox.shrink();
    return AppCard(
      emphasis: CardEmphasis.tinted,
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const PartnerText('Sharing is paused', size: 17, strong: true),
          const SizedBox(height: AppSpacing.xs),
          PartnerText(
            ref
                    .watch(partnerShareSettingsProvider)
                    .valueOrNull
                    ?.heldText(policy) ??
                '',
          ),
          const SizedBox(height: AppSpacing.xs),
          const PartnerText.muted(
            'They see “No update right now”. They may notice.',
          ),
          const SizedBox(height: AppSpacing.lg),
          PrimaryButton(
            key: const ValueKey('partner-held-continue'),
            label: 'Continue sharing',
            onPressed: () async {
              if (await confirmOwner(context, ref)) {
                await ref
                    .read(partnerShareSettingsProvider.notifier)
                    .confirmStage(policy);
              }
            },
          ),
          const SizedBox(height: AppSpacing.sm),
          PrimaryButton(
            key: const ValueKey('partner-held-stop'),
            label: 'Stop sharing',
            outlined: true,
            onPressed: () =>
                ref.read(partnerLiveProvider.notifier).stopSharing(),
          ),
        ],
      ),
    );
  }
}
