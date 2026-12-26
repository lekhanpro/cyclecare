import 'package:flutter/material.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../education/domain/article_library.dart';
import '../../education/presentation/article_shelf.dart';
import '../domain/condition_packs.dart';
import '../domain/self_checks.dart';
import '../domain/urgent_advice.dart';
import 'health_widgets.dart';
import 'step_bar.dart';
import 'urgent_advice_card.dart';

extension SelfCheckArt on SelfCheck {
  ArtScene get scene => switch (id) {
    'heavy_bleeding' => ArtScene.blanket,
    'endometriosis' => ArtScene.hotWaterBottle,
    'pcos' => ArtScene.moonHills,
    _ => ArtScene.umbrella,
  };

  AppTone get tone => switch (id) {
    'heavy_bleeding' => AppTone.rose,
    'endometriosis' => AppTone.clay,
    'pcos' => AppTone.violet,
    _ => AppTone.peach,
  };
}

/// A set of questions, as a card.
class SelfCheckCard extends StatelessWidget {
  const SelfCheckCard({
    super.key,
    required this.check,
    this.width = PictureShelf.width,
  });

  final SelfCheck check;
  final double width;

  @override
  Widget build(BuildContext context) => PictureCard(
    title: check.title,
    tone: check.tone,
    picture: PaperArt(check.scene, tone: check.tone),
    width: width,
    height: PictureShelf.height,
    onTap: () => SelfCheckScreen.open(context, check),
  );
}

/// One question at a time. It can suggest a conversation, never a diagnosis.
///
/// The answers live as long as this page and are not written anywhere: an old
/// answer sheet would look like a result.
class SelfCheckScreen extends StatefulWidget {
  const SelfCheckScreen({super.key, required this.check});
  final SelfCheck check;

  static Future<void> open(BuildContext context, SelfCheck check) =>
      Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(builder: (_) => SelfCheckScreen(check: check)),
      );

  @override
  State<SelfCheckScreen> createState() => _SelfCheckScreenState();
}

class _SelfCheckScreenState extends State<SelfCheckScreen> {
  static const _intro = -1;

  int _page = _intro;
  final Map<int, bool> _answers = {};

  SelfCheck get _check => widget.check;
  int get _count => _check.questions.length;

  /// Said yes to the question that needs somebody to talk to.
  bool get _needsSupport => _answers[_check.supportQuestion] == true;

  void _go(int page) => setState(() => _page = page);

  void _answer(bool yes) {
    setState(() {
      _answers[_page] = yes;
      // The way to a crisis line is shown under this very question. Going on is
      // then the person's own step.
      if (!(yes && _page == _check.supportQuestion)) _page++;
    });
  }

  void _restart() => setState(() {
    _answers.clear();
    _page = _intro;
  });

