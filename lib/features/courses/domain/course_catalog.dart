import '../../../core/theme/app_tones.dart';
import '../../../widgets/art/paper_art.dart';
import 'course.dart';
import 'course_sources.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Six short courses. A day is two or three short pages and one small thing to
// do, read and done in about two minutes. Each day lists the sources its
// health statements rest on (course_sources.dart). No diets, no weight loss,
// no seed cycling, no contraception advice, no diagnosis.
// ─────────────────────────────────────────────────────────────────────────────

const understandCycle = Course(
  id: CourseId.understandCycle,
  title: 'Understand your cycle',
  summary: 'What a cycle is, what a period is, and what changes along the way.',
  scene: ArtScene.moonHills,
  tone: AppTone.peach,
  days: [
    CourseDay(
      title: 'Day 1 is the first day of bleeding',
      pages: [
        CoursePage(
          'A cycle runs from the first day of a period to the day before the '
          'next one starts.',
          symbol: 'cycle_basics',
        ),
        CoursePage(
          'About 28 days is average, and regular cycles anywhere from 21 to '
          '35 days are normal.',
          symbol: 'period_coming',
        ),
      ],
      activity:
          'Find the first day of your last period and check it is '
          'recorded.',
      sources: [nhsFertilityCycle, nhsPeriods],
    ),
    CourseDay(
      title: 'What a period is',
      pages: [
        CoursePage(
          'A period is blood and the lining of the womb leaving the body.',
          symbol: 'period',
        ),
        CoursePage(
          'It lasts 2 to 7 days, often about 5, and is usually heaviest in the '
          'first 2 days.',
          symbol: 'flow_medium',
        ),
        CoursePage(
          'Most people lose about 20 to 90 ml, 1 to 5 tablespoons. Some bleed '
          'more, and help is there if that is a problem.',
          symbol: 'flow_light',
        ),
      ],
      activity: 'Next period, notice which days feel heaviest.',
      sources: [nhsPeriods, nhsFertilityCycle],
    ),
    CourseDay(
      title: 'Hormones lead the way',
      pages: [
        CoursePage(
          'In the first part of the cycle, rising oestrogen helps an egg '
          'develop and the womb lining thicken.',
          symbol: 'phase_follicular',
        ),
        CoursePage(
          'After an egg is released, progesterone helps the lining get ready. '
          'If there is no pregnancy, both hormones fall and a period starts.',
          symbol: 'phase_luteal',
        ),
      ],
      activity:
          'Take a look at today on Home. Any phase there is an '
          'estimate, not a measurement.',
      sources: [nhsFertilityCycle],
    ),
    CourseDay(
      title: 'Ovulation',
      pages: [
        CoursePage(
          'Ovulation is when an ovary releases an egg. It usually happens 10 '
          'to 16 days before the next period.',
          symbol: 'phase_ovulation',
        ),
        CoursePage(
          'So it moves when a cycle is longer or shorter. Day 14 only fits a '
          'regular 28 day cycle.',
          scene: ArtScene.sunWindow,
        ),
        CoursePage(
          'Around ovulation, discharge often turns thin and stretchy, a bit '
          'like raw egg white.',
          symbol: 'discharge_egg_white',
        ),
      ],
      activity: 'Notice your discharge today. Just notice, nothing to judge.',
      sources: [nhsFertilityCycle, nhsPeriods],
    ),
    CourseDay(
      title: 'Periods can change',
      pages: [
        CoursePage(
          'Periods can change over time. They may last longer or get lighter.',
          scene: ArtScene.path,
        ),
        CoursePage(
          'A change is not always a problem, but it is worth asking a GP or a '
          'clinic about.',
          symbol: 'appointment',
        ),
      ],
      activity: 'Look back at your last few periods in the calendar.',
      sources: [nhsPeriods],
    ),
    CourseDay(
      title: 'When to get checked',
      pages: [
        CoursePage(
          'Bleeding between periods, after sex or after the menopause should '
          'be checked by a doctor.',
          symbol: 'bleeding',
        ),
        CoursePage(
          'So should 3 missed periods in a row when a pregnancy test is '
          'negative.',
          symbol: 'late_period',
        ),
      ],
      activity: 'Save your GP or clinic number where you can find it.',
      sources: [nhsPeriods],
    ),
  ],
);

