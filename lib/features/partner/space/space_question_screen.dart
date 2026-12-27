import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../application/partner_space_controller.dart';
import '../domain/shared_space.dart';
import '../domain/space_catalog.dart';
import '../partner_kit.dart';
import 'space_kit.dart';

/// The question for two: pick a picture, add a line or not, or skip.
class SpaceQuestionScreen extends ConsumerStatefulWidget {
  const SpaceQuestionScreen({
    super.key,
    required this.linkId,
    required this.who,
  });
  final String linkId;
  final String who;

  @override
  ConsumerState<SpaceQuestionScreen> createState() =>
      _SpaceQuestionScreenState();
}

class _SpaceQuestionScreenState extends ConsumerState<SpaceQuestionScreen> {
  final _line = TextEditingController();

  /// The pick belongs to the question it was made for: the question changes by
  /// itself every few days.
  (String question, String pick)? _picked;

  /// Just answered on this page.
  String? _answered;
  bool _busy = false;

  SpaceActions get _actions =>
      ref.read(partnerSpaceActionsProvider(widget.linkId));

  @override
  void dispose() {
    _line.dispose();
    super.dispose();
  }

  Future<void> _act(
    Future<String?> Function() change, {
    String? answered,
  }) async {
    setState(() => _busy = true);
    final done = await doInSpace(context, change);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (!done) return;
      _answered = answered;
      _picked = null;
      _line.clear();
    });
  }

  Future<void> _takeBack(String question) async {
    final done = await doInSpace(context, () => _actions.takeBack(question));
    if (!done || !mounted) return;
    if (_answered == question) setState(() => _answered = null);
    showAppToast(
      context,
      message:
          'Gone from both phones, once each is open. They may already have '
          'seen it.',
      kind: ToastKind.info,
    );
  }

  @override
  Widget build(BuildContext context) => SpacePage(
    linkId: widget.linkId,
    title: 'A question for two',
    bottomBar: (context, view) {
      final question = view.question;
      if (_answered != null) {
        return _Pair(
          first: GlassButton(
            key: const ValueKey('space-next'),
            label: 'Another one',
            kind: GlassButtonKind.tonal,
            expand: true,
            onPressed: () => setState(() => _answered = null),
          ),
          second: GlassButton(
            key: const ValueKey('space-done'),
            label: 'Done',
            expand: true,
            onPressed: () => Navigator.of(context).pop(),
          ),
        );
      }
      if (question == null) return null;
      final pick = _picked?.$1 == question.id ? _picked!.$2 : null;
      return _Pair(
        first: GlassButton(
          key: const ValueKey('space-skip'),
          label: 'Skip',
          kind: GlassButtonKind.tonal,
          expand: true,
          onPressed: _busy
              ? null
              : () => _act(() => _actions.skip(question.id)),
        ),
        second: GlassButton(
          key: const ValueKey('space-save'),
          label: 'Save',
          expand: true,
          onPressed: _busy || pick == null
              ? null
              : () => _act(
                  () => _actions.answer(question.id, pick, _line.text),
                  answered: question.id,
                ),
        ),
      );
    },
    builder: (context, view) {
      final question = view.question;
      final justNow = _answered;
      final opened = [
        for (final o in view.opened)
          if (o.question.id != justNow) o,
      ];
      final saved = [
        for (final s in view.saved)
          if (s.$1.id != justNow) s,
      ];
      return [
        if (justNow != null)
          _AfterAnswer(
            view: view,
            question: justNow,
            who: widget.who,
            onTakeBack: () => _takeBack(justNow),
          )
        else if (question != null)
          ..._form(question, view.lines)
        else ...[
          const SpaceQuestionText('That is enough for now'),
          const SizedBox(height: AppSpacing.sm),
          const PartnerText.muted('There are more in a few days.', size: 15),
        ],
        if (opened.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xxxl),
          const SectionHeader(title: 'You both answered'),
          for (final o in opened) ...[
            _OpenedCard(
              opened: o,
              who: widget.who,
              onTakeBack: () => _takeBack(o.question.id),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
        ],
        if (saved.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xxxl),
          const SectionHeader(
            title: 'Your answers',
            subtitle: 'You see both when there are two.',
          ),
          for (final (q, pick, line) in saved) ...[
            _SavedCard(
              question: q,
              pick: pick,
              line: line,
              onTakeBack: () => _takeBack(q.id),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
        ],
      ];
    },
  );

  List<Widget> _form(SpaceQuestion question, bool lines) {
    final pick = _picked?.$1 == question.id ? _picked!.$2 : null;
    return [
      SpaceQuestionText(question.text),
      const SizedBox(height: AppSpacing.xl),
      ChoiceGrid(
        children: [
          for (final id in question.picks)
            PictureChoice(
              key: ValueKey('space-pick-$id'),
              title: spacePicks[id]!.label,
              symbol: spacePicks[id]!.symbol,
              selected: pick == id,
              onTap: () => setState(() => _picked = (question.id, id)),
            ),
        ],
      ),
      if (lines) ...[
        const SizedBox(height: AppSpacing.lg),
        SpaceLineField(
          key: const ValueKey('space-line'),
          controller: _line,
          label: 'Add a line',
          limit: SpaceLimits.line,
        ),
      ],
    ];
  }
}

/// Two buttons of equal weight. One under the other where the words are large.
class _Pair extends StatelessWidget {
  const _Pair({required this.first, required this.second});
  final Widget first;
  final Widget second;

  @override
  Widget build(BuildContext context) {
    final large = MediaQuery.textScalerOf(context).scale(16) / 16 > 1.4;
    return large
        ? Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              second,
              const SizedBox(height: AppSpacing.sm),
              first,
            ],
          )
        : Row(
            children: [
              Expanded(child: first),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: second),
            ],
          );
  }
}