  @override
  Widget build(BuildContext context) => PopScope(
    // The phone's Back goes to the question before.
    canPop: _page <= _intro,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) _go(_page - 1);
    },
    child: GlassPageScaffold(
      title: _check.title,
      // Leaves, from any question.
      onBack: Navigator.of(context).pop,
      children: [
        BlurSwap(
          child: KeyedSubtree(
            key: ValueKey(_page),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: switch (_page) {
                _intro => _start(context),
                final page when page < _count => _question(context),
                _ => _result(context),
              },
            ),
          ),
        ),
      ],
    ),
  );

  List<Widget> _start(BuildContext context) => [
    PictureHeader(scene: _check.scene, tone: _check.tone),
    const SizedBox(height: AppSpacing.xl),
    Text(
      _check.subtitle,
      style: AppTextStyles.heading(
        fontSize: 26,
      ).copyWith(color: context.inkColor),
    ),
    const SizedBox(height: AppSpacing.md),
    Text(
      '$_count short questions. They cannot diagnose anything. They help you '
      'arrive at an appointment with clear answers.',
      style: healthBody(context),
    ),
    if (_check.note case final note?) ...[
      const SizedBox(height: AppSpacing.md),
      Text(note, style: healthBody(context, muted: true)),
    ],
    const SizedBox(height: AppSpacing.xl),
    GlassButton(
      key: const ValueKey('self-check-start'),
      label: 'Start',
      expand: true,
      onPressed: () => _go(0),
    ),
    const SizedBox(height: AppSpacing.md),
    Text(
      'Your answers are not saved.',
      textAlign: TextAlign.center,
      style: healthNote(context),
    ),
  ];

  List<Widget> _question(BuildContext context) => [
    StepBar(step: _page + 1, count: _count, tone: _check.tone),
    const SizedBox(height: AppSpacing.xxl),
    Semantics(
      liveRegion: true,
      child: Text(
        _check.questions[_page],
        textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.6),
        style: AppTextStyles.heading(
          fontSize: 25,
        ).copyWith(color: context.inkColor),
      ),
    ),
    const SizedBox(height: AppSpacing.xxl),
    for (final yes in const [true, false]) ...[
      AnswerButton(
        key: ValueKey('answer-$yes'),
        label: yes ? 'Yes' : 'No',
        tone: _check.tone,
        selected: _answers[_page] == yes,
        onTap: () => _answer(yes),
      ),
      const SizedBox(height: AppSpacing.md),
    ],
    // Shown at once: someone who feels hopeless should not have to finish a
    // questionnaire to be offered a person to talk to.
    if (_page == _check.supportQuestion && _needsSupport) ...[
      const SizedBox(height: AppSpacing.sm),
      UrgentAdviceCard(advice: urgentAdvice(UrgentReason.selfHarm)),
      const SizedBox(height: AppSpacing.md),
    ],
    Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: GlassButton(
            key: const ValueKey('self-check-back'),
            label: 'Back',
            icon: AppIcons.back,
            kind: GlassButtonKind.quiet,
            onPressed: () => _go(_page - 1),
          ),
        ),
        if (_answers.containsKey(_page))
          Flexible(
            child: GlassButton(
              key: const ValueKey('self-check-next'),
              label: 'Next',
              kind: GlassButtonKind.tonal,
              onPressed: () => _go(_page + 1),
            ),
          ),
      ],
    ),
  ];

  List<Widget> _result(BuildContext context) {
    final overlaps = _check.overlaps(_answers);
    final said = [
      for (final (i, question) in _check.questions.indexed)
        if (_answers[i] == true) question,
    ];
    final articles = [
      for (final pack in conditionPacks)
        if (pack.id == _check.id)
          for (final id in pack.articleIds) ?articleById(id),
    ];
    return [
      StepBar(step: _count, count: _count, tone: _check.tone),
      const SizedBox(height: AppSpacing.xl),
      if (_needsSupport) ...[
        UrgentAdviceCard(advice: urgentAdvice(UrgentReason.selfHarm)),
        const SizedBox(height: AppSpacing.xl),
      ],
      Semantics(
        liveRegion: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              overlaps ? 'Worth raising with a doctor' : 'Not a close match',
              style: AppTextStyles.heading(
                fontSize: 26,
              ).copyWith(color: context.inkColor),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              overlaps ? _check.overlap : SelfCheck.noOverlap,
              style: healthBody(context),
            ),
          ],
        ),
      ),
      if (said.isNotEmpty) ...[
        const SizedBox(height: AppSpacing.xl),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const HealthHeading('You said yes to'),
              HealthBullets(said),
            ],
          ),
        ),
      ],
      const SizedBox(height: AppSpacing.xl),
      GlassButton(
        key: const ValueKey('self-check-done'),
        label: 'Done',
        expand: true,
        onPressed: Navigator.of(context).pop,
      ),
      const SizedBox(height: AppSpacing.sm),
      GlassButton(
        label: 'Start again',
        kind: GlassButtonKind.quiet,
        expand: true,
        onPressed: _restart,
      ),
      if (articles.isNotEmpty) ...[
        const SectionGap(),
        ArticleShelf(title: 'Read more', articles: articles),
      ],
    ];
  }
}
