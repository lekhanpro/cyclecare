import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/haptics.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';
import '../together/together.dart';
import 'partner_kit.dart';

/// Asks before a connection ends, on either side. It says what goes from this
/// phone, and offers to clear what is kept in Together with it.
///
/// Null when they changed their mind, otherwise whether to clear Together.
Future<bool?> askToEnd(
  BuildContext context,
  WidgetRef ref, {
  required String title,
  required String message,
  required String confirmLabel,
}) async {
  final kept = await ref
      .read(togetherProvider.future)
      .then((r) => !r.isEmpty, onError: (_) => false);
  if (!context.mounted) return null;
  var clear = kept;
  final brightness = Theme.of(context).brightness;
  final agreed = await showGlassDialog<bool>(
    context: context,
    builder: (dialog) => StatefulBuilder(
      builder: (dialog, setState) => AlertDialog(
        scrollable: true,
        title: Semantics(header: true, child: Text(title)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(message),
            const SizedBox(height: AppSpacing.md),
            const Text(
              'What you wrote to each other here is deleted from this phone.',
            ),
            if (kept) ...[
              const SizedBox(height: AppSpacing.sm),
              SwitchRow(
                key: const ValueKey('partner-end-clear'),
                title: 'Clear Together as well',
                description: 'Kept lines, plans, days and your own cards.',
                value: clear,
                showDivider: false,
                onChanged: (on) => setState(() => clear = on),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: Text(
              'Cancel',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: context.mutedColor,
              ),
            ),
          ),
          TextButton(
            key: const ValueKey('partner-end-confirm'),
            onPressed: () {
              Haptics.warn();
              Navigator.of(dialog).pop(true);
            },
            child: Text(
              confirmLabel,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: AccentRoles.dangerText(brightness),
              ),
            ),
          ),
        ],
      ),
    ),
  );
  return agreed == true ? clear : null;
}

/// Clears Together after a connection ended, and says so if it could not.
Future<void> clearTogether(BuildContext context, WidgetRef ref) async {
  try {
    await ref.read(togetherProvider.notifier).removeEverything();
  } catch (_) {
    if (context.mounted) {
      showAppToast(
        context,
        message: 'Together could not be cleared. Try again under Kept.',
        kind: ToastKind.error,
      );
    }
  }
}

/// One line into Together, for any page.
class TogetherLine extends StatelessWidget {
  const TogetherLine({
    super.key,
    required this.onTap,
    this.title = 'Time for two',
    this.text = 'On one phone, side by side',
  });
  final VoidCallback onTap;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final large = MediaQuery.textScalerOf(context).scale(10) > 13;
    return TonedPane(
      tone: AppTone.peach,
      onTap: onTap,
      semanticLabel: '$title. $text',
      child: SizedBox(
        height: large ? null : 116,
        child: Row(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(20, 16, 4, 16),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTextStyles.heading(
                        fontSize: 21,
                        height: 1.15,
                      ).copyWith(color: context.inkColor),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    PartnerText.muted(text),
                  ],
                ),
              ),
            ),
            if (!large)
              const SizedBox(
                width: 128,
                height: double.infinity,
                child: Padding(
                  padding: EdgeInsets.only(top: AppSpacing.sm),
                  child: PaperArt(ArtScene.twoMugs, tone: AppTone.peach),
                ),
              ),
            Padding(
              padding: const EdgeInsetsDirectional.only(
                start: AppSpacing.xs,
                end: AppSpacing.lg,
              ),
              child: Icon(
                AppIcons.forward,
                size: 18,
                color: context.mutedColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
