import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/providers/today_provider.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../core/utils/calendar_day.dart';
import '../../widgets/widgets.dart';
import 'onboarding_answers.dart';
import 'onboarding_pages.dart' show OnboardingPage;

/// The first estimate as a range, or an honest reason there is none yet.
class ResultPage extends ConsumerWidget {
  const ResultPage({super.key, required this.answers});

  final OnboardingAnswers answers;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final result = describeFirstEstimate(answers, today);
    final note = ageNote(answers.birthYear, today.year);

    return OnboardingPage(
      symbol: answers.isPregnant
          ? 'goal_pregnancy'
          : answers.firstPeriods
          ? 'first_period'
          : result.headline == null
          ? 'self_care'
          : 'predictions',
      title: result.title,
      children: [
        GlassCard(
          padding: const EdgeInsets.all(AppSpacing.xxl),
          borderRadius: BorderRadius.circular(AppRadii.hero),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (result.headline != null) ...[
                Text(
                  result.headline!,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.heading(
                    fontSize: 32,
                    height: 1.2,
                  ).copyWith(color: context.inkColor),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              Text(
                result.body,
                textAlign: TextAlign.center,
                style: AppTextStyles.body(
                  fontSize: 16,
                  height: 1.5,
                ).copyWith(color: context.inkColor),
              ),
            ],
          ),
        ),
        if (note != null && !answers.isPregnant) ...[
          const SizedBox(height: AppSpacing.lg),
          Text(
            note,
            textAlign: TextAlign.center,
            style: AppTextStyles.body(
              fontSize: 15,
              height: 1.5,
            ).copyWith(color: context.mutedColor),
          ),
        ],
        const SizedBox(height: AppSpacing.xl),
        Text(
          answers.firstPeriods
              ? 'Estimates can be wrong, and are not medical advice.'
              : 'Estimates can be wrong. They are not contraception and not '
                    'medical advice.',
          textAlign: TextAlign.center,
          style: AppTextStyles.body(
            fontSize: 13,
            height: 1.45,
          ).copyWith(color: context.mutedColor),
        ),
      ],
    );
  }
}

typedef FirstEstimate = ({String title, String? headline, String body});

/// Words for the last page. Pure, so every branch is tested.
FirstEstimate describeFirstEstimate(OnboardingAnswers answers, DateTime today) {
  final long = DateFormat('d MMMM');
  if (answers.isPregnant) {
    final due = answers.dueDate;
    if (due == null) {
      return (
        title: 'You’re all set',
        headline: null,
        body: 'Add your due date when you have one and the weeks appear.',
      );
    }
    final day = 280 - calendarDaysBetween(today, due);
    return (
      title: 'Your pregnancy',
      headline: 'Week ${day ~/ 7}, day ${day % 7}',
      body:
          'Due around ${DateFormat('d MMMM yyyy').format(due)}. Period and '
          'fertile estimates are paused.',
    );
  }

  final policy = answers.policy;
  // On hormonal contraception a bleed follows the pack, so no cycle date is
  // offered as a first impression either.
  // First period mode has no phases either, but has a date once it has enough.
  if (!policy.phases && !(policy.firstPeriods && policy.period)) {
    return (
      title: 'You’re all set',
      headline: null,
      body: policy.explanation ?? 'Estimates are paused.',
    );
  }

  final prediction = answers.estimate(today);
  if (prediction == null) {
    return (
      title: 'You’re all set',
      headline: null,
      body:
          'Add the first day of your next period and your first estimate '
          'appears.',
    );
  }
  if (prediction.isLate || prediction.isTimingUnknown) {
    return (
      title: 'You’re all set',
      headline: null,
      body:
          'Your last date was a while ago, so there is no estimate yet. Add '
          'your next period when it starts.',
    );
  }

  final from = prediction.periodRangeStart;
  final to = prediction.periodRangeEnd;
  final cycles = answers.observedLengths.length;
  final basis = cycles == 0
      ? answers.cycleLength == null
            ? 'It starts from an average cycle and gets closer as you log.'
            : 'It uses the length you gave and gets closer as you log.'
      : cycles == 1
      ? 'It uses the two dates you added and gets closer as you log.'
      : 'It uses the ${cycles + 1} dates you added and gets closer as you log.';
  return (
    title: 'Your first estimate',
    headline: from.month == to.month
        ? '${from.day} to ${long.format(to)}'
        : '${long.format(from)} to ${long.format(to)}',
    body:
        'Your next period may start in this range, most likely around '
        '${long.format(prediction.nextPeriodStart)}. $basis',
  );
}