class _AfterAnswer extends StatelessWidget {
  const _AfterAnswer({
    required this.view,
    required this.question,
    required this.who,
    required this.onTakeBack,
  });
  final SpaceView view;
  final String question;
  final String who;
  final VoidCallback onTakeBack;

  @override
  Widget build(BuildContext context) {
    final opened = view.opened.where((o) => o.question.id == question);
    if (opened.isNotEmpty) {
      return _OpenedCard(
        opened: opened.first,
        who: who,
        onTakeBack: onTakeBack,
      );
    }
    final saved = view.saved.where((s) => s.$1.id == question);
    if (saved.isEmpty) return const SizedBox.shrink();
    final (q, pick, line) = saved.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          child: const SpaceQuestionText(
            'Saved. You see both when there are two.',
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        _SavedCard(question: q, pick: pick, line: line, onTakeBack: onTakeBack),
      ],
    );
  }
}

class _OpenedCard extends StatelessWidget {
  const _OpenedCard({
    required this.opened,
    required this.who,
    required this.onTakeBack,
  });
  final OpenedAnswers opened;
  final String who;
  final VoidCallback onTakeBack;

  @override
  Widget build(BuildContext context) => _AnswerCard(
    question: opened.question.text,
    onTakeBack: onTakeBack,
    children: [
      SpaceAnswerRow(
        who: startOf(who),
        pick: opened.theirs.pick,
        line: opened.theirs.line,
      ),
      const SizedBox(height: AppSpacing.lg),
      SpaceAnswerRow(
        who: 'You',
        pick: opened.mine.pick,
        line: opened.mine.line,
      ),
    ],
  );
}

class _SavedCard extends StatelessWidget {
  const _SavedCard({
    required this.question,
    required this.pick,
    required this.line,
    required this.onTakeBack,
  });
  final SpaceQuestion question;
  final SpacePick pick;
  final String line;
  final VoidCallback onTakeBack;

  @override
  Widget build(BuildContext context) => _AnswerCard(
    question: question.text,
    onTakeBack: onTakeBack,
    children: [SpaceAnswerRow(who: 'You', pick: pick, line: line)],
  );
}

class _AnswerCard extends StatelessWidget {
  const _AnswerCard({
    required this.question,
    required this.children,
    required this.onTakeBack,
  });
  final String question;
  final List<Widget> children;
  final VoidCallback onTakeBack;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.lg,
      AppSpacing.lg,
      AppSpacing.lg,
      AppSpacing.sm,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SpaceQuestionText(question, size: 20),
        const SizedBox(height: AppSpacing.lg),
        ...children,
        const SizedBox(height: AppSpacing.sm),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: GlassButton(
            label: 'Take mine back',
            kind: GlassButtonKind.quiet,
            compact: true,
            onPressed: onTakeBack,
          ),
        ),
      ],
    ),
  );
}
