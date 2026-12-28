import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/platform/hand_out.dart';
import '../../core/providers/today_provider.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';
import 'application/partner_policy.dart';
import 'application/partner_share_settings_controller.dart';
import 'domain/partner_code.dart';
import 'domain/partner_share_code.dart';
import 'partner_kit.dart';
import 'partner_today.dart';
import 'partner_view.dart';

export 'application/partner_policy.dart' show ownerSnapshotProvider;

// Owner flows used from more than one place: the full preview, sending a
// pairing code and sending a one-off snapshot.

/// "What they see": the real partner view, fed by the live snapshot.
class PartnerPreviewScreen extends ConsumerWidget {
  const PartnerPreviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(partnerShareSettingsProvider).valueOrNull;
    final snapshot = ref.watch(ownerSnapshotProvider);
    if (snapshot == null) {
      return GlassPageScaffold(
        title: 'What they see',
        children: [
          if (settings == null)
            const SkeletonListRows()
          else
            const PartnerNoUpdate(),
        ],
      );
    }
    // The page itself, and under it what they find in their calendar: nothing that
    // is sent may be missing from a page with this name.
    final today = ref.watch(todayProvider);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: PartnerTodayRoom(
        news: PartnerNews.update,
        snapshot: snapshot.asOf(today),
        live: true,
        onBack: () => Navigator.of(context).maybePop(),
        alsoShared: PartnerMiniPreview.lines(snapshot, today),
      ),
    );
  }
}

/// Shown for a pause, a hold, a connection that has ended or has nothing sent
/// yet, and an update that has aged out. The same words each time: a partner who
/// could tell them apart could ask why, and losing access can make somebody
/// dangerous.
class PartnerNoUpdate extends StatelessWidget {
  const PartnerNoUpdate({super.key});

  @override
  Widget build(BuildContext context) => const EmptyState(
    symbol: 'partner',
    title: 'No update right now',
    message: 'If there is a new one, it appears here by itself.',
  );
}

/// The message sent with a pairing code.
String partnerInviteMessage(String code) =>
    'Connect with me on CycleCare. Install the app, tap “I have a partner '
    'code” and enter:\n\n${formatPairingCode(code)}\n\n'
    'It works once, for 24 hours.';

/// The message sent with a one-off code: how to open it, then the code.
String partnerShareMessage(String code, DateTime expires) =>
    'Here is my CycleCare update. In CycleCare, tap “I have a partner code” '
    'and paste this whole message. It opens until '
    '${DateFormat('d MMM').format(expires)}.\n\n$code';

Rect? _originOf(BuildContext context) {
  final box = context.findRenderObject() as RenderBox?;
  return box == null ? null : box.localToGlobal(Offset.zero) & box.size;
}

Future<void> sendPairingCode(BuildContext context, String code) => kIsWeb
    ? HandOut.text(partnerInviteMessage(code), title: 'CycleCare')
    : SharePlus.instance.share(
      ShareParams(
        text: partnerInviteMessage(code),
        subject: 'CycleCare',
        sharePositionOrigin: _originOf(context),
      ),
    );

/// Shows the one-off code with Copy and Send. Nothing leaves the phone until
/// the owner taps one of them.
Future<void> showPartnerShareSheet(BuildContext context, WidgetRef ref) async {
  final snapshot = ref.read(ownerSnapshotProvider);
  if (snapshot == null) {
    showAppToast(
      context,
      message: 'Sharing is paused or nothing is chosen.',
      kind: ToastKind.info,
    );
    return;
  }
  final code = encodeShareCode(snapshot);
  final settings = ref.read(partnerShareSettingsProvider.notifier);

  await showAppSheet<void>(
    context: context,
    title: 'One-off snapshot',
    child: Builder(
      builder: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const PartnerText.muted(
            'This code holds what you chose, as it is now. It does not update.',
          ),
          const SizedBox(height: AppSpacing.sm),
          const PartnerText.muted(
            'It is not encrypted. Anyone who has it can read it.',
          ),
          const SizedBox(height: AppSpacing.lg),
          GlassPanel(
            material: GlassMaterial.thin,
            padding: const EdgeInsets.all(AppSpacing.lg),
            borderRadius: BorderRadius.circular(AppRadii.control),
            child: Text(
              code,
              key: const ValueKey('partner-share-code'),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.body(
                fontSize: 13,
                height: 1.6,
              ).copyWith(color: sheet.inkColor, fontFamily: 'monospace'),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          PartnerText.muted(
            'Opens until ${DateFormat('d MMM').format(snapshot.expiresAt)}',
            size: 13,
          ),
          const SizedBox(height: AppSpacing.xl),
          PrimaryButton(
            key: const ValueKey('partner-share-send'),
            label: 'Send',
            icon: AppIcons.share,
            onPressed: () async {
              if (kIsWeb) {
                final text = partnerShareMessage(code, snapshot.expiresAt);
                if (!await HandOut.text(text, title: 'CycleCare')) return;
                await settings.markShared(DateTime.now());
                if (sheet.mounted) Navigator.of(sheet).pop();
                return;
              }
              final result = await SharePlus.instance.share(
                ShareParams(
                  text: partnerShareMessage(code, snapshot.expiresAt),
                  subject: 'CycleCare',
                  sharePositionOrigin: _originOf(sheet),
                ),
              );
              // Closing the share sheet without choosing an app sent nothing.
              if (result.status == ShareResultStatus.dismissed) return;
              await settings.markShared(DateTime.now());
              if (sheet.mounted) Navigator.of(sheet).pop();
            },
          ),
          const SizedBox(height: AppSpacing.sm),
          PrimaryButton(
            key: const ValueKey('partner-share-copy'),
            label: 'Copy',
            icon: AppIcons.copy,
            outlined: true,
            onPressed: () async {
              await Clipboard.setData(
                ClipboardData(
                  text: partnerShareMessage(code, snapshot.expiresAt),
                ),
              );
              await settings.markShared(DateTime.now());
              if (sheet.mounted) showAppToast(sheet, message: 'Copied');
            },
          ),
        ],
      ),
    ),
  );
}
