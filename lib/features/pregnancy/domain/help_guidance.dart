/// Who the warning signs are written for.
enum HelpAudience { pregnant, afterBirth, afterLoss }

class HelpSign {
  const HelpSign(this.title, this.detail, {this.audiences});

  final String title;
  final String detail;

  /// Null = everyone.
  final Set<HelpAudience>? audiences;

  bool appliesTo(HelpAudience audience) =>
      audiences == null || audiences!.contains(audience);
}

/// When to get help in pregnancy and for a year afterwards.
///
/// Our own wording, from the CDC urgent maternal warning signs and the NHS
/// pre-eclampsia, movements, labour, itching and after-birth pages, read
/// December 2026. Not reviewed by a clinician. Works offline.
abstract final class HelpGuidance {
  static const Set<HelpAudience> _pregnant = {HelpAudience.pregnant};
  static const Set<HelpAudience> _afterBirth = {HelpAudience.afterBirth};

  static const List<HelpSign> urgent = [
    HelpSign(
      'Your baby is moving less, or the pattern changed',
      'Call now, day or night. Do not wait until tomorrow, and do not use a '
          'home doppler to check.',
      audiences: _pregnant,
    ),
    HelpSign(
      'Bleeding, or fluid leaking',
      'Any bleeding in pregnancy, or your waters breaking.',
      audiences: _pregnant,
    ),
    HelpSign(
      'Signs of labour before 37 weeks',
      'Regular tightenings, or pain that comes and goes.',
      audiences: _pregnant,
    ),
    HelpSign(
      'Heavy bleeding or large clots',
      'Soaking a pad in an hour, clots larger than an egg, or discharge that '
          'smells bad.',
      audiences: {HelpAudience.afterBirth, HelpAudience.afterLoss},
    ),
    HelpSign(
      'A severe headache',
      'One that comes on suddenly, gets worse, or will not go away.',
    ),
    HelpSign(
      'Changes in your sight',
      'Blurring, flashing lights, blind spots or double vision.',
    ),
    HelpSign(
      'Chest pain, a racing heart or trouble breathing',
      'Including being breathless when you lie flat.',
    ),
    HelpSign(
      'Fainting, or dizziness that keeps coming back',
      'Or gaps in your memory.',
    ),
    HelpSign(
      'Severe belly pain, or pain below your ribs',
      'Pain that comes on suddenly, gets worse or does not go away.',
    ),
    HelpSign(
      'Sudden swelling of your face, hands or feet',
      'More than mild end-of-day swelling.',
    ),
    HelpSign(
      'Swelling, redness or pain in one leg or arm',
      'Often one calf, sometimes warm to touch.',
    ),
    HelpSign(
      'A temperature of 38 °C (100.4 °F) or higher',
      'Or feeling very unwell with chills.',
    ),
    HelpSign(
      'Being sick and unable to keep fluids down',
      'For more than 8 hours.',
    ),
    HelpSign(
      'Very itchy palms, soles or skin',
      'Especially at night, even without a rash.',
      audiences: _pregnant,
    ),
    HelpSign(
      'Sudden, overwhelming tiredness',
      'Rest does not help, or you cannot care for yourself or your baby.',
      audiences: _afterBirth,
    ),
    HelpSign(
      'Thoughts of harming yourself or your baby',
      'You will not be judged. Tell someone now.',
      audiences: {HelpAudience.pregnant, HelpAudience.afterBirth},
    ),
    HelpSign(
      'Thoughts of harming yourself',
      'You will not be judged. Tell someone now.',
      audiences: {HelpAudience.afterLoss},
    ),
  ];

  static List<HelpSign> signsFor(HelpAudience audience) =>
      urgent.where((s) => s.appliesTo(audience)).toList();

  static String whatToSay(HelpAudience audience) => switch (audience) {
    HelpAudience.pregnant =>
      'Say "I am pregnant" and how many weeks. You do not need to be sure '
          'something is wrong to call.',
    HelpAudience.afterBirth =>
      'Say "I gave birth" and the date. This matters for a year after birth. '
          'You do not need to be sure something is wrong to call.',
    HelpAudience.afterLoss =>
      'Say "I was pregnant recently" and the date. You do not need to be sure '
          'something is wrong to call.',
  };

  static const String emergency =
      'If you are very unwell, or nobody answers, call your local emergency '
      'number.';

  static const List<(String, String)> sources = [
    (
      'Urgent maternal warning signs (CDC)',
      'https://www.cdc.gov/hearher/maternal-warning-signs/index.html',
    ),
    ('Pre-eclampsia (NHS)', 'https://www.nhs.uk/conditions/pre-eclampsia/'),
  ];

  static const List<(String, String)> pregnancySources = [
    (
      "Your baby's movements (NHS)",
      'https://www.nhs.uk/pregnancy/keeping-well/your-babys-movements/',
    ),
    (
      'Itching in pregnancy (NHS)',
      'https://www.nhs.uk/pregnancy/complications/itching-and-intrahepatic-cholestasis/',
    ),
  ];

  static const String helplineUrl = 'https://findahelpline.com/';
}

/// Words for the days after a pregnancy ended. No reason is assumed, and
/// nothing here mentions a baby. From the NHS miscarriage and abortion
/// recovery pages, read December 2026.
abstract final class EndedPregnancyCopy {
  static const String title = 'Take the time you need';
  static const String stopped =
      'Pregnancy tracking, weekly updates and appointment reminders have '
      'stopped. Your records are kept.';
  static const List<String> body = [
    'Bleeding can last for up to a few weeks. Pads make it easier to see how '
        'much you are bleeding.',
    'A period can take up to 8 weeks to come back. Estimates stay off until '
        'you record one.',
    'You can become pregnant again before your first period.',
  ];
  static const List<(String, String, String)> support = [
    (
      'Talk to someone where you live',
      'Free, confidential helplines in many countries',
      'https://findahelpline.com/',
    ),
    (
      'Miscarriage UK',
      'Helpline, live chat and support groups',
      'https://www.miscarriageuk.org/get-support/',
    ),
    (
      'After a miscarriage (NHS)',
      'Recovery, and help for you and a partner',
      'https://www.nhs.uk/conditions/miscarriage/afterwards/',
    ),
    (
      'After an abortion (NHS)',
      'Recovery, and where to get support',
      'https://www.nhs.uk/conditions/abortion/recovery/',
    ),
  ];
}
