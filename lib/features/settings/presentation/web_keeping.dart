import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/web/web_records.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../application/full_backup_service.dart';
import '../data_backup_screen.dart';

/// Whether the browser promised to keep this site's data. Asked for here by
/// itself once there is something to keep, except in Firefox, which shows a
/// question of its own that should follow a tap.
final webPromiseProvider = FutureProvider.autoDispose<bool?>((ref) async {
  final records = WebRecords.instance;
  if (records == null || records.lookingAround) return null;
  final host = records.host;
  final promised = await host.promised();
  if (promised != false || host.promiseNeedsTap) return promised;
  if (!await ref.read(fullBackupServiceProvider).hasRecords()) return promised;
  return host.askPromise();
});

/// "Your data": the browser's real answer, in plain words.
class WebKeepingNote extends ConsumerWidget {
  const WebKeepingNote({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final records = WebRecords.instance;
    if (records == null || records.lookingAround) {
      return const SizedBox.shrink();
    }
    final answer = ref.watch(webPromiseProvider);
    if (answer.isLoading) return const SizedBox.shrink();
    final promised = answer.valueOrNull;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: InfoBanner(
        icon: promised == true ? AppIcons.success : AppIcons.info,
        title: switch (promised) {
          true => 'This browser keeps your records',
          false => 'This browser may clear your records',
          null => 'This browser does not say if it keeps your records',
        },
        message: switch (promised) {
          true => 'It will not clear them by itself, only when you do.',
          _ =>
            'If space runs out, it can delete them without asking. A backup '
                'file is the safe copy.',
        },
        actionLabel: promised == false ? 'Ask it to keep them' : null,
        onAction: promised == false
            ? () async {
                final now = await records.host.askPromise();
                ref.invalidate(webPromiseProvider);
                if (context.mounted && now != true) {
                  showAppToast(
                    context,
                    message:
                        'The browser said no for now. It decides by how often '
                        'you use CycleCare.',
                    kind: ToastKind.info,
                  );
                }
              }
            : null,
      ),
    );
  }
}

/// On Today, when a backup is due. On phones this is a line in Settings; a
/// browser loses data more easily, so here it is where people look.
class WebBackupCard extends ConsumerWidget {
  const WebBackupCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (WebRecords.instance == null) return const SizedBox.shrink();
    // Both change with what was logged: the first record is the moment to ask
    // the browser to keep it.
    ref.listen(
      cycleTrackerControllerProvider.select((state) {
        final data = state.valueOrNull;
        return data == null ? 0 : data.periods.length + data.logs.length;
      }),
      (_, _) => ref
        ..invalidate(webPromiseProvider)
        ..invalidate(backupStatusProvider),
    );
    ref.watch(webPromiseProvider);
    final status = ref.watch(backupStatusProvider).valueOrNull;
    if (status == null || !status.due) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: GlassGroup(
        padding: EdgeInsets.zero,
        children: [
          ListRow(
            symbol: 'backup',
            title: status.lastAt == null
                ? 'Save a backup'
                : 'Save a new backup',
            subtitle: 'Your records are only in this browser',
            showDivider: false,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const DataBackupScreen()),
            ),
            trailing: IconButton(
              tooltip: 'Remind me in a few days',
              icon: const Icon(AppIcons.close, size: 18),
              onPressed: () async {
                await ref.read(fullBackupServiceProvider).snoozeReminder();
                ref.invalidate(backupStatusProvider);
              },
            ),
          ),
        ],
      ),
    );
  }
}
