import 'package:flutter/material.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../domain/self_checks.dart';
import '../domain/urgent_advice.dart';
import 'health_widgets.dart';
import 'urgent_advice_card.dart';

/// Short question sets that can suggest a conversation, never a diagnosis.
class ChecksTab extends StatefulWidget {
  const ChecksTab({
    super.key,
    required this.answers,
    required this.onAnswer,
    required this.onReset,
  });

  final Map<String, Map<int, bool>> answers;
  final void Function(String id, int index, bool value) onAnswer;
  final ValueChanged<String> onReset;

  @override
  State<ChecksTab> createState() => _ChecksTabState();
}

class _ChecksTabState extends State<ChecksTab> {
  String? _open;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const InfoBanner(
        icon: AppIcons.info,
        title: 'These questions cannot diagnose anything',
        message:
            'They help you arrive at an appointment with clear answers. Your '
            'answers are not saved.',
      ),
      const SizedBox(height: AppSpacing.lg),
      for (final check in selfChecks) ...[
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListRow(
                icon: check.icon,
                title: check.title,
                subtitle: _progress(check),
                showDivider: false,
                semanticValue: _open == check.id ? 'Open' : 'Closed',
                trailing: Icon(
                  _open == check.id ? AppIcons.up : AppIcons.down,
                  size: 20,
                  color: context.mutedColor,
                ),
                onTap: () =>
                    setState(() => _open = _open == check.id ? null : check.id),
              ),
              if (_open == check.id)
                _Questions(
                  check: check,
                  answers: widget.answers[check.id] ?? const {},
                  onAnswer: (i, v) => widget.onAnswer(check.id, i, v),
                  onReset: () => widget.onReset(check.id),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
      ],
    ],
  );

  String _progress(SelfCheck check) {
    final answered = widget.answers[check.id]?.length ?? 0;
    return answered == 0
        ? check.subtitle
        : '$answered of ${check.questions.length} answered';
  }
}

class _Questions extends StatelessWidget {
  const _Questions({
    required this.check,
    required this.answers,
    required this.onAnswer,
    required this.onReset,
  });

  final SelfCheck check;
  final Map<int, bool> answers;
  final void Function(int index, bool value) onAnswer;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final complete = answers.length == check.questions.length;
    final overlaps = check.overlaps(answers);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (check.note != null) Text(check.note!, style: healthNote(context)),
        for (final (index, question) in check.questions.indexed) ...[
          const SizedBox(height: AppSpacing.lg),
          Semantics(
            container: true,
            explicitChildNodes: true,
            label:
                'Question ${index + 1} of ${check.questions.length}. $question',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ExcludeSemantics(
                  child: Text(question, style: healthBody(context)),
                ),
                const SizedBox(height: AppSpacing.sm),
                ChoiceChips<bool>(
                  options: const {true: 'Yes', false: 'No'},
                  value: answers[index],
                  onChanged: (value) =>
                      onAnswer(index, value ?? answers[index]!),
                ),
              ],
            ),
          ),
          // Shown at once: someone who feels hopeless should not have to
          // finish a questionnaire to be offered a person to talk to.
          if (index == check.supportQuestion && answers[index] == true)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.md),
              child: UrgentAdviceCard(
                advice: urgentAdvice(UrgentReason.selfHarm),
              ),
            ),
        ],
        if (complete) ...[
          const SizedBox(height: AppSpacing.lg),
          Semantics(
            liveRegion: true,
            child: InfoBanner(
              icon: overlaps ? AppIcons.flag : AppIcons.info,
              title: overlaps
                  ? 'Worth raising with a doctor'
                  : 'Not a close match',
              message: overlaps ? check.overlap : SelfCheck.noOverlap,
            ),
          ),
        ],
        if (answers.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          PrimaryButton(
            label: 'Clear answers',
            outlined: true,
            onPressed: onReset,
          ),
        ],
      ],
    );
  }
}
