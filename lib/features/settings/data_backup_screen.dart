import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';
import 'application/backup_transport.dart';
import 'application/full_backup.dart';
import 'application/full_backup_service.dart';
import 'passphrase_field.dart';

/// Makes a .cyclecare file and hands it to the place the person picks.
class DataBackupScreen extends ConsumerStatefulWidget {
  const DataBackupScreen({super.key});

  @override
  ConsumerState<DataBackupScreen> createState() => _DataBackupScreenState();
}

enum _Target { save, share }

class _DataBackupScreenState extends ConsumerState<DataBackupScreen> {
  final _passphrase = TextEditingController();
  final _repeat = TextEditingController();
  bool _protect = true;
  _Target? _busy;
  String? _passphraseError;
  String? _repeatError;

  @override
  void dispose() {
    _passphrase.dispose();
    _repeat.dispose();
    super.dispose();
  }

  bool _valid() {
    if (!_protect) return true;
    setState(() {
      _passphraseError =
          _passphrase.text.length < BackupFile.minPassphraseLength
              ? 'Use at least ${BackupFile.minPassphraseLength} characters'
              : null;
      _repeatError = _passphrase.text == _repeat.text
          ? null
          : 'This does not match the one above';
    });
    return _passphraseError == null && _repeatError == null;
  }

  Future<void> _run(_Target target) async {
    if (_busy != null || !_valid()) return;
    final box = context.findRenderObject() as RenderBox?;
    final origin =
        box == null ? null : box.localToGlobal(Offset.zero) & box.size;
    setState(() => _busy = target);
    try {
      final service = ref.read(fullBackupServiceProvider);
      final transport = ref.read(backupTransportProvider);
      final backup = await service.create();
      final Uint8List bytes = await BackupFile.encode(
        backup,
        passphrase: _protect ? _passphrase.text : null,
      );
      final name = BackupFile.nameFor(service.clock());
      final sent = target == _Target.save
          ? await transport.save(bytes, name)
          : await transport.share(bytes, name, origin: origin);
      if (sent) {
        await service.markBackedUp();
        ref.invalidate(backupStatusProvider);
      }
      if (!mounted || !sent) return;
      showAppToast(
        context,
        message: target == _Target.save ? 'Backup saved' : 'Backup shared',
      );
      Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        showAppToast(
          context,
          message: 'The backup could not be made. Your records are unchanged.',
          kind: ToastKind.error,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final muted = AppTextStyles.body(fontSize: 15, height: 1.45)
        .copyWith(color: context.mutedColor);
    return GlassPageScaffold(
      title: 'Back up',
      children: [
        Text('One file with all your records.', style: AppTextStyles.title1),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'It holds your cycle, health, contraception and pregnancy records, '
          'reminders and settings. Your PIN, assistant key and partner '
          'connection are left out.',
          style: muted,
        ),
        const SectionGap(),
        GlassGroup(
          padding: EdgeInsets.zero,
          dividerInset: 72,
          children: [
            ListRow(
              icon: _protect ? AppIcons.locked : AppIcons.unlock,
              title: 'Protect with a passphrase',
              subtitle: _protect
                  ? 'The file is encrypted'
                  : 'Anyone who gets the file can read it',
              showDivider: false,
              trailing: AppToggle(
                key: const ValueKey('backup-protect'),
                value: _protect,
                semanticLabel: 'Protect with a passphrase',
                onChanged: _busy != null
                    ? null
                    : (value) => setState(() => _protect = value),
              ),
            ),
          ],
        ),
        if (_protect) ...[
          const SizedBox(height: AppSpacing.lg),
          PassphraseField(
            key: const ValueKey('backup-passphrase'),
            controller: _passphrase,
            label: 'Passphrase',
            error: _passphraseError,
            enabled: _busy == null,
          ),
          const SizedBox(height: AppSpacing.md),
          PassphraseField(
            key: const ValueKey('backup-passphrase-repeat'),
            controller: _repeat,
            label: 'Passphrase again',
            error: _repeatError,
            enabled: _busy == null,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Write it down somewhere safe. Without it, nobody can open this '
            'backup, including us.',
            style: muted.copyWith(fontSize: 13),
          ),
        ],
        const SectionGap(),
        PrimaryButton(
          key: const ValueKey('backup-save'),
          label: 'Save to files',
          icon: AppIcons.download,
          loading: _busy == _Target.save,
          onPressed: _busy == null ? () => _run(_Target.save) : null,
        ),
        const SizedBox(height: AppSpacing.md),
        PrimaryButton(
          key: const ValueKey('backup-share'),
          label: 'Share',
          icon: AppIcons.share,
          outlined: true,
          loading: _busy == _Target.share,
          onPressed: _busy == null ? () => _run(_Target.share) : null,
        ),
      ],
    );
  }
}
