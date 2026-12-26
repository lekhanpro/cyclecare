// First periods, for someone who has not had one yet or had their first in
// the last two years. Gentle, plain and age-appropriate: nothing about
// fertility, sex or pregnancy.
//
// Our own words from, read December 2026:
//  NHS   Starting periods; Periods; Toxic shock syndrome.
//  ACOG  Your first period (patient FAQ); Committee Opinion 651, Menstruation
//        in girls and adolescents: using the menstrual cycle as a vital sign
//        (2015, reaffirmed).

import '../../tracking/domain/life_stage.dart';

/// Where someone is.
enum FirstPeriodStage {
  /// No period yet.
  notYet,

  /// The first one came, within the last two years.
  firstYears,
}

class FirstPeriodTopic {
  const FirstPeriodTopic({
    required this.id,
    required this.title,
    required this.symbol,
    required this.lines,
  });

  final String id;
  final String title;

  /// An AppSymbol name.
  final String symbol;
  final List<String> lines;
}

abstract final class FirstPeriodGuide {
  /// Recorded period starts before any estimate appears.
  static const int startsBeforeEstimates = firstPeriodStartsBeforeEstimates;

  /// How long "first years" lasts.
  static const int firstYearsMonths = 24;

  static const List<String> signs = [
    'Breasts start to grow, often 2 to 3 years before a first period.',
    'Hair grows under the arms and between the legs.',
    'A white or yellowish discharge in your pants, often a few months '
        'before.',
    'Most people start between 10 and 15. Anywhere from 8 to 16 is common.',
  ];

  static const List<String> pack = [
    'A pad or two, or period pants, in a small bag or pencil case.',
    'A spare pair of pants.',
    'A few wipes or tissues.',
    'A small bag to wrap a used pad in until you find a bin.',
  ];

  static const List<FirstPeriodTopic> products = [
    FirstPeriodTopic(
      id: 'pads',
      title: 'Pads',
      symbol: 'flow_light',
      lines: [
        'Pads stick inside your pants and soak up the blood. They are the '
            'easiest to start with.',
        'Peel off the backing, press the sticky side to the inside of your '
            'pants, and fold any wings around the sides.',
        'Change it every few hours, or sooner if it feels full.',
        'Wrap the used one in its wrapper or toilet paper and put it in a '
            'bin. Do not flush it.',
      ],
    ),
    FirstPeriodTopic(
      id: 'pants',
      title: 'Period pants',
      symbol: 'flow_medium',
      lines: [
        'They look like normal pants with a soft layer that holds blood.',
        'Wear them on their own on lighter days, or with a pad for extra '
            'cover at night.',
        'Rinse in cold water, then wash as the label says.',
      ],
    ),
    FirstPeriodTopic(
      id: 'tampons',
      title: 'Tampons',
      symbol: 'flow_heavy',
      lines: [
        'A tampon goes inside the vagina. You can use one from your first '
            'period if you want to. There is no rush.',
        'Use the lowest absorbency that works for you, and follow the leaflet '
            'in the box.',
        'Change it every 4 to 8 hours. Never leave one in longer than 8 '
            'hours.',
        'Toxic shock syndrome is rare but serious. If you feel suddenly very '
            'ill with a high temperature, a rash or being sick while using a '
            'tampon, take it out and get help at once.',
      ],
    ),
    FirstPeriodTopic(
      id: 'cups',
      title: 'Cups and discs',
      symbol: 'flow_very_heavy',
      lines: [
        'A soft cup sits inside the vagina and collects blood. It is emptied, '
            'rinsed and used again.',
        'Many people try one later, once they know their periods. Follow the '
            'instructions for your cup.',
        'Wash your hands before and after.',
      ],
    ),
  ];

  static const List<String> tellSomeone = [
    'You could say: "I think my period has started. Can you help me get '
        'some pads?"',
    'A parent, carer, older sibling, school nurse or a teacher you trust can '
        'help. They will have helped someone before.',
    'If saying it is hard, a message works too.',
    'Friends often find it a relief to talk. Everyone gets there in their '
        'own time.',
  ];

  static const List<String> varies = [
    'For the first couple of years, periods often come at uneven times. '
        'Anything from 21 to 45 days apart is common.',
    'A period usually lasts 2 to 7 days.',
    'Months can be skipped. This usually settles with time.',
    'So CycleCare does not guess dates until a few periods are recorded.',
  ];

  /// When to see a doctor or nurse (ACOG CO 651; NHS Periods).
  static const List<String> seeDoctor = [
    'No period by 15.',
    'No period 3 years after your breasts started to grow.',
    'Periods that come more often than every 21 days, or more than 45 days '
        'apart.',
    'Bleeding that lasts longer than 7 days.',
    'Needing to change a pad or tampon every 1 to 2 hours.',
    'Pain that stops you doing everyday things, even with pain relief.',
    'Periods stop for 3 months or more after they had settled.',
  ];

  static const String urgent =
      'Get help at once if you feel faint, are very pale, or the bleeding '
      'will not slow down.';

  static const List<(String, String)> sources = [
    (
      'Starting periods (NHS)',
      'https://www.nhs.uk/conditions/periods/starting-periods/',
    ),
    ('Periods (NHS)', 'https://www.nhs.uk/conditions/periods/'),
    (
      'Toxic shock syndrome (NHS)',
      'https://www.nhs.uk/conditions/toxic-shock-syndrome/',
    ),
    (
      'Your first period (ACOG)',
      'https://www.acog.org/womens-health/faqs/your-first-period',
    ),
    (
      'Menstruation in girls and adolescents (ACOG Committee Opinion 651)',
      'https://www.acog.org/clinical/clinical-guidance/committee-opinion/articles/2015/12/menstruation-in-girls-and-adolescents-using-the-menstrual-cycle-as-a-vital-sign',
    ),
  ];
}
