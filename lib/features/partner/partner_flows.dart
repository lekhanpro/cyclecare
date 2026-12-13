import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/app_icons.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';
import '../tracking/application/cycle_tracker_controller.dart';
import 'application/partner_share_settings_controller.dart';
import 'application/partner_sharing_controller.dart';
import 'domain/partner_share_code.dart';
import 'domain/partner_share_settings.dart';
import 'domain/partner_snapshot_builder.dart';
import 'partner_view.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Partner flows: preview, share an update, open a code.
// ─────────────────────────────────────────────────────────────────────────────

/// The owner's current snapshot under their saved settings, rebuilt whenever
/// their data or settings change. Null while loading; a snapshot with nothing
/// in it when setup is incomplete or sharing is paused.
final ownerSnapshotProvider = Provider.autoDispose<PartnerSnapshot?>((ref) {
  final data = ref.watch(cycleTrackerControllerProvider).valueOrNull;
  final settings = ref.watch(partnerShareSettingsProvider).valueOrNull;
  if (data == null || settings == null) return null;
  return buildPartnerSnapshot(
    prediction: data.prediction,
    todayLog: data.logFor(DateTime.now()),
    options: PartnerSharingOptions.fromSettings(settings),
    ownerName: settings.shares(PartnerCategory.name)
        ? data.preferences.profileName
        : '',
    now: DateTime.now(),
    periods: data.periods,
    historyWindow: settings.historyWindow,
  );
});

/// "What your partner sees": the real partner view, fed by the live snapshot.
class PartnerPreviewScreen extends ConsumerWidget {
  const PartnerPreviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshot = ref.watch(ownerSnapshotProvider);
    return GlassPageScaffold(
      title: 'Partner preview',
      children: [
        if (snapshot == null)
          const SkeletonListRows()
        else
          PartnerTodayView(
            snapshot: snapshot,
            banner: const InfoBanner(
              icon: AppIcons.eye,
              title: 'This is what your partner sees',
              message: 'Change what you share and this updates straight away.',
            ),
          ),
      ],
    );
  }
}

/// Groups of six, so a person reading a code aloud can keep their place.
/// Decoding strips the spaces again.
String groupShareCode(String code) {
  final b = StringBuffer();
  for (var i = 0; i < code.length; i += 6) {
    if (i > 0) b.write(' ');
    b.write(code.substring(i, (i + 6).clamp(0, code.length)));
  }
  return b.toString();
}

/// The message sent with a one-off code: how to open it, then the code.
String partnerShareMessage(String code, DateTime expires) =>
    'Here is my CycleCare update. In CycleCare, open Partner › I’m supporting '
    'someone › Add a code, and paste this (valid until '
    '${DateFormat('d MMM').format(expires)}):\n\n$code';

