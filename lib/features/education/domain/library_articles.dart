import '../../../core/theme/app_icons.dart';
import 'article.dart';

// ─────────────────────────────────────────────────────────────────────────────
// The December 2026 library expansion
//
// Written from the sources attached in `article_sources.dart`, each of which
// was fetched and read for this review. Same rules as the original articles:
// describe, say what is worth getting checked and how urgently, and stop
// there. No dosages, no diagnoses, no promises.
// ─────────────────────────────────────────────────────────────────────────────

final List<Article> kLibraryArticles = List.unmodifiable(<Article>[
  // ── Cycle basics ──────────────────────────────────────────────────────────
  Article(
    id: 'normal-period',
    title: 'What a Normal Period Looks Like',
    category: ArticleCategory.basics,
    icon: AppIcons.flow,
    readMinutes: 5,
    standfirst: 'The four measures clinicians use, with the actual numbers.',
    body:
        '''Gynaecologists worldwide describe bleeding with a system from FIGO, the International Federation of Gynecology and Obstetrics. It looks at four things, measured over the last 6 months, outside pregnancy.

## 1. How often
A normal cycle, from the first day of one period to the first day of the next, is **24 to 38 days**. Under 24 days is called frequent, over 38 days infrequent, and no bleeding at all is called amenorrhoea.

## 2. How long
Bleeding for up to **8 days**, counting light spotting at the end, is normal. Longer than 8 days is called prolonged.

## 3. How regular
Regularity is the difference between your shortest and longest cycle. It can be up to **9 days** at ages 18 to 25 and 42 to 45, and up to **7 days** at ages 26 to 41. Before 18 and after 45, irregular cycles are common and norms are less well defined.

## 4. How heavy
Volume is judged by you, not by a measuring cup. Bleeding counts as heavy when it interferes with your physical, social, emotional or material quality of life.

## Also worth noticing
Bleeding between regular periods, and unscheduled bleeding while using hormonal contraception, are treated as abnormal patterns worth assessing.

## In everyday terms
The NHS describes periods of 2 to 7 days, about 5 on average, with 20 to 90 ml of blood lost.

CycleCare's cycle-review checks use the same kinds of measures. They describe your records; only a clinician can assess what they mean for you.''',
  ),
  Article(
    id: 'predictions-are-ranges',
    title: 'Why Your Predictions Are Ranges',
    category: ArticleCategory.basics,
    icon: AppIcons.chart,
    readMinutes: 4,
    standfirst:
        'What the research says about predicting periods and ovulation.',
    body:
        '''CycleCare shows your next period and fertile window as ranges with a confidence note, not as single dates. Here is why.

## Cycles vary
In a study of more than 600,000 cycles, the average was 29.3 days and only 13% were exactly 28 days. Even people with regular cycles see some variation.

## Ovulation moves the most
The phase before ovulation averaged 16.9 days and varied widely. The phase after ovulation averaged 12.4 days and varied less. A later ovulation means a later period, which a calendar cannot know in advance.

## The fertile window moves too
In a prospective study of 696 cycles, the fertile window fell entirely within days 10 to 17 for only about 30% of women. The authors concluded that the timing of the fertile window can be highly unpredictable, even when cycles are usually regular.

## What makes an estimate better
- More logged cycles, so the range reflects your own history
- Marking cycles affected by illness, pregnancy or medication so they do not distort the average
- Logging signs such as LH tests, temperature or discharge, which reflect what is happening in this cycle rather than past ones

## What an estimate cannot do
A predicted fertile window is not contraception, and a predicted period date is not a promise.''',
  ),
  Article(
    id: 'missed-periods',
    title: 'Missed or Late Periods',
    category: ArticleCategory.basics,
    icon: AppIcons.calendarOff,
    readMinutes: 4,
    standfirst: 'The common causes, and when to get it checked.',
    body:
        '''Many people have a missed or late period at some point. Most of the time it is nothing to worry about, but it is worth knowing the causes.

## Common causes
- Pregnancy
- Stress
- The start of perimenopause, usually between 45 and 55
- PMOS (formerly called PCOS)
- Sudden weight loss, being overweight, or exercising too much
- Some hormonal contraception, such as the pill, injection or IUS
- Breastfeeding

Periods can also stop because of medical conditions such as heart disease, diabetes, or an overactive or underactive thyroid.

## Ruling out pregnancy
Most pregnancy tests work from the first day of a missed period. If you do not know when your period is due, test at least 21 days after you last had unprotected sex.

## When to see a doctor
- You have missed your period 3 times in a row
- Your periods have not started by age 15
- You have missed a period and have weight changes, tiredness, facial hair growth, or dry or oily skin
- Your periods have become irregular

## Around perimenopause
Gaps of 60 days or more without a period are one of the markers researchers use for the later stage of the transition to menopause.''',
  ),

  // ── Symptoms ──────────────────────────────────────────────────────────────
  Article(
    id: 'spotting',
    title: 'Spotting and Bleeding Between Periods',
    category: ArticleCategory.symptoms,
    icon: AppIcons.spotting,
    readMinutes: 4,
    standfirst: 'When light bleeding is expected, and when to get it checked.',
    body:
        '''Spotting is light bleeding outside your usual period: a few drops or a light stain. Some causes are expected; others are worth checking.

## Times it can be expected
- **Around ovulation:** some people notice a little bleeding or discharge when they ovulate, often with a one-sided twinge
- **Early pregnancy:** a bleed similar to a very light period around when a period is due, called implantation bleeding
- **Puberty and approaching menopause:** cycles are often less regular at these times

## Why it still matters
Clinicians treat bleeding between regular periods, and unscheduled bleeding while using hormonal contraception, as patterns worth assessing.

## See a doctor if
- You bleed between periods or after sex
- Your periods become irregular or your pattern changes
- You have pain during sex, or when peeing or pooing

>! If you might be pregnant and have bleeding, especially with tummy pain, get advice today from a maternity unit, early pregnancy unit or doctor.

Logging spotting as its own entry, separate from your period, helps keep your cycle estimates accurate and shows a clinician exactly when it happens.''',
  ),
  Article(
    id: 'ovulation-pain',
    title: 'Ovulation Pain',
    category: ArticleCategory.symptoms,
    icon: AppIcons.ovulation,
    readMinutes: 3,
    standfirst: 'A mid-cycle twinge that is usually nothing to worry about.',
    body:
        '''Some people feel pain when they ovulate. It is common and usually nothing to worry about.

## What it is usually like
- A dull ache or sharp, sudden twinges
- On one side of the lower tummy, often switching sides between cycles
- Lasting from a few minutes to a day or two
- About 14 days before a period

Some people also notice a little bleeding or discharge at the same time.

## What helps
A warm bath or painkillers such as paracetamol or ibuprofen are often enough. A doctor may suggest contraception that stops ovulation.

## When it may be something else
Conditions such as endometriosis, ovarian cysts, some infections like chlamydia, scar tissue from surgery, and ectopic pregnancy can cause similar pain.

>! Get medical advice today if the pain is severe and painkillers have not helped, if it keeps coming back, or if you think you may be pregnant.''',
  ),
  Article(
    id: 'discharge',
    title: 'Discharge Through Your Cycle',
    category: ArticleCategory.symptoms,
    icon: AppIcons.discharge,
    readMinutes: 4,
    standfirst: 'What is normal, how it changes, and signs of infection.',
    body:
        '''Vaginal discharge is normal. It keeps the vagina clean and moist and helps protect it from infection.

## Usually normal
Discharge that does not smell strong or unpleasant and is clear or white, thick and sticky, or slippery and wet. It is often heavier in pregnancy, with sexual activity, or with some contraception.

## How it changes with your cycle
Around ovulation discharge often becomes clearer, wetter and stretchy, like raw egg white. After ovulation it becomes thicker. These changes are what fertility awareness methods track.

## Changes that can mean infection
- Smells fishy: possibly bacterial vaginosis
- Thick and white, like cottage cheese: possibly thrush
- Green, yellow or frothy: possibly trichomoniasis
- With pelvic pain or bleeding: possibly chlamydia or gonorrhoea
- With blisters or sores: possibly genital herpes

These are possibilities, not a diagnosis.

## Get help from a doctor or a sexual health clinic if
- Discharge changes colour, smell or texture, or you have more than usual
- You feel itchy or sore, or have pain when peeing
- You bleed between periods or after sex, or have pelvic pain''',
  ),

  // ── Conditions ────────────────────────────────────────────────────────────
  Article(
    id: 'adenomyosis',
    title: 'Adenomyosis',
    category: ArticleCategory.conditions,
    icon: AppIcons.pelvis,
    readMinutes: 4,
    standfirst: 'When the womb lining grows into the muscle wall.',
    body:
        '''Adenomyosis is where the lining of the womb starts growing into the muscle in the wall of the womb. Symptoms usually affect people over 35, and some people have no symptoms at all.

## Symptoms
- Painful periods, sometimes severe enough to stop usual activities
- Heavy bleeding during periods
- Pelvic pain at any time in the cycle
- Bloating, heaviness or fullness in the tummy
- Pain during or after sex

It can make it harder to get pregnant and can increase the risk of miscarriage.

## Not the same as endometriosis
In endometriosis, cells similar to the womb lining grow outside the womb, for example on the ovaries.

## Diagnosis
It can take time, because symptoms overlap with endometriosis, fibroids, polyps and a thickened womb lining. Tests may include an ultrasound scan.

>! Get medical advice today if pelvic or period pain is severe or worse than usual and painkillers have not helped.

See a doctor if periods become more painful, heavier or irregular, if you have pain during sex, or if you have felt bloated for about 3 weeks.''',
  ),
  Article(
    id: 'fibroids',
    title: 'Fibroids',
    category: ArticleCategory.conditions,
    icon: AppIcons.conditions,
    readMinutes: 4,
    standfirst: 'Common, non-cancerous growths in or around the womb.',
    body:
        '''Fibroids are common, non-cancerous growths that develop in or around the womb. They mainly affect people who have not been through menopause, and they do not always cause symptoms.

## Possible symptoms
- Heavy or painful periods
- Tummy pain or lower back pain
- Needing to pee more often or suddenly
- Constipation, bloating or pain when pooing
- Pain or discomfort during sex
- Difficulty getting pregnant

## Diagnosis
A doctor may examine you and refer you for an ultrasound scan, which shows how many fibroids there are, where they are and how big they are. Fibroids are sometimes found during other scans, such as a pregnancy scan.

## Treatment
Treatment is not always needed. If fibroids cause pain or heavy bleeding, options include painkillers, tranexamic acid or a hormone medicine such as the combined pill. If medicine does not help, procedures range from removing the fibroids to blocking their blood supply so they shrink. If you plan to have children, ask how each option could affect that.

## Why it is worth treating heavy bleeding
Untreated heavy bleeding from fibroids can cause iron deficiency anaemia.

See a doctor if you have symptoms, if they affect your daily life, or if painkillers are not helping.''',
  ),

  // ── Life stages ───────────────────────────────────────────────────────────
  Article(
    id: 'first-periods',
    title: 'First Periods',
    category: ArticleCategory.lifeStages,
    icon: AppIcons.school,
    readMinutes: 4,
    standfirst: 'What to expect, and when to ask for help.',
    body:
        '''Periods usually start at around age 12, but anywhere from 8 upwards is normal. Starting later is not usually a cause for concern, and most people have regular periods by 16 to 18.

## What a first period is like
It might not last long. It can take some months for your body to settle into a pattern. Once settled, periods usually come every 23 to 35 days and last 2 to 7 days.

## How much blood
It might seem like a lot, but it is only about 20 to 90 ml, around 1 to 5 tablespoons. It often shows as a reddish-brown stain rather than a sudden gush.

## Products
Pads, tampons, menstrual cups and period underwear are all safe from your first period. Many people start with pads, because tampons and cups can take some getting used to. A tampon cannot get lost inside you; the vagina holds it in place and the string stays outside.

## Getting ready
- Talk to a parent or an adult you trust about what to expect
- Carry pads or tampons in your bag before your first period
- Keep spare underwear at school, or ask a teacher or school nurse if you are caught out

## See a doctor if
- Periods have not started by age 15, or by 13 if there are no other signs of puberty
- Period pain is so bad that it affects your daily life
- Periods are so heavy they get in the way of everyday life

Aspirin should not be taken by anyone under 16.''',
  ),
  Article(
    id: 'first-three-years',
    title: 'Your First Three Years of Periods',
    category: ArticleCategory.lifeStages,
    icon: AppIcons.calendar,
    readMinutes: 3,
    standfirst: 'Why early cycles jump around, and when to ask about them.',
    body:
        '''Your body needs time to settle into a cycle. Adult numbers do not fit the first few years.

## The first year
Irregular cycles are expected in the first year after your first period. Long gaps and early periods are both common.

## Years one to three
Cycles anywhere from **21 to 45 days** are in the expected range. That is a much wider range than for adults.

## After three years
The adult range starts to apply: about **21 to 35 days**, with at least eight periods a year.

## What this means for estimates
Any estimate is a rough guide while your cycle settles. Keep a pad with you rather than planning around a date.

## Ask a doctor if
- You have missed three periods in a row
- Your periods have not started by age 15
- Bleeding lasts longer than 7 days
- Pain or bleeding gets in the way of school, sleep or sport

You can bring someone with you, and you can ask to speak to the doctor on your own.''',
    reviewed: DateTime(2026, 12, 25),
  ),
  Article(
    id: 'periods-at-school',
    title: 'Periods at School',
    category: ArticleCategory.lifeStages,
    icon: AppIcons.school,
    readMinutes: 3,
    standfirst: 'Leaks, cramps, sport, and who to tell.',
    body: '''## If it starts and you have nothing with you
Folded toilet paper in your underwear works for a short while. A teacher, school nurse or friend can usually help you find a pad.

## A small kit
- Two or three pads, or whatever you use
- Spare underwear
- A small bag for used products
- Something for pain, if an adult at home has agreed it and your school allows it

## If you leak
It happens to almost everyone who has periods. Tie a jumper around your waist and ask to go to the toilet. You do not have to explain why.

## Cramps in class
Warmth, stretching and moving around can ease cramps. Ask a pharmacist or an adult you trust about pain relief. Aspirin is not for anyone under 16.

## Sport and swimming
You can do any sport on your period. For swimming, a tampon, cup or period swimwear works better than a pad. Change tampons as often as the pack says, usually every 4 to 8 hours.

## Pain that keeps you home
Missing school because of period pain is common, but it is not something you have to put up with. It can be treated, and sometimes there is a cause worth finding. Write down the days and what you missed, then see a doctor.

>! Get medical help today if pain is severe and painkillers have not helped, or if you soak through a pad every hour for more than 2 hours.''',
    reviewed: DateTime(2026, 12, 25),
  ),
  Article(
    id: 'menopause-hrt',
    title: 'Menopause and HRT',
    category: ArticleCategory.lifeStages,
    icon: AppIcons.goalPerimenopause,
    readMinutes: 6,
    standfirst: 'What changes, what helps, and the current view on HRT risks.',
    body:
        '''Menopause is when periods stop because hormone levels fall. It is diagnosed once you have not had a period for 12 months, and it usually happens between 45 and 55.

## Early and premature menopause
Menopause before 45 is called early, and before 40 premature. It can happen naturally or after treatment for other conditions. If you are under 45 and think you have menopause symptoms, see a doctor.

## Symptoms
Hot flushes and night sweats, sleep problems, mood changes and brain fog, vaginal dryness, more urinary infections, joint pain and changes to skin and hair are all common. Some people have very few symptoms. People from a Black ethnic background are more likely to have hot flushes that are severe and last longer.

## Hormone replacement therapy (HRT)
HRT replaces oestrogen and progesterone. It is the main treatment for symptoms for those who need it, and it helps prevent osteoporosis. Symptoms often improve within days or weeks.

## The current view on risks
The NHS says the benefits usually outweigh the risks for people under 60 with symptoms who are not at high risk of breast cancer or blood clots.
- **Breast cancer:** combined HRT slightly increases risk: around 5 extra cases per 1,000 women taking it for 5 years. Oestrogen-only HRT has little or no increase.
- **Blood clots:** HRT tablets slightly increase the risk; patches, sprays and gels do not.

HRT may not be suitable after breast, ovarian or womb cancer, or with untreated high blood pressure or liver disease. A doctor can talk through your own risks.

>! Contact a doctor if you have any vaginal bleeding after 12 months without a period.''',
  ),

  // ── Contraception ─────────────────────────────────────────────────────────
  Article(
    id: 'contraception-effectiveness',
    title: 'How Well Contraception Works',
    category: ArticleCategory.contraception,
    icon: AppIcons.shield,
    readMinutes: 5,
    standfirst: 'Effectiveness with perfect use, and with everyday use.',
    body:
        '''Many methods are very effective when used exactly as instructed, and less effective in everyday use, when pills are missed or condoms slip. These are the NHS figures.

## Over 99% effective, not dependent on daily use
- Implant
- Hormonal coil (IUS)
- Copper coil (IUD)
- Female sterilisation and vasectomy

## Over 99% with perfect use, less in everyday use
- **Combined pill, patch and vaginal ring:** about 91% in everyday use, so around 9 in 100 people get pregnant in a year
- **Progestogen-only pill:** about 91% if not always taken correctly
- **Injection:** about 94% if an injection is late

## Barrier methods
- **External condoms:** up to 98% with perfect use, about 82% in everyday use
- **Internal condoms:** up to 95% with perfect use, about 79% in everyday use
- **Diaphragms and caps:** about 92 to 96% with perfect use

## Fertility awareness
91 to 99% when taught by an expert and followed exactly; about 76% otherwise.

## After a birth
The lactational amenorrhoea method is over 99% effective in the first 6 months if followed exactly, and about 98% otherwise.

## Protection from infections
Using a condom every time is the best way to protect against HIV and other sexually transmitted infections. Other methods do not protect against them.''',
  ),
  Article(
    id: 'emergency-contraception',
    title: 'Emergency Contraception',
    category: ArticleCategory.contraception,
    icon: AppIcons.clock,
    readMinutes: 3,
    standfirst: 'The options, the time limits, and where to get it.',
    body:
        '''Emergency contraception can stop a pregnancy after sex without contraception, or when contraception may have failed. It needs to be used within **3 to 5 days**, and the sooner the better.

## The copper coil (IUD)
- The most effective type of emergency contraception
- Can be fitted up to 5 days (120 hours) after sex
- Needs an appointment with a trained nurse or doctor
- Can stay in as your regular contraception for 5 or 10 years

## The emergency pill
- Levonorgestrel must be taken within 3 days (72 hours)
- Ulipristal acetate must be taken within 5 days (120 hours)

## Ask the pharmacist about
- Which pill fits your timing. Ulipristal works better than levonorgestrel from day 3 to day 5
- Your weight. Levonorgestrel may work less well at a higher body weight
- What to do if you vomit within 3 hours of taking it
- When to start or restart hormonal contraception. After ulipristal you wait 5 days

Take a pregnancy test if you have not had a bleed within 3 weeks.

## Where to get it
Pharmacies, sexual health clinics and doctors. Rules and prices differ by country. In the UK it is free from most clinics and pharmacies.

Emergency contraception is not a regular method. A clinic can help you find one that suits you.''',
  ),

  // ── Pregnancy ─────────────────────────────────────────────────────────────
  Article(
    id: 'pregnancy-tests',
    title: 'When to Take a Pregnancy Test',
    category: ArticleCategory.pregnancy,
    icon: AppIcons.bloodTest,
    readMinutes: 3,
    standfirst: 'Timing, how tests work, and reading the result.',
    body:
        '''Pregnancy tests detect a hormone called hCG, which the body starts producing around 6 days after fertilisation.

## When to test
- Most tests work from the **first day of a missed period**
- If you do not know when your period is due, test at least **21 days** after you last had unprotected sex
- Some very sensitive tests can be used before a missed period
- You can use urine from any time of day

## Reading the result
A positive result is almost certainly correct. A negative result is less reliable, especially if you tested too early or did not follow the instructions. Some medicines can affect results.

If you get a negative result but still think you are pregnant, wait a few days and test again. If a second test is negative and your period has still not come, speak to a doctor.

## On the pill
Hormonal contraception does not stop a pregnancy test from working.

## Where to get one
From pharmacies and supermarkets, or free from some sexual health services.''',
  ),
  Article(
    id: 'early-pregnancy',
    title: 'Early Signs of Pregnancy',
    category: ArticleCategory.pregnancy,
    icon: AppIcons.pregnancy,
    readMinutes: 4,
    standfirst: 'Common early symptoms, and the ones that need help.',
    body:
        '''Early signs usually start around **4 to 6 weeks** of pregnancy. Not everyone has all of them.

## Common early signs
- A missed period
- A bleed like a very light period around when a period is due (implantation bleeding)
- Feeling or being sick, at any time of day
- Feeling very tired
- Sore, larger or tender breasts
- Needing to pee more often
- Constipation and more discharge
- A metallic taste, sensitivity to smells, or new cravings
- Mood changes

A pregnancy test is the way to find out.

## Bleeding in pregnancy
Bleeding is not always serious but can sometimes need urgent treatment, so it is important to get advice. If you are less than 20 weeks pregnant, an early pregnancy unit may help.

## Ectopic pregnancy
Around 1 in 90 pregnancies in the UK is ectopic, where the pregnancy implants outside the womb, usually in a fallopian tube. Symptoms tend to appear between weeks 4 and 12.

>! Get medical advice today if you might be pregnant and have a combination of tummy pain low down on one side, vaginal bleeding or brown watery discharge, pain in the tip of your shoulder, or discomfort when peeing or pooing, even without a positive test.

>! Call your local emergency number or go to an emergency department for a combination of sharp, sudden, intense tummy pain, feeling very dizzy or fainting, feeling sick, and looking very pale.''',
  ),
  Article(
    id: 'pregnancy-week-guide',
    title: 'Pregnancy, Week by Week',
    category: ArticleCategory.pregnancy,
    icon: AppIcons.weekByWeek,
    readMinutes: 3,
    standfirst:
        'How pregnancy is divided, and where our weekly notes come from.',
    body:
        '''Pregnancy is usually described in three trimesters, and CycleCare's pregnancy mode follows the same structure.

## The three trimesters
- **First trimester, weeks 4 to 12:** early pregnancy symptoms, and early growth and development
- **Second trimester, weeks 13 to 27:** about a third of the way through, and many people are past the worst of early symptoms
- **Third trimester, weeks 28 to 41:** the final stretch, with around 12 weeks to go

## Vaccinations offered in pregnancy in the UK
- Flu vaccine in autumn or winter, at any stage
- Whooping cough vaccine, usually around week 20
- RSV vaccine, usually around week 28

## About our weekly notes
CycleCare's week-by-week notes are general background, organised the same way as the NHS week-by-week guide linked below. They cannot replace your antenatal appointments, and every pregnancy is different.

If you are worried about your health or your baby's health at any time, contact your midwife, maternity unit or doctor.''',
  ),
  Article(
    id: 'after-birth',
    title: 'Periods and Fertility After Birth',
    category: ArticleCategory.pregnancy,
    icon: AppIcons.baby,
    readMinutes: 4,
    standfirst: 'Bleeding after birth, when periods return, and contraception.',
    body: '''## Bleeding after birth
Bleeding after birth, called lochia, is heavy at first. It can look redder and heavier while breastfeeding, because feeding makes the womb contract. Over a few weeks it turns brownish and gradually stops.

Use pads rather than tampons or menstrual cups until after your 6-week postnatal check, to lower the risk of infection while you heal.

## When periods come back
It varies. With bottle feeding, or a mix of bottle and breastfeeding, a first period can come as soon as **5 to 6 weeks** after birth. With full breastfeeding, including at night, periods may not return until you start to breastfeed less.

## You can get pregnant before your first period
Pregnancy is possible from **3 weeks** after birth, even while breastfeeding and before periods return. The NHS advises starting contraception within 21 days of giving birth if you do not want to get pregnant.

## Contraception choices
The implant, injection, progestogen-only pill and condoms can be started straight after birth, including while breastfeeding. An IUD or IUS can be fitted within 48 hours of the birth, or otherwise from 4 weeks after it. Other methods have waiting times. Fully breastfeeding a baby under 6 months can also prevent pregnancy if the lactational amenorrhoea method is followed exactly.

## Warning signs, for a year after birth
>! Get medical help straight away for heavy bleeding or large clots, a severe headache or one that will not go away, changes in your sight, chest pain, trouble breathing, a temperature of 38 °C or higher, swelling or pain in one leg, or thoughts of harming yourself or your baby. Say that you gave birth recently.

CycleCare can start predicting again once you log your first period after birth.''',
  ),

  // ── Wellbeing and sexual health ───────────────────────────────────────────
  Article(
    id: 'period-products',
    title: 'Period Products and Toxic Shock Syndrome',
    category: ArticleCategory.wellbeing,
    icon: AppIcons.box,
    readMinutes: 4,
    standfirst: 'Choosing products, and a rare risk worth knowing.',
    body: '''## The main options
- **Pads:** absorbent strips that stick to underwear, in many sizes; reusable washable pads exist too
- **Tampons:** inserted into the vagina to absorb blood, with or without an applicator
- **Menstrual cups:** silicone cups that collect rather than absorb blood, and can be washed and reused
- **Period underwear:** absorbent, leak-resistant and washable

All are safe to use from a first period. A tampon cannot get lost inside you.

## If a tampon will not come out
It can turn sideways or move higher up. A doctor or sexual health clinic can remove it.

## Toxic shock syndrome (TSS)
TSS is rare but life-threatening. It can happen when using a tampon or menstrual cup, and symptoms come on quickly: a high temperature, muscle aches, a sandpaper-like rash and flu-like symptoms.

## Lowering the risk
- Wash your hands and follow the instructions for tampons, cups, caps and diaphragms
- Do not leave them in longer than recommended; for tampons this is usually every 4 to 8 hours

>! If you have possible TSS symptoms, remove the tampon or cup and get urgent medical help. Call your local emergency number for confusion, a rash that does not fade under a glass, difficulty breathing, or large areas of peeling skin.''',
  ),
  Article(
    id: 'cycle-syncing',
    title: 'Cycle Syncing: What the Research Shows',
    category: ArticleCategory.wellbeing,
    icon: AppIcons.science,
    readMinutes: 4,
    standfirst: 'Plans built around phases are popular. The evidence is thin.',
    body:
        '''Cycle syncing means changing food, exercise or work to match the phase of your cycle. It is widely sold. Here is what studies have found so far.

## Exercise performance
A 2020 review pooled 78 studies. Performance in the first days of a cycle was lower by a trivial amount, and most of the studies were low quality. The authors said general advice by phase cannot be given, and suggested going by how you respond.

## Building muscle
A small study of 12 people compared strength training in two phases. Muscle building after exercise was the same in both.

## Thinking and focus
A 2025 analysis of 102 articles found no solid evidence that thinking skills shift across the cycle.

## Seed cycling
A 2025 review found 10 small, short studies, mostly without strong controls. The results were hopeful, but the studies cannot show that the seeds were the cause.

## What this does not mean
Averages hide people. Cramps, heavy bleeding, poor sleep or low mood before a period can change what you feel able to do, and resting then is reasonable.

>> Your own record beats a general plan.

## If you want to test it
Log energy, sleep and how exercise felt for three cycles. If the same days are harder each time, plan around those days.''',
    reviewed: DateTime(2026, 12, 25),
  ),
  Article(
    id: 'sexual-health',
    title: 'Sexual Health Basics',
    category: ArticleCategory.sexualHealth,
    icon: AppIcons.shield,
    readMinutes: 4,
    standfirst: 'STIs, testing and screening, in plain terms.',
    body:
        '''Sexually transmitted infections (STIs) are common, can pass on during sex or sexual contact, and can usually be treated.

## Many have no symptoms
Many STIs cause no symptoms. Most people with chlamydia, for example, have none. Testing is the only way to know.

## Possible symptoms
- Unusual discharge from the vagina, penis or anus
- Pain when peeing
- Lumps, a rash, blisters, sores or warts around the genitals or anus
- Itching, or unusual vaginal bleeding

## Testing
STIs can take up to **7 weeks** after unprotected sex to show on a test. Sexual health clinics usually see you without a referral, and self-test kits for some infections can be done at home.

## Go to a sexual health clinic if
- You think you may have an STI, or a partner has symptoms
- You are worried after sex without a condom or dental dam
- You are pregnant and have symptoms
- You are having sex with new partners

## Protection
Using a condom every time is the best way to protect against HIV and other STIs.

## Cervical screening
Cervical screening checks for high-risk types of HPV that can cause cell changes in the cervix. It helps prevent cancer; it is not a test for cancer. In England, women and people with a cervix aged 25 to 64 are invited every 5 years.''',
  ),
  Article(
    id: 'when-to-get-help',
    title: 'When to See a Doctor About Your Cycle',
    category: ArticleCategory.wellbeing,
    icon: AppIcons.clinician,
    readMinutes: 4,
    standfirst: 'A single checklist drawn from NHS guidance.',
    body:
        '''Most cycle changes are not serious, but some are worth an appointment, and a few need urgent help.

## Book an appointment if
- Your periods are irregular, or your usual pattern changes
- You have missed 3 periods in a row and are not pregnant
- Periods last longer than 7 days, or are heavy enough to affect your life
- Period pain stops your usual activities, or periods become more painful
- You bleed between periods or after sex
- You have pain during sex or when peeing or pooing
- You have bleeding after 12 months without a period

## Get urgent medical advice if
- Pelvic or period pain is severe or worse than usual and painkillers have not helped
- You might be pregnant and have bleeding or tummy pain
- You have possible signs of toxic shock syndrome while using a tampon or cup

>! Call your local emergency number for a sudden, extremely painful headache, or if you have symptoms such as confusion, difficulty breathing or a rash that does not fade under a glass.

## Bring your records
A diary of at least 2 cycles (start dates, flow, pain and symptoms) gives a clinician far more to work with than memory. CycleCare's health report can prepare one for you to share.''',
  ),
]);
