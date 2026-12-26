// Week by week checklist and questions, for the antenatal schedule the person
// chooses. Our own plain words. Timing differs by clinic, so every line is a
// prompt to ask, never an instruction or a diagnosis.
//
// Ids are stored when a line is ticked: never rename or reuse one.
//
// Sources, read December 2026:
//  UK     NHS, Your antenatal appointments; Vaccinations in pregnancy.
//  India  MoHFW, Guidelines for antenatal care and skilled attendance at birth
//         (four visits); Pradhan Mantri Surakshit Matritva Abhiyan (PMSMA);
//         Anemia Mukt Bharat; MoHFW gestational diabetes guidelines 2018.
//  US     ACOG patient FAQs: routine tests during pregnancy, group B strep
//         and pregnancy, vaccines during pregnancy; AAFP 2023 prenatal care.

/// Whose schedule the checklist follows. Chosen by the person, never guessed.
enum AntenatalRegion {
  uk('UK', 'NHS'),
  india('India', 'MoHFW'),
  us('US', 'ACOG');

  const AntenatalRegion(this.label, this.body);
  final String label;

  /// Who the schedule comes from.
  final String body;

  static AntenatalRegion? fromName(Object? name) =>
      values.where((v) => v.name == name).firstOrNull;
}

/// One thing to do or ask about. Ticking it is the person's own record.
class AntenatalItem {
  const AntenatalItem(this.id, this.text, {this.detail});

  final String id;
  final String text;
  final String? detail;
}

/// One appointment or stretch of weeks.
class AntenatalContact {
  const AntenatalContact({
    required this.id,
    required this.fromWeek,
    required this.toWeek,
    required this.title,
    this.who,
    this.items = const [],
    this.questions = const [],
  });

  final String id;

  /// Completed weeks, inclusive.
  final int fromWeek, toWeek;
  final String title;

  /// "First pregnancy only" and the like, when it does not apply to everyone.
  final String? who;
  final List<AntenatalItem> items;
  final List<String> questions;

  String get weeksLabel =>
      fromWeek == toWeek ? '$fromWeek weeks' : '$fromWeek to $toWeek weeks';

  bool contains(int week) => week >= fromWeek && week <= toWeek;
}

class AntenatalSchedule {
  const AntenatalSchedule({
    required this.region,
    required this.intro,
    required this.contacts,
    required this.sources,
  });

  final AntenatalRegion region;
  final String intro;
  final List<AntenatalContact> contacts;
  final List<(String, String)> sources;

  /// The contact for [week], or the next one ahead. Null after the last.
  AntenatalContact? nowOrNext(int week) {
    for (final c in contacts) {
      if (c.contains(week) || c.fromWeek > week) return c;
    }
    return null;
  }

  /// Contacts whose weeks have all passed.
  List<AntenatalContact> before(int week) => [
    for (final c in contacts)
      if (c.toWeek < week) c,
  ];

  List<AntenatalItem> get allItems => [for (final c in contacts) ...c.items];

  static AntenatalSchedule of(AntenatalRegion region) => switch (region) {
    AntenatalRegion.uk => uk,
    AntenatalRegion.india => india,
    AntenatalRegion.us => us,
  };