const easierPeriods = Course(
  id: CourseId.easierPeriods,
  title: 'Easier periods',
  summary: 'Small, proven ways to ease cramps, and when pain needs a doctor.',
  scene: ArtScene.hotWaterBottle,
  tone: AppTone.clay,
  days: [
    CourseDay(
      title: 'Why it hurts',
      pages: [
        CoursePage(
          'Period pain comes from the womb tightening. It is common and often '
          'a normal part of the cycle.',
          symbol: 'cramps',
        ),
        CoursePage(
          'It usually starts around the first day and lasts up to 3 days. It '
          'can spread to the back and thighs.',
          symbol: 'back_pain',
        ),
      ],
      activity: 'Put a hot water bottle or heat pad where you can reach it.',
      sources: [nhsPeriodPain],
    ),
    CourseDay(
      title: 'Warmth',
      pages: [
        CoursePage(
          'A warm bath or shower can ease cramps.',
          scene: ArtScene.bath,
        ),
        CoursePage(
          'So can a heat pad or a hot water bottle wrapped in a towel, on your '
          'tummy.',
          symbol: 'heat_pad',
        ),
      ],
      activity: 'Find a soft towel to wrap your hot water bottle in.',
      sources: [nhsPeriodPain],
    ),
    CourseDay(
      title: 'Move gently',
      pages: [
        CoursePage(
          'Gentle exercise, like yoga, swimming, walking or cycling, can help.',
          symbol: 'walking',
        ),
        CoursePage(
          'A review of many studies found that regular exercise may lower '
          'period pain.',
          scene: ArtScene.catStretch,
        ),
      ],
      activity: 'Try the gentle movement in Relax, or a 10 minute walk.',
      sources: [nhsPeriodPain, cochraneExercise],
    ),
    CourseDay(
      title: 'Hands and habits',
      pages: [
        CoursePage(
          'Massaging your tummy and lower back can ease the ache.',
          scene: ArtScene.kneesToChest,
        ),
        CoursePage(
          'Cutting down on alcohol and not smoking may help too.',
          scene: ArtScene.waterGlass,
        ),
      ],
      activity: 'Rub slow circles on your lower tummy for one minute.',
      sources: [nhsPeriodPain],
    ),
    CourseDay(
      title: 'Painkillers',
      pages: [
        CoursePage(
          'Paracetamol or ibuprofen can ease period pain.',
          symbol: 'medicine',
        ),
        CoursePage(
          'Anti-inflammatory painkillers like ibuprofen work well for many '
          'people. Read the leaflet, and ask a pharmacist if you are not sure '
          'one suits you.',
          scene: ArtScene.notebook,
        ),
      ],
      activity:
          'Check you have a painkiller that suits you, and read its '
          'leaflet.',
      sources: [nhsPeriodPain, cochraneNsaids],
    ),
    CourseDay(
      title: 'When pain is not usual',
      pages: [
        CoursePage(
          'If pain is severe or worse than usual and painkillers have not '
          'helped, ask for an urgent GP appointment or call 111.',
          symbol: 'pain_severe',
        ),
        CoursePage(
          'See a GP if periods get more painful, heavier or irregular, or if '
          'pain stops you doing your usual things.',
          symbol: 'appointment',
        ),
      ],
      activity: 'Write down what helped you most last time.',
      sources: [nhsPeriodPain],
    ),
  ],
);

