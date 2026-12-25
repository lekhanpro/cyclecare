import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/platform/app_restart.dart';
import '../../core/storage/storage_registry.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';
import 'application/backup_transport.dart';
import 'application/full_backup.dart';
import 'application/full_backup_service.dart';
import 'passphrase_field.dart';

/// Chooses a backup, shows what is in it, then adds or replaces.
///
/// Also works before onboarding, for someone moving from another phone.
class DataRestoreScreen extends ConsumerStatefulWidget {
  const DataRestoreScreen({super.key});

  @override
  ConsumerState<DataRestoreScreen> createState() => _DataRestoreScreenState();
}

class _DataRestoreScreenState extends ConsumerState<DataRestoreScreen> {
  final _passphrase = TextEditingController();
  Uint8List? _bytes;
  BackupOpening? _opening;
  RestoreMode _mode = RestoreMode.merge;
  bool _busy = false;

  @override
  void dispose() {
    _passphrase.dispose();
    super.dispose();
  }

  Future<void> _guard(Future<void> Function() work, String failure) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await work();
    } catch (_) {
      if (mounted) {
        showAppToast(context, message: failure, kind: ToastKind.error);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _read(Uint8List bytes) async {
    final opening = await BackupFile.open(bytes);
    if (!mounted) return;
    setState(() {
      _bytes = bytes;
      _opening = opening;
      _passphrase.clear();
    });
  }

  Future<void> _pick() => _guard(() async {
        final bytes = await ref.read(backupTransportProvider).pick();
        if (bytes != null) await _read(bytes);
      }, 'That file could not be opened.');

  Future<void> _paste() => _guard(() async {
        final data = await Clipboard.getData(Clipboard.kTextPlain);
        final text = data?.text?.trim() ?? '';
        if (text.isEmpty) {
          if (mounted) {
            showAppToast(
              context,
              message: 'Copy your backup text first',
              kind: ToastKind.info,
            );
          }
          return;
        }
        await _read(utf8.encode(text));
      }, 'The copied text could not be read.');

  Future<void> _unlock() => _guard(() async {
        final bytes = _bytes;
        if (bytes == null || _passphrase.text.isEmpty) return;
        final opening =
            await BackupFile.open(bytes, passphrase: _passphrase.text);
        if (mounted) setState(() => _opening = opening);
      }, 'That did not work. Try again.');

  Future<void> _restore(FullBackup backup) async {
    if (_mode == RestoreMode.replace) {
      final confirmed = await confirmAction(
        context,
        title: 'Replace what is on this phone?',
        message: 'Your current records are swapped for the ones in the '
            'backup. You can undo this for ${FullBackupService.undoDays} days.',
        confirmLabel: 'Replace',
      );
      if (!confirmed || !mounted) return;
    }
    await _guard(() async {
      await ref.read(fullBackupServiceProvider).restore(backup, _mode);
      if (mounted) AppRestart.of(context);
    }, 'The backup could not be restored. Your records are as they were.');
  }

  @override
  Widget build(BuildContext context) {
    final muted = AppTextStyles.body(fontSize: 15, height: 1.45)
        .copyWith(color: context.mutedColor);
    final opening = _opening;
    return GlassPageScaffold(
      title: 'Restore a backup',
      children: [
        if (opening case BackupOpened(:final backup))
          ..._preview(context, backup, muted)
        else if (opening case BackupLocked(:final wrong)) ...[
          Text('This backup is protected.', style: AppTextStyles.title1),
          const SizedBox(height: AppSpacing.sm),
          Text('Enter the passphrase it was made with.', style: muted),
          const SizedBox(height: AppSpacing.lg),
          PassphraseField(
            key: const ValueKey('restore-passphrase'),
            controller: _passphrase,
            label: 'Passphrase',
            error: wrong ? 'That is not the passphrase' : null,
            enabled: !_busy,
            onSubmitted: _unlock,
          ),
          const SizedBox(height: AppSpacing.lg),
          PrimaryButton(
            label: 'Open backup',
            icon: AppIcons.unlock,
            loading: _busy,
            onPressed: _unlock,
          ),
          const SizedBox(height: AppSpacing.md),
          _anotherFile(),
        ] else ...[
          Text(
            'Bring your records back.',
            style: AppTextStyles.title1,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Choose a CycleCare backup file. You see what is in it before '
            'anything changes.',
            style: muted,
          ),
          if (opening case BackupRefused(:final reason)) ...[
            const SizedBox(height: AppSpacing.lg),
            Semantics(
              liveRegion: true,
              child: InfoBanner(
                icon: AppIcons.warning,
                tone: AppColors.warning,
                message: reason,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.xl),
          PrimaryButton(
            key: const ValueKey('restore-pick'),
            label: 'Choose a file',
            icon: AppIcons.upload,
            loading: _busy,
            onPressed: _pick,
          ),
          const SizedBox(height: AppSpacing.md),
          PrimaryButton(
            key: const ValueKey('restore-paste'),
            label: 'Use copied backup text',
            icon: AppIcons.paste,
            outlined: true,
            onPressed: _busy ? null : _paste,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Copied text is how CycleCare 2.4 and earlier made backups.',
            style: muted.copyWith(fontSize: 13),
          ),
        ],
      ],
    );
  }

  Widget _anotherFile() => PrimaryButton(
        label: 'Choose another file',
        outlined: true,
        onPressed: _busy ? null : _pick,
      );

  List<Widget> _preview(
    BuildContext context,
    FullBackup backup,
    TextStyle muted,
  ) {
    final contents = BackupContents.of(backup);
    final date = DateFormat.yMMMd();
    final made = backup.exportedAt;
    final partial = backup.covers.length < backupKeys.length;
    final first = contents.first;
    final last = contents.last;
    return [
      Text(
        made == null ? 'Your backup' : 'Backup from ${date.format(made)}',
        style: AppTextStyles.title1,
      ),
      if (first != null && last != null) ...[
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Records from ${date.format(first)} to ${date.format(last)}',
          style: muted,
        ),
      ],
      const SizedBox(height: AppSpacing.lg),
      IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: StatTile(label: 'Periods', value: '${contents.periods}'),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: StatTile(label: 'Days logged', value: '${contents.logs}'),
            ),
          ],
        ),
      ),
      if (contents.others.isNotEmpty || contents.hasSettings) ...[
        const SizedBox(height: AppSpacing.md),
        Text(
          'Also in it: ${[
            for (final section in contents.others)
              section.count == null
                  ? section.label
                  : '${section.label} (${section.count})',
            if (contents.hasSettings) 'Settings',
          ].join(', ')}',
          style: muted,
        ),
      ],
      if (backup.unreadableRows > 0) ...[
        const SizedBox(height: AppSpacing.md),
        InfoBanner(
          icon: AppIcons.warning,
          tone: AppColors.warning,
          message: backup.unreadableRows == 1
              ? 'One damaged record cannot be read and is left out.'
              : '${backup.unreadableRows} damaged records cannot be read and '
                  'are left out.',
        ),
      ],
      const SectionGap(),
      SegmentedTabs<RestoreMode>(
        semanticLabel: 'How to restore',
        segments: const [
          SegmentOption(value: RestoreMode.merge, label: 'Add missing'),
          SegmentOption(value: RestoreMode.replace, label: 'Replace all'),
        ],
        value: _mode,
        onChanged: _busy ? null : (mode) => setState(() => _mode = mode),
      ),
      const SizedBox(height: AppSpacing.sm),
      Text(
        _mode == RestoreMode.merge
            ? 'Adds what this phone does not have. Where both have a record '
                'for the same day, the one on this phone stays.'
            : partial
                ? 'Swaps your periods, daily logs and cycle settings for the '
                    'ones in the backup. This older kind of backup holds '
                    'nothing else, so the rest stays as it is.'
                : 'Makes this phone match the backup. Records that are only '
                    'on this phone are removed.',
        style: muted,
      ),
      const SectionGap(),
      PrimaryButton(
        key: const ValueKey('restore-run'),
        label: _mode == RestoreMode.merge
            ? 'Add to this phone'
            : 'Replace with backup',
        icon: AppIcons.restore,
        destructive: _mode == RestoreMode.replace,
        loading: _busy,
        onPressed: contents.isEmpty && !contents.hasSettings
            ? null
            : () => _restore(backup),
      ),
      const SizedBox(height: AppSpacing.md),
      _anotherFile(),
    ];
  }
}
