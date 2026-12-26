import '../../../core/theme/app_tones.dart';
import '../../education/article_sources.dart';
import '../../health/domain/urgent_advice.dart';
import '../../pregnancy/domain/help_guidance.dart';
import '../../self_care/domain/comfort_tips.dart';

// "Good to know": five minutes on one subject, for a partner.
//
// Rules:
//  • Every subject is always listed, in this order. The list must never follow
//    what the other person shared or stopped sharing: a list that changes would
//    tell a partner about a pregnancy or a loss.
//  • One idea and one thing to do on each card.
//  • Written from the pages in [PartnerTopic.sources], opened on 26 December
//    2026. No clinician has read it yet; the PMDD, birth and loss cards should be
//    read by one before they are changed.
//  • Phone numbers never stand here. They come from `help_lines.dart`, by country.

const _nhsPms = ArticleSource(
  title: 'PMS (premenstrual syndrome)',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/conditions/pre-menstrual-syndrome/',
);
const _nhsPeriods = ArticleSource(
  title: 'Periods',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/conditions/periods/',
);
const _nhsInfertility = ArticleSource(
  title: 'Infertility',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/conditions/infertility/',
);
const _hfeaSupport = ArticleSource(
  title: 'Getting emotional support',
  publisher: 'HFEA',
  url:
      'https://www.hfea.gov.uk/treatments/explore-all-treatments/getting-emotional-support/',
);
const _nhsPartnersPregnancy = ArticleSource(
  title: 'Advice for partners',
  publisher: 'NHS Best Start in Life',
  url:
      'https://www.nhs.uk/best-start-in-life/pregnancy/advice-for-partners/',
);
const _nhsPartnersBirth = ArticleSource(
  title: 'Tips for your birthing partner',
  publisher: 'NHS Best Start in Life',
  url:
      'https://www.nhs.uk/best-start-in-life/pregnancy/preparing-for-labour-and-birth/tips-for-your-birthing-partner-or-partners/',
);
const _nhsPostnatalDepression = ArticleSource(
  title: 'Postnatal depression',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/mental-health/conditions/postnatal-depression/',
);
const _nhsPsychosis = ArticleSource(
  title: 'Postpartum psychosis',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/mental-health/conditions/post-partum-psychosis/',
);
const _nhsSexAfterBirth = ArticleSource(
  title: 'Sex and contraception after birth',
  publisher: 'NHS',
  url:
      'https://www.nhs.uk/baby/support-and-services/sex-and-contraception-after-birth/',
);
const _scotMiscarriage = ArticleSource(
  title: 'Miscarriage: dads and partners',
  publisher: 'Scottish Government and NHS Scotland',
  url:
      'https://www.gov.scot/publications/miscarriage-dads-partners/pages/1/',
  year: 2025,
);
const _nhsMiscarriage = ArticleSource(
  title: 'Miscarriage',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/conditions/miscarriage/',
);
const _nhsMenopause = ArticleSource(
  title: 'Symptoms of menopause and perimenopause',
  publisher: 'NHS',
  url:
      'https://www.nhs.uk/conditions/menopause-and-perimenopause/symptoms/',
);
const _nhsMenopauseHelp = ArticleSource(
  title: 'Things you can do',
  publisher: 'NHS',
  url:
      'https://www.nhs.uk/conditions/menopause-and-perimenopause/things-you-can-do/',
);
const _rethinkSuicide = ArticleSource(
  title: 'Suicidal thoughts: how to support someone',
  publisher: 'Rethink Mental Illness',
  url:
      'https://www.rethink.org/advice-and-information/carers-hub/getting-help-for-someone-in-crisis/suicidal-thoughts-how-to-support-someone-signs-help-and-support/',
);
const _nhsSuicide = ArticleSource(
  title: 'Help for suicidal thoughts',
  publisher: 'NHS',
  url:
      'https://www.nhs.uk/mental-health/feelings-symptoms-behaviours/behaviours/help-for-suicidal-thoughts/',
);
const _pmddReview = ArticleSource(
  title:
      'Prevalence, risk factors, and treatments for suicidality in people '
      'living with PMDD: a systematic review',
  publisher: 'Administration and Policy in Mental Health',
  year: 2026,
  url: 'https://doi.org/10.1007/s10488-026-01504-y',
  type: ArticleSourceType.research,
);
const _pmddPartners = ArticleSource(
  title:
      'Examining the impact of premenstrual dysphoric disorder on life and '
      'relationship quality',
  publisher: 'PLOS ONE',
  year: 2025,
  url: 'https://doi.org/10.1371/journal.pone.0322314',
  type: ArticleSourceType.research,
);
const _nhsWellbeing = ArticleSource(
  title: '5 steps to mental wellbeing',
  publisher: 'NHS',
  url:
      'https://www.nhs.uk/mental-health/self-help/guides-tools-and-activities/five-steps-to-mental-wellbeing/',
);
const _nhsAbuse = ArticleSource(
  title: 'Domestic violence and abuse',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/live-well/getting-help-for-domestic-violence/',
);

