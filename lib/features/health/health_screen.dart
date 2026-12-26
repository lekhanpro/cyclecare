import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';
import '../education/education_screen.dart';
import '../tracking/presentation/health_report_screen.dart';
import 'application/health_controller.dart';
import 'domain/condition_packs.dart';
import 'presentation/bleeding_detail_sheet.dart';
import 'presentation/checks_tab.dart';
import 'presentation/get_help_sheet.dart';
import 'presentation/health_widgets.dart';
import 'presentation/pain_tab.dart';
import 'presentation/premenstrual_screen.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Health
//
// Three jobs: keep a record worth bringing to an appointment, explain the
// conditions that apply to you, and get you to help quickly. The content sits
// in the domain files, so it can be reviewed without reading layout code.
// ─────────────────────────────────────────────────────────────────────────────

enum _HealthTab { overview, pain, checks }

class HealthScreen extends StatefulWidget {
  const HealthScreen({super.key});

  @override
  State<HealthScreen> createState() => _HealthScreenState();
}

class _HealthScreenState extends State<HealthScreen> {
  _HealthTab _tab = _HealthTab.overview;

  /// Answers to the self checks. Kept while moving between tabs, never saved:
  /// an old answer sheet would look like a result.
  final Map<String, Map<int, bool>> _answers = {};

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    title: 'Health',
    actions: [
      IconButton(
        tooltip: 'Get help',
        onPressed: () => showGetHelpSheet(context),
        icon: const Icon(AppIcons.help),
      ),
    ],
    children: [
      SegmentedTabs<_HealthTab>(
        semanticLabel: 'Health sections',
        segments: const [
          SegmentOption(value: _HealthTab.overview, label: 'Overview'),
          SegmentOption(value: _HealthTab.pain, label: 'Pain'),
          SegmentOption(value: _HealthTab.checks, label: 'Self checks'),
        ],
        value: _tab,
        onChanged: (tab) => setState(() => _tab = tab),
      ),
      const SizedBox(height: AppSpacing.lg),
      BlurSwap(
        child: KeyedSubtree(
          key: ValueKey(_tab),
          child: switch (_tab) {
            _HealthTab.overview => _Overview(
              onOpenPain: () => setState(() => _tab = _HealthTab.pain),
            ),
            _HealthTab.pain => const PainTab(),
            _HealthTab.checks => ChecksTab(
              answers: _answers,
              onAnswer: (id, index, value) => setState(() {
                final answers = _answers.putIfAbsent(id, () => {});
                if (answers[index] == value) {
                  answers.remove(index);
                } else {
                  answers[index] = value;
                }
              }),
              onReset: (id) => setState(() => _answers.remove(id)),
            ),
          },
        ),
      ),
      const SizedBox(height: AppSpacing.xl),
      Text(
        'For information and record keeping. CycleCare is not a medical '
        'device and does not diagnose.',
        style: healthNote(context),
      ),
    ],
  );
}

