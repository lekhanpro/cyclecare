import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../self_care/presentation/comfort_cards.dart' show SourceLinks;
import '../../tracking/application/life_stage_provider.dart';
import '../../tracking/domain/life_stage.dart';
import '../domain/breast_check.dart';
import 'get_help_sheet.dart';
import 'health_widgets.dart';
import 'step_bar.dart';

const AppTone _tone = AppTone.sage;

/// The way in, for Care and Health.
class BreastCheckCard extends StatelessWidget {
  const BreastCheckCard({super.key, this.width = PictureShelf.width});
  final double width;

  @override
  Widget build(BuildContext context) => PictureCard(
    key: const ValueKey('breast-check'),
    title: 'Breast and chest check',
    tone: _tone,
    picture: const PaperArt(ArtScene.flower, tone: _tone),
    width: width,
    height: PictureShelf.height,
    onTap: () => context.push(AppRoutes.breastCheck),
  );
}

/// Look, feel, nipples, then "Nothing new" or "Something changed".
///
/// Neither the check nor its answer is recorded, and no answer is met with "all
/// is well".
class BreastCheckScreen extends ConsumerStatefulWidget {
  const BreastCheckScreen({super.key});

  @override
  ConsumerState<BreastCheckScreen> createState() => _BreastCheckScreenState();
}

enum _Page { intro, look, feel, nipples, nothingNew, changed }

class _BreastCheckScreenState extends ConsumerState<BreastCheckScreen> {
  _Page _page = _Page.intro;

  void _go(_Page page) => setState(() => _page = page);

  void _back() => _go(
    _page.index > _Page.nipples.index
        ? _Page.nipples
        : _Page.values[_page.index - 1],
  );

  void _leave() => Navigator.of(context).canPop()
      ? Navigator.of(context).pop()
      : context.go(AppRoutes.home);

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _page == _Page.intro,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) _back();
    },
    child: GlassPageScaffold(
      title: 'Breast and chest check',
      onBack: _leave,
      children: [
        BlurSwap(
          child: KeyedSubtree(
            key: ValueKey(_page),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: switch (_page) {
                _Page.intro => _intro(),
                _Page.look => _step(BreastCheckStep.look),
                _Page.feel => _step(BreastCheckStep.feel),
                _Page.nipples => _step(BreastCheckStep.nipples),
                _Page.nothingNew => _nothingNew(),
                _Page.changed => _changed(),
              },
            ),
          ),
        ),
      ],
    ),
  );

  Text _heading(String text) => Text(
    text,
    style: AppTextStyles.heading(
      fontSize: 28,
    ).copyWith(color: context.inkColor),
  );

  Widget get _signs => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: const [
        HealthHeading('See a doctor about'),
        HealthBullets(breastCheckSigns),
      ],
    ),
  );

  List<Widget> _intro() {
    final stage = ref.watch(estimatePolicyProvider).stage;
    final cycling =
        stage != LifeStage.pregnant && stage != LifeStage.postpartum;
    return [
      const PictureHeader(scene: ArtScene.flower, tone: _tone),
      const SizedBox(height: AppSpacing.xl),
      _heading('Know what is usual for you'),
      const SizedBox(height: AppSpacing.sm),
      Text(
        'Three steps, about once a month. You are looking for a change.'
        '${cycling ? ' Breasts can change with your cycle.' : ''}',
        style: healthBody(context),
      ),
      const SizedBox(height: AppSpacing.xl),
      _signs,
      const SizedBox(height: AppSpacing.xl),
      GlassButton(
        key: const ValueKey('breast-check-start'),
        label: 'Start',
        expand: true,
        onPressed: () => _go(_Page.look),
      ),
      const SizedBox(height: AppSpacing.sm),
      GlassButton(
        label: 'Remind me each month',
        kind: GlassButtonKind.quiet,
        icon: AppIcons.reminders,
        expand: true,
        onPressed: () => context.push(AppRoutes.reminders),
      ),
      const SizedBox(height: AppSpacing.md),
      const SourceLinks(sources: [breastCheckSource]),
    ];
  }

  List<Widget> _step(BreastCheckStep step) {
    final last = step == BreastCheckStep.nipples;
    return [
      StepBar(step: step.index + 1, count: 3, tone: _tone),
      const SizedBox(height: AppSpacing.lg),
      PictureHeader(
        scene: switch (step) {
          BreastCheckStep.look => ArtScene.chestLook,
          BreastCheckStep.feel => ArtScene.chestFeel,
          BreastCheckStep.nipples => ArtScene.chestNipples,
        },
        tone: _tone,
        height: 268,
      ),
      const SizedBox(height: AppSpacing.xl),
      Semantics(liveRegion: true, child: _heading(step.title)),
      const SizedBox(height: AppSpacing.sm),
      Text(
        step.how,
        style: AppTextStyles.body(
          fontSize: 17,
          height: 1.5,
        ).copyWith(color: context.inkColor),
      ),
      const SizedBox(height: AppSpacing.xl),
      if (last) ...[
        AnswerButton(
          key: const ValueKey('breast-check-nothing'),
          label: 'Nothing new',
          onTap: () => _go(_Page.nothingNew),
        ),
        const SizedBox(height: AppSpacing.md),
        AnswerButton(
          key: const ValueKey('breast-check-changed'),
          label: 'Something changed',
          onTap: () => _go(_Page.changed),
        ),
      ] else
        GlassButton(
          key: const ValueKey('breast-check-next'),
          label: 'Next',
          expand: true,
          onPressed: () => _go(_Page.values[_page.index + 1]),
        ),
      const SizedBox(height: AppSpacing.sm),
      _backButton(),
    ];
  }

  Widget _backButton() => Align(
    alignment: AlignmentDirectional.centerStart,
    child: GlassButton(
      key: const ValueKey('breast-check-back'),
      label: 'Back',
      icon: AppIcons.back,
      kind: GlassButtonKind.quiet,
      onPressed: _back,
    ),
  );

  List<Widget> _nothingNew() => [
    const PictureHeader(scene: ArtScene.moonHills, tone: _tone),
    const SizedBox(height: AppSpacing.xl),
    Semantics(liveRegion: true, child: _heading('See you next month')),
    const SizedBox(height: AppSpacing.sm),
    Text(breastCheckNothingNew, style: healthBody(context)),
    const SizedBox(height: AppSpacing.xl),
    _signs,
    const SizedBox(height: AppSpacing.xl),
    GlassButton(label: 'Done', expand: true, onPressed: _leave),
    const SizedBox(height: AppSpacing.sm),
    _backButton(),
  ];

  List<Widget> _changed() => [
    const PictureHeader(scene: ArtScene.notebook, tone: _tone),
    const SizedBox(height: AppSpacing.xl),
    Semantics(liveRegion: true, child: _heading('See a doctor')),
    const SizedBox(height: AppSpacing.sm),
    Text(breastCheckSeeDoctor, style: healthBody(context)),
    const SizedBox(height: AppSpacing.xl),
    GlassButton(
      label: 'Get help',
      icon: AppIcons.help,
      expand: true,
      onPressed: () => showGetHelpSheet(context),
    ),
    const SizedBox(height: AppSpacing.sm),
    GlassButton(
      label: 'Done',
      kind: GlassButtonKind.tonal,
      expand: true,
      onPressed: _leave,
    ),
    const SizedBox(height: AppSpacing.sm),
    _backButton(),
    const SizedBox(height: AppSpacing.sm),
    const SourceLinks(sources: [breastCheckSource]),
  ];
}
