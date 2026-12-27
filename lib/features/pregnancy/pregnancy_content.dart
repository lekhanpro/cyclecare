// ─────────────────────────────────────────────────────────────────────────────
// Week-by-week pregnancy content
//
// Pure Dart on purpose. This is a content table, not a widget: keeping it free
// of Flutter imports means it can be unit-tested, reused by a notification
// scheduler, or serialised later without dragging the framework along.
//
// Editorial rules this table follows, and any future edit must keep:
//
//  • Descriptive, never prescriptive. It says what commonly happens, not what
//    the reader should do about it. No dosages, no diagnoses, no treatment.
//  • Anything clinical is routed to the reader's own care team rather than
//    answered here.
//  • Ranges and averages are framed as typical, because pregnancies vary and a
//    reader who differs from the table should not read that as a problem.
//  • A symptom that can also be a warning sign is never described as only
//    normal. Give it a [PregnancyWeek.callNote] saying when to call.
//
// Sources, read December 2026: NHS Best Start in Life week-by-week guide,
// NHS pages on pre-eclampsia, itching and intrahepatic cholestasis, your
// baby's movements and signs of labour, and the CDC urgent maternal warning
// signs. [PregnancyContent.sources] lists them for the reader.
//
// Weeks are gestational (counted from the last menstrual period), matching how
// the rest of the feature calculates progress.
// ─────────────────────────────────────────────────────────────────────────────

/// One week's worth of content.
class PregnancyWeek {
  const PregnancyWeek({
    required this.week,
    required this.trimester,
    required this.babyUpdate,
    required this.bodyUpdate,
    required this.tip,
    this.callNote,
  });

  /// Gestational week, counted from the last menstrual period.
  final int week;

  /// 1, 2 or 3. Matches [PregnancyContent.trimesterFor].
  final int trimester;

  final String babyUpdate;
  final String bodyUpdate;

  /// One practical, non-prescriptive line.
  final String tip;

  /// When something common this week needs a call instead.
  final String? callNote;
}

/// Typical size at one completed week.
class PregnancySize {
  const PregnancySize(
    this.week,
    this.lengthMm, [
    this.lowGrams,
    this.highGrams,
  ]);

  final int week;

  /// NHS Best Start in Life, week-by-week guide.
  final int lengthMm;

  /// 10th to 90th percentile of estimated weight: Hadlock et al. 1991,
  /// Radiology 181:129-133, table 1. Starts at week 10.
  final int? lowGrams;
  final int? highGrams;

  /// Legs are measured from week 20, which is why the length jumps there.
  bool get headToHeel => week >= 20;

  String get lengthLabel => lengthMm < 100
      ? '$lengthMm mm'
      : '${(lengthMm / 10).toStringAsFixed(1)} cm';

  String get measuredLabel => week < 7
      ? 'long'
      : headToHeel
      ? 'head to heel'
      : 'head to bottom';

  /// "275 to 387 g" or "1.2 to 1.7 kg"; null before week 10.
  String? get weightLabel {
    final low = lowGrams;
    final high = highGrams;
    if (low == null || high == null) return null;
    if (high < 1000) return '$low to $high g';
    String kg(int g) => (g / 1000).toStringAsFixed(1);
    return '${kg(low)} to ${kg(high)} kg';
  }
}

/// The week-by-week table, covering weeks 4 through 41.
class PregnancyContent {
  PregnancyContent._();

  /// First week with content. Earlier than this there is little to describe and
  /// most people have not yet missed a period.
  static const int minWeek = 4;

  /// Last week with content. Past-due weeks resolve to this entry.
  static const int maxWeek = 41;