const sleepBeforePeriod = Course(
  id: CourseId.sleepBeforePeriod,
  title: 'Sleeping better before a period',
  summary:
      'Why nights can be harder before a period, and small things that '
      'help.',
  scene: ArtScene.moonHills,
  tone: AppTone.blue,
  days: [
    CourseDay(
      title: 'Why nights change',
      pages: [
        CoursePage(
          'Poor sleep is reported more often in the last few days before a '
          'period and the first days of bleeding. Not everyone notices it.',
          symbol: 'poor_sleep',
        ),
        CoursePage(
          'Trouble sleeping is also one of the common signs of PMS.',
          symbol: 'tired',
        ),
      ],
      activity: 'Tomorrow morning, log how you slept.',
      sources: [paperSleep, nhsPms],
    ),
    CourseDay(
      title: 'A steady rhythm',
      pages: [
        CoursePage(
          'Getting up at the same time every day helps your body settle into '
          'sleep.',
          scene: ArtScene.sunWindow,
        ),
        CoursePage(
          'Most adults need around 7 to 9 hours, but it differs from person '
          'to person.',
          symbol: 'restful_sleep',
        ),
      ],
      activity: 'Pick a wake-up time you could keep, weekends too.',
      sources: [nhsInsomnia, nhsSleep],
    ),
    CourseDay(
      title: 'Dark, quiet, comfortable',
      pages: [
        CoursePage(
          'Noise, a room that is too hot or cold, or an uncomfortable bed can '
          'keep you awake.',
          scene: ArtScene.blanket,
        ),
        CoursePage(
          'Curtains, an eye mask or ear plugs can help make the room dark and '
          'quiet.',
          scene: ArtScene.moonHills,
        ),
      ],
      activity:
          'Try a sound in Relax with the sleep timer, so it fades by '
          'itself.',
      sources: [nhsInsomnia],
    ),
    CourseDay(
      title: 'Winding down',
      pages: [
        CoursePage(
          'Give yourself an hour to relax before bed, with a bath or a book.',
          scene: ArtScene.book,
        ),
        CoursePage(
          'Tea, coffee and alcohol in the 6 hours before bed, or a big meal '
          'late at night, can make sleep harder.',
          scene: ArtScene.teaCup,
        ),
      ],
      activity: 'Choose the time of your last tea or coffee tomorrow.',
      sources: [nhsInsomnia],
    ),
    CourseDay(
      title: 'Screens, and when to ask',
      pages: [
        CoursePage(
          'Screens right before bed can keep you more awake.',
          symbol: 'insomnia',
        ),
        CoursePage(
          'If sleep has been hard for months, or it is hard to cope, see a GP.',
          symbol: 'appointment',
        ),
      ],
      activity: 'Put your phone face down a little earlier tonight.',
      sources: [nhsInsomnia, nhsSleep],
    ),
  ],
);

const eatingAndIron = Course(
  id: CourseId.eatingAndIron,
  title: 'Eating well and iron',
  summary: 'Why iron matters with periods, and easy places to find it.',
  scene: ArtScene.bowl,
  tone: AppTone.honey,
  days: [
    CourseDay(
      title: 'Why iron matters',
      pages: [
        CoursePage(
          'Iron helps make red blood cells, which carry oxygen around the '
          'body.',
          symbol: 'health',
        ),
        CoursePage(
          'Women aged 19 to 49 need about 14.8 mg a day, more than men. Most '
          'people can get it all from food.',
          symbol: 'nutrition',
        ),
      ],
      activity: 'Notice one food with iron in it today.',
      sources: [nhsIron],
    ),
    CourseDay(
      title: 'Where iron is',
      pages: [
        CoursePage(
          'Beans and chickpeas, nuts, dried apricots and fortified breakfast '
          'cereals all have iron.',
          scene: ArtScene.bowl,
        ),
        CoursePage(
          'So do red meat and dark green leafy vegetables like watercress and '
          'kale.',
          scene: ArtScene.leaves,
        ),
      ],
      activity: 'Add beans, lentils or nuts to one meal this week.',
      sources: [nhsIron, nhsIronAnaemia],
    ),
    CourseDay(
      title: 'Tea, coffee and timing',
      pages: [
        CoursePage(
          'Large amounts of tea, coffee, milk and dairy can make it harder to '
          'absorb iron.',
          scene: ArtScene.teaCup,
        ),
        CoursePage(
          'Vitamin C is in oranges, peppers, strawberries and broccoli. The '
          'body cannot store it, so it is needed every day.',
          scene: ArtScene.flower,
        ),
      ],
      activity: 'Notice when you usually have tea or coffee.',
      sources: [nhsIronAnaemia, nhsVitaminC],
    ),
    CourseDay(
      title: 'Heavy periods and iron',
      pages: [
        CoursePage(
          'Heavy periods are one of the most common causes of low iron, '
          'called iron deficiency anaemia.',
          symbol: 'flow_heavy',
        ),
        CoursePage(
          'Signs can include tiredness, feeling short of breath, a pounding '
          'heartbeat and paler skin. A GP can check with a blood test.',
          symbol: 'tired',
        ),
      ],
      activity:
          'If you often feel worn out around your period, note it in '
          'your log.',
      sources: [nhsIronAnaemia, nhsIron],
    ),
    CourseDay(
      title: 'Your plate, your way',
      pages: [
        CoursePage(
          'Varied meals give most people all the iron they need. At least 5 '
          'portions of fruit and vegetables a day is a good base.',
          scene: ArtScene.bowl,
        ),
        CoursePage(
          'More iron is not always better. Supplements above 17 mg a day can '
          'cause side effects, so take more only if a GP advises it. Keep them '
          'away from children.',
          symbol: 'medicine',
        ),
      ],
      activity:
          'Plan one meal you enjoy with beans, greens or fortified '
          'cereal.',
      sources: [nhsIron, nhsEatwell],
    ),
  ],
);

