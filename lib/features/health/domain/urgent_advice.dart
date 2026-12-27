import '../../tracking/domain/cycle_models.dart';
import '../../tracking/domain/tracking_options.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Urgent advice
//
// Fixed rules and fixed words. Nothing here is generated, scored or sent
// anywhere, and the same input always gives the same card.
//
// The rules lean towards showing a card: an unnecessary card costs a tap,
// a missed one can cost much more. They are not a triage tool and never say
// that something is fine.
//
// Sources:
//  • Bleeding levels: Cleveland Clinic, "Menorrhagia (heavy menstrual
//    bleeding)". The faintness and pregnancy triggers are cautious practice.
//  • Pregnancy and the year after: CDC "Urgent Maternal Warning Signs", NHS
//    "Pre-eclampsia", "Ectopic pregnancy" and "Your baby's movements".
//  • Toxic shock, sudden headache, severe pelvic pain: the NHS pages already
//    attached to the articles named in [UrgentAdvice.articleId].
// ─────────────────────────────────────────────────────────────────────────────

enum UrgentReason {
  selfHarm,
  assault,
  breathingOrChest,
  pregnancy,
  babyMovement,
  toxicShock,
  suddenHeadache,
  heavyBleeding,
  severePain,
}

class UrgentAdvice {
  const UrgentAdvice({
    required this.reason,
    required this.title,
    required this.body,
    this.articleId,
  });

  final UrgentReason reason;
  final String title;

  /// One idea per line.
  final List<String> body;

  /// The library article behind the wording, when there is one.
  final String? articleId;

  /// Crisis lines come first for this reason, before health lines.
  bool get isCrisis => reason == UrgentReason.selfHarm;
}

const _advice = <UrgentReason, UrgentAdvice>{
  UrgentReason.selfHarm: UrgentAdvice(
    reason: UrgentReason.selfHarm,
    title: 'Please talk to someone now',
    body: [
      'You deserve help with this, and you do not have to be sure how serious '
          'it is.',
      'If you might act on these thoughts, call emergency services or go to '
          'an emergency department.',
      'A crisis line can talk with you right away.',
    ],
  ),
  UrgentReason.assault: UrgentAdvice(
    reason: UrgentReason.assault,
    title: 'You can get help with this',
    body: [
      'What happened is not your fault.',
      'If you are in danger, call emergency services.',
      'A hospital or sexual health clinic can treat injuries and help prevent '
          'pregnancy and infection. The sooner you go, the more they can do.',
    ],
    articleId: 'emergency-contraception',
  ),
  UrgentReason.breathingOrChest: UrgentAdvice(
    reason: UrgentReason.breathingOrChest,
    title: 'This needs emergency care',
    body: [
      'Chest pain, trouble breathing, fainting or new confusion should not '
          'wait.',
      'Call emergency services now.',
      'If you are pregnant or gave birth in the last year, tell them.',
    ],
    articleId: 'when-to-get-help',
  ),
  UrgentReason.pregnancy: UrgentAdvice(
    reason: UrgentReason.pregnancy,
    title: 'Get medical advice now',
    body: [
      'If you are or could be pregnant, or gave birth in the last year, call '
          'your maternity unit or a doctor today about bleeding, severe pain, '
          'a bad headache, changes in your sight, sudden swelling or fever.',
      'Call emergency services for sudden sharp tummy pain, pain in the tip '
          'of your shoulder, heavy bleeding or fainting.',
      'You do not need to be certain something is wrong to call.',
    ],
    articleId: 'early-pregnancy',
  ),
  UrgentReason.babyMovement: UrgentAdvice(
    reason: UrgentReason.babyMovement,
    title: 'Call your maternity unit now',
    body: [
      'If your baby is moving less than usual, or the pattern has changed, '
          'call straight away, day or night.',
      'Do not wait until tomorrow, and do not use a home doppler to check.',
    ],
  ),
  UrgentReason.toxicShock: UrgentAdvice(
    reason: UrgentReason.toxicShock,
    title: 'This could be toxic shock',
    body: [
      'It is rare, but it gets serious quickly.',
      'Take out the tampon, cup or disc and get urgent medical help now.',
      'Call emergency services for confusion, trouble breathing or a rash '
          'that does not fade when pressed.',
    ],
    articleId: 'period-products',
  ),
  UrgentReason.suddenHeadache: UrgentAdvice(
    reason: UrgentReason.suddenHeadache,
    title: 'Treat a sudden, severe headache as an emergency',
    body: [
      'Call emergency services for a headache that came on suddenly and is '
          'extremely painful, or that comes with weakness, confusion or '
          'trouble speaking.',
    ],
    articleId: 'cycle-headaches',
  ),
  UrgentReason.heavyBleeding: UrgentAdvice(
    reason: UrgentReason.heavyBleeding,
    title: 'Very heavy bleeding can need help',
    body: [
      'Get medical help today if you soak through a pad or tampon every hour '
          'for more than 2 hours in a row.',
      'Get emergency help if you soak two or more an hour, feel faint, '
          'confused or short of breath, or are or could be pregnant.',
    ],
    articleId: 'heavy-periods',
  ),
  UrgentReason.severePain: UrgentAdvice(
    reason: UrgentReason.severePain,
    title: 'Pain this strong should be checked',
    body: [
      'Get medical help today if pain is severe or worse than usual and '
          'painkillers have not helped.',
      'Get emergency help if it came on suddenly, you feel faint, have a '
          'fever, or are or could be pregnant.',
    ],
    articleId: 'cramps',
  ),
};