  static const AntenatalSchedule uk = AntenatalSchedule(
    region: AntenatalRegion.uk,
    intro:
        'The NHS offers at least 10 appointments in a first pregnancy and at '
        'least 7 after that. Your midwife may plan more.',
    contacts: [
      AntenatalContact(
        id: 'uk.booking',
        fromWeek: 8,
        toWeek: 12,
        title: 'Booking appointment',
        items: [
          AntenatalItem(
            'uk.booking.notes',
            'Get your maternity notes',
            detail: 'Bring them to every appointment.',
          ),
          AntenatalItem(
            'uk.booking.bloods',
            'Blood tests, blood pressure and a urine test',
          ),
          AntenatalItem(
            'uk.booking.history',
            'Talk about your health and any earlier pregnancies',
          ),
        ],
        questions: [
          'Which screening tests are offered, and what do they look for?',
          'How do I reach the maternity unit at night?',
          'Is there anything in my history you want to watch?',
        ],
      ),
      AntenatalContact(
        id: 'uk.dating',
        fromWeek: 11,
        toWeek: 14,
        title: 'Dating scan',
        items: [
          AntenatalItem(
            'uk.dating.scan',
            'Dating scan',
            detail: 'Checks the due date and how many babies there are.',
          ),
          AntenatalItem(
            'uk.dating.screening',
            'Decide about screening for Down’s, Edwards’ and Patau’s',
            detail: 'Screening is your choice.',
          ),
        ],
        questions: ['When and how will I hear the screening results?'],
      ),
      AntenatalContact(
        id: 'uk.16',
        fromWeek: 16,
        toWeek: 16,
        title: 'Results and the next scan',
        items: [
          AntenatalItem('uk.16.results', 'Go through your screening results'),
          AntenatalItem(
            'uk.16.whooping',
            'Ask about the whooping cough vaccine',
            detail: 'Offered from 16 weeks.',
          ),
        ],
        questions: ['What happens at the 20-week scan?'],
      ),
      AntenatalContact(
        id: 'uk.anomaly',
        fromWeek: 18,
        toWeek: 21,
        title: '20-week screening scan',
        items: [
          AntenatalItem(
            'uk.anomaly.scan',
            'Mid-pregnancy scan',
            detail: 'Looks at how your baby is developing.',
          ),
        ],
        questions: ['Who will explain it if the scan finds something?'],
      ),
      AntenatalContact(
        id: 'uk.gdm',
        fromWeek: 24,
        toWeek: 28,
        title: 'Gestational diabetes test',
        who: 'If you have a higher chance of gestational diabetes',
        items: [
          AntenatalItem(
            'uk.gdm.test',
            'Glucose test, if it was offered to you',
          ),
        ],
        questions: ['Do I need to stop eating before the test?'],
      ),
      AntenatalContact(
        id: 'uk.25',
        fromWeek: 25,
        toWeek: 25,
        title: 'Midwife check',
        who: 'First pregnancy',
        items: [
          AntenatalItem('uk.25.bump', 'Bump measured, blood pressure, urine'),
          AntenatalItem(
            'uk.25.mood',
            'Talk about how you are feeling',
            detail: 'Your mental health is part of the check.',
          ),
        ],
        questions: ['What should I do if the movements change?'],
      ),
      AntenatalContact(
        id: 'uk.28',
        fromWeek: 28,
        toWeek: 28,
        title: '28-week appointment',
        items: [
          AntenatalItem('uk.28.bloods', 'Blood tests for iron and antibodies'),
          AntenatalItem(
            'uk.28.antiD',
            'Anti-D injection, if your blood group is RhD negative',
          ),
          AntenatalItem(
            'uk.28.rsv',
            'Ask about the RSV vaccine',
            detail: 'Offered from 28 weeks to protect your baby.',
          ),
        ],
        questions: ['What will the newborn checks look for?'],
      ),
      AntenatalContact(
        id: 'uk.31',
        fromWeek: 31,
        toWeek: 31,
        title: 'Midwife check',
        who: 'First pregnancy',
        items: [AntenatalItem('uk.31.labour', 'Talk about how labour starts')],
        questions: ['When should I come in once labour starts?'],
      ),
      AntenatalContact(
        id: 'uk.34',
        fromWeek: 34,
        toWeek: 34,
        title: 'Preparing for the birth',
        items: [
          AntenatalItem('uk.34.preferences', 'Go over your birth preferences'),
        ],
        questions: ['What are my options for pain relief here?'],
      ),
      AntenatalContact(
        id: 'uk.36',
        fromWeek: 36,
        toWeek: 36,
        title: '36-week appointment',
        items: [
          AntenatalItem('uk.36.position', 'Baby’s position checked'),
          AntenatalItem(
            'uk.36.feeding',
            'Talk about feeding and the first days',
          ),
        ],
        questions: [
          'What happens if my baby is bottom first?',
          'Who do I call if I am worried after the birth?',
        ],
      ),
      AntenatalContact(
        id: 'uk.38',
        fromWeek: 38,
        toWeek: 38,
        title: '38-week appointment',
        items: [
          AntenatalItem(
            'uk.38.after40',
            'Talk about what happens after 40 weeks',
          ),
        ],
        questions: ['What is a membrane sweep, and is it my choice?'],
      ),
      AntenatalContact(
        id: 'uk.40',
        fromWeek: 40,
        toWeek: 40,
        title: '40-week appointment',
        who: 'First pregnancy',
        items: [
          AntenatalItem('uk.40.check', 'Check, and talk about your options'),
        ],
        questions: ['When would induction be offered?'],
      ),
      AntenatalContact(
        id: 'uk.41',
        fromWeek: 41,
        toWeek: 41,
        title: '41-week appointment',
        items: [
          AntenatalItem(
            'uk.41.choices',
            'Talk about induction and other choices',
          ),
        ],
        questions: ['What happens if I choose to wait?'],
      ),
    ],
    sources: [
      (
        'Your antenatal appointments (NHS)',
        'https://www.nhs.uk/pregnancy/your-pregnancy-care/your-antenatal-appointments/',
      ),
      (
        'Vaccinations in pregnancy (NHS)',
        'https://www.nhs.uk/pregnancy/keeping-well/vaccinations/',
      ),
    ],
  );