/// Shows the one-off update code with Copy and Share. Nothing leaves the
/// phone until the owner taps one of them; doing so records "last shared".
Future<void> showPartnerShareSheet(BuildContext context, WidgetRef ref) async {
  final settings = ref.read(partnerShareSettingsProvider).valueOrNull;
  final snapshot = ref.read(ownerSnapshotProvider);
  if (settings == null || snapshot == null) return;
  if (!settings.isSharing) {
    showAppToast(
      context,
      message: settings.paused
          ? 'Sharing is paused. Resume it to send an update.'
          : 'Choose what to share first.',
      kind: ToastKind.info,
    );
    return;
  }
  final code = encodeShareCode(snapshot);
  Future<void> sent() => ref
      .read(partnerShareSettingsProvider.notifier)
      .markShared(DateTime.now());

  await showAppSheet<void>(
    context: context,
    title: 'Send an update',
    child: Builder(
      builder: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'This code carries only what you chose to share, as it is now. '
            'Anyone you send it to can read it until it expires.',
            style: AppTextStyles.body(
              fontSize: 15,
              height: 1.45,
            ).copyWith(color: sheet.mutedColor),
          ),
          const SizedBox(height: AppSpacing.lg),
          GlassPanel(
            material: GlassMaterial.thin,
            padding: const EdgeInsets.all(AppSpacing.lg),
            borderRadius: BorderRadius.circular(AppRadii.control),
            child: SelectableText(
              groupShareCode(code),
              key: const ValueKey('partner-share-code'),
              maxLines: 6,
              style: AppTextStyles.body(
                fontSize: 13,
                height: 1.6,
              ).copyWith(color: sheet.inkColor, fontFamily: 'monospace'),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Valid until ${DateFormat('EEE d MMM').format(snapshot.expiresAt)}',
            style: AppTextStyles.body(
              fontSize: 12,
            ).copyWith(color: sheet.mutedColor),
          ),
          const SizedBox(height: AppSpacing.xl),
          PrimaryButton(
            label: 'Share update',
            icon: AppIcons.share,
            onPressed: () async {
              final box = sheet.findRenderObject() as RenderBox?;
              await Share.share(
                partnerShareMessage(code, snapshot.expiresAt),
                subject: 'CycleCare update',
                sharePositionOrigin: box == null
                    ? null
                    : box.localToGlobal(Offset.zero) & box.size,
              );
              await sent();
            },
          ),
          const SizedBox(height: AppSpacing.sm),
          PrimaryButton(
            label: 'Copy code',
            icon: AppIcons.copy,
            outlined: true,
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: code));
              await sent();
              if (sheet.mounted) {
                showAppToast(sheet, message: 'Code copied');
              }
            },
          ),
        ],
      ),
    ),
  );
}

/// Codes the partner chose to keep, stored on their device only.
class SavedPartnerCodes {
  static const _key = 'cyclecare.partner.saved_codes';

  static Future<List<String>> load() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_key) ?? const [];
  }

  /// Newest first, with no duplicates.
  static Future<void> keep(String code) async {
    final prefs = await SharedPreferences.getInstance();
    final list = (prefs.getStringList(_key) ?? []).where((c) => c != code);
    await prefs.setStringList(_key, [code, ...list]);
  }

  static Future<void> remove(String code) async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_key) ?? [];
    await prefs.setStringList(_key, list.where((c) => c != code).toList());
  }
}

/// The partner's side for a one-off code: paste, then see their Today.
class PartnerOpenCodeScreen extends StatefulWidget {
  const PartnerOpenCodeScreen({super.key});

  @override
  State<PartnerOpenCodeScreen> createState() => _PartnerOpenCodeScreenState();
}

class _PartnerOpenCodeScreenState extends State<PartnerOpenCodeScreen> {
  final _controller = TextEditingController();
  String? _error;
  List<String> _saved = const [];

  @override
  void initState() {
    super.initState();
    _refreshSaved();
  }

  Future<void> _refreshSaved() async {
    final saved = await SavedPartnerCodes.load();
    if (mounted) setState(() => _saved = saved);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _open(String code, {required bool alreadyKept}) {
    try {
      final snapshot = decodeShareCode(code);
      setState(() => _error = null);
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => _OpenedCodeScreen(
            code: code.replaceAll(RegExp(r'\s'), ''),
            snapshot: snapshot,
            alreadyKept: alreadyKept,
            onChanged: _refreshSaved,
          ),
        ),
      );
    } on ShareCodeException catch (e) {
      setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GlassPageScaffold(
      title: 'Open an update',
      children: [
        Text(
          'Paste the code you were sent',
          style: AppTextStyles.heading(fontSize: 26),
        ),
        const SizedBox(height: AppSpacing.md),
        PartnerCodeField(
          fieldKey: const Key('partner-code-field'),
          controller: _controller,
          error: _error,
        ),
        const SizedBox(height: AppSpacing.lg),
        PrimaryButton(
          label: 'Open',
          icon: AppIcons.unlock,
          onPressed: () => _open(_controller.text, alreadyKept: false),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Nothing is saved unless you choose to keep it.',
          textAlign: TextAlign.center,
          style: AppTextStyles.body(
            fontSize: 12,
          ).copyWith(color: context.mutedColor),
        ),
        if (_saved.isNotEmpty) ...[
          const SectionGap(),
          GlassGroup(
            // ListRow has no gutter of its own; the group supplies it.
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            dividerInset: 56,
            title: 'Kept on this device',
            children: [
              for (final code in _saved) _SavedRow(code: code, onOpen: _open),
            ],
          ),
        ],
      ],
    );
  }
}

