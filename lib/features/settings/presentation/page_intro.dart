import 'package:flutter/material.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';

/// A page's picture and what the page does, for a page with one job.
class PageIntro extends StatelessWidget {
  const PageIntro(this.symbol, this.text, {super.key, this.title});

  final String symbol;
  final String text;

  /// Only where it says more than the title of the page.
  final String? title;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      const SizedBox(height: AppSpacing.sm),
      AppSymbol(symbol, size: 96),
      const SizedBox(height: AppSpacing.lg),
      if (title != null) ...[
        Semantics(
          header: true,
          child: Text(
            title!,
            textAlign: TextAlign.center,
            style: AppTextStyles.title1.copyWith(color: context.inkColor),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
      ],
      Text(
        text,
        textAlign: TextAlign.center,
        style: AppTextStyles.body(
          fontSize: 15,
          height: 1.45,
        ).copyWith(color: context.mutedColor),
      ),
    ],
  );
}
