import 'package:flutter/widgets.dart' show IconData;

import '../../../core/theme/app_icons.dart';

/// Optional sections of the cycle report a condition makes worth including.
enum ReportFocus { bleeding, pain, relief, symptoms, premenstrual, moods }

/// A condition, what it usually looks like, and what logging can add.
///
/// Choosing one never says someone has it. It changes what the app suggests.
class ConditionPack {
  const ConditionPack({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.icon,
    required this.summary,
    required this.signs,
    required this.seeSomeone,
    required this.tracking,
    required this.articleIds,
    this.logFields = const [],
    this.symptoms = const [],
    this.reminders = const [],
    this.report = const {},
  });

  /// Stored in the person's choices. Never rename one: 'pcos' stays 'pcos'.
  final String id;
  final String name;
  final String subtitle;
  final IconData icon;
  final String summary;
  final List<String> signs;
  final String seeSomeone;
  final String tracking;

  /// Library articles, most useful first. Their sources back this text.
  final List<String> articleIds;

  /// Logging catalogue field ids worth keeping in view.
  final List<String> logFields;

  /// Catalogue symptom labels worth offering first.
  final List<String> symptoms;

  /// Suggested reminders, in words. The person decides.
  final List<String> reminders;
  final Set<ReportFocus> report;
}

