import 'package:flutter/material.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';

/// Something recorded: its picture, its name and a word about it.
class SymbolFact extends StatelessWidget {
  const SymbolFact({
    super.key,
    required this.symbol,
    required this.label,
    this.detail,
  });

  final String? symbol;
  final String label;
  final String? detail;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (symbol != null) ...[
          AppSymbol(symbol!, size: 32),
          const SizedBox(width: AppSpacing.sm),
        ],
        Flexible(
          child: Text.rich(
            TextSpan(
              text: label,
              children: [
                if (detail != null)
                  TextSpan(text: '  $detail', style: AppTextStyles.body(
                      fontSize: 14,
                    ).copyWith(color: context.mutedColor)),
              ],
            ),
            style: AppTextStyles.body(
              fontSize: 15,
              height: 1.3,
              fontWeight: FontWeight.w500,
            ).copyWith(color: context.inkColor),
          ),
        ),
      ],
    ),
  );
}
