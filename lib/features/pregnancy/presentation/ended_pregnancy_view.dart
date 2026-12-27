import 'package:flutter/material.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../domain/help_guidance.dart';
import 'care_widgets.dart';
import 'help_screen.dart';

/// After a pregnancy ended. Nothing about a baby, no reason, no tasks.
class EndedPregnancyView extends StatelessWidget {
  const EndedPregnancyView({super.key});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const CareCard(
        title: EndedPregnancyCopy.title,
        lines: [EndedPregnancyCopy.stopped],
      ),
      const SectionGap(),
      GlassGroup(
        title: 'If you want support',
        dividerInset: AppSpacing.lg,
        padding: EdgeInsets.zero,
        children: [
          for (final (title, subtitle, url) in EndedPregnancyCopy.support)
            ListRow(
              title: title,
              subtitle: subtitle,
              showDivider: false,
              trailing: Icon(
                AppIcons.external,
                size: 18,
                color: context.mutedColor,
              ),
              onTap: () => openExternal(context, url),
            ),
        ],
      ),
      const SectionGap(),
      const CareCard(
        title: 'Your body',
        lines: EndedPregnancyCopy.body,
        emphasis: CardEmphasis.outlined,
      ),
      const SectionGap(),
      HelpCard(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                const PregnancyHelpScreen(audience: HelpAudience.afterLoss),
          ),
        ),
      ),
    ],
  );
}