const moodsBeforePeriod = Course(
  id: CourseId.moodsBeforePeriod,
  title: 'Moods before a period',
  summary: 'What is common, what helps, and when to ask for more.',
  scene: ArtScene.teaCup,
  tone: AppTone.magenta,
  days: [
    CourseDay(
      title: 'You are not imagining it',
      pages: [
        CoursePage(
          'Mood swings, feeling irritable, low, anxious or tearful are common '
          'in the days before a period.',
          symbol: 'mood_swings',
        ),
        CoursePage(
          'They usually ease once the period starts. Not everyone gets them.',
          symbol: 'calm',
        ),
      ],
      activity: 'Name how you feel today in one word, and log it.',
      sources: [nhsPms, nhsPeriods],
    ),
    CourseDay(
      title: 'A diary shows the pattern',
      pages: [
        CoursePage(
          'Writing down how you feel for at least 2 cycles shows whether '
          'moods follow your periods.',
          symbol: 'journal',
        ),
        CoursePage(
          'It is also the most useful thing to bring to a GP.',
          scene: ArtScene.notebook,
        ),
      ],
      activity: 'Log your mood each day this week.',
      sources: [nhsPms],
    ),
    CourseDay(
      title: 'Move and rest',
      pages: [
        CoursePage(
          'Regular exercise and plenty of sleep can ease PMS.',
          symbol: 'walking',
        ),
        CoursePage('Yoga or meditation can help lower stress.', symbol: 'yoga'),
      ],
      activity: 'Try 3 minutes of slow breathing in Relax.',
      sources: [nhsPms],
    ),
    CourseDay(
      title: 'Small meals, small kindnesses',
      pages: [
        CoursePage(
          'Some people feel steadier eating smaller meals every 2 to 3 hours.',
          scene: ArtScene.bowl,
        ),
        CoursePage(
          'Painkillers like ibuprofen or paracetamol can help with the aches '
          'that wear you down.',
          symbol: 'medicine',
        ),
      ],
      activity: 'Plan one easy snack for the days before your next period.',
      sources: [nhsPms],
    ),
    CourseDay(
      title: 'Help that works',
      pages: [
        CoursePage(
          'If moods affect your daily life and changes have not helped, a GP '
          'can help.',
          symbol: 'appointment',
        ),
        CoursePage(
          'Options include talking therapy (CBT), hormonal medicine and '
          'antidepressants.',
          scene: ArtScene.sunWindow,
        ),
      ],
      activity: 'Tell someone you trust how the days before your period feel.',
      sources: [nhsPms],
    ),
    CourseDay(
      title: 'When it is more than PMS',
      pages: [
        CoursePage(
          'If symptoms make it hard to work, see people or keep relationships '
          'going, it may be PMDD. Talk to a GP.',
          symbol: 'emotional',
        ),
        CoursePage(
          'If you feel you cannot keep yourself safe, get help now: call 999 '
          'or go to A&E. In the UK, Samaritans listen on 116 123.',
          symbol: 'help_now',
        ),
      ],
      activity: 'Save the number you would call on a very hard day.',
      sources: [nhsPms, nhsUrgentMentalHealth],
    ),
  ],
);