/// One idea, and one thing to do about it.
class TopicCard {
  const TopicCard({
    required this.symbol,
    required this.idea,
    required this.text,
    required this.action,
  });

  /// An AppSymbol name.
  final String symbol;
  final String idea;
  final String text;
  final String action;
}

/// When this subject needs help from somebody else, and which numbers lead.
class TopicHelp {
  const TopicHelp({
    required this.title,
    required this.lines,
    this.numbers = TopicNumbers.none,
    this.links = const [],
  });

  final String title;

  /// One idea per line, exactly as its source has it, in our words.
  final List<String> lines;
  final TopicNumbers numbers;

  /// Title, what is there, address.
  final List<(String, String, String)> links;
}

/// Which of the country's numbers stand on the card itself.
enum TopicNumbers {
  /// Only the button to all of them.
  none,

  /// The crisis line first, then the emergency number.
  crisis,

  /// The emergency number first, then the health line.
  emergency,
}

class PartnerTopic {
  const PartnerTopic({
    required this.id,
    required this.title,
    required this.symbol,
    required this.tone,
    required this.cards,
    required this.sources,
    this.help,
    this.articles = const [],
  });

  final String id;
  final String title;
  final String symbol;
  final AppTone tone;
  final List<TopicCard> cards;
  final TopicHelp? help;

  /// Longer reads from the library, by id.
  final List<String> articles;
  final List<ArticleSource> sources;
}

/// The app's own words for bad pain and heavy bleeding, so a partner reads what
/// the person themself would.
List<String> _advice(UrgentReason reason) => urgentAdvice(reason).body;