const List<ConditionPack> conditionPacks = [
  ConditionPack(
    id: 'pcos',
    name: 'PMOS (formerly PCOS)',
    subtitle: 'Polyendocrine metabolic ovarian syndrome',
    icon: AppIcons.cycle,
    summary:
        'A common hormone condition. It was called polycystic ovary syndrome '
        'until 2026. Existing diagnoses have not changed.',
    signs: [
      'Long gaps between periods, or periods you cannot predict',
      'Acne or oily skin that lasts beyond the teenage years',
      'More hair on the face, chest or tummy, or thinning hair on the scalp',
      'Weight gain, or finding it hard to lose weight',
      'Difficulty getting pregnant',
    ],
    seeSomeone:
        'Book an appointment if cycles are often longer than 35 days, or you '
        'have fewer than eight periods a year. Irregular cycles are common in '
        'the first years after a first period. If you are trying to get '
        'pregnant, ask after a year, or sooner if you are 35 or over or your '
        'periods are already irregular.',
    tracking:
        'A year of start dates shows how long your gaps really are, and '
        'whether a treatment is changing them.',
    articleIds: ['pcos', 'irregular-periods', 'missed-periods'],
    logFields: ['flow', 'symptomsSkin', 'weightKg', 'mood', 'medicineTaken'],
    symptoms: ['Acne', 'Oily skin', 'Hair changes', 'Weight gain'],
    reminders: ['A daily log reminder', 'A medicine reminder, if you take one'],
    report: {ReportFocus.symptoms},
  ),
  ConditionPack(
    id: 'endometriosis',
    name: 'Endometriosis',
    subtitle: 'Cells like the womb lining growing elsewhere',
    icon: AppIcons.pain,
    summary:
        'Cells similar to the lining of the womb grow in other places, most '
        'often around the ovaries, tubes and pelvis. How bad the pain is does '
        'not show how much there is.',
    signs: [
      'Period pain that stops you doing ordinary things',
      'Pain in the lower tummy or back at other times',
      'Pain during or after sex',
      'Pain when pooing or peeing, often worse around a period',
      'Heavy periods',
      'Extreme tiredness',
    ],
    seeSomeone:
        'See a doctor if pain keeps you off work or school, needs more relief '
        'than it used to, or comes with bowel or bladder symptoms. You can be '
        'a teenager and still have endometriosis. A normal scan does not rule '
        'it out.',
    tracking:
        'Diagnosis often takes a long time, partly because symptoms overlap '
        'with other conditions. A dated record of pain, and what it stopped '
        'you doing, can help the conversation.',
    articleIds: ['endometriosis', 'cramps', 'adenomyosis'],
    logFields: [
      'painLevel',
      'painLocation',
      'painInterference',
      'flow',
      'symptomsDigestion',
      'medicineTaken',
    ],
    symptoms: ['Pelvic discomfort', 'Bloating', 'Fatigue', 'Back pain'],
    reminders: ['An evening reminder to log pain while you remember it'],
    report: {ReportFocus.pain, ReportFocus.relief, ReportFocus.bleeding},
  ),
  ConditionPack(
    id: 'pmdd',
    name: 'PMDD',
    subtitle: 'Premenstrual dysphoric disorder',
    icon: AppIcons.moodIrritable,
    summary:
        'A severe premenstrual condition. What sets it apart is timing: '
        'symptoms come in the week or two before a period and ease soon after '
        'it starts.',
    signs: [
      'Marked irritability, anger or conflict with people close to you',
      'Feeling hopeless, very self-critical or out of control',
      'Anxiety or tension',
      'Losing interest in things you enjoy',
      'Sleeping much more or less',
      'Feeling clearly better within a few days of bleeding',
    ],
    seeSomeone:
        'Speak to a doctor if the days before a period make it hard to work, '
        'study or be with people. If you have thoughts of harming yourself, '
        'get help now rather than collecting more notes.',
    tracking:
        'Assessment usually asks for daily severity ratings over two cycles. '
        'Mood notes are a helpful start but are not those ratings. The '
        'premenstrual check-in takes about 30 seconds a day.',
    articleIds: ['pms-pmdd', 'stress-late', 'sleep-cycle'],
    logFields: ['mood', 'sleepHours', 'sleepQuality', 'energy'],
    symptoms: ['Sleep changes', 'Fatigue', 'Cravings', 'Tender breasts'],
    reminders: ['A daily reminder for the premenstrual check-in'],
    report: {ReportFocus.premenstrual, ReportFocus.moods},
  ),
  ConditionPack(
    id: 'perimenopause',
    name: 'Perimenopause',
    subtitle: 'The years before menopause',
    icon: AppIcons.goalPerimenopause,
    summary:
        'Hormone levels change in the years before periods stop. It usually '
        'starts between 45 and 55 and can start earlier. Menopause is 12 '
        'months without a period.',
    signs: [
      'Periods coming more or less often, or skipping',
      'Bleeding that is heavier or lighter than your usual',
      'Hot flushes or night sweats',
      'Poor sleep, brain fog or mood changes',
      'Vaginal dryness',
      'Joint pain',
    ],
    seeSomeone:
        'See a doctor about any bleeding after 12 months without a period, '
        'bleeding after sex or between periods, or bleeding that is getting '
        'heavier. If you are under 45 and think this is starting, ask for a '
        'check.',
    tracking:
        'Changes in cycle length only show over many months. Your start dates '
        'show the shape of the change.',
    articleIds: ['perimenopause', 'menopause-hrt', 'sleep-cycle'],
    logFields: ['flow', 'symptomsRest', 'sleepHours', 'mood', 'medicineTaken'],
    symptoms: ['Hot flashes', 'Night sweats', 'Brain fog', 'Vaginal dryness'],
    reminders: ['A daily log reminder', 'A medicine reminder, if you use HRT'],
    report: {ReportFocus.symptoms, ReportFocus.bleeding},
  ),
  ConditionPack(
    id: 'thyroid',
    name: 'Thyroid condition',
    subtitle: 'Underactive or overactive thyroid',
    icon: AppIcons.speed,
    summary:
        'The thyroid is a small gland in the neck. When it makes too much or '
        'too little hormone, periods can become irregular, heavy or stop.',
    signs: [
      'Irregular, heavy or missing periods',
      'Feeling very tired',
      'Feeling much colder or warmer than people around you',
      'Weight change without a clear reason',
      'Dry skin or hair changes',
    ],
    seeSomeone:
        'Periods that change along with tiredness, weight or skin changes are '
        'worth an appointment. A blood test can check the thyroid.',
    tracking:
        'Start dates before and after a change in treatment show whether your '
        'periods settle.',
    articleIds: ['thyroid-cycle', 'irregular-periods', 'iron-energy'],
    logFields: ['flow', 'weightKg', 'energy', 'symptomsRest', 'medicineTaken'],
    symptoms: ['Fatigue', 'Weight gain', 'Dry skin', 'Hair changes'],
    reminders: ['A medicine reminder, if you take one'],
    report: {ReportFocus.symptoms, ReportFocus.bleeding},
  ),
  ConditionPack(
    id: 'heavy_bleeding',
    name: 'Heavy bleeding',
    subtitle: 'Periods that get in the way of life',
    icon: AppIcons.waves,
    summary:
        'Bleeding is heavy when it affects your life, not when it passes a '
        'number. Fibroids, adenomyosis, bleeding disorders and some medicines '
        'can cause it. Often there is no single cause.',
    signs: [
      'Changing a pad or tampon every 1 to 2 hours',
      'Clots larger than about 2.5 cm',
      'Bleeding through to clothes or bedding',
      'Periods longer than 7 days',
      'Planning your days around bleeding',
      'Feeling tired or short of breath a lot',
    ],
    seeSomeone:
        'Book an appointment if bleeding affects your life. Ask about a blood '
        'count and ferritin, which show whether iron is low. Get help today '
        'if you soak through a pad or tampon every hour for more than 2 hours '
        'in a row.',
    tracking:
        'How often you change, clots, leaks and what you missed say more than '
        '"heavy". Add them as bleeding detail on any day.',
    articleIds: ['heavy-periods', 'iron-energy', 'fibroids'],
    logFields: ['flow', 'energy', 'symptomsBody', 'medicineTaken'],
    symptoms: ['Fatigue', 'Dizziness', 'Low energy'],
    reminders: ['A daily log reminder during your period'],
    report: {ReportFocus.bleeding},
  ),
  ConditionPack(
    id: 'amenorrhea',
    name: 'Absent periods',
    subtitle: 'Also called amenorrhoea',
    icon: AppIcons.calendarOff,
    summary:
        'Periods that have not started, or have stopped. Pregnancy, '
        'breastfeeding and some contraception are expected reasons. Otherwise '
        'the cause is worth finding.',
    signs: [
      'Three missed periods in a row',
      'No first period by age 15',
      'A recent large change in training, eating or weight',
      'Lasting stress or illness',
    ],
    seeSomeone:
        'See a doctor after three missed periods with a negative pregnancy '
        'test. Go sooner with milky breast discharge, new headaches or a '
        'change in your sight.',
    tracking:
        'The date of your last period is the first thing you will be asked.',
    articleIds: ['missed-periods', 'movement-cycle', 'pregnancy-tests'],
    logFields: ['flow', 'weightKg', 'exerciseMinutes', 'mood'],
    symptoms: ['Headache', 'Weight gain', 'Hot flashes'],
    reminders: ['A daily log reminder'],
    report: {ReportFocus.symptoms},
  ),
];

/// The combined suggestions of the chosen packs, in pack order.
class ConditionSuggestions {
  const ConditionSuggestions(this.packs);

  factory ConditionSuggestions.of(Iterable<String> ids) =>
      ConditionSuggestions([
        for (final pack in conditionPacks)
          if (ids.contains(pack.id)) pack,
      ]);

  final List<ConditionPack> packs;

  bool get isEmpty => packs.isEmpty;

  Set<String> get logFields => {for (final p in packs) ...p.logFields};
  Set<String> get symptoms => {for (final p in packs) ...p.symptoms};
  Set<String> get reminders => {for (final p in packs) ...p.reminders};
  Set<String> get articleIds => {for (final p in packs) ...p.articleIds};
  Set<ReportFocus> get report => {for (final p in packs) ...p.report};

  /// Offer the bleeding detail sheet beside flow.
  bool get bleedingDetail => report.contains(ReportFocus.bleeding);

  /// Offer the premenstrual check-in.
  bool get premenstrualCheckIn => report.contains(ReportFocus.premenstrual);
}
