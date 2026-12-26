import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../partner/application/partner_together.dart';

/// Stands in place of Together while something is kept here from before a new
/// connection. It shows none of it: the other person may be looking.
class TogetherAsk extends ConsumerStatefulWidget {
  const TogetherAsk({super.key});

  @override
  ConsumerState<TogetherAsk> createState() => _TogetherAskState();
}

class _TogetherAskState extends ConsumerState<TogetherAsk> {
  bool _busy = false;

  Future<void> _answer({required bool fresh}) async {
    setState(() => _busy = true);
    try {
      await ref.read(togetherAnswerProvider)(fresh: fresh);
    } catch (_) {
      if (mounted) {
        showAppToast(
          context,
          message: 'That could not be saved. Try again.',
          kind: ToastKind.error,
        );
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => AppCard(
    key: const ValueKey('together-ask'),
    padding: const EdgeInsets.all(AppSpacing.xl),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppSymbol('keepsake_box', size: 64),
        ),
        const SizedBox(height: AppSpacing.md),
        Semantics(
          header: true,
          child: Text(
            'Together has things in it already',
            style: AppTextStyles.title2.copyWith(color: context.inkColor),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'They were kept on this phone before the new connection, and are '
          'hidden until you choose. Start fresh deletes them.',
          style: AppTextStyles.callout.copyWith(color: context.mutedColor),
        ),
        const SizedBox(height: AppSpacing.lg),
        PrimaryButton(
          key: const ValueKey('together-start-fresh'),
          label: 'Start fresh',
          onPressed: _busy ? null : () => _answer(fresh: true),
        ),
        const SizedBox(height: AppSpacing.sm),
        PrimaryButton(
          key: const ValueKey('together-keep-these'),
          label: 'Keep these',
          outlined: true,
          onPressed: _busy ? null : () => _answer(fresh: false),
        ),
      ],
    ),
  );
}
