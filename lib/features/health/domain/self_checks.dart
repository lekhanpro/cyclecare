import 'package:flutter/widgets.dart' show IconData;

import '../../../core/theme/app_icons.dart';

/// A short set of questions a clinician might ask early on. It can suggest a
/// conversation. It can never name a condition or say there isn't one.
class SelfCheck {
  const SelfCheck({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.questions,
    required this.threshold,
    required this.overlap,
    this.note,
    this.required = const {},
    this.supportQuestion,
  });

  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final List<String> questions;

  /// "Yes" answers needed before suggesting a conversation. Kept low: an
  /// unneeded conversation costs far less than talking someone out of one.
  final int threshold;

  /// Questions that must be "yes" for the pattern to fit at all.
  final Set<int> required;

  /// A "yes" here shows the way to a crisis line at once, whatever else is
  /// answered.
  final int? supportQuestion;
  final String overlap;

  /// Who the questions fit less well.
  final String? note;

  bool overlaps(Map<int, bool> answers) =>
      required.every((i) => answers[i] == true) &&
      answers.values.where((yes) => yes).length >= threshold;

  static const noOverlap =
      'Your answers do not match this pattern closely. That does not rule '
      'anything out. If something feels wrong to you, that is reason enough '
      'to ask.';
}

const List<SelfCheck> selfChecks = [
  SelfCheck(
    id: 'heavy_bleeding',
    title: 'Heavy periods',
    subtitle: 'How bleeding affects your days',
    icon: AppIcons.waves,
    threshold: 1,
    questions: [
      'Do you change a pad or tampon every 1 to 2 hours on your heaviest days?',
      'Do you pass clots larger than about 2.5 cm?',
      'Do you bleed through to clothes or bedding?',
      'Do your periods last longer than 7 days?',
      'Do you skip things because of bleeding?',
    ],
    overlap:
        'These are signs of heavy periods. They can be treated. Ask about a '
        'blood count and ferritin, which show whether iron is low.',
  ),
  SelfCheck(
    id: 'endometriosis',
    title: 'Pelvic pain',
    subtitle: 'Pain around periods and at other times',
    icon: AppIcons.pain,
    threshold: 1,
    questions: [
      'Does period pain stop you doing ordinary things?',
      'Do you get pelvic pain when you are not on your period?',
      'Do you have pain during or after sex?',
      'Do you have pain when pooing or peeing around your period?',
      'Do you miss school or work because of pain?',
    ],
    overlap:
        'Any one of these is worth an appointment, at any age. Several '
        'conditions cause pain like this. A dated pain record helps.',
  ),
  SelfCheck(
    id: 'pcos',
    title: 'Cycle and hormone patterns',
    subtitle: 'Questions asked when PMOS (formerly PCOS) comes up',
    icon: AppIcons.cycle,
    threshold: 3,
    questions: [
      'Have your cycles often been longer than 35 days for a year or more?',
      'Have you had fewer than eight periods in the last twelve months?',
      'Have you had acne or oily skin well past your teens?',
      'Have you noticed coarser hair on your face, chest or tummy?',
      'Have you noticed hair thinning on your scalp?',
      'Has your weight gone up without a clear reason?',
      'Does a parent or sibling have PMOS or type 2 diabetes?',
    ],
    overlap:
        'Several answers match what doctors look at for PMOS. This is not a '
        'diagnosis: thyroid problems, stress and ordinary variation give the '
        'same answers. Bring your cycle lengths.',
    note:
        'If your first period was less than 3 years ago, cycles of 21 to 45 '
        'days are common and these questions fit less well.',
  ),
  SelfCheck(
    id: 'pmdd',
    title: 'Premenstrual mood patterns',
    subtitle: 'The week or two before bleeding',
    icon: AppIcons.moodIrritable,
    threshold: 4,
    required: {5, 6},
    supportQuestion: 1,
    questions: [
      'In the week or two before your period, are you unusually irritable or angry?',
      'Do you feel hopeless or very self-critical in that time?',
      'Do you feel anxious or on edge in that time?',
      'Do you lose interest in things you usually enjoy?',
      'Does it affect your work, studies or relationships?',
      'Does it ease within a few days of bleeding starting?',
      'Has this happened in most of your recent cycles?',
    ],
    overlap:
        'Your answers describe a premenstrual pattern worth raising. This is '
        'not a diagnosis. Assessment usually asks for daily severity ratings '
        'over two cycles, which the premenstrual check-in records.',
  ),
];
