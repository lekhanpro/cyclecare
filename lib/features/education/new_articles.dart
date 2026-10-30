import 'package:flutter/material.dart';

import '../../core/theme/cyclecare_theme.dart';
import 'education_screen.dart';

// Articles added with the sources work. Kept apart from the original list in
// education_screen.dart so that file stays readable. Same voice and rules:
// describe tendencies, hedge, never diagnose, and never quote a figure that
// is not in the linked source.

const kNewArticles = <Article>[
  Article(
    id: 'real-world-cycles',
    title: 'What 600,000 Cycles Showed',
    category: ArticleCategory.basics,
    icon: AppIcons.chart,
    readMinutes: 4,
    summary: 'A large study of real app data, and why 28 days is not the rule.',
    body: '''
Most of what people are told about the cycle comes from small clinical studies and a tidy textbook diagram. A 2019 study in **npj Digital Medicine** looked instead at hundreds of thousands of cycles logged in a period-tracking app.

## The 28-day cycle is not the norm
Only a minority of cycles in the data were exactly 28 days long. Cycles a few days either side were just as ordinary, and the typical length shifted gradually with age.

## Most of the variation is before ovulation
The time from ovulation to the next period was fairly steady from cycle to cycle. The stretch before ovulation varied far more. That is why a month with illness, travel or stress can push a period later without anything being wrong.

## What this means for you
A prediction based on your own logged cycles is more useful than one based on a textbook. The more cycles you log, the better CycleCare can fit its estimates to you.

The full paper is linked below.
''',
  ),
  Article(
    id: 'irregular-periods',
    title: 'When Your Cycle Is Irregular',
    category: ArticleCategory.basics,
    icon: AppIcons.calendarRange,
    readMinutes: 4,
    summary: 'Some variation is normal. Here is when it is worth a closer look.',
    body: '''
An irregular cycle is one where the length changes noticeably from one month to the next. A few days of difference is common and usually not a concern.

## Common reasons a cycle shifts
- The first few years after periods begin, and the years leading up to menopause
- Stress, poor sleep, travel or a change in routine
- Big changes in weight or exercise
- Hormonal contraception, starting or stopping it
- Pregnancy and breastfeeding
- Conditions such as PCOS or thyroid problems

## When to talk to a clinician
It is worth seeking advice if your periods stop for several months and you are not pregnant, if your cycle is often much shorter or longer than usual, or if irregular periods come with heavy bleeding or a lot of pain.

## How logging helps
Bringing a record of your start dates to an appointment turns "my periods are all over the place" into a pattern someone can actually read.
''',
  ),
  Article(
    id: 'heavy-periods',
    title: 'Heavy Periods',
    category: ArticleCategory.symptoms,
    icon: Icons.waves_rounded,
    readMinutes: 5,
    summary: 'How to tell if your flow is heavy, and why it is worth checking.',
    body: '''
Heavy periods are common and often go unmentioned because people assume their own flow is normal. It is worth knowing the signs, because heavy bleeding can wear down your iron levels over time.

## Signs a period may be heavy
- Needing to change a pad or tampon very often, including through the night
- Using two kinds of protection together
- Passing large clots
- Bleeding through to clothes or bedding
- A period that lasts longer than about a week
- Feeling tired or short of breath around your period

## Why it matters
Losing more blood than your body can replace can lead to iron deficiency. That can show up as tiredness, feeling cold, or being breathless more easily.

## What can help
There are several treatments, from medicines taken during a period to longer-term options. A clinician can talk through what suits you, and may suggest a blood test to check your iron.

Logging your flow each day gives you something concrete to show them.
''',
  ),
  Article(
    id: 'perimenopause',
    title: 'Perimenopause: The Years Before Menopause',
    category: ArticleCategory.conditions,
    icon: AppIcons.goalPerimenopause,
    readMinutes: 5,
    summary: 'What changes in the lead-up to menopause, and what can help.',
    body: '''
Menopause is the point when periods have stopped for a year. The years before it are called perimenopause, and they can begin earlier than many people expect.

## What can change
- Periods becoming irregular, heavier or lighter
- Hot flushes and night sweats
- Poorer sleep
- Changes in mood, anxiety or concentration
- Vaginal dryness

Not everyone has all of these, and how strong they are varies a great deal.

## You can still get pregnant
Ovulation becomes less predictable rather than stopping straight away, so contraception is still needed until a clinician says otherwise.

## What can help
Treatments range from lifestyle changes to hormone therapy. If symptoms are affecting your daily life, it is worth talking to a clinician rather than waiting it out.

Tracking cycle changes and symptoms here can make that conversation easier.
''',
  ),
  Article(
    id: 'contraception-basics',
    title: 'Contraception: The Main Types',
    category: ArticleCategory.fertility,
    icon: AppIcons.pill,
    readMinutes: 5,
    summary: 'An overview of the options, to make a clinic visit easier.',
    body: '''
There are many kinds of contraception, and the right one depends on your health, your plans and what you find easy to use. This is a plain overview, not advice on which to choose.

## Hormonal methods
Pills, the patch, the vaginal ring, the injection, the implant and the hormonal coil. They work mainly by stopping ovulation or thickening cervical mucus.

## Non-hormonal methods
The copper coil, condoms, diaphragms and caps. Condoms are the only method that also protects against sexually transmitted infections.

## Long-acting methods
The implant and the coils last for years once fitted and do not depend on remembering anything day to day.

## Fertility awareness
Tracking natural signs to avoid sex on fertile days. It needs careful daily observation and works best when taught by a trained practitioner.

## Choosing
How well each method works depends a lot on how it is used. A clinic or pharmacist can help you compare options for your situation.
''',
  ),
  Article(
    id: 'fertility-awareness',
    title: 'Fertility Awareness and Cycle Apps',
    category: ArticleCategory.fertility,
    icon: AppIcons.fertile,
    readMinutes: 4,
    summary: 'Why a predicted fertile window is not a method of contraception.',
    body: '''
Fertility awareness means watching your body's own signs, such as temperature and cervical mucus, to work out when you are likely to be fertile.

## What CycleCare's fertile window is
It is an **estimate** based on your past cycle lengths. It does not measure ovulation, and ovulation can move from month to month.

## Why that matters for contraception
Using a calendar estimate on its own to avoid pregnancy is not reliable. Fertility awareness methods used as contraception combine several daily signs, need careful record keeping, and are best learned from a trained practitioner.

## What the estimate is good for
- Getting a feel for your own pattern
- Planning around likely symptoms
- Giving you a starting point if you are trying to conceive

If you want to avoid pregnancy, talk to a clinic about a method that suits you.
''',
  ),
];
