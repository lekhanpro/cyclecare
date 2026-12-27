import 'package:flutter/material.dart';

import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';
import 'domain/partner_about.dart';
import 'domain/partner_help.dart';
import 'domain/partner_share_settings.dart';
import 'partner_about_editor.dart';
import 'partner_kit.dart';

const List<(String, List<PartnerCategory>)> _groups = [
  (
    'Your cycle',
    [
      PartnerCategory.phase,
      PartnerCategory.periodEstimate,
      PartnerCategory.history,
    ],
  ),
  (
    'Being supportive',
    [PartnerCategory.help, PartnerCategory.about, PartnerCategory.tips],
  ),
  (
    'How you are today',
    [PartnerCategory.mood, PartnerCategory.symptoms, PartnerCategory.pain],
  ),
  (
    'Fertility estimates',
    [
      PartnerCategory.fertileWindow,
      PartnerCategory.ovulation,
      PartnerCategory.pms,
    ],
  ),
  ('About you', [PartnerCategory.name, PartnerCategory.note]),
];

/// Every idea, in the order that leaves the fewest half-empty lines.
const List<HelpIdea> _ideas = [
  HelpIdea.heat,
  HelpIdea.space,
  HelpIdea.food,
  HelpIdea.company,
  HelpIdea.rest,
  HelpIdea.hug,
  HelpIdea.sleep,
  HelpIdea.walk,
  HelpIdea.chores,
  HelpIdea.listen,
];

/// A switch for each thing that can be shared, with its own choices under it
/// while it is on. The same list before a code is made and once somebody is
/// linked.
class PartnerShareToggles extends StatelessWidget {
  const PartnerShareToggles({
    super.key,
    required this.settings,
    required this.onChanged,
    required this.note,
  });

  final PartnerShareSettings settings;
  final ValueChanged<PartnerShareSettings> onChanged;

  /// Where the message is written, under its switch.
  final Widget note;

  void _toggle(PartnerCategory c, bool on) => onChanged(
    settings.copyWith(
      categories: on
          ? {...settings.categories, c}
          : settings.categories.difference({c}),
    ),
  );

  /// Written first and shared then. Emptying every line switches it off again.
  Future<void> _writeAbout(BuildContext context) async {
    final lines = await AboutEditorScreen.open(
      context,
      lines: settings.about,
      owner: true,
    );
    if (lines == null || !context.mounted) return;
    onChanged(
      settings.copyWith(
        about: lines,
        categories: {
          ...settings.categories.difference({PartnerCategory.about}),
          if (lines.isNotEmpty) PartnerCategory.about,
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, (title, categories)) in _groups.indexed) ...[
        if (i > 0) const SectionGap(),
        GlassGroup(
          title: title,
          dividerInset: 52,
          children: [
            for (final c in categories) ...[
              SwitchRow(
                key: ValueKey('partner-choose-${c.wire}'),
                symbol: partnerCategorySymbol(c),
                title: c.label,
                description: c.description,
                value: settings.categories.contains(c),
                showDivider: false,
                onChanged: (on) =>
                    c == PartnerCategory.about && on && settings.about.isEmpty
                    ? _writeAbout(context)
                    : _toggle(c, on),
              ),
              if (settings.categories.contains(c)) ?_detail(context, c),
            ],
          ],
        ),
      ],
    ],
  );

  Widget? _detail(BuildContext context, PartnerCategory c) => switch (c) {
    PartnerCategory.history => Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: SegmentedTabs<PartnerHistoryWindow>(
        semanticLabel: 'How far back',
        segments: [
          for (final w in PartnerHistoryWindow.values)
            if (w != PartnerHistoryWindow.todayOnly)
              SegmentOption(value: w, label: w.label),
        ],
        value: settings.historyWindow,
        onChanged: (w) => onChanged(settings.copyWith(historyWindow: w)),
      ),
    ),
    PartnerCategory.help => Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: [
          for (final idea in _ideas)
            ItemPill(
              key: ValueKey('partner-help-${idea.name}'),
              label: idea.label,
              symbol: helpIdeaSymbol(idea),
              tone: AppTone.sage,
              selected: settings.helps.contains(idea),
              onTap: () => onChanged(
                settings.copyWith(
                  helps: settings.helps.contains(idea)
                      ? settings.helps.difference({idea})
                      : {...settings.helps, idea},
                ),
              ),
            ),
        ],
      ),
    ),
    PartnerCategory.about => ListRow(
      key: const ValueKey('partner-edit-about'),
      icon: AppIcons.edit,
      iconTileSize: 40,
      title: 'What you wrote',
      subtitle: [
        for (final line in AboutLine.values)
          if (settings.about.containsKey(line)) line.label,
      ].join(', '),
      showDivider: false,
      showChevron: true,
      onTap: () => _writeAbout(context),
    ),
    PartnerCategory.note => Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: note,
    ),
    _ => null,
  };
}
