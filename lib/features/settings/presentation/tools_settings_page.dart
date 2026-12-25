import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';

/// Links to the screens people come to Settings looking for.
class ToolsSettingsPage extends StatelessWidget {
  const ToolsSettingsPage({super.key});

  static const _groups = [
    [
      (AppIcons.journal, 'Journal', 'Search every day you logged', AppRoutes.journal),
      (AppIcons.story, 'Cycle review', 'Your year in records', AppRoutes.cycleReview),
      (AppIcons.report, 'Health report', 'Choose what to share with a clinician', AppRoutes.healthReport),
      (AppIcons.conditions, 'Conditions and pain diary', 'Guides and dated pain notes', AppRoutes.health),
    ],
    [
      (AppIcons.pregnancy, 'Pregnancy', 'Weeks, movements and appointments', AppRoutes.pregnancy),
      (AppIcons.pill, 'Birth control', 'Your method and pill pack', AppRoutes.birthControl),
      (AppIcons.selfCare, 'Self-care', 'Breathing and comfort ideas', AppRoutes.selfCare),
    ],
    [
      (AppIcons.library, 'Learn', 'Articles that work offline', AppRoutes.education),
      (AppIcons.chat, 'Assistant connection', 'Off unless you connect one', AppRoutes.aiConnection),
      (AppIcons.compass, 'My dashboard', 'Tools for what you track', AppRoutes.mode),
    ],
  ];

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    title: 'Health tools',
    children: [
      for (final (index, group) in _groups.indexed) ...[
        if (index > 0) const SectionGap(),
        GlassGroup(
          children: [
            for (final (icon, title, subtitle, route) in group)
              ListRow(
                icon: icon,
                title: title,
                subtitle: subtitle,
                showDivider: false,
                onTap: () => context.push(route),
              ),
          ],
        ),
      ],
    ],
  );
}