  static const AntenatalSchedule india = AntenatalSchedule(
    region: AntenatalRegion.india,
    intro:
        'MoHFW asks for at least four antenatal check-ups. More are often '
        'needed, and your doctor or ANM may plan them.',
    contacts: [
      AntenatalContact(
        id: 'in.first',
        fromWeek: 4,
        toWeek: 12,
        title: 'First check-up and registration',
        items: [
          AntenatalItem(
            'in.first.register',
            'Register your pregnancy',
            detail: 'As soon as you know, and within 12 weeks.',
          ),
          AntenatalItem(
            'in.first.mcp',
            'Get your Mother and Child Protection card',
            detail: 'Bring it to every visit and to the birth.',
          ),
          AntenatalItem(
            'in.first.tests',
            'Blood pressure, weight, haemoglobin, urine and blood group',
          ),
          AntenatalItem('in.first.hiv', 'Tests for HIV and syphilis'),
          AntenatalItem(
            'in.first.gdm',
            'Glucose test for gestational diabetes',
            detail: 'Offered at the first visit, and again later.',
          ),
          AntenatalItem(
            'in.first.td',
            'Ask about the Td (tetanus and diphtheria) injections',
          ),
        ],
        questions: [
          'Which scans will I have, and where?',
          'Where do I go for the free check-up on the 9th of the month?',
          'Who do I call at night?',
        ],
      ),
      AntenatalContact(
        id: 'in.second',
        fromWeek: 14,
        toWeek: 26,
        title: 'Second check-up',
        items: [
          AntenatalItem(
            'in.second.ifa',
            'Ask about iron and folic acid tablets',
            detail: 'Given free from the fourth month.',
          ),
          AntenatalItem(
            'in.second.calcium',
            'Ask about calcium tablets',
            detail: 'Offered after the first three months.',
          ),
          AntenatalItem(
            'in.second.pmsma',
            'A check-up with a doctor under PMSMA',
            detail:
                'Free on the 9th of every month in the second and third '
                'trimesters.',
          ),
        ],
        questions: [
          'What did my haemoglobin show?',
          'When should I feel my baby move?',
        ],
      ),
      AntenatalContact(
        id: 'in.gdm',
        fromWeek: 24,
        toWeek: 28,
        title: 'Second glucose test',
        items: [
          AntenatalItem('in.gdm.test', 'Glucose test for gestational diabetes'),
        ],
        questions: ['Do I need to come without eating?'],
      ),
      AntenatalContact(
        id: 'in.third',
        fromWeek: 28,
        toWeek: 34,
        title: 'Third check-up',
        items: [
          AntenatalItem(
            'in.third.doctor',
            'See a medical officer at least once',
            detail: 'Often at this visit.',
          ),
          AntenatalItem(
            'in.third.bp',
            'Blood pressure, weight and haemoglobin',
          ),
        ],
        questions: [
          'Where will I give birth, and how will I get there at night?',
          'Am I eligible for Janani Suraksha Yojana?',
        ],
      ),
      AntenatalContact(
        id: 'in.fourth',
        fromWeek: 36,
        toWeek: 40,
        title: 'Fourth check-up',
        items: [
          AntenatalItem('in.fourth.position', 'Baby’s position checked'),
          AntenatalItem(
            'in.fourth.plan',
            'Make a birth plan with your ANM or ASHA',
            detail: 'Place of birth, transport and someone to come with you.',
          ),
        ],
        questions: [
          'What signs mean I should come in straight away?',
          'What happens after my due date?',
        ],
      ),
    ],
    sources: [
      (
        'Maternal health guidelines (MoHFW, National Health Mission)',
        'https://nhm.gov.in/index1.php?lang=1&level=3&sublinkid=822&lid=218',
      ),
      (
        'Pradhan Mantri Surakshit Matritva Abhiyan (MoHFW)',
        'https://nhm.gov.in/images/pdf/programmes/maternal-health/guidelines/Pradhan_Mantri_Surakshit_Matritva_Abhiyan.pdf',
      ),
      ('Anemia Mukt Bharat (MoHFW)', 'https://anemiamuktbharat.info/'),
    ],
  );