class _Overview extends ConsumerWidget {
  const _Overview({required this.onOpenPain});
  final VoidCallback onOpenPain;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mine = ref.watch(myConditionsProvider);
    final suggestions = ref.watch(conditionSuggestionsProvider);
    void push(Widget screen) => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => screen));

    // What someone chose comes first. The rest keeps its order.
    final packs = [
      ...conditionPacks.where((p) => mine.contains(p.id)),
      ...conditionPacks.where((p) => !mine.contains(p.id)),
    ];
    final tools = [
      (
        suggestions.premenstrualCheckIn,
        ListRow(
          icon: AppIcons.pms,
          title: 'Premenstrual check-in',
          subtitle: 'Rate the day in about 30 seconds',
          showDivider: false,
          showChevron: true,
          onTap: () => push(const PremenstrualScreen()),
        ),
      ),
      (
        suggestions.bleedingDetail,
        ListRow(
          icon: AppIcons.waves,
          title: 'Bleeding detail',
          subtitle: 'Clots, leaks, products and nights',
          showDivider: false,
          onTap: () => showBleedingDetailSheet(context),
        ),
      ),
      (
        suggestions.report.contains(ReportFocus.pain),
        ListRow(
          icon: AppIcons.pain,
          title: 'Pain history',
          subtitle: 'Levels, places and what helped',
          showDivider: false,
          onTap: onOpenPain,
        ),
      ),
      (
        false,
        ListRow(
          icon: AppIcons.report,
          title: 'Report for an appointment',
          subtitle: 'A PDF made on this phone',
          showDivider: false,
          showChevron: true,
          onTap: () => push(const HealthReportScreen()),
        ),
      ),
    ]..sort((a, b) => (b.$1 ? 1 : 0) - (a.$1 ? 1 : 0));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlassGroup(
          padding: EdgeInsets.zero,
          dividerInset: 72,
          children: [for (final tool in tools) tool.$2],
        ),
        const SectionGap(),
        SectionHeader(
          title: 'Conditions',
          subtitle: mine.isEmpty
              ? 'Choose any that apply. It changes what CycleCare suggests'
              : '${mine.length} chosen',
        ),
        GlassGroup(
          padding: EdgeInsets.zero,
          dividerInset: 72,
          children: [
            for (final pack in packs)
              ListRow(
                icon: pack.icon,
                title: pack.name,
                subtitle: pack.subtitle,
                showDivider: false,
                semanticValue: mine.contains(pack.id) ? 'Chosen' : null,
                trailing: Icon(
                  mine.contains(pack.id)
                      ? AppIcons.checkCircle
                      : AppIcons.forward,
                  size: 20,
                  color: mine.contains(pack.id)
                      ? context.accent.text
                      : context.mutedColor,
                ),
                onTap: () => push(ConditionScreen(pack: pack)),
              ),
          ],
        ),
      ],
    );
  }
}

/// One condition: what it is, when to see someone, and what choosing it does.
class ConditionScreen extends ConsumerWidget {
  const ConditionScreen({super.key, required this.pack});
  final ConditionPack pack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chosen = ref.watch(myConditionsProvider).contains(pack.id);
    final articles = [
      for (final id in pack.articleIds)
        ...kArticles.where((article) => article.id == id),
    ];
    return GlassPageScaffold(
      title: 'Condition',
      children: [
        Text(pack.name, style: AppTextStyles.heading(fontSize: 28)),
        const SizedBox(height: AppSpacing.xs),
        Text(pack.subtitle, style: healthBody(context, muted: true)),
        const SizedBox(height: AppSpacing.lg),
        SwitchRow(
          title: 'This applies to me',
          description: 'Kept on this phone. You can change it any time.',
          value: chosen,
          showDivider: false,
          onChanged: (_) async {
            try {
              await ref.read(myConditionsProvider.notifier).toggle(pack.id);
            } catch (_) {
              if (context.mounted) {
                showAppToast(
                  context,
                  message: 'Could not save that. Please try again.',
                  kind: ToastKind.error,
                );
              }
            }
          },
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(pack.summary, style: healthBody(context)),
        const SectionGap(),
        const HealthHeading('Common signs'),
        HealthBullets(pack.signs),
        const SectionGap(),
        InfoBanner(
          icon: AppIcons.clinician,
          title: 'When to see someone',
          message: pack.seeSomeone,
          actionLabel: 'Get help now',
          onAction: () => showGetHelpSheet(context),
        ),
        const SectionGap(),
        const HealthHeading('What logging adds'),
        Text(pack.tracking, style: healthBody(context)),
        if (pack.reminders.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          Text(
            'Reminders that may help: ${pack.reminders.join('. ')}.',
            style: healthBody(context, muted: true),
          ),
        ],
        const SectionGap(),
        const SectionHeader(title: 'Read more'),
        for (final article in articles)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: ActionTile(
              icon: article.icon,
              title: article.title,
              subtitle: '${article.readMinutes} min read, with sources',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ArticleReaderScreen(article: article),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