final List<PartnerTopic> partnerTopics = List.unmodifiable([
  PartnerTopic(
    id: 'cramps',
    title: 'Cramps',
    symbol: 'cramps',
    tone: AppTone.rose,
    cards: const [
      TopicCard(
        symbol: 'lower_belly_pain',
        idea: 'It is the womb tightening',
        text:
            'Period pain usually comes at the start of a period and lasts up '
            'to 3 days. It can spread to the back and thighs.',
        action: 'Ask where it hurts today.',
      ),
      TopicCard(
        symbol: 'comfort',
        idea: 'Warmth, a bath, a gentle rub',
        text:
            'The NHS lists a wrapped hot water bottle or heat pad, a warm '
            'bath, gentle exercise and a tummy or back massage. Different '
            'things work for different people.',
        action: 'Find out where the heat pad lives.',
      ),
      TopicCard(
        symbol: 'medicine',
        idea: 'Painkillers are ordinary',
        text:
            'Many people take one for period pain. A pharmacist can say which '
            'one suits them.',
        action: 'Keep the kind they normally take in the house.',
      ),
      TopicCard(
        symbol: 'appointment',
        idea: 'Pain can have a cause',
        text:
            'Endometriosis, adenomyosis and fibroids are some of them. Pain '
            'that stops somebody doing what they normally do is a reason to '
            'see a doctor.',
        action: 'Offer to come along to the appointment.',
      ),
    ],
    help: TopicHelp(
      title: 'When pain needs help',
      lines: _advice(UrgentReason.severePain),
      numbers: TopicNumbers.emergency,
    ),
    articles: const ['cramps', 'endometriosis'],
    sources: const [comfortSourceNhsPeriodPain],
  ),
  PartnerTopic(
    id: 'pms',
    title: 'PMS and PMDD',
    symbol: 'condition_pmdd',
    tone: AppTone.violet,
    cards: const [
      TopicCard(
        symbol: 'premenstrual_days',
        idea: 'It is real, and it varies',
        text:
            'Some people feel it in their mood, some in their body, some '
            'hardly at all. It can change from month to month.',
        action: 'Ask what it is like for them.',
      ),
      TopicCard(
        symbol: 'someone_to_listen',
        idea: 'Take what they say as meant',
        text:
            'Being before a period does not make a complaint less true. '
            'It still deserves an answer.',
        action: 'Answer what they said. Leave the calendar out of it.',
      ),
      TopicCard(
        symbol: 'care_other',
        idea: 'Plan on an easy day',
        text:
            'Three questions are enough. What helps? What makes it worse? '
            'What should I just do without asking?',
        action: 'Ask all three this week, and write the answers down.',
      ),
      TopicCard(
        symbol: 'condition_pmdd',
        idea: 'PMDD is more than PMS',
        text:
            'When symptoms make it difficult to work, see people or keep '
            'relationships going, it can be PMDD. It is a health condition, '
            'and there is treatment.',
        action:
            'Offer to help keep a diary for two cycles, and to go to the '
            'doctor with it.',
      ),
    ],
    help: const TopicHelp(
      title: 'If they talk about wanting to die',
      lines: [
        'People with PMDD have a higher risk of suicidal thoughts. Always take '
            'it seriously, whatever day of the cycle it is.',
        'Ask directly: “Are you thinking about suicide?” Asking does not '
            'usually make it more likely, and it can be a relief to talk.',
        'Do not leave them on their own if they may act on it.',
        'If their life is in danger, call emergency services now, or take them '
            'to an emergency department.',
        'You can call a crisis line yourself, for advice about somebody else.',
      ],
      numbers: TopicNumbers.crisis,
    ),
    articles: const ['pms-pmdd'],
    sources: const [_nhsPms, _pmddReview, _rethinkSuicide, _nhsSuicide],
  ),
  const PartnerTopic(
    id: 'first_days',
    title: 'The first days of a period',
    symbol: 'period',
    tone: AppTone.clay,
    cards: [
      TopicCard(
        symbol: 'flow_heavy',
        idea: 'The start is usually the heaviest',
        text:
            'A period lasts between 2 and 7 days. Bleeding tends to be '
            'heaviest in the first 2.',
        action: 'Ask if they would like those evenings kept free.',
      ),
      TopicCard(
        symbol: 'period_products',
        idea: 'Everybody has their own kit',
        text:
            'Pads, tampons, cups or period pants, in many sizes. The right one '
            'is the one they use.',
        action: 'Take a photo of the pack, and buy exactly that.',
      ),
      TopicCard(
        symbol: 'help_with_chores',
        idea: 'Leaks happen',
        text: 'Blood on a sheet or a chair is washing, and nothing more.',
        action: 'Change the sheets, and say nothing about it.',
      ),
      TopicCard(
        symbol: 'calm',
        idea: 'A date tells you nothing about today',
        text:
            'Some people are sore or tired. Others feel as they always do, and '
            'would like to be treated that way.',
        action: 'Ask “How is today?” and go by the answer.',
      ),
    ],
    articles: ['normal-period', 'period-products', 'cycle-phases'],
    sources: [_nhsPeriods, comfortSourceNhsPeriodPain],
  ),
  PartnerTopic(
    id: 'heavy',
    title: 'Heavy periods',
    symbol: 'condition_heavy_bleeding',
    tone: AppTone.magenta,
    cards: const [
      TopicCard(
        symbol: 'pad_full',
        idea: 'What counts as heavy',
        text:
            'Changing a pad or tampon every 1 to 2 hours, bleeding for more '
            'than 7 days, clots larger than about 2.5 cm, or missing work and '
            'plans because of it.',
        action: 'When they say it is a lot, believe them.',
      ),
      TopicCard(
        symbol: 'fatigue',
        idea: 'It wears people out',
        text:
            'Feeling tired or short of breath a lot can go with heavy '
            'periods. A blood test can check for low iron.',
        action: 'Take over one thing this week that needs energy.',
      ),
      TopicCard(
        symbol: 'shopping_bag',
        idea: 'Going out takes planning',
        text: 'Where is the toilet, is there a spare, what am I sitting on?',
        action: 'Keep a spare of what they use in your own bag or car.',
      ),
      TopicCard(
        symbol: 'appointment',
        idea: 'It can be treated',
        text:
            'There are medicines and other treatments, and sometimes a cause '
            'to find. It is worth a visit even after years of it.',
        action: 'Offer to book the appointment, or to come along.',
      ),
    ],
    help: TopicHelp(
      title: 'When bleeding needs help today',
      lines: _advice(UrgentReason.heavyBleeding),
      numbers: TopicNumbers.emergency,
    ),
    articles: const ['heavy-periods', 'iron-energy'],
    sources: const [comfortSourceNhsHeavyPeriods],
  ),
  const PartnerTopic(
    id: 'conceive',
    title: 'Trying to conceive',
    symbol: 'goal_conceive',
    tone: AppTone.honey,
    cards: [
      TopicCard(
        symbol: 'cycle_basics',
        idea: 'It often takes months',
        text:
            'More than 8 in 10 couples where the woman is under 40 conceive '
            'within a year of regular sex without contraception. Others wait '
            'longer, and that is nobody’s failure.',
        action: 'Plan one evening this week that has nothing to do with it.',
      ),
      TopicCard(
        symbol: 'partner',
        idea: 'It is about both of you',
        text:
            'Fertility problems can affect either partner. In about a quarter '
            'of cases no cause is found.',
        action: 'When tests start, book yours too.',
      ),
      TopicCard(
        symbol: 'not_that',
        idea: 'Leave out “just relax”',
        text:
            'The UK’s fertility regulator says there is no conclusive evidence '
            'that stress changes how fertility treatment turns out.',
        action: 'Say “This is hard, and I am here” instead.',
      ),
      TopicCard(
        symbol: 'pregnancy_test_not_taken',
        idea: 'Test days are hard to share',
        text: 'Some people want company for it. Some want to find out alone.',
        action: 'Ask how to be there: beside them, on the phone, or later.',
      ),
      TopicCard(
        symbol: 'appointment',
        idea: 'When to ask for help',
        text:
            'See a doctor after a year of trying. Go sooner from the age of '
            '36, or if either of you knows of a problem.',
        action: 'Go together, with your questions written down.',
      ),
    ],
    articles: ['fertile-window', 'pregnancy-tests'],
    sources: [_nhsInfertility, _hfeaSupport],
  ),
  PartnerTopic(
    id: 'pregnancy',
    title: 'Pregnancy',
    symbol: 'goal_pregnancy',
    tone: AppTone.peach,
    cards: const [
      TopicCard(
        symbol: 'alcohol',
        idea: 'Change your habits as well',
        text:
            'Second-hand smoke can harm them and the baby. Cutting down on '
            'alcohol and eating well is easier for two.',
        action: 'If you smoke, look for help with stopping this week.',
      ),
      TopicCard(
        symbol: 'course',
        idea: 'Learn it with them',
        text:
            'The more you know about labour and birth, the more help you can '
            'be. Classes are for you too.',
        action: 'Put the classes and appointments in your own calendar.',
      ),
      TopicCard(
        symbol: 'birth_plan',
        idea: 'Know the birth plan',
        text:
            'You may have to explain to a midwife or doctor what they want. '
            'Plans often change at the last minute, and that is all right.',
        action: 'Read it until you could say it for them.',
      ),
      TopicCard(
        symbol: 'breathing',
        idea: 'Breathe together',
        text:
            'In labour you can help them keep to a slow breath, bring drinks '
            'and snacks, and give them something to lean on. Do not mind being '
            'told to stop talking.',
        action: 'Practise five slow breaths together tonight.',
      ),
      TopicCard(
        symbol: 'hospital_bag',
        idea: 'Take a whole job',
        text: 'The paperwork, the route, the bag. Each has a lot of thinking in it.',
        action: 'Pick one and finish it without being reminded.',
      ),
    ],
    help: TopicHelp(
      title: 'When to call at once',
      lines: _advice(UrgentReason.pregnancy),
      numbers: TopicNumbers.emergency,
    ),
    articles: const ['pregnancy-week-guide', 'early-pregnancy'],
    sources: const [
      _nhsPartnersPregnancy,
      _nhsPartnersBirth,
      _nhsMiscarriage,
    ],
  ),
  const PartnerTopic(
    id: 'after_birth',
    title: 'After a birth',
    symbol: 'goal_postpartum',
    tone: AppTone.teal,
    cards: [
      TopicCard(
        symbol: 'interrupted_sleep',
        idea: 'Sleep comes first',
        text: 'Broken nights are easier when both of you know who gets up.',
        action: 'Agree it before the evening ends, not at 3 in the morning.',
      ),
      TopicCard(
        symbol: 'bottle_feeding',
        idea: 'Feeding is work',
        text:
            'With breastfeeding, water and snacks in reach help. With a '
            'bottle, you can do some feeds, the washing and the making up.',
        action: 'Take a feed, a nappy, and the thinking that goes with them.',
      ),
      TopicCard(
        symbol: 'partner',
        idea: 'There is no date for sex',
        text:
            'The NHS says there are no rules about when to start again. It may '
            'be some time before they want to, and you can be close in other '
            'ways.',
        action: 'Do not ask when. Say there is no hurry.',
      ),
      TopicCard(
        symbol: 'sad',
        idea: 'Low mood can be more than tiredness',
        text:
            'Feeling down for a few days after a birth is very common. If it '
            'goes on past 2 weeks, gets worse or makes it hard to cope, it '
            'needs help. Partners can get depression too.',
        action:
            'Say what you have noticed, and offer to call the midwife, health '
            'visitor or doctor together.',
      ),
    ],
    help: TopicHelp(
      title: 'Postpartum psychosis is an emergency',
      lines: [
        'It is rare and usually starts suddenly, within 2 weeks of the birth. '
            'Rarely it starts later.',
        'They may see or hear things that are not there, believe things that '
            'are unlikely to be true, feel very high or overactive, or be very '
            'confused.',
        'They may not realise they are ill, so you may be the one who has to '
            'act.',
        'See a doctor at once and ask for an urgent assessment the same day.',
        'If anybody may be in danger, call emergency services or go to an '
            'emergency department now.',
      ],
      numbers: TopicNumbers.emergency,
    ),
    articles: ['after-birth'],
    sources: [
      _nhsPartnersPregnancy,
      _nhsSexAfterBirth,
      _nhsPostnatalDepression,
      _nhsPsychosis,
    ],
  ),
  PartnerTopic(
    id: 'loss',
    title: 'Losing a pregnancy',
    symbol: 'care_other',
    tone: AppTone.blue,
    cards: const [
      TopicCard(
        symbol: 'someone_to_listen',
        idea: 'You do not need the right words',
        text:
            '“I am sorry, and I am here” is enough. Leave out “at least”, '
            '“next time” and reasons.',
        action: 'Say it once. Then listen.',
      ),
      TopicCard(
        symbol: 'a_message',
        idea: 'Do not avoid the subject',
        text:
            'It is tempting to say nothing. It can help to talk, and to let '
            'them grieve in their own way.',
        action: 'Ask “Do you want to talk about it today?” Both answers are fine.',
      ),
      TopicCard(
        symbol: 'help_with_chores',
        idea: 'Take the practical things',
        text:
            'Large pads and painkillers in the house, meals, and going along '
            'to appointments.',
        action: 'Ask who to tell, and how, before you tell anybody.',
      ),
      TopicCard(
        symbol: 'some_space',
        idea: 'There is no timetable',
        text:
            'You may feel it at different times and in different ways. The '
            'first period afterwards and certain dates can be hard.',
        action: 'Ask if they would like to mark a date, or let it pass.',
      ),
      TopicCard(
        symbol: 'self_care',
        idea: 'It happened to you too',
        text:
            'People may ask about your partner and forget to ask about you. '
            'Miscarriages rarely happen because of something either of you '
            'did.',
        action: 'Choose one person you can talk to this week.',
      ),
    ],
    help: TopicHelp(
      title: 'When to get help',
      lines: const [
        'Soaking a pad in an hour, severe belly pain, fainting, or a '
            'temperature of 38 °C (100.4 °F) or higher: get medical help now. '
            'Say “They were pregnant recently” and the date.',
        'If either of you has thoughts of harming yourself, tell somebody now. '
            'A crisis line can talk with you right away.',
        'A doctor or the hospital can tell you about counselling. It is there '
            'for partners too.',
      ],
      numbers: TopicNumbers.crisis,
      links: [
        for (final link in EndedPregnancyCopy.support)
          if (link.$3.contains('miscarriage') ||
              link.$3 == HelpGuidance.helplineUrl)
            link,
      ],
    ),
    sources: const [_scotMiscarriage, _nhsMiscarriage],
  ),
  const PartnerTopic(
    id: 'menopause',
    title: 'Menopause',
    symbol: 'goal_perimenopause',
    tone: AppTone.sage,
    cards: [
      TopicCard(
        symbol: 'cycle_varies',
        idea: 'It takes years, and differs',
        text:
            'Symptoms usually last 7 to 9 years, sometimes longer, and change '
            'along the way. Some people have hardly any.',
        action: 'Ask what has changed for them lately.',
      ),
      TopicCard(
        symbol: 'hot_flashes',
        idea: 'Heat at night',
        text:
            'A flush can last several minutes and wake them. A cool bedroom, '
            'a fan and a cold drink can help.',
        action: 'Get separate covers. It is about the heat, not about you.',
      ),
      TopicCard(
        symbol: 'brain_fog',
        idea: 'Mood, sleep and memory',
        text:
            'Low mood, anxiety and trouble remembering can be part of it, and '
            'bad sleep makes them worse.',
        action: 'Take it as meant, and ask “What would help tonight?”',
      ),
      TopicCard(
        symbol: 'walking',
        idea: 'Moving helps, and so does company',
        text:
            'Exercise that carries your own weight, such as walking or '
            'dancing, helps to protect bones.',
        action: 'Join in once this week.',
      ),
      TopicCard(
        symbol: 'appointment',
        idea: 'There is treatment',
        text:
            'A doctor can go through the options. Any bleeding after 12 months '
            'without a period needs a check, even once, even a little.',
        action: 'Offer to come along.',
      ),
    ],
    articles: ['perimenopause', 'menopause-hrt'],
    sources: [_nhsMenopause, _nhsMenopauseHelp],
  ),
  const PartnerTopic(
    id: 'yourself',
    title: 'Looking after yourself',
    symbol: 'self_care',
    tone: AppTone.neutral,
    cards: [
      TopicCard(
        symbol: 'energy_low',
        idea: 'Supporting somebody takes energy',
        text:
            'In one study, partners of people with PMDD also rated their own '
            'quality of life lower. It is not a weakness to notice that.',
        action: 'Name one thing that fills you up. Do it this week.',
      ),
      TopicCard(
        symbol: 'phone_call',
        idea: 'Have somebody of your own',
        text:
            'Good relationships outside this one help you to keep going. You '
            'can say how you are without telling what is private to your '
            'partner.',
        action: 'Call one friend, about you.',
      ),
      TopicCard(
        symbol: 'health',
        idea: 'You are not the doctor',
        text:
            'You can offer, listen and go along. You cannot fix a body, and '
            'nobody asked you to.',
        action: 'Try “I do not know. Shall we ask?”',
      ),
      TopicCard(
        symbol: 'assertive',
        idea: 'Kind, and clear',
        text:
            'You can care about somebody and still say what is not all right.',
        action:
            'Say what happened, how it felt, and one thing you would like.',
      ),
    ],
    help: TopicHelp(
      title: 'If you feel afraid of your partner',
      lines: [
        'Being threatened, hurt, watched or controlled is abuse. It can happen '
            'to anybody, and it is never a symptom.',
        'You do not have to wait for an emergency to get help. Telling '
            'somebody, such as a doctor, is a start.',
        'If you are in danger, call emergency services.',
      ],
      numbers: TopicNumbers.emergency,
    ),
    sources: [_nhsWellbeing, _pmddPartners, _nhsAbuse],
  ),
]);

/// How long a subject takes to read, in minutes. Shown on its card.
int partnerTopicMinutes(PartnerTopic topic) {
  var words = 0;
  for (final card in topic.cards) {
    words += '${card.idea} ${card.text} ${card.action}'.split(' ').length;
  }
  for (final line in topic.help?.lines ?? const <String>[]) {
    words += line.split(' ').length;
  }
  // Slow reading, with a pause for each picture.
  return (words / 130 + topic.cards.length * 0.25).ceil().clamp(2, 5);
}