  static const AntenatalSchedule us = AntenatalSchedule(
    region: AntenatalRegion.us,
    intro:
        'Visits are often every 4 weeks until 28 weeks, every 2 weeks until '
        '36, then weekly. Your clinic may plan them differently.',
    contacts: [
      AntenatalContact(
        id: 'us.first',
        fromWeek: 6,
        toWeek: 13,
        title: 'First prenatal visit',
        items: [
          AntenatalItem(
            'us.first.bloods',
            'Blood type, Rh factor, blood count and infection tests',
            detail: 'Including hepatitis B, hepatitis C, HIV and syphilis.',
          ),
          AntenatalItem(
            'us.first.screening',
            'Decide about genetic screening',
            detail: 'Screening and testing are your choice.',
          ),
          AntenatalItem(
            'us.first.insurance',
            'Check what your insurance covers',
          ),
        ],
        questions: [
          'Which screening tests do you offer, and what do they cost?',
          'Who do I call after hours?',
        ],
      ),
      AntenatalContact(
        id: 'us.anatomy',
        fromWeek: 18,
        toWeek: 22,
        title: 'Anatomy ultrasound',
        items: [
          AntenatalItem('us.anatomy.scan', 'Ultrasound of your baby’s anatomy'),
        ],
        questions: ['Who will explain the results?'],
      ),
      AntenatalContact(
        id: 'us.glucose',
        fromWeek: 24,
        toWeek: 28,
        title: 'Glucose screening',
        items: [
          AntenatalItem(
            'us.glucose.test',
            'Screening for gestational diabetes',
          ),
          AntenatalItem(
            'us.glucose.rh',
            'Rh immune globulin, if you are Rh negative',
            detail: 'Often given around 28 weeks.',
          ),
        ],
        questions: ['What happens if the first glucose test is high?'],
      ),
      AntenatalContact(
        id: 'us.tdap',
        fromWeek: 27,
        toWeek: 36,
        title: 'Whooping cough vaccine',
        items: [
          AntenatalItem(
            'us.tdap.dose',
            'Tdap vaccine',
            detail: 'Recommended in every pregnancy, between 27 and 36 weeks.',
          ),
        ],
        questions: ['Should the people around my baby be vaccinated too?'],
      ),
      AntenatalContact(
        id: 'us.rsv',
        fromWeek: 32,
        toWeek: 36,
        title: 'RSV protection for your baby',
        who: 'September to January',
        items: [
          AntenatalItem(
            'us.rsv.choice',
            'Ask about the RSV vaccine or an antibody for your baby',
          ),
        ],
        questions: ['Which is right for us this season?'],
      ),
      AntenatalContact(
        id: 'us.gbs',
        fromWeek: 36,
        toWeek: 37,
        title: 'Group B strep test',
        items: [
          AntenatalItem(
            'us.gbs.test',
            'Group B strep swab',
            detail: 'If positive, antibiotics are given during labor.',
          ),
          AntenatalItem('us.gbs.position', 'Baby’s position checked'),
        ],
        questions: [
          'When should I call, and when should I come in?',
          'What happens if I go past my due date?',
        ],
      ),
      AntenatalContact(
        id: 'us.weekly',
        fromWeek: 38,
        toWeek: 41,
        title: 'Weekly visits',
        items: [
          AntenatalItem('us.weekly.plan', 'Talk about induction and timing'),
        ],
        questions: ['What monitoring is offered after 40 weeks?'],
      ),
    ],
    sources: [
      (
        'Routine tests during pregnancy (ACOG)',
        'https://www.acog.org/womens-health/faqs/routine-tests-during-pregnancy',
      ),
      (
        'Group B strep and pregnancy (ACOG)',
        'https://www.acog.org/womens-health/faqs/group-b-strep-and-pregnancy',
      ),
      (
        'Vaccines during pregnancy (ACOG)',
        'https://www.acog.org/womens-health/experts-and-stories/the-latest/vaccines-during-pregnancy',
      ),
      (
        'Prenatal care: an evidence-based approach (AAFP, 2023)',
        'https://www.aafp.org/pubs/afp/issues/2023/0800/prenatal-care.html',
      ),
    ],
  );
}

/// Packing additions that depend on the schedule chosen. The NHS hospital bag
/// list in pregnancy_lists.dart is shown as it is; these only add to it.
const Map<AntenatalRegion, List<AntenatalItem>> packingExtras = {
  AntenatalRegion.uk: [
    AntenatalItem(
      'pack.uk.notes',
      'Your maternity notes, or the app your trust uses',
    ),
  ],
  AntenatalRegion.india: [
    AntenatalItem('pack.in.mcp', 'Mother and Child Protection card'),
    AntenatalItem(
      'pack.in.id',
      'ID and any scheme papers',
      detail: 'Such as Janani Suraksha Yojana documents.',
    ),
  ],
  AntenatalRegion.us: [
    AntenatalItem('pack.us.insurance', 'Insurance card and photo ID'),
    AntenatalItem(
      'pack.us.preregister',
      'Hospital pre-registration papers, if you have them',
    ),
  ],
};