  static const List<(String, String)> sources = [
    (
      'Week-by-week guide (NHS)',
      'https://www.nhs.uk/best-start-in-life/pregnancy/week-by-week-guide-to-pregnancy/',
    ),
    (
      'Fetal weight standards (Hadlock, 1991)',
      'https://obgyn.utoronto.ca/sites/default/files/Hadlock%20Growth%20Chart-Radiology-1991.pdf',
    ),
    (
      "Your baby's movements (NHS)",
      'https://www.nhs.uk/pregnancy/keeping-well/your-babys-movements/',
    ),
    (
      'Urgent maternal warning signs (CDC)',
      'https://www.cdc.gov/hearher/maternal-warning-signs/index.html',
    ),
  ];

  /// Null outside weeks 4 to 40.
  static PregnancySize? sizeFor(int week) =>
      sizes.where((s) => s.week == week).firstOrNull;

  static const List<PregnancySize> sizes = [
    PregnancySize(4, 2),
    PregnancySize(5, 2),
    PregnancySize(6, 6),
    PregnancySize(7, 10),
    PregnancySize(8, 16),
    PregnancySize(9, 22),
    PregnancySize(10, 30, 29, 41),
    PregnancySize(11, 41, 37, 53),
    PregnancySize(12, 54, 48, 68),
    PregnancySize(13, 74, 61, 85),
    PregnancySize(14, 85, 77, 109),
    PregnancySize(15, 101, 97, 137),
    PregnancySize(16, 116, 121, 171),
    PregnancySize(17, 120, 150, 212),
    PregnancySize(18, 142, 185, 261),
    PregnancySize(19, 153, 227, 319),
    PregnancySize(20, 256, 275, 387),
    PregnancySize(21, 267, 331, 467),
    PregnancySize(22, 278, 398, 559),
    PregnancySize(23, 289, 471, 665),
    PregnancySize(24, 300, 556, 784),
    PregnancySize(25, 346, 652, 918),
    PregnancySize(26, 356, 758, 1068),
    PregnancySize(27, 366, 876, 1234),
    PregnancySize(28, 376, 1004, 1416),
    PregnancySize(29, 386, 1145, 1613),
    PregnancySize(30, 399, 1294, 1824),
    PregnancySize(31, 411, 1453, 2049),
    PregnancySize(32, 424, 1621, 2285),
    PregnancySize(33, 437, 1794, 2530),
    PregnancySize(34, 450, 1973, 2781),
    PregnancySize(35, 462, 2154, 3036),
    PregnancySize(36, 474, 2335, 3291),
    PregnancySize(37, 486, 2513, 3543),
    PregnancySize(38, 498, 2686, 3786),
    PregnancySize(39, 507, 2851, 4019),
    PregnancySize(40, 512, 3004, 4234),
  ];

  /// Returns the entry for [week], or the nearest defined one if [week] falls
  /// outside the table. Never returns null, so callers do not need a fallback.
  static PregnancyWeek forWeek(int week) {
    var best = weeks.first;
    var bestDistance = (best.week - week).abs();
    for (final entry in weeks) {
      final distance = (entry.week - week).abs();
      if (distance < bestDistance) {
        best = entry;
        bestDistance = distance;
      }
    }
    return best;
  }

  /// 1 for weeks up to 12, 2 for 13 to 27, 3 from 28 onward, as the NHS week
  /// guide and the app's own articles count them.
  static int trimesterFor(int week) {
    if (week <= 12) return 1;
    if (week <= 27) return 2;
    return 3;
  }

  /// Ordinal label for a trimester number, e.g. `'2nd'`.
  static String trimesterLabel(int trimester) {
    return switch (trimester) {
      1 => '1st',
      2 => '2nd',
      _ => '3rd',
    };
  }

  /// Inclusive week range for a trimester, useful for jump-to controls.
  static ({int start, int end}) trimesterRange(int trimester) {
    return switch (trimester) {
      1 => (start: minWeek, end: 12),
      2 => (start: 13, end: 27),
      _ => (start: 28, end: maxWeek),
    };
  }