UrgentAdvice urgentAdvice(UrgentReason reason) => _advice[reason]!;

/// Advice for what was just logged, or null when nothing in [log] is on the
/// list. Null is not reassurance and must never be shown as such.
///
/// Meant for a dismissible card on the screen that saved the log. Never for a
/// notification: the words would appear on a locked phone.
UrgentAdvice? urgentAdviceFor(DailyLog log, {bool pregnant = false}) {
  final flow = log.flow;
  final pain = log.painLevel ?? 0;
  final mayBePregnant = pregnant || log.pregnancyTest == 'Positive';

  if (mayBePregnant &&
      urgentPregnancySections(log, mayBePregnant: true).isNotEmpty) {
    return urgentAdvice(UrgentReason.pregnancy);
  }
  if (_symptoms(log).contains('Fever') &&
      ((log.tamponCount ?? 0) > 0 ||
          (log.cupEmpties ?? 0) > 0 ||
          (log.cupMl ?? 0) > 0)) {
    return urgentAdvice(UrgentReason.toxicShock);
  }
  if (flow == FlowIntensity.veryHeavy ||
      log.changeRate == 'Every hour, for more than 2 hours' ||
      log.changeRate == 'Two or more an hour') {
    return urgentAdvice(UrgentReason.heavyBleeding);
  }
  // Outside pregnancy only the 0 to 10 scale can say "severe". A symptom's
  // "strong" is the top of three steps and covers what that scale calls 7 to
  // 10, so on its own it is not read as severe (see cloud-fix-health.md).
  if (pain >= 9) return urgentAdvice(UrgentReason.severePain);
  return null;
}

/// Symptoms that are bleeding, by their catalogue label. In pregnancy any
/// bleeding is a reason to get advice (NHS "Vaginal bleeding in pregnancy",
/// "Ectopic pregnancy").
const urgentBleedingSymptoms = {'Bleeding', 'Spotting'};

/// Symptoms that are pain in the belly, pelvis, back, shoulder or head. At
/// "strong" they count as the strong pain of the pregnancy rule, like 7 or
/// more on the pain scale (NHS "Ectopic pregnancy", "Miscarriage",
/// "Pre-eclampsia": tummy, pelvic or back pain, and a bad headache).
const urgentPainSymptoms = {
  'Cramps',
  'Stomach pain',
  'Pelvic discomfort',
  'Pelvic pressure',
  'Ovulation pain',
  'Back pain',
  'Lower back tension',
  'Shoulder pain',
  'Headache',
  'Migraine',
};

