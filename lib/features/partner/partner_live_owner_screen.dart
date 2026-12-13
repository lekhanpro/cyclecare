import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme/app_icons.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';
import '../tracking/application/cycle_tracker_controller.dart';
import 'application/partner_live_controller.dart';
import 'application/partner_share_settings_controller.dart';
import 'data/partner_sync_models.dart';
import 'domain/partner_share_settings.dart';
import 'partner_hub_screen.dart';
import 'partner_view.dart';

/// Labels for live-link consent fields, in display order.
final Map<String, String> partnerFieldLabels = {
  for (final c in PartnerCategory.values) c.wire: c.label,
};

/// Live connections the owner holds: invite, change access, revoke.
class PartnerLiveOwnerScreen extends ConsumerWidget {
  const PartnerLiveOwnerScreen({super.key});

  Future<void> _revoke(
    BuildContext context,
    WidgetRef ref,
    PartnerConnection link,
  ) async {
    if (await confirmAction(
      context,
      title: 'Revoke partner access?',
      message:
          'Future server access stops and the server’s shared snapshot '
          'is deleted. Copies already received offline cannot be recalled.',
      confirmLabel: 'Revoke',
      destructive: true,
    )) {
      await ref.read(partnerLiveProvider.notifier).revoke(link.id);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(partnerLiveProvider);
    final state = async.valueOrNull;
    final links = state == null
        ? const <PartnerConnection>[]
        : state.links.where((l) => l.ownerId == state.userId).toList();
    return GlassPageScaffold(
      title: 'Live updates',
      actions: [
        if (state != null && state.signedIn)
          IconButton(
            tooltip: 'Check connections',
            onPressed: state.busy
                ? null
                : () => ref.read(partnerLiveProvider.notifier).refresh(),
            icon: const Icon(AppIcons.refresh),
          ),
      ],
      bottomBar: state == null
          ? null
          : (!state.configured || !state.signedIn)
          ? PrimaryButton(
              label: 'Set up partner server',
              icon: AppIcons.hub,
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const PartnerServerSetupScreen(),
                ),
              ),
            )
          : PrimaryButton(
              key: const ValueKey('partner-live-invite'),
              label: 'Invite my partner',
              icon: AppIcons.linkAdd,
              onPressed: state.busy
                  ? null
                  : () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const PartnerConsentScreen(),
                      ),
                    ),
            ),
      children: [
        if (state == null)
          const SkeletonListRows()
        else ...[
          Text(
            'You choose the access',
            style: AppTextStyles.heading(fontSize: 28),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Pair once, then share only what you enable. Updates send while '
            'CycleCare is open. Revoking stops access on the server at once.',
            style: AppTextStyles.body(
              fontSize: 15,
              height: 1.45,
            ).copyWith(color: context.mutedColor),
          ),
          if (state.uploadsPaused) ...[
            const SizedBox(height: AppSpacing.md),
            const InfoBanner(
              icon: AppIcons.pauseCircle,
              title: 'Updates paused on this phone',
              message:
                  'A previous deletion request paused automatic uploads. '
                  'Save permissions or create a new invitation to resume.',
            ),
          ],
          if (state.error != null) ...[
            const SizedBox(height: AppSpacing.md),
            InfoBanner(
              icon: AppIcons.error,
              tone: AppColors.error,
              title: 'Action needs attention',
              message: state.error!,
            ),
          ],
          if (state.busy) ...[
            const SizedBox(height: AppSpacing.md),
            const LinearProgressIndicator(
              semanticsLabel: 'Updating partner connections',
            ),
          ],
          const SectionGap(),
          if (state.configured && state.signedIn)
            links.isEmpty
                ? const EmptyState(
                    icon: AppIcons.partnerPair,
                    title: 'No live connections yet',
                    message:
                        'Invite your partner to pair their phone. The '
                        'invitation carries no health records.',
                  )
                : GlassGroup(
                    title: 'Connections',
                    dividerInset: AppSpacing.lg,
                    children: [
                      for (final link in links)
                        _ConnectionRow(
                          link: link,
                          busy: state.busy,
                          onEdit: () => Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  PartnerConsentScreen(connection: link),
                            ),
                          ),
                          onRevoke: () => _revoke(context, ref, link),
                        ),
                    ],
                  ),
          const SectionGap(),
          const ExpansionTile(
            title: Text('Privacy & timing'),
            children: [
              Text(
                'Unselected fields never enter an update, and the server '
                'strips any field you did not allow. Your partner cannot edit '
                'your records. A phone that is offline may keep its last copy '
                'until it reconnects or that update expires. Connections '
                'expire after 90 days; invitations after 24 hours and can be '
                'accepted once.',
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _ConnectionRow extends StatelessWidget {
  const _ConnectionRow({
    required this.link,
    required this.busy,
    required this.onEdit,
    required this.onRevoke,
  });

  final PartnerConnection link;
  final bool busy;
  final VoidCallback onEdit;
  final VoidCallback onRevoke;

  @override
  Widget build(BuildContext context) {
    final expired = link.expiredAt(DateTime.now());
    final status = link.revoked
        ? 'Access revoked'
        : expired
        ? 'Connection expired'
        : link.partnerId == null
        ? 'Invitation pending'
        : 'Partner connected';
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                link.revoked ? AppIcons.blocked : AppIcons.partnerPair,
                size: 20,
                color: context.accent.text,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  status,
                  style: AppTextStyles.body(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ).copyWith(color: context.inkColor),
                ),
              ),
              ListRowBadge(
                label: link.consent.automaticUpdates ? 'Live' : 'Paused',
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '${link.consent.fields.length} shared · updated '
            '${DateFormat('d MMM, HH:mm').format(link.updatedAt.toLocal())}',
            style: AppTextStyles.body(
              fontSize: 13,
            ).copyWith(color: context.mutedColor),
          ),
          if (!link.revoked) ...[
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: PrimaryButton(
                    label: 'Access',
                    icon: AppIcons.sliders,
                    outlined: true,
                    onPressed: busy ? null : onEdit,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: PrimaryButton(
                    label: 'Revoke',
                    icon: AppIcons.blocked,
                    outlined: true,
                    destructive: true,
                    onPressed: busy ? null : onRevoke,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Field and page access for one live link, with an exact preview.
class PartnerConsentScreen extends ConsumerStatefulWidget {
  const PartnerConsentScreen({super.key, this.connection});
  final PartnerConnection? connection;
  @override
  ConsumerState<PartnerConsentScreen> createState() =>
      _PartnerConsentScreenState();
}

class _PartnerConsentScreenState extends ConsumerState<PartnerConsentScreen> {
  late final Set<String> _fields = widget.connection != null
      ? {...widget.connection!.consent.fields}
      : {
          // A new invitation starts from what the owner already chose on the
          // hub, if anything; otherwise from nothing.
          ...?ref.read(partnerShareSettingsProvider).valueOrNull?.consentFields,
        };
  late bool _home = widget.connection?.consent.home ?? true;
  late bool _calendar = widget.connection?.consent.calendar ?? true;
  late bool _automatic = widget.connection?.consent.automaticUpdates ?? false;

  PartnerConsent get _consent => PartnerConsent(
    fields: [
      for (final f in PartnerConsent.allowedFields)
        if (_fields.contains(f)) f,
    ],
    home: _home,
    calendar: _calendar,
    automaticUpdates: _automatic,
  );

  Future<void> _preview() async {
    final data = ref.read(cycleTrackerControllerProvider).valueOrNull;
    if (data == null) return;
    final settings = ref.read(partnerShareSettingsProvider).valueOrNull;
    final snapshot = partnerSnapshotForConsent(
      data,
      _automatic ? _consent : const PartnerConsent(),
      settings?.note ?? '',
      historyWindow: settings?.historyWindow ?? PartnerHistoryWindow.todayOnly,
    );
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => GlassPageScaffold(
          title: _automatic ? 'Exact shared preview' : 'Nothing is sent',
          children: [
            PartnerTodayView(
              snapshot: snapshot,
              live: true,
              banner: InfoBanner(
                icon: AppIcons.eye,
                title: 'This is what your partner sees',
                message: _automatic
                    ? 'Exactly the fields and pages selected for this link.'
                    : 'Ongoing updates are off, so no data is sent.',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _save() async {
    final notifier = ref.read(partnerLiveProvider.notifier);
    if (widget.connection != null) {
      if (await notifier.publish(widget.connection!, _consent) && mounted) {
        Navigator.pop(context);
      }
      return;
    }
    final invite = await notifier.invite(_consent);
    if (invite == null || !mounted) return;
    await showAppSheet<void>(
      context: context,
      title: 'Send this invitation',
      child: Builder(
        builder: (sheet) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Valid for 24 hours and for one phone. Your partner opens '
              'Partner › I’m supporting someone › Add a code. The invitation '
              'pairs devices; it contains no health records.',
              style: AppTextStyles.body(
                fontSize: 14,
                height: 1.45,
              ).copyWith(color: sheet.mutedColor),
            ),
            const SizedBox(height: AppSpacing.md),
            GlassPanel(
              material: GlassMaterial.thin,
              padding: const EdgeInsets.all(AppSpacing.lg),
              borderRadius: BorderRadius.circular(AppRadii.control),
              child: SelectableText(
                invite.code,
                style: AppTextStyles.body(
                  fontSize: 13,
                  height: 1.5,
                ).copyWith(color: sheet.inkColor, fontFamily: 'monospace'),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            PrimaryButton(
              label: 'Share invitation',
              icon: AppIcons.share,
              onPressed: () => Share.share(
                'Join me on CycleCare: open Partner › I’m supporting someone › '
                'Add a code, and paste this within 24 hours:\n\n${invite.code}',
                subject: 'CycleCare partner invitation',
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            PrimaryButton(
              label: 'Copy invitation',
              icon: AppIcons.copy,
              outlined: true,
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: invite.code));
                if (sheet.mounted) {
                  showAppToast(sheet, message: 'Invitation copied');
                }
              },
            ),
          ],
        ),
      ),
    );
    if (mounted) Navigator.pop(context);
    // The coordinator also sends later record changes under this saved consent.
    await notifier.synchronizeOwner();
  }

  Widget _toggle(
    String title,
    String? subtitle,
    bool value,
    ValueChanged<bool> onChanged, {
    IconData? icon,
  }) => ListRow(
    icon: icon,
    title: title,
    subtitle: subtitle,
    showDivider: false,
    trailing: AppToggle(
      value: value,
      semanticLabel: title,
      onChanged: onChanged,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final state =
        ref.watch(partnerLiveProvider).valueOrNull ?? const PartnerLiveState();
    return GlassPageScaffold(
      title: 'Partner access',
      bottomBar: PrimaryButton(
        label: state.busy
            ? 'Saving…'
            : widget.connection == null
            ? 'Create invitation'
            : 'Save access',
        loading: state.busy,
        onPressed: state.busy ? null : _save,
      ),
      children: [
        Text(
          'Your partner sees only what you switch on here.',
          style: AppTextStyles.body(
            fontSize: 15,
            height: 1.45,
          ).copyWith(color: context.mutedColor),
        ),
        const SectionGap(),
        GlassGroup(
          // ListRow has no gutter of its own; the group supplies it.
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          dividerInset: 56,
          title: 'What to share',
          children: [
            for (final c in PartnerCategory.values)
              _toggle(
                c.label,
                c.description,
                _fields.contains(c.wire),
                (v) => setState(
                  () => v ? _fields.add(c.wire) : _fields.remove(c.wire),
                ),
                icon: partnerCategoryIcon(c),
              ),
          ],
        ),
        const SectionGap(),
        GlassGroup(
          // ListRow has no gutter of its own; the group supplies it.
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          dividerInset: 56,
          title: 'Pages they can open',
          subtitle: 'Their own connection settings always stay available',
          children: [
            _toggle(
              'Today',
              'Phase, tips and how you are',
              _home,
              (v) => setState(() => _home = v),
              icon: AppIcons.home,
            ),
            _toggle(
              'Calendar',
              'Period and window dates only',
              _calendar,
              (v) => setState(() => _calendar = v),
              icon: AppIcons.calendar,
            ),
          ],
        ),
        const SectionGap(),
        GlassGroup(
          // ListRow has no gutter of its own; the group supplies it.
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          dividerInset: 56,
          children: [
            _toggle(
              'Send ongoing updates',
              'Sent while CycleCare is open, until you change or revoke this',
              _automatic,
              (v) => setState(() => _automatic = v),
              icon: AppIcons.refresh,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        PrimaryButton(
          label: 'Preview what they see',
          icon: AppIcons.eye,
          outlined: true,
          onPressed: _preview,
        ),
        if (state.error != null) ...[
          const SizedBox(height: AppSpacing.md),
          InfoBanner(
            icon: AppIcons.error,
            tone: AppColors.error,
            title: 'Could not save',
            message: state.error!,
          ),
        ],
      ],
    );
  }
}