  static const List<PregnancyWeek> weeks = [
    PregnancyWeek(
      week: 4,
      trimester: 1,
      babyUpdate:
          'The ball of cells that will become your baby has settled '
          'into the lining of the uterus and is now called an embryo. The '
          'amniotic sac and the earliest structures of the placenta are '
          'forming around it.',
      bodyUpdate:
          'Many people notice nothing beyond a missed period this '
          'week. Others feel mild cramping or light spotting as implantation '
          'happens, along with tender breasts and unusual tiredness.',
      tip:
          'Note the first day of your last period somewhere you will not '
          'lose it. It is the first thing a midwife or doctor will ask for.',
      callNote:
          'Bleeding, or pain low in your belly or at the tip of your '
          'shoulder, needs a call the same day. Heavy bleeding, severe '
          'pain or feeling faint is an emergency.',
    ),
    PregnancyWeek(
      week: 5,
      trimester: 1,
      babyUpdate:
          'The neural tube, which becomes the brain and spinal cord, '
          'is closing along the length of the embryo. A small cluster of cells '
          'starts to pulse: the earliest version of a heart.',
      bodyUpdate:
          'Pregnancy hormones are climbing quickly, and this is often '
          'the week nausea and a strange metallic taste arrive. Sudden '
          'aversions to coffee or to food you normally like are common.',
      tip:
          'If mornings are the worst part, some people find eating something '
          'plain before getting out of bed settles their stomach.',
      callNote:
          'Being sick so often that you cannot keep fluids down needs a '
          'call the same day.',
    ),
    PregnancyWeek(
      week: 6,
      trimester: 1,
      babyUpdate:
          'Facial features begin as dark spots and shallow pits where '
          'the eyes and ears will be. Arm and leg buds appear as small paddles, '
          "and the heart is beating at roughly twice an adult's rate.",
      bodyUpdate:
          'Breast tenderness and needing the bathroom constantly tend '
          'to show up together around now. Fatigue can feel wildly out of '
          'proportion to how much you have actually done.',
      tip:
          'Short rests beat pushing through. Early-pregnancy tiredness '
          'responds far better to sleep than to caffeine.',
      callNote:
          'Bleeding, or pain low in your belly or at the tip of your '
          'shoulder, needs a call the same day. Heavy bleeding, severe '
          'pain or feeling faint is an emergency.',
    ),
    PregnancyWeek(
      week: 7,
      trimester: 1,
      babyUpdate:
          'The brain is growing fast, adding cells at an extraordinary '
          'rate. Hands and feet are still webbed paddles, and the small tail '
          'the embryo started with is beginning to disappear.',
      bodyUpdate:
          'Saliva may increase and your sense of smell can turn '
          'uncomfortably sharp. The uterus has already doubled in size, even '
          'though nothing shows from the outside yet.',
      tip:
          'Keep a plain snack in your bag. Long gaps between meals tend to '
          'make nausea worse rather than better.',
    ),
    PregnancyWeek(
      week: 8,
      trimester: 1,
      babyUpdate:
          'Fingers and toes are separating from the paddles, and '
          'eyelids have formed but stay fused shut. Breathing tubes are '
          'branching from the throat down toward the developing lungs.',
      bodyUpdate:
          'Your waistband may feel snug from bloating rather than from '
          'the bump. Mood shifts are common. Hormones are changing faster now '
          'than at almost any other point.',
      tip:
          'This is the usual window for booking your first scan and '
          'appointment, if that is not already in the calendar.',
    ),
    PregnancyWeek(
      week: 9,
      trimester: 1,
      babyUpdate:
          'The embryo is officially called a fetus from this week. The '
          'essential organs are all present in basic form, and tiny muscles '
          'allow the first jerky movements, far too small to feel.',
      bodyUpdate:
          'Nausea often peaks somewhere around now, which is worth '
          'knowing because it usually means the far side is close. Veins may '
          'look more visible as blood volume rises.',
      tip:
          'Soft, loose clothing helps more than you would expect while your '
          'shape is changing week to week.',
      callNote:
          'Being sick so often that you cannot keep fluids down needs a '
          'call the same day.',
    ),
    PregnancyWeek(
      week: 10,
      trimester: 1,
      babyUpdate:
          'Tiny nails are starting on the fingers and toes, and the '
          'bones of the arms and legs are beginning to harden. The stomach is '
          'producing digestive juices and the kidneys are making urine.',
      bodyUpdate:
          'Twinges along the sides of the abdomen as the uterus '
          'stretches can catch you off guard. Headaches turn up for some '
          'people as blood vessels adapt to the extra volume.',
      tip:
          'Stand up slowly. Feeling briefly dizzy on rising is common now '
          'that your circulation is working differently.',
      callNote:
          'A severe headache, one that comes on suddenly or will not go '
          'away, or fainting needs a call straight away.',
    ),
    PregnancyWeek(
      week: 11,
      trimester: 1,
      babyUpdate:
          'The head is still around half the total length, but the '
          'body is catching up quickly. Hands can open and close into fists, '
          'and hair follicles are forming across the skin.',
      bodyUpdate:
          'The worst of the nausea starts to ease for many people '
          'around this point. Appetite can return suddenly and with real '
          'force after weeks of nothing appealing.',
      tip:
          'Gentle regular movement, like a walk most days, tends to do more '
          'for energy and sleep right now than intense sessions.',
    ),
    PregnancyWeek(
      week: 12,
      trimester: 1,
      babyUpdate:
          'Reflexes are developing: fingers curl, toes flex, and the '
          'fetus can suck. The face has moved into recognisable proportions '
          'with the eyes settled at the front rather than the sides.',
      bodyUpdate:
          'The uterus has grown beyond the pelvis and you may be able '
          'to feel it low in your abdomen. Skin changes in either direction, a '
          'glow or a breakout, are both normal.',
      tip:
          'The end of the first trimester is a natural moment to think about '
          'who you want to tell, and when.',
    ),
    PregnancyWeek(
      week: 13,
      trimester: 2,
      babyUpdate:
          'Vocal cords are forming, and the intestines have moved from '
          'the umbilical cord into the abdomen where they belong. Fingerprints '
          'have already appeared on the fingertips.',
      bodyUpdate:
          'The second trimester begins. Energy often returns and sleepiness '
          'lifts. Some people notice a darker vertical line appearing down the '
          'middle of the belly.',
      tip:
          'If food has been unappealing for weeks, the returning appetite is '
          'a good chance to eat across a broader range again.',
    ),
    PregnancyWeek(
      week: 14,
      trimester: 2,
      babyUpdate:
          'The fetus can make facial expressions, squinting and '
          'frowning, though not deliberately. A fine downy hair called lanugo '
          'is spreading across the skin.',
      bodyUpdate:
          'Breasts keep growing while nausea recedes, and many people describe finally feeling like '
          'themselves again.',
      tip:
          'A supportive bra fitted to your current size, not your old one, '
          'makes a genuine difference to how the day feels.',
    ),
    PregnancyWeek(
      week: 15,
      trimester: 2,
      babyUpdate:
          'Bones are becoming denser and now show up clearly on a '
          'scan. The fetus is moving amniotic fluid in and out through its '
          'nose and airways, rehearsing for breathing.',
      bodyUpdate:
          'You may be visibly showing. Blocked nose and the occasional '
          'nosebleed happen as blood flow to the mucous membranes increases.',
      tip:
          'Sleeping slightly propped up eases pregnancy congestion for a lot '
          'of people without needing anything from a pharmacy.',
    ),
    PregnancyWeek(
      week: 16,
      trimester: 2,
      babyUpdate:
          'The eyes are starting to move behind closed lids and can '
          'register light through the abdominal wall. Leg muscles are strong '
          'enough now for definite kicks.',
      bodyUpdate:
          'Some people feel the first flutters of movement, called '
          'quickening, particularly if this is not a first pregnancy. Your '
          'heart is pumping noticeably more blood than it was.',
      tip:
          'Note roughly when you first feel movement. Your care team will '
          'ask, and it is surprisingly easy to forget.',
    ),
    PregnancyWeek(
      week: 17,
      trimester: 2,
      babyUpdate:
          'Fat stores are starting to build beneath skin that is still '
          'thin and translucent. Soft cartilage throughout the skeleton is '
          'hardening into bone.',
      bodyUpdate:
          'Your centre of gravity is shifting and backache can begin. '
          'Vivid, strange dreams are very widely reported around this stage.',
      tip:
          'Sitting with both feet flat and your lower back supported protects '
          'your back better than any single stretch does.',
    ),
    PregnancyWeek(
      week: 18,
      trimester: 2,
      babyUpdate:
          'The ears have moved into their final position and the fetus '
          'may react to loud sounds. Nerves are gaining a protective coating '
          'that speeds up the signals travelling along them.',
      bodyUpdate:
          'You may feel stretching along the sides of the abdomen. '
          'Occasional lightheadedness is common while blood pressure runs a '
          'little lower than usual.',
      tip:
          'The mid-pregnancy anatomy scan usually falls within the next '
          'couple of weeks, so it is worth checking it is booked.',
      callNote:
          'Fainting, dizziness that keeps coming back, or a severe '
          'headache needs a call straight away.',
    ),
    PregnancyWeek(
      week: 19,
      trimester: 2,
      babyUpdate:
          'A waxy white coating called vernix forms over the skin to '
          'protect it from months in amniotic fluid. The brain is mapping out '
          'dedicated areas for touch, taste, smell, sight and hearing.',
      bodyUpdate:
          'Hips and pelvis can ache as the ligaments loosen. Skin '
          'across the belly may feel tight, dry and itchy as it stretches.',
      tip:
          'Unscented moisturiser will not prevent stretch marks, but it can '
          'ease mild dryness across your belly.',
      callNote:
          'Itching on your palms or the soles of your feet, or itching '
          'that is worse at night, needs a same-day call to your '
          'maternity unit, even without a rash.',
    ),
    PregnancyWeek(
      week: 20,
      trimester: 2,
      babyUpdate:
          'Roughly the halfway mark. The fetus is swallowing more and '
          'its digestive system is producing meconium. Distinct sleeping and '
          'waking cycles are starting to appear.',
      bodyUpdate:
          'Your uterus is around the level of your navel. Some '
          'people feel clear movements by now. With a first baby it may take a '
          'few more weeks.',
      tip:
          'Once you feel movement most days, get to know when your baby is '
          'usually active.',
    ),
    PregnancyWeek(
      week: 21,
      trimester: 2,
      babyUpdate:
          'Eyebrows and eyelids are fully formed. The fetus responds '
          'to sound and may startle at something sudden and loud.',
      bodyUpdate:
          'Braxton Hicks tightenings can begin. They are usually painless, '
          'irregular, and ease off on their own. Feet may swell a '
          'little by the end of a long day.',
      tip:
          'Putting your feet up above hip level for a while in the evening '
          'helps end-of-day swelling settle.',
      callNote:
          'Sudden swelling of your face, hands or feet needs a call '
          'straight away, especially with a headache or changes in your '
          'sight.',
    ),
    PregnancyWeek(
      week: 22,
      trimester: 2,
      babyUpdate:
          'Lips, eyelids and eyebrows are distinct, and the first '
          'tooth buds are sitting under the gums. Grip is developing, and the '
          'fetus may hold onto the umbilical cord.',
      bodyUpdate:
          'Hair may look thicker as normal shedding slows down. '
          'Heartburn becomes more common as the uterus presses upward on the '
          'stomach.',
      tip:
          'Smaller meals more often, and staying upright for a while after '
          'eating, is what tends to help reflux most.',
    ),
    PregnancyWeek(
      week: 23,
      trimester: 2,
      babyUpdate:
          'The lungs are building the network of blood vessels they '
          'will need to breathe air. Hearing is now good enough to pick your '
          'voice out from background noise.',
      bodyUpdate:
          'Balance can feel slightly off as your shape changes. Some '
          'people notice their belly button flattening or protruding.',
      tip:
          'Talking or reading aloud is not purely sentimental. Your baby is '
          'learning the sound of your voice.',
    ),
    PregnancyWeek(
      week: 24,
      trimester: 2,
      babyUpdate:
          'The lungs start producing surfactant, the substance that '
          'lets air sacs stay open. Facial features are essentially complete '
          'and now just need fat to fill them out.',
      bodyUpdate:
          'Stretch marks may appear across the belly, breasts, hips or '
          'thighs. Leg cramps that wake you at night are common at this stage.',
      tip:
          'Standing calf stretches before bed help some people avoid the '
          'middle-of-the-night cramp entirely.',
      callNote:
          'If you have not felt your baby move by 24 weeks, tell your '
          'midwife or doctor.',
    ),
    PregnancyWeek(
      week: 25,
      trimester: 2,
      babyUpdate:
          'Fat is filling out skin that was wrinkled, and hair is '
          'developing real colour and texture. Reactions to your movement and '
          'to sound are becoming clearer and more consistent.',
      bodyUpdate:
          'Sleep gets harder as finding a comfortable position turns '
          'into a project. Constipation and haemorrhoids are unglamorous but '
          'extremely common.',
      tip:
          'Fibre and fluids together do far more for pregnancy constipation '
          'than either one does alone.',
    ),
    PregnancyWeek(
      week: 26,
      trimester: 2,
      babyUpdate:
          'The eyes are beginning to open after months fused shut. '
          'Brainwave activity for hearing and for sight is now detectable.',
      bodyUpdate:
          'Your bump is probably making stairs and shoelaces real '
          'work. Discomfort under the ribs can start as the uterus pushes '
          'upward.',
      tip:
          'A pillow between your knees when sleeping on your side takes real '
          'strain off your hips and lower back.',
      callNote:
          'Severe pain just below the ribs is different. Call your maternity '
          'unit straight away, above all with a bad headache, changes in your '
          'sight, or sudden swelling of your face, hands or feet.',
    ),
    PregnancyWeek(
      week: 27,
      trimester: 2,
      babyUpdate:
          'Sleeping and waking rhythms are established, and hiccups '
          'may be noticeable as light rhythmic taps. The lungs are still '
          'immature but developing steadily week by week.',
      bodyUpdate:
          'Last week of the second trimester. Getting out of breath '
          'from mild effort is normal now that your diaphragm has less room to '
          'work with.',
      tip:
          'A good week to ask about your options for birth and start '
          'thinking about what you would prefer.',
      callNote:
          'Chest pain, a racing heart or trouble breathing that is more '
          'than mild needs help now.',
    ),
    PregnancyWeek(
      week: 28,
      trimester: 3,
      babyUpdate:
          'The eyes can open and blink, and the fetus can tell light '
          'from dark through the abdominal wall. Fat keeps building while the '
          'brain develops its deep characteristic folds.',
      bodyUpdate:
          'The third trimester begins and appointments usually get '
          'more frequent from here. Braxton Hicks tightenings may be more '
          'noticeable than they were.',
      tip:
          "Get to know your baby's usual pattern of movement. If it changes, "
          'slows or stops, call your maternity unit straight away, day or '
          'night.',
      callNote:
          'Itching on your palms or soles, or itching that is worse at '
          'night, needs a same-day call, even without a rash.',
    ),
    PregnancyWeek(
      week: 29,
      trimester: 3,
      babyUpdate:
          'Bones are taking up a lot of calcium as the skeleton '
          'hardens. Kicks and jabs can feel stronger now. Babies keep moving '
          'right up to and during labour.',
      bodyUpdate:
          'Heartburn, breathlessness and frequent bathroom trips can '
          'all overlap now. Varicose veins may become more visible in the legs.',
      tip:
          'Anything you can do sitting rather than standing is worth doing '
          'sitting this trimester.',
      callNote:
          'If your baby moves less than usual, or the pattern changes, '
          'call your maternity unit straight away, day or night.',
    ),
    PregnancyWeek(
      week: 30,
      trimester: 3,
      babyUpdate:
          'Lanugo starts to disappear as the fetus becomes better at '
          'holding its own temperature. Bone marrow has taken over production '
          'of red blood cells.',
      bodyUpdate:
          'Deep fatigue often returns after a comfortable stretch. '
          'Leg cramps and an aching back are common too.',
      tip:
          'Naps count. Third-trimester tiredness is not a sign you are doing '
          'anything wrong.',
    ),
    PregnancyWeek(
      week: 31,
      trimester: 3,
      babyUpdate:
          'All five senses are working. The fetus can turn its head, '
          'and rapid brain and nerve development carries on right through to '
          'birth and beyond.',
      bodyUpdate:
          'Breasts may start leaking colostrum. Braxton Hicks '
          'tightenings can come and go. They are usually irregular and settle '
          'on their own.',
      tip:
          'Learning the difference between practice tightenings and '
          'rhythmic, regular contractions is worth doing before you need it.',
      callNote:
          'Before 37 weeks, regular tightenings, waters breaking or '
          'bleeding need a call straight away.',
    ),
    PregnancyWeek(
      week: 32,
      trimester: 3,
      babyUpdate:
          'Fingernails and toenails have fully grown in and the hair '
          'on the head may be thick. Most babies have settled head-down by '
          'now, though plenty still have not.',
      bodyUpdate:
          'The bump feels heavy and low. Sleep is often broken by a '
          'mix of discomfort and trips to the bathroom.',
      tip:
          "Ask about your baby's position at your next appointment. It is "
          'one of the things being checked at each visit.',
    ),
    PregnancyWeek(
      week: 33,
      trimester: 3,
      babyUpdate:
          'The skull bones stay unfused and flexible so the head can '
          'move through the birth canal. The immune system is picking up '
          'antibodies passed across from you.',
      bodyUpdate:
          'Pelvic pressure increases and walking may turn into a '
          'waddle. Numbness or tingling in the hands can happen from fluid '
          'retention.',
      tip:
          'If you are planning to work up to your due date, it is worth '
          'sketching out a backup plan as well.',
      callNote:
          'Sudden swelling of your face, hands or feet needs a call '
          'straight away, especially with a headache or changes in your '
          'sight.',
    ),
    PregnancyWeek(
      week: 34,
      trimester: 3,
      babyUpdate:
          'The lungs are close to mature and the central nervous '
          'system is well developed. Vernix is thickening and most of what '
          'happens from here is weight gain.',
      bodyUpdate: 'Tiredness and hip discomfort are common at this stage.',
      tip:
          'Get your bag roughly packed now, while it is a calm decision '
          'rather than a rushed one.',
      callNote:
          'Blurred vision, flashing lights, a severe headache, pain below '
          'your ribs, or sudden swelling of your face, hands or feet are '
          'not things to wait on. Call your maternity unit straight away.',
    ),
    PregnancyWeek(
      week: 35,
      trimester: 3,
      babyUpdate:
          'Most development is complete and the remaining weeks are '
          'largely about growth. The kidneys are fully developed and the liver '
          'is processing some waste on its own.',
      bodyUpdate:
          'Your uterus is pressing up against your ribs and lungs. '
          'Frequent urination is at roughly its most inconvenient.',
      tip:
          'Know your route to where you plan to give birth, including at a '
          'time of day when the traffic is bad.',
    ),
    PregnancyWeek(
      week: 36,
      trimester: 3,
      babyUpdate:
          'The baby may drop lower into the pelvis, a shift often '
          'called lightening. Cheek muscles and the sucking reflex are ready '
          'for feeding.',
      bodyUpdate:
          'Breathing may get easier once the baby drops, while pelvic '
          'pressure increases in exchange. Weekly appointments are common from '
          'here on.',
      tip:
          'If breathing suddenly feels easier and you need the bathroom even '
          'more, the baby has likely moved down.',
      callNote:
          'If your baby moves less than usual, or the pattern changes, '
          'call your maternity unit straight away, day or night.',
    ),
    PregnancyWeek(
      week: 37,
      trimester: 3,
      babyUpdate:
          'Considered early term. The baby practises breathing, '
          'sucking and blinking while continuing to gain weight. The gut is '
          'getting ready for a first feed.',
      bodyUpdate:
          'You may notice thicker discharge, or lose the mucus plug. '
          'A burst of nesting energy or complete exhaustion can both show up, '
          'sometimes on the same day.',
      tip:
          'Write down the signs your care team asked you to call about, and '
          'put the list somewhere you will actually see it.',
      callNote:
          'Waters breaking, bleeding, or your baby moving less than usual '
          'needs a call straight away.',
    ),
    PregnancyWeek(
      week: 38,
      trimester: 3,
      babyUpdate:
          'The lungs are still finishing their final stage of '
          'maturing. Fat has filled out the arms, legs and cheeks, and hair '
          'colour may not be what anyone predicted.',
      bodyUpdate:
          'Feet and ankles may swell a little by evening. Practice '
          'contractions can be strong enough to make you genuinely wonder if '
          'this is it.',
      tip:
          'Timing from the start of one contraction to the start of the next '
          'is the number your care team will ask for.',
      callNote:
          'Sudden swelling of your face, hands or feet needs a call '
          'straight away, especially with a headache or changes in your '
          'sight.',
    ),
    PregnancyWeek(
      week: 39,
      trimester: 3,
      babyUpdate:
          'Full term. The baby is adding the last layers of fat needed '
          'to hold its temperature after birth, and the cord is still passing '
          'antibodies across right up to delivery.',
      bodyUpdate:
          'The cervix begins to soften and thin. Sleep is broken and '
          'patience is generally thin too, which is entirely fair.',
      tip:
          'Rest without waiting to feel tired. Labour is unpredictable and '
          'stored rest is useful.',
    ),
    PregnancyWeek(
      week: 40,
      trimester: 3,
      babyUpdate:
          'The baby is ready to be born, though only a small minority '
          'arrive exactly on the due date. Nails may extend past the '
          'fingertips and the skull stays flexible for the journey.',
      bodyUpdate:
          'Contractions may become regular and steadily more intense. '
          'A rush of energy, a rush of nerves, or both at once are all normal '
          'in this stretch.',
      tip:
          'A due date is a midpoint estimate rather than a deadline. Your '
          'care team will talk you through what happens if you go past it.',
      callNote:
          'If your baby moves less than usual, or the pattern changes, '
          'call your maternity unit straight away, day or night.',
    ),
    PregnancyWeek(
      week: 41,
      trimester: 3,
      babyUpdate:
          'Many babies arrive after their due date. Most weigh around '
          '3 to 4 kg by now.',
      bodyUpdate:
          'Waiting can be tiring and uncomfortable. You may have more '
          'appointments from here.',
      tip:
          'Ask your care team what they offer after 41 weeks, including '
          'extra checks and induction. It is your choice.',
      callNote:
          'If your baby moves less than usual, or the pattern changes, '
          'call your maternity unit straight away, day or night.',
    ),
  ];
}
