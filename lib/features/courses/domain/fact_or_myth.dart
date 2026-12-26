import '../../education/article_sources.dart';
import 'course_sources.dart';

/// A statement to call a fact or a myth, then a short, kind explanation.
///
/// No answer is stored and nothing is scored. [cyclic] cards are about
/// periods or the cycle, so they are not shown in pregnancy, after a birth or
/// after a loss.
class FactOrMyth {
  const FactOrMyth({
    required this.id,
    required this.statement,
    required this.fact,
    required this.why,
    required this.sources,
    this.cyclic = true,
  });

  /// Stable, for tests and keys.
  final String id;
  final String statement;
  final bool fact;
  final String why;
  final List<ArticleSource> sources;
  final bool cyclic;
}

const kFactsOrMyths = <FactOrMyth>[
  FactOrMyth(
    id: 'cycle-day-one',
    statement: 'A cycle is counted from the first day of bleeding.',
    fact: true,
    why:
        'Day 1 is the first day of a period, and the cycle runs to the day '
        'before the next one.',
    sources: [nhsFertilityCycle],
  ),
  FactOrMyth(
    id: 'cycle-28',
    statement: 'A healthy cycle is always 28 days.',
    fact: false,
    why:
        '28 days is only the average. Regular cycles from 21 to 35 days are '
        'normal.',
    sources: [nhsFertilityCycle],
  ),
  FactOrMyth(
    id: 'period-length',
    statement: 'Periods usually last between 2 and 7 days.',
    fact: true,
    why: 'Often about 5, and usually heaviest in the first 2 days.',
    sources: [nhsPeriods],
  ),
  FactOrMyth(
    id: 'blood-cup',
    statement: 'A period loses about a cup of blood.',
    fact: false,
    why:
        'It is usually about 20 to 90 ml, 1 to 5 tablespoons. Some people '
        'bleed more, and help is there if that is a problem.',
    sources: [nhsPeriods],
  ),
  FactOrMyth(
    id: 'tampon-lost',
    statement: 'A tampon can get lost inside you.',
    fact: false,
    why:
        'It cannot. The vagina holds it in place, and the string lets you '
        'take it out.',
    sources: [nhsPeriods],
  ),
  FactOrMyth(
    id: 'tampon-feel',
    statement: 'A tampon that is in properly should not be felt.',
    fact: true,
    why: 'If you can feel it or it hurts, it might not be in properly.',
    sources: [nhsPeriods],
  ),
  FactOrMyth(
    id: 'exercise-pain',
    statement: 'Gentle exercise can ease period pain.',
    fact: true,
    why:
        'Walking, swimming, yoga or cycling can help, and a review of studies '
        'found regular exercise may lower period pain.',
    sources: [nhsPeriodPain, cochraneExercise],
  ),
  FactOrMyth(
    id: 'pain-put-up',
    statement: 'Pain that stops your daily life is just part of periods.',
    fact: false,
    why: 'Pain like that is worth seeing a GP about. Treatment can help.',
    sources: [nhsPeriodPain],
  ),
  FactOrMyth(
    id: 'heat-cramps',
    statement: 'Warmth on your tummy can ease cramps.',
    fact: true,
    why:
        'A heat pad or a hot water bottle wrapped in a towel, or a warm bath, '
        'can help.',
    sources: [nhsPeriodPain],
  ),
  FactOrMyth(
    id: 'painkillers',
    statement: 'Ibuprofen can help with period pain.',
    fact: true,
    why:
        'Anti-inflammatory painkillers work well for many people. Read the '
        'leaflet and ask a pharmacist if you are unsure.',
    sources: [nhsPeriodPain, cochraneNsaids],
  ),
  FactOrMyth(
    id: 'everyone-pms',
    statement: 'Everyone who has periods gets PMS.',
    fact: false,
    why: 'Many people do at some point, but not everyone.',
    sources: [nhsPeriods, nhsPms],
  ),
  FactOrMyth(
    id: 'pms-eases',
    statement: 'PMS usually eases once a period starts.',
    fact: true,
    why:
        'Symptoms tend to improve when bleeding starts and fade a few days '
        'later.',
    sources: [nhsPeriods],
  ),
  FactOrMyth(
    id: 'diary-helps',
    statement: 'A symptom diary can help at a GP appointment.',
    fact: true,
    why:
        'Notes from at least 2 cycles show whether symptoms follow your '
        'periods.',
    sources: [nhsPms],
  ),
  FactOrMyth(
    id: 'severe-moods',
    statement: 'Very hard moods before a period just have to be lived with.',
    fact: false,
    why:
        'If they make work or relationships hard, it may be PMDD, and a GP '
        'can help.',
    sources: [nhsPms],
  ),
  FactOrMyth(
    id: 'heavy-hourly',
    statement: 'Changing a pad every 1 to 2 hours can mean heavy periods.',
    fact: true,
    why:
        'So can periods over 7 days, clots bigger than about 2.5 cm, or '
        'bleeding through to clothes.',
    sources: [nhsHeavyPeriods],
  ),
  FactOrMyth(
    id: 'heavy-wrong',
    statement: 'Heavy periods always mean something is wrong.',
    fact: false,
    why:
        'They can be normal for you. If they get in the way of life, '
        'treatment can help.',
    sources: [nhsHeavyPeriods],
  ),
  FactOrMyth(
    id: 'heavy-iron',
    statement: 'Heavy periods can lead to low iron.',
    fact: true,
    why:
        'They are one of the most common causes of iron deficiency anaemia. '
        'A GP can check with a blood test.',
    sources: [nhsIronAnaemia],
  ),
  FactOrMyth(
    id: 'iron-need',
    statement: 'Women aged 19 to 49 need more iron than men.',
    fact: true,
    why: 'About 14.8 mg a day, compared with 8.7 mg for men.',
    sources: [nhsIron],
  ),
  FactOrMyth(
    id: 'iron-foods',
    statement: 'Beans, nuts and dried apricots have iron in them.',
    fact: true,
    why: 'So do fortified cereals, red meat and dark leafy greens.',
    sources: [nhsIron, nhsIronAnaemia],
    cyclic: false,
  ),
  FactOrMyth(
    id: 'iron-meat-only',
    statement: 'Only red meat has useful iron.',
    fact: false,
    why:
        'Beans, chickpeas, nuts, dried fruit and fortified cereals are good '
        'sources too.',
    sources: [nhsIron],
    cyclic: false,
  ),
  FactOrMyth(
    id: 'iron-more',
    statement: 'More iron tablets are always better.',
    fact: false,
    why:
        'High doses can cause side effects. Take more than 17 mg a day only '
        'if a GP says so.',
    sources: [nhsIron],
    cyclic: false,
  ),
  FactOrMyth(
    id: 'tea-iron',
    statement: 'Lots of tea or coffee can make iron harder to absorb.',
    fact: true,
    why:
        'Large amounts of tea, coffee and milk get in the way of iron from '
        'food and tablets.',
    sources: [nhsIronAnaemia],
    cyclic: false,
  ),
  FactOrMyth(
    id: 'vitamin-c-store',
    statement: 'The body can store vitamin C for weeks.',
    fact: false,
    why:
        'It cannot store it, so it is needed every day. Fruit and vegetables '
        'have plenty.',
    sources: [nhsVitaminC],
    cyclic: false,
  ),
  FactOrMyth(
    id: 'seed-cycling',
    statement: 'Seed cycling is proven to balance hormones.',
    fact: false,
    why:
        'The studies so far are small and of moderate quality, so it is not '
        'proven.',
    sources: [paperSeedCycling],
  ),
  FactOrMyth(
    id: 'sleep-hours',
    statement: 'Most adults need around 7 to 9 hours of sleep.',
    fact: true,
    why: 'The exact amount differs from person to person.',
    sources: [nhsSleep, nhsInsomnia],
    cyclic: false,
  ),
  FactOrMyth(
    id: 'sleep-before-period',
    statement: 'Sleep can be harder just before a period.',
    fact: true,
    why:
        'Poor sleep is reported more often in the last days before a period '
        'and the first days of bleeding, though not by everyone.',
    sources: [paperSleep, nhsPms],
  ),
  FactOrMyth(
    id: 'nightcap',
    statement: 'A drink of alcohol before bed helps you sleep well.',
    fact: false,
    why:
        'Alcohol is a common cause of poor sleep. It is best avoided in the '
        '6 hours before bed.',
    sources: [nhsInsomnia],
    cyclic: false,
  ),
  FactOrMyth(
    id: 'sleep-in',
    statement: 'Sleeping in after a bad night helps you catch up.',
    fact: false,
    why: 'Keeping to your usual waking time helps sleep settle again.',
    sources: [nhsInsomnia],
    cyclic: false,
  ),
  FactOrMyth(
    id: 'screens',
    statement: 'Screens right before bed can keep you awake.',
    fact: true,
    why: 'Putting the phone down a little earlier can help.',
    sources: [nhsInsomnia],
    cyclic: false,
  ),
  FactOrMyth(
    id: 'stress-sleep',
    statement: 'Stress and worry are common reasons for poor sleep.',
    fact: true,
    why:
        'They are among the most common causes. Winding down for an hour '
        'before bed can help.',
    sources: [nhsInsomnia],
    cyclic: false,
  ),
  FactOrMyth(
    id: 'exercise-harm',
    statement: 'Exercise during a period is harmful.',
    fact: false,
    why: 'Gentle exercise is fine, and it can even ease cramps.',
    sources: [nhsPeriodPain],
  ),
  FactOrMyth(
    id: 'swim',
    statement: 'You can swim on your period.',
    fact: true,
    why:
        'Swimming is one of the gentle exercises that can help with period '
        'pain.',
    sources: [nhsPeriodPain],
  ),
  FactOrMyth(
    id: 'ovulation-timing',
    statement: 'Ovulation is usually 10 to 16 days before the next period.',
    fact: true,
    why: 'Which is why its date moves when cycles are longer or shorter.',
    sources: [nhsFertilityCycle],
  ),
  FactOrMyth(
    id: 'ovulation-day-14',
    statement: 'Everyone ovulates on day 14.',
    fact: false,
    why:
        'Day 14 only fits a regular 28 day cycle. It is earlier or later in '
        'others.',
    sources: [nhsFertilityCycle],
  ),
  FactOrMyth(
    id: 'discharge-changes',
    statement: 'Discharge changes through the cycle.',
    fact: true,
    why:
        'Around ovulation it often turns thin and stretchy, like raw egg '
        'white.',
    sources: [nhsFertilityCycle],
  ),
  FactOrMyth(
    id: 'between-periods',
    statement: 'Bleeding between periods is worth checking with a doctor.',
    fact: true,
    why: 'So is bleeding after sex. A doctor can find the cause.',
    sources: [nhsPeriods],
  ),
  FactOrMyth(
    id: 'endo-quick',
    statement: 'Endometriosis is quick to diagnose.',
    fact: false,
    why:
        'It can take a long time and several tests. Keep going back if '
        'symptoms do not improve.',
    sources: [nhsEndometriosis],
  ),
  FactOrMyth(
    id: 'pain-spread',
    statement: 'Period pain can spread to the back and thighs.',
    fact: true,
    why: 'Cramps often start in the tummy and spread out from there.',
    sources: [nhsPeriodPain],
  ),
  FactOrMyth(
    id: 'tss-common',
    statement: 'Toxic shock syndrome is common with tampons.',
    fact: false,
    why:
        'It is rare but serious. With a high temperature, a rash or feeling '
        'very unwell, take the tampon or cup out and get help at once.',
    sources: [nhsToxicShock],
  ),
  FactOrMyth(
    id: 'periods-change',
    statement: 'A change in your periods is worth asking about.',
    fact: true,
    why:
        'Periods that get longer, lighter or heavier are not always a '
        'problem, but a GP or clinic can check.',
    sources: [nhsPeriods],
  ),
];

/// Cards about ovulation, which first period mode leaves out. Bleeding between
/// periods stays: it says when to see a doctor.
const Set<String> kFactsNotInFirstPeriodMode = {
  'ovulation-timing',
  'ovulation-day-14',
  'discharge-changes',
};

/// The cards someone may be shown: all of them, or only those that are not
/// about the cycle in pregnancy, after a birth or after a loss.
List<FactOrMyth> factsFor({
  required bool cyclic,
  bool firstPeriods = false,
}) => [
  for (final card in kFactsOrMyths)
    if ((cyclic || !card.cyclic) &&
        (!firstPeriods || !kFactsNotInFirstPeriodMode.contains(card.id)))
      card,
];

/// Today's card: a new one each day, the same all day, round and round.
/// [dayNumber] counts calendar days, so it does not jump at a time change.
FactOrMyth? factOfTheDay(List<FactOrMyth> cards, int dayNumber) =>
    cards.isEmpty ? null : cards[dayNumber % cards.length];