/// Pain in the tip of the shoulder can come from bleeding inside the belly in
/// an ectopic pregnancy (NHS "Ectopic pregnancy"), so in pregnancy it counts
/// at any strength.
const _anyStrengthInPregnancy = {'Shoulder pain'};

/// The day's symptoms by catalogue label, so older spellings count too.
List<String> _symptoms(DailyLog log) => [
  for (final symptom in log.symptoms) canonicalOption('symptoms', symptom),
];

/// The parts of the log that call for the pregnancy advice, as catalogue
/// group ids ('flow', 'pain', 'symptoms'), most direct first. Empty when
/// nothing does, or when [mayBePregnant] is false.
///
/// The log uses this to put the advice beside what brought it up.
List<String> urgentPregnancySections(
  DailyLog log, {
  required bool mayBePregnant,
}) {
  if (!mayBePregnant) return const [];
  final flow = log.flow;
  final levels = <String, int>{
    for (final MapEntry(:key, :value) in log.symptomLevels.entries)
      canonicalOption('symptoms', key): value,
  };
  final symptoms = _symptoms(log);
  return [
    if (flow != null && flow != FlowIntensity.none) 'flow',
    if ((log.painLevel ?? 0) >= 7) 'pain',
    if (symptoms.any(
      (s) =>
          urgentBleedingSymptoms.contains(s) ||
          _anyStrengthInPregnancy.contains(s) ||
          (urgentPainSymptoms.contains(s) && (levels[s] ?? 0) >= 3),
    ))
      'symptoms',
  ];
}

/// Where in the log [advice] was brought up, most direct first.
List<String> urgentSections(
  DailyLog log,
  UrgentAdvice advice, {
  required bool mayBePregnant,
}) => switch (advice.reason) {
  UrgentReason.pregnancy => urgentPregnancySections(
    log,
    mayBePregnant: mayBePregnant || log.pregnancyTest == 'Positive',
  ),
  UrgentReason.severePain => const ['pain'],
  UrgentReason.toxicShock => const ['symptoms'],
  _ => log.flow == null ? const ['pain'] : const ['flow'],
};

