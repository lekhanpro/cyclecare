import 'package:flutter/material.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../domain/insights_summary.dart';

TextStyle insightBody(BuildContext context) => AppTextStyles.body(
  fontSize: 15,
  height: 1.4,
).copyWith(color: context.inkColor);

TextStyle insightNote(BuildContext context) => AppTextStyles.body(
  fontSize: 13,
  height: 1.4,
).copyWith(color: context.mutedColor);

String countOf(int count, String one, [String? many]) =>
    '$count ${count == 1 ? one : many ?? '${one}s'}';

/// One question: its name, the answer in words, then the picture.
class InsightSection extends StatelessWidget {
  const InsightSection({
    super.key,
    required this.title,
    required this.answer,
    required this.children,
    this.note,
  });

  final String title;
  final String answer;
  final List<Widget> children;

  /// What was counted, in small type under everything.
  final String? note;

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: AppTextStyles.body(
              fontSize: 14,
              height: 1.3,
              fontWeight: FontWeight.w600,
            ).copyWith(color: context.mutedColor),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          answer,
          style: AppTextStyles.body(
            fontSize: 18,
            height: 1.32,
            letterSpacing: -0.3,
            fontWeight: FontWeight.w700,
          ).copyWith(color: context.inkColor),
        ),
        const SizedBox(height: AppSpacing.lg),
        ...children,
        if (note != null) ...[
          const SizedBox(height: AppSpacing.md),
          Text(note!, style: insightNote(context)),
        ],
      ],
    ),
  );
}

/// The finding the page opens with.
class FindingCard extends StatelessWidget {
  const FindingCard({super.key, required this.finding});
  final Finding finding;

  @override
  Widget build(BuildContext context) => Padding(
    key: const ValueKey('insights-finding'),
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.xs,
      AppSpacing.sm,
      AppSpacing.xs,
      AppSpacing.sm,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            finding.text,
            style: AppTextStyles.heading(
              fontSize: 26,
              height: 1.22,
            ).copyWith(color: context.inkColor),
          ),
        ),
        if (finding.basis.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(finding.basis, style: insightNote(context)),
        ],
      ],
    ),
  );
}

class InsightNote extends StatelessWidget {
  const InsightNote({super.key, required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.xs,
      vertical: AppSpacing.sm,
    ),
    child: Text(text, style: insightNote(context)),
  );
}

class MissingInsight {
  const MissingInsight({
    required this.title,
    required this.needs,
    required this.action,
    required this.onTap,
  });
  final String title;
  final String needs;
  final String action;
  final VoidCallback onTap;
}

class MissingSection extends StatelessWidget {
  const MissingSection({super.key, required this.items});
  final List<MissingInsight> items;

  @override
  Widget build(BuildContext context) => AppCard(
    emphasis: CardEmphasis.outlined,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            'What shows next',
            style: AppTextStyles.body(
              fontSize: 14,
              height: 1.3,
              fontWeight: FontWeight.w600,
            ).copyWith(color: context.mutedColor),
          ),
        ),
        for (final item in items) ...[
          const SizedBox(height: AppSpacing.md),
          Text(
            item.title,
            style: insightBody(context).copyWith(fontWeight: FontWeight.w600),
          ),
          Text(item.needs, style: insightNote(context)),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              onPressed: item.onTap,
              child: Text(
                item.action,
                semanticsLabel: '${item.action}, for ${item.title}',
              ),
            ),
          ),
        ],
      ],
    ),
  );
}