/// A multi-line glass field for pasting a code, with a Paste button.
class PartnerCodeField extends StatelessWidget {
  const PartnerCodeField({
    super.key,
    required this.controller,
    this.fieldKey,
    this.error,
    this.hint = 'CC1-… or CCLINK-…',
  });

  final TextEditingController controller;
  final Key? fieldKey;
  final String? error;
  final String hint;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlassPanel(
          material: GlassMaterial.thin,
          padding: EdgeInsets.zero,
          borderRadius: BorderRadius.circular(AppRadii.field),
          child: TextField(
            key: fieldKey,
            controller: controller,
            minLines: 3,
            maxLines: 6,
            autocorrect: false,
            enableSuggestions: false,
            style: AppTextStyles.body(
              fontSize: 14,
              height: 1.5,
            ).copyWith(color: context.inkColor, fontFamily: 'monospace'),
            decoration: InputDecoration(
              hintText: hint,
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              errorBorder: InputBorder.none,
              focusedErrorBorder: InputBorder.none,
              contentPadding: const EdgeInsets.all(AppSpacing.lg),
              suffixIcon: IconButton(
                tooltip: 'Paste',
                icon: const Icon(AppIcons.paste),
                onPressed: () async {
                  final data = await Clipboard.getData(Clipboard.kTextPlain);
                  if (data?.text != null) controller.text = data!.text!;
                },
              ),
            ),
          ),
        ),
        if (error != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Semantics(
            liveRegion: true,
            child: Text(
              error!,
              style: AppTextStyles.body(
                fontSize: 13,
                height: 1.4,
              ).copyWith(color: AppColors.error),
            ),
          ),
        ],
      ],
    );
  }
}

class _SavedRow extends StatelessWidget {
  const _SavedRow({required this.code, required this.onOpen});

  final String code;
  final void Function(String, {required bool alreadyKept}) onOpen;

  @override
  Widget build(BuildContext context) {
    String title;
    String subtitle;
    try {
      final s = decodeShareCode(code);
      title = s.ownerName ?? 'Cycle update';
      subtitle = 'Shared ${DateFormat('d MMM').format(s.createdAt)}';
    } on ShareCodeException catch (e) {
      title = 'Saved code';
      subtitle = e.error == ShareCodeError.expired ? 'Expired' : 'Unreadable';
    }
    return ListRow(
      icon: AppIcons.partnerPair,
      title: title,
      subtitle: subtitle,
      showDivider: false,
      onTap: () => onOpen(code, alreadyKept: true),
    );
  }
}

class _OpenedCodeScreen extends StatefulWidget {
  const _OpenedCodeScreen({
    required this.code,
    required this.snapshot,
    required this.alreadyKept,
    required this.onChanged,
  });

  final String code;
  final PartnerSnapshot snapshot;
  final bool alreadyKept;
  final VoidCallback onChanged;

  @override
  State<_OpenedCodeScreen> createState() => _OpenedCodeScreenState();
}

class _OpenedCodeScreenState extends State<_OpenedCodeScreen> {
  late bool _kept = widget.alreadyKept;

  Future<void> _toggle() async {
    if (_kept) {
      await SavedPartnerCodes.remove(widget.code);
    } else {
      await SavedPartnerCodes.keep(widget.code);
    }
    widget.onChanged();
    if (!mounted) return;
    setState(() => _kept = !_kept);
    showAppToast(
      context,
      message: _kept ? 'Kept on this device' : 'Removed from this device',
    );
  }

  @override
  Widget build(BuildContext context) {
    return GlassPageScaffold(
      title: widget.snapshot.ownerName ?? 'Cycle update',
      actions: [
        IconButton(
          tooltip: _kept ? 'Remove from this device' : 'Keep on this device',
          onPressed: _toggle,
          icon: Icon(_kept ? AppIcons.bookmarkRemove : AppIcons.bookmarkAdd),
        ),
      ],
      children: [PartnerTodayView(snapshot: widget.snapshot)],
    );
  }
}
