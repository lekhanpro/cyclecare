import 'package:flutter/material.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../pregnancy/presentation/care_widgets.dart';

/// The picture and one calm sentence at the top of a stage page.
class StageHeader extends StatelessWidget {
  const StageHeader({
    super.key,
    required this.scene,
    required this.tone,
    required this.intro,
  });

  final ArtScene scene;
  final AppTone tone;
  final String intro;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PictureHeader(scene: scene, tone: tone, height: 150),
      const SizedBox(height: AppSpacing.lg),
      Text(intro, style: careBody(context, size: 15)),
    ],
  );
}

/// A symbol beside a line of text, for lists people read rather than tick.
class SymbolLine extends StatelessWidget {
  const SymbolLine({
    super.key,
    required this.symbol,
    required this.text,
    this.detail,
  });

  final String symbol;
  final String text;
  final String? detail;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppSymbol(symbol, size: 32),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  text,
                  style: careBody(
                    context,
                    size: 15,
                  ).copyWith(color: context.inkColor),
                ),
                if (detail != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(detail!, style: careBody(context, size: 13)),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// Plain lines under a heading, each a sentence of its own.
class BulletLines extends StatelessWidget {
  const BulletLines({super.key, required this.lines});

  final List<String> lines;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final line in lines)
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sm),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: Padding(
                  padding: const EdgeInsets.only(top: 8, right: AppSpacing.sm),
                  child: Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      color: context.mutedColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
              Expanded(child: Text(line, style: careBody(context))),
            ],
          ),
        ),
    ],
  );
}

/// The warning card that always comes first when something needs a call.
class UrgentCard extends StatelessWidget {
  const UrgentCard({
    super.key,
    required this.title,
    required this.lines,
    this.children = const [],
  });

  final String title;
  final List<String> lines;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => AppCard(
    emphasis: CardEmphasis.outlined,
    borderColor: AppColors.warning.withValues(alpha: 0.55),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const AppSymbol('help_now', size: 40),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(title, style: careTitle(context)),
              ),
            ),
          ],
        ),
        for (final line in lines)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Text(
              line,
              style: careBody(context).copyWith(color: context.inkColor),
            ),
          ),
        ...children,
      ],
    ),
  );
}

/// Shown in place of a page that does not belong to the person's life right
/// now. It names nothing, so it is safe after any ending.
class StageUnavailable extends StatelessWidget {
  const StageUnavailable({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    title: title,
    children: [
      const SectionGap(),
      CareCard(
        title: 'Nothing to show here now',
        lines: const ['This page is put away. Your records are kept.'],
        children: [
          const SizedBox(height: AppSpacing.lg),
          PrimaryButton(
            label: 'Back',
            outlined: true,
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ],
      ),
    ],
  );
}