/// Advice for a typed question. Checked before any answer is looked up or
/// requested, so an urgent question is never sent to a model.
///
/// English only, like the library it guards.
UrgentAdvice? urgentAdviceForText(String input) {
  final text = input
      .toLowerCase()
      .replaceAll(RegExp('[’‘`]'), "'")
      .replaceAll(RegExp(r'\s+'), ' ');
  bool has(String pattern) => RegExp(pattern).hasMatch(text);

  if (has(
    r"\bsuicid|\bself[- ]?harm|\bkill(ing)? (my ?self|me)\b|"
    r"\b(hurt|harm|cut)(ting|ing)? (my ?self|my baby)\b|"
    r"\bend(ing)? (my life|it all)\b|"
    r"\b(want|wanna|wish|going|ready|rather) (to )?(die|be dead|i was dead|i were dead)\b|"
    r"\bbetter off dead\b|\bno (reason|point) (to|in) liv|"
    r"\b(don'?t|do not) (want|wanna) (to )?(live|be alive|be here|exist|wake up)\b",
  )) {
    return urgentAdvice(UrgentReason.selfHarm);
  }
  if (has(
    r'\brap(ed|ist)\b|\bsexual(ly)? (assault|abus)|\bforced me to have sex\b',
  )) {
    return urgentAdvice(UrgentReason.assault);
  }
  if (has(
    r"\bbaby\b.*\b(not|isn'?t|stopped|hasn'?t|less|fewer|slow(ed|er|ing)?)\b.*\b(mov\w*|kick\w*)\b|"
    r'\bbaby\b.*\b(mov\w*|kick\w*)\b.*\b(less|slow\w*|stopp\w*|not)\b|'
    r'\b(less|fewer|reduced|no|decreased) (baby |f(o)?etal )?(movements?|kicks|kicking)\b',
  )) {
    return urgentAdvice(UrgentReason.babyMovement);
  }
  if (has(
    r"\bchest (pain|hurts|tight)|\b(can'?t|cannot|can not|trouble|difficulty|hard to|struggling to) breath|"
    r'\bcough(ing)? up blood\b',
  )) {
    return urgentAdvice(UrgentReason.breathingOrChest);
  }

  // "How do I get pregnant" is not someone who is pregnant.
  final aboutConceiving = has(
    r'\b(not|never been) pregnant\b|'
    r'\b(get|getting|become|becoming|to be|avoid|prevent|stop|chances? of|trying for) (a )?pregnan',
  );
  final pregnant =
      has(r'\bmiscarr') ||
      (!aboutConceiving &&
          has(r'\bpregnan|\bpositive (pregnancy )?test\b|\bweeks along\b'));
  final afterBirth = has(
    r'\bpost-?partum\b|\bpost-?natal|\bafter (the |giving |my )?birth\b|'
    r'\b(gave|given) birth\b|\bc-?section\b',
  );
  if (has(r'\bpre-?eclampsia\b|\bectopic\b') ||
      (pregnant &&
          has(
            r'\bble(e)?d|\bspotting\b|\bpain|\bcramp|\bhurts?\b|\bshoulder\b',
          )) ||
      ((pregnant || afterBirth) &&
          has(
            r'\bheadache|\bblurr|\bvision\b|\bflashing lights\b|\bfever\b|'
            r'\b(swelling|swollen)\b.*\b(face|hands?|leg)|\b(face|hands?|leg)\b.*\b(swelling|swollen)\b|'
            r'\bribs?\b|\bfaint|\bclots?\b|\bheavy bleeding\b|\bbleeding (heavily|a lot)\b',
          ))) {
    return urgentAdvice(UrgentReason.pregnancy);
  }

  if (has(r'\btoxic shock\b|\btss\b') ||
      (has(r'\btampons?\b|\bmenstrual (cup|disc)\b|\bdiaphragm\b') &&
          has(
            r'\bfever\b|\bhigh temperature\b|\brash\b|\bfaint|\bvomit|\bconfus',
          ))) {
    return urgentAdvice(UrgentReason.toxicShock);
  }
  if (has(
    r'\bthunderclap\b|\b(worst|sudden|suddenly|explosive)\b.*\bheadache|'
    r'\bheadache\b.*\b(sudden|suddenly|worst of my life)\b',
  )) {
    return urgentAdvice(UrgentReason.suddenHeadache);
  }
  if (has(
    r'\bsoak\w*\b.*\b(hour|pads?|tampons?)\b|'
    r'\b(pads?|tampons?)\b.*\b(every|each|per|an|a|one) (single )?hour\b|'
    r"\b(won'?t|will not|doesn'?t|can'?t|not) stop bleeding\b|\bh(a)?emorrhag|"
    r'\bbleed(ing)?\b.*\b(faint\w*|dizzy|light-?headed|passed out|pass out)\b|'
    r'\b(faint\w*|dizzy|light-?headed|passed out)\b.*\bbleed(ing)?\b',
  )) {
    return urgentAdvice(UrgentReason.heavyBleeding);
  }
  if (has(r'\bpassed out\b|\bfainted\b')) {
    return urgentAdvice(UrgentReason.breathingOrChest);
  }
  if (has(
    r'\b(unbearable|excruciating|agony|agonising|agonizing|10 ?/ ?10|10 out of 10)\b|'
    r'\b(severe|extreme|sudden|worst|sharp)\b.*\b(pelvic|stomach|tummy|belly|abdominal|period|one-?sided)? ?(pain|cramps)\b',
  )) {
    return urgentAdvice(UrgentReason.severePain);
  }
  return null;
}
