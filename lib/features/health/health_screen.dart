import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';
import '../education/application/library_rules.dart';
import '../tracking/presentation/health_report_screen.dart';
import 'application/health_controller.dart';
import 'domain/condition_packs.dart';
import 'domain/self_checks.dart';
import 'presentation/bleeding_detail_sheet.dart';
import 'presentation/breast_check_screen.dart';
import 'presentation/conditions.dart';
import 'presentation/get_help_sheet.dart';
import 'presentation/health_widgets.dart';
import 'presentation/pain_tab.dart';
import 'presentation/premenstrual_screen.dart';
import 'presentation/self_check_screen.dart';

export 'presentation/conditions.dart' show ConditionScreen, ConditionsScreen;

// ─────────────────────────────────────────────────────────────────────────────
// Health
//
// Three jobs: keep a record worth bringing to an appointment, explain the
// conditions that apply to you, and get you to help quickly. The content sits
// in the domain files, so it can be reviewed without reading layout code.
// ─────────────────────────────────────────────────────────────────────────────

enum HealthTab { overview, pain, checks }

class HealthScreen extends StatefulWidget {
  const HealthScreen({super.key, this.tab = HealthTab.overview});

  /// The part it opens on.
  final HealthTab tab;

  static Future<void> open(BuildContext context, HealthTab tab) => Navigator.of(
    context,
    rootNavigator: true,
  ).push(MaterialPageRoute<void>(builder: (_) => HealthScreen(tab: tab)));

  @override
  State<HealthScreen> createState() => _HealthScreenState();
}

class _HealthScreenState extends State<HealthScreen> {
  late HealthTab _tab = widget.tab;

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    title: 'Health',
    actions: [
      IconButton(
        tooltip: 'Get help',
        onPressed: () => showGetHelpSheet(context),
        icon: const AppSymbol('help_now', size: 32),
      ),
    ],
    children: [
      SegmentedTabs<HealthTab>(
        semanticLabel: 'Health sections',
        segments: const [
          SegmentOption(value: HealthTab.overview, label: 'Overview'),
          SegmentOption(value: HealthTab.pain, label: 'Pain'),
          SegmentOption(value: HealthTab.checks, label: 'Checks'),
        ],
        value: _tab,
        onChanged: (tab) => setState(() => _tab = tab),
      ),
      const SizedBox(height: AppSpacing.xl),
      BlurSwap(
        child: KeyedSubtree(
          key: ValueKey(_tab),
          child: switch (_tab) {
            HealthTab.overview => _Overview(
              onOpenPain: () => setState(() => _tab = HealthTab.pain),
            ),
            HealthTab.pain => const PainTab(),
            HealthTab.checks => const _Checks(),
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
    final suggestions = ref.watch(conditionSuggestionsProvider);
    final afterLoss = ref.watch(afterLossProvider);
    void push(Widget screen) => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => screen));

    // What a chosen condition suggests comes first. The rest keeps its order.
    final tools = [
      (
        suggestions.report.contains(ReportFocus.pain),
        'Pain history',
        'pain_diary',
        AppTone.clay,
        onOpenPain,
      ),
      (
        suggestions.bleedingDetail,
        'Bleeding detail',
        'bleeding',
        AppTone.rose,
        () => showBleedingDetailSheet(context),
      ),
      if (!afterLoss)
        (
          suggestions.premenstrualCheckIn,
          'Premenstrual check-in',
          'premenstrual_days',
          AppTone.peach,
          () => push(const PremenstrualScreen()),
        ),
      (
        false,
        'Medicines',
        'medicine',
        AppTone.blue,
        () => context.push(AppRoutes.medicines),
      ),
      (
        false,
        'Report for an appointment',
        'report_for_doctor',
        AppTone.sage,
        () => push(const HealthReportScreen()),
      ),
    ];
    final ordered = [...tools.where((t) => t.$1), ...tools.where((t) => !t.$1)];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PictureShelf(
          title: 'Keep a record',
          itemCount: ordered.length,
          itemBuilder: (context, i) {
            final (_, title, symbol, tone, open) = ordered[i];
            return PictureCard(
              title: title,
              tone: tone,
              symbol: symbol,
              width: PictureShelf.width,
              height: PictureShelf.height,
              onTap: open,
            );
          },
        ),
        const SectionGap(large: true),
        const SectionHeader(title: 'Conditions'),
        const ConditionPills(),
        const SectionGap(),
        const ConditionShelf(title: 'About each one'),
      ],
    );
  }
}

/// Four sets of questions, and the breast and chest check. Each its own page.
class _Checks extends ConsumerWidget {
  const _Checks();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final checks = ref.watch(afterLossProvider)
        ? const <SelfCheck>[]
        : selfChecks;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'These cannot diagnose anything. They help you arrive at an '
          'appointment with clear answers, which are not saved.',
          style: healthBody(context, muted: true),
        ),
        const SizedBox(height: AppSpacing.lg),
        PictureGrid(
          itemCount: checks.length + 1,
          itemBuilder: (context, i, width) => i == checks.length
              ? BreastCheckCard(width: width)
              : SelfCheckCard(
                  key: ValueKey('self-check-${checks[i].id}'),
                  check: checks[i],
                  width: width,
                ),
        ),
      ],
    );
  }
}
