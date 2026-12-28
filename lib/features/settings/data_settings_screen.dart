import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/platform/app_restart.dart';
import '../../core/router/app_router.dart';
import '../../core/storage/secure_preferences.dart';
import '../../core/storage/web/web_records.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';
import '../health_connect/presentation/health_connect_screen.dart';
import '../tracking/presentation/period_import_screen.dart';
import 'application/full_backup_service.dart';
import 'data_backup_screen.dart';
import 'data_erase_screen.dart';
import 'data_restore_screen.dart';
import 'presentation/web_keeping.dart';

/// "Your data": backup, restore, export and erase.
class DataSettingsScreen extends ConsumerWidget {
  const DataSettingsScreen({super.key});

  Future<void> _open(BuildContext context, Widget screen) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => screen));

  Future<void> _undo(BuildContext context, WidgetRef ref) async {
    final confirmed = await confirmAction(
      context,
      title: 'Undo the restore?',
      message:
          'CycleCare goes back to how it was just before. Anything you '
          'added since then is lost.',
      confirmLabel: 'Undo restore',
    );
    if (!confirmed) return;
    try {
      await ref.read(fullBackupServiceProvider).undo();
      if (context.mounted) AppRestart.of(context);
    } catch (_) {
      if (context.mounted) {
        showAppToast(
          context,
          message: 'The restore could not be undone. Try again.',
          kind: ToastKind.error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(backupStatusProvider).valueOrNull;
    final date = DateFormat.yMMMd();
    final healed = SecurePreferences.instance?.healed ?? 0;

    return GlassPageScaffold(
      title: 'Your data',
      children: [
        Text(
          WebRecords.instance == null
              ? 'Your records live on this phone only. If it is lost or '
                    'CycleCare is uninstalled, a backup file is the only way '
                    'to get them back.'
              : 'Your records live in this browser only. If website data is '
                    'cleared or CycleCare is removed from the home screen, a '
                    'backup file is the only way to get them back.',
          style: AppTextStyles.body(
            fontSize: 15,
            height: 1.45,
          ).copyWith(color: context.mutedColor),
        ),
        const WebKeepingNote(),
        if (status?.due ?? false) ...[
          const SizedBox(height: AppSpacing.md),
          InfoBanner(
            message: status!.lastAt == null
                ? 'You have records worth keeping and no backup yet.'
                : 'Your last backup is from '
                      '${date.format(status.lastAt!)}.',
            actionLabel: 'Remind me later',
            onAction: () async {
              await ref.read(fullBackupServiceProvider).snoozeReminder();
              ref.invalidate(backupStatusProvider);
            },
          ),
        ],
        if (healed > 0) ...[
          const SizedBox(height: AppSpacing.md),
          InfoBanner(
            icon: AppIcons.warning,
            tone: AppColors.warning,
            message: healed == 1
                ? 'One saved item was damaged. CycleCare used the copy from '
                      'before its last change, so please check your latest '
                      'entries.'
                : '$healed saved items were damaged. CycleCare used the '
                      'copies from before their last change, so please check '
                      'your latest entries.',
          ),
        ],
        const SectionGap(),
        GlassGroup(
          padding: EdgeInsets.zero,
          dividerInset: 72,
          title: 'Backup',
          children: [
            ListRow(
              symbol: 'backup',
              title: 'Back up',
              subtitle: status == null
                  ? null
                  : status.lastAt == null
                  ? 'No backup yet'
                  : 'Last backup ${date.format(status.lastAt!)}',
              showDivider: false,
              showChevron: true,
              onTap: () => _open(context, const DataBackupScreen()),
            ),
            ListRow(
              symbol: 'import',
              title: 'Restore a backup',
              subtitle: 'See what is in it before anything changes',
              showDivider: false,
              showChevron: true,
              onTap: () => _open(context, const DataRestoreScreen()),
            ),
            ListRow(
              symbol: 'goal_track_cycle',
              title: 'Import past periods',
              subtitle: 'A CSV file from CycleCare or another app',
              showDivider: false,
              showChevron: true,
              onTap: () => _open(context, const PeriodImportScreen()),
            ),
            if (status?.undo case final undo?)
              ListRow(
                icon: AppIcons.undo,
                title: 'Undo the last restore',
                subtitle:
                    'From ${date.format(undo.takenAt)}. Available for '
                    '${FullBackupService.undoDays} days.',
                showDivider: false,
                onTap: () => _undo(context, ref),
              ),
          ],
        ),
        const HealthConnectEntry(),
        const SectionGap(),
        GlassGroup(
          padding: EdgeInsets.zero,
          dividerInset: 72,
          title: 'Export',
          children: [
            ListRow(
              symbol: 'export',
              title: 'Export as spreadsheet',
              subtitle: 'Daily logs and periods as a CSV file',
              showDivider: false,
              showChevron: true,
              onTap: () => context.push(AppRoutes.csvExport),
            ),
            ListRow(
              symbol: 'report_for_doctor',
              title: 'Report for a clinician',
              subtitle: 'Choose what goes in',
              showDivider: false,
              showChevron: true,
              onTap: () => context.push(AppRoutes.healthReport),
            ),
          ],
        ),
        const SectionGap(),
        GlassGroup(
          padding: EdgeInsets.zero,
          dividerInset: 72,
          children: [
            ListRow(
              symbol: 'erase_data',
              title: 'Erase everything',
              subtitle: 'All records, settings and partner connections',
              danger: true,
              showDivider: false,
              showChevron: true,
              onTap: () => _open(context, const DataEraseScreen()),
            ),
          ],
        ),
      ],
    );
  }
}