const doctorAboutPain = Course(
  id: CourseId.doctorAboutPain,
  title: 'Getting ready to see a doctor about pain',
  summary: 'What to note, what to say, and what may happen next.',
  scene: ArtScene.notebook,
  tone: AppTone.teal,
  days: [
    CourseDay(
      title: 'Your pain is worth checking',
      pages: [
        CoursePage(
          'See a GP if period pain stops your usual activities, or periods '
          'become more painful, heavier or irregular.',
          symbol: 'pain_moderate',
        ),
        CoursePage(
          'If pain is severe or worse than usual and painkillers have not '
          'helped, ask for an urgent appointment or call 111.',
          symbol: 'help_now',
        ),
      ],
      activity: 'Note one thing pain stopped you doing lately.',
      sources: [nhsPeriodPain],
    ),
    CourseDay(
      title: 'Keep a pain diary',
      pages: [
        CoursePage(
          'Give your GP as much detail about your symptoms as you can.',
          symbol: 'pain_diary',
        ),
        CoursePage(
          'Note when pain starts, where it is, how strong it is and what '
          'helped.',
          scene: ArtScene.notebook,
        ),
      ],
      activity: 'Add today to the pain diary, even if there is no pain.',
      sources: [nhsEndometriosis],
    ),
    CourseDay(
      title: 'Other things to mention',
      pages: [
        CoursePage(
          'Mention pain during sex, or when peeing or pooing.',
          symbol: 'pelvic_discomfort',
        ),
        CoursePage(
          'Mention bleeding between periods, a swollen tummy, or losing weight '
          'without trying.',
          symbol: 'bloating',
        ),
      ],
      activity: 'Write down any of these that apply to you.',
      sources: [nhsPeriodPain],
    ),
    CourseDay(
      title: 'Heavy bleeding counts too',
      pages: [
        CoursePage(
          'Changing a pad or tampon every 1 to 2 hours, or needing two '
          'products at once, can mean heavy periods.',
          symbol: 'flow_very_heavy',
        ),
        CoursePage(
          'So can clots bigger than about 2.5 cm, periods longer than 7 days, '
          'or bleeding through to clothes.',
          symbol: 'flow_heavy',
        ),
      ],
      activity: 'Next period, count your changes on the heaviest day.',
      sources: [nhsHeavyPeriods],
    ),
    CourseDay(
      title: 'What may happen',
      pages: [
        CoursePage(
          'The GP will ask about your symptoms and may offer an examination, '
          'which can include an internal one, and blood tests.',
          symbol: 'appointment',
        ),
        CoursePage(
          'They may suggest a scan or a gynaecologist. Some conditions, like '
          'endometriosis, can take a long time to diagnose, so it is fine to '
          'go back.',
          scene: ArtScene.path,
        ),
      ],
      activity: 'Write your three most important questions.',
      sources: [nhsEndometriosis, nhsPeriodPain],
    ),
    CourseDay(
      title: 'Bring your records',
      pages: [
        CoursePage(
          'CycleCare can make a report from your own records to show your '
          'doctor.',
          symbol: 'report_for_doctor',
        ),
        CoursePage(
          'Treatment can help, and you can ask again if it does not.',
          scene: ArtScene.sunWindow,
        ),
      ],
      activity: 'Open the health report and see what it would show.',
      sources: [nhsEndometriosis, nhsPeriodPain],
    ),
  ],
);

/// Every course, in a neutral order.
const kCourses = <Course>[
  understandCycle,
  easierPeriods,
  sleepBeforePeriod,
  eatingAndIron,
  moodsBeforePeriod,
  doctorAboutPain,
];

Course courseOf(CourseId id) => kCourses.firstWhere((c) => c.id == id);
