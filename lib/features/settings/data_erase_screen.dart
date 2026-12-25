import 'package:flutter/material.dart';

import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';
import '../app/erase_confirm.dart';
import 'data_backup_screen.dart';

/// "Erase everything", with what it covers in plain words.
class DataEraseScreen extends StatelessWidget {
  const DataEraseScreen({super.key});

  static const _items = [
    'Periods, daily logs and notes',
    'Pain diary, conditions, contraception and pregnancy records',
    'Reminders, widgets, companion and settings',
    'Your PIN, assistant key and encryption key',
    'Partner connections, when this phone is online',
  ];

  @override
  Widget build(BuildContext context) {
    final body = AppTextStyles.body(fontSize: 15, height: 1.45)
        .copyWith(color: context.inkColor);
    final muted = body.copyWith(color: context.mutedColor);
    return GlassPageScaffold(
      title: 'Erase everything',
      children: [
        Text('This cannot be undone.', style: AppTextStyles.title1),
        const SizedBox(height: AppSpacing.md),
        for (final item in _items)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(
                    AppIcons.close,
                    size: 18,
                    color: AccentRoles.dangerText(
                      Theme.of(context).brightness,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(child: Text(item, style: body)),
              ],
            ),
          ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Backup files you saved, and anything a partner has already seen, '
          'are outside CycleCare and stay where they are.',
          style: muted,
        ),
        const SectionGap(),
        PrimaryButton(
          label: 'Back up first',
          icon: AppIcons.download,
          outlined: true,
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const DataBackupScreen()),
          ),
        ),
        const SectionGap(),
        const EraseConfirm(),
      ],
    );
  }
}
