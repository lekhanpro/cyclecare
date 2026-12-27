import '../../tracking/domain/cycle_models.dart';
import 'partner_share_code.dart' show PartnerPart;

// What the partner's "What would help" card says. The owner's own picks come
// first; the general ideas after them never claim to know how somebody feels.

/// Something the owner can say helps them. Only the id travels.
enum HelpIdea {
  heat('A heat pad'),
  food('Food or snacks'),
  rest('A quiet evening'),
  sleep('An early night'),
  chores('Help with chores'),
  company('Company'),
  space('Some space'),
  hug('A hug'),
  walk('A walk together'),
  listen('Someone to listen');

  const HelpIdea(this.label);
  final String label;

  static HelpIdea? fromId(Object? id) {
    for (final idea in values) {
      if (idea.name == id) return idea;
    }
    return null;
  }
}

/// A general idea, with the library article whose sources back it. Null where
/// it is plain courtesy rather than a health claim.
class PartnerTip {
  const PartnerTip(this.text, [this.articleId]);
  final String text;
  final String? articleId;
}

/// What a phase is, for someone who has never tracked a cycle.
///
/// Nothing here says how a phase feels. In a review of 47 studies with daily
/// records from people who had not asked for help, 18 found no link between mood
/// and any phase and 7 found low mood before the period only (Romans 2012,
/// doi:10.1016/j.genm.2012.07.003). That is the general population: PMS and
/// PMDD are real for the people who have them.
String phaseMeaningFor(CyclePhase phase) => switch (phase) {
  CyclePhase.menstrual =>
    'These are the days of the period. Some people have cramps or feel tired. '
        'Others feel as usual.',
  CyclePhase.follicular =>
    'The days between the period and ovulation. Its length varies the most.',
  CyclePhase.ovulation =>
    'Around the day an egg is likely released. The day is an estimate.',
  CyclePhase.luteal =>
    'The days between ovulation and the next period. Some people notice '
        'changes before a period. Others do not.',
};

/// What a part of the cycle is, without a word about ovulation.
String partMeaningFor(PartnerPart part) => switch (part) {
  PartnerPart.period => phaseMeaningFor(CyclePhase.menstrual),
  PartnerPart.between =>
    'The days after one period and before the next. Their number varies, also '
        'for the same person.',
  PartnerPart.before =>
    'The next period may be a few days away. Some people notice changes now. '
        'Others do not.',
};

/// General ideas for a part of the cycle, as [partnerTipsFor].
List<PartnerTip> partnerTipsForPart(PartnerPart? part) => switch (part) {
  PartnerPart.period => partnerTipsFor(CyclePhase.menstrual),
  PartnerPart.before => partnerTipsFor(CyclePhase.luteal),
  PartnerPart.between || null => partnerTipsFor(null),
};

/// General ideas for a phase, offered after the owner's own picks.
List<PartnerTip> partnerTipsFor(CyclePhase? phase) => switch (phase) {
  CyclePhase.menstrual => const [
    PartnerTip('Ask what would help today.'),
    PartnerTip(
      'Warmth can ease cramps. Offer a wrapped heat pad or hot water bottle.',
      'cramps',
    ),
    PartnerTip(
      'Pain that stops normal life is worth a check-up. Offer to go along.',
      'when-to-get-help',
    ),
  ],
  CyclePhase.luteal => const [
    PartnerTip('Ask how today is going, and listen to the answer.'),
    PartnerTip(
      'Some people have PMS in these days. It is real, and it differs from '
          'person to person.',
      'pms-pmdd',
    ),
    PartnerTip('Take feelings at face value. They are not just hormones.'),
  ],
  CyclePhase.ovulation => const [
    PartnerTip('Ask how today is going.'),
    PartnerTip(
      'This day is an estimate. Never use it as contraception.',
      'predictions-are-ranges',
    ),
  ],
  CyclePhase.follicular || null => const [
    PartnerTip('Ask how today is going.'),
    PartnerTip('Take on a chore without being asked.'),
    PartnerTip(
      'Learning how cycles work makes it easier to talk about them.',
      'cycle-phases',
    ),
  ],
};

/// The one-line tip carried by one-off codes, for app versions before 3.0.
String supportTipFor(CyclePhase phase) => partnerTipsFor(phase).first.text;

/// Things a partner can send back. Fixed phrases, so nothing hurtful can be
/// typed and nothing needs moderating. Ids are on the wire: never reorder.
enum PartnerReaction {
  thinking('Thinking of you'),
  proud('Proud of you'),
  help('Can I help with anything?'),
  dinner('Dinner is on me tonight');

  const PartnerReaction(this.label);
  final String label;

  static PartnerReaction? fromId(Object? id) {
    for (final r in values) {
      if (r.name == id) return r;
    }
    return null;
  }
}

/// Library articles picked for someone supporting a partner, in reading order.
const List<(String, List<String>)> partnerReadingList = [
  ('Start here', ['cycle-phases', 'normal-period', 'predictions-are-ranges']),
  (
    'Being useful',
    ['cramps', 'pms-pmdd', 'cycle-headaches', 'period-products'],
  ),
  (
    'Good to know',
    [
      'irregular-periods',
      'heavy-periods',
      'endometriosis',
      'pcos',
      'perimenopause',
    ],
  ),
  ('When to get help', ['when-to-get-help']),
];
