import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../health_connect/application/health_connect_controller.dart'
    show healthConnectCopies;
import '../../core/platform/app_restart.dart';
import '../../core/storage/erase_service.dart';
import '../../core/storage/web/web_records.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';

/// Typed confirmation, then the erase itself. Shared by "Erase everything" in
/// Settings and the forgotten PIN path.
class EraseConfirm extends ConsumerStatefulWidget {
  const EraseConfirm({super.key});

  static const String word = 'ERASE';

  @override
  ConsumerState<EraseConfirm> createState() => _EraseConfirmState();
}

class _EraseConfirmState extends ConsumerState<EraseConfirm> {
  final _controller = TextEditingController();
  bool _busy = false;
  EraseReport? _report;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _confirmed =>
      _controller.text.trim().toUpperCase() == EraseConfirm.word;

  Future<void> _erase() async {
    if (!_confirmed || _busy) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _busy = true);
    final report = await ref.read(eraseServiceProvider).eraseEverything();
    if (!mounted) return;
    if (report.complete && report.notReached.isEmpty) {
      AppRestart.of(context);
      return;
    }
    setState(() {
      _busy = false;
      _report = report;
    });
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;
    if (report != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (report.complete)
            InfoBanner(
              icon: AppIcons.cloudOff,
              tone: AppColors.warning,
              title: 'Erased from this phone',
              message: [
                if (report.notReached.contains(healthConnectCopies))
                  'What CycleCare wrote to Health Connect is still there. '
                      'Delete it in the Health Connect app.',
                if (report.notReached
                    .where((name) => name != healthConnectCopies)
                    .join(', ')
                    case final online when online.isNotEmpty)
                  'Not reached online: $online. '
                      'Nothing new can be shared from here. Ask your partner '
                      'to disconnect in their app.',
              ].join(' '),
            )
          else
            InfoBanner(
              icon: AppIcons.warning,
              tone: AppColors.warning,
              title: 'Not everything could be erased',
              message: 'Left on this phone: ${report.leftOnPhone.join(', ')}. '
                  '${WebRecords.instance == null
                      ? 'Try again, or uninstall CycleCare to remove it.'
                      : 'Try again, or clear the data of this website in your '
                          'browser settings.'}',
            ),
          const SizedBox(height: AppSpacing.lg),
          if (!report.complete) ...[
            PrimaryButton(
              label: 'Try again',
              destructive: true,
              loading: _busy,
              onPressed: _erase,
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          PrimaryButton(
            label: 'Start over',
            outlined: !report.complete,
            onPressed: () => AppRestart.of(context),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const ValueKey('erase-word'),
          controller: _controller,
          enabled: !_busy,
          autocorrect: false,
          enableSuggestions: false,
          textCapitalization: TextCapitalization.characters,
          inputFormatters: [LengthLimitingTextInputFormatter(12)],
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _erase(),
          decoration: const InputDecoration(
            labelText: 'Type ${EraseConfirm.word} to confirm',
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        PrimaryButton(
          label: 'Erase everything',
          icon: AppIcons.deleteForever,
          destructive: true,
          loading: _busy,
          onPressed: _confirmed ? _erase : null,
        ),
      ],
    );
  }
}
