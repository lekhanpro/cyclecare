import '../../../core/theme/app_icons.dart';
import 'article.dart';

// ─────────────────────────────────────────────────────────────────────────────
// The original 26 articles, re-verified in December 2026
//
// Ids and order are unchanged so bookmarks and reading progress survive. The
// text was checked sentence by sentence against the sources attached in
// `article_sources.dart`; where a source disagreed with the old copy, the copy
// changed. Notable corrections:
//
//  • blood loss per period is 20 to 90 ml (NHS), not 30 to 80
//  • sperm can survive up to 7 days (NHS), not 5
//  • the luteal phase averages about 12 to 13 days in large datasets, not 14
//  • the last day of fertile mucus is "almost always within 4 days" of
//    ovulation, not "within a day either side"
//  • PCOS is now called polyendocrine metabolic ovarian syndrome (PMOS)
//  • PMDD prevalence is given from the 2024 meta-analysis (3.2% confirmed)
//  • claims no fetched source supported (libido as a fertile sign, menstrual
//    migraine being "without aura", phase-specific micronutrients, the
//    hypothalamic mechanism of stress) were removed
//
// test/fixtures/pre_migration_articles.json mirrors this file; edit both
// together. Content rules: describe, name what is worth getting checked, stop
// there. No dosages, no diagnoses, no "you have".
// ─────────────────────────────────────────────────────────────────────────────

/// The 26 articles that predate the library expansion, in their original
/// order.
final List<Article> kCoreArticles = List.unmodifiable(<Article>[
  Article(
    id: 'cycle-phases',
    title: 'The Phases of Your Cycle',
    category: ArticleCategory.basics,
    icon: AppIcons.cycle,
    readMinutes: 6,
    standfirst: 'What happens across a cycle, and which part varies most.',
    body:
        '''A menstrual cycle runs from the first day of one period to the day before the next. Day 1 is the first day of bleeding.

## Menstruation
If no pregnancy has started, oestrogen and progesterone fall, and the womb lining comes away and leaves the body as a period. Bleeding usually lasts 2 to 7 days.

## The follicular phase
From day 1 until ovulation, rising oestrogen helps an egg mature in the ovary and the womb lining starts to thicken again. In a very large study of app-logged cycles this phase averaged about **17 days**, and it is the part of the cycle that varies most.

## Ovulation
A surge of luteinising hormone (LH) from the brain tells the ovary to release an egg. The egg survives for about **12 to 24 hours**.

## The luteal phase
After ovulation, progesterone prepares the womb lining for a possible pregnancy. The NHS gives the time from ovulation to the next period as around 10 to 16 days, and the same large study found an average of about **12.4 days**, shorter than the 14 days textbooks often assume.

## Why your cycle is not a fixed 28 days
Only about 13% of cycles in that study were exactly 28 days long. Because most of the variation comes before ovulation, a later ovulation simply means a later period. That is why CycleCare shows estimates as ranges and refines them from your own logged cycles.''',
  ),
  Article(
    id: 'cycle-length',
    title: 'What Counts as a Normal Cycle',
    category: ArticleCategory.basics,
    icon: AppIcons.calendarRange,
    readMinutes: 4,
    standfirst: 'The normal range is wider than most people are told.',
    body:
        '''A cycle is counted from the first day of one period to the first day of the next. The NHS describes cycles from **21 to 35 days** as normal. The international gynaecology federation, FIGO, uses a slightly wider clinical range of **24 to 38 days**.

## How much variation is normal
FIGO describes cycles as regular when the gap between your shortest and longest cycle is up to **7 to 9 days**, depending on age. It also describes bleeding of up to **8 days** as normal.

## Worth raising with a doctor
- Cycles that are often shorter than 21 days or longer than 35 days
- Periods lasting longer than 7 days
- Missing your period 3 times in a row
- Bleeding between periods
- A change in your usual pattern

## Things that can shift a cycle
Puberty and the approach to menopause, pregnancy, hormonal contraception, stress, losing or gaining a lot of weight, and exercising a lot can all change cycle length.

This is general information, not a diagnosis. A logged history of your start dates is the most useful thing to bring to an appointment.''',
  ),
  Article(
    id: 'reading-flow',
    title: 'Reading Your Flow',
    category: ArticleCategory.basics,
    icon: AppIcons.period,
    readMinutes: 4,
    standfirst: 'Colour, amount and clots: what is ordinary and what is not.',
    body:
        '''Most people lose about **20 to 90 ml** of blood during a period, roughly 1 to 5 tablespoons. Bleeding tends to be heaviest in the first 2 days.

## Colour
When a period is at its heaviest the blood is red. On lighter days it may be pink or brown.

## Signs a period may be heavy
- Changing a pad or tampon every 1 to 2 hours
- Needing two types of period product at once
- A period lasting more than 7 days
- Clots larger than about 2.5 cm, the size of a 10p coin
- Bleeding through to clothes or bedding
- Feeling tired or short of breath a lot

## Discharge between periods
Normal discharge is clear or white and has no strong smell. A change in smell, colour or texture, itching or soreness can be a sign of an infection and is worth getting checked rather than self-diagnosed.

## What to log
Flow level, how often you change products and any pain give a clinician a clearer picture than memory can.''',
  ),
  Article(
    id: 'hormones-101',
    title: 'The Hormones Behind Your Cycle',
    category: ArticleCategory.basics,
    icon: AppIcons.microscope,
    readMinutes: 5,
    standfirst: 'Four messengers, and what each one is doing.',
    body:
        '''Your cycle is controlled by hormones from the brain and the ovaries.

## Follicle-stimulating hormone (FSH)
Released by the pituitary gland in the brain, FSH helps follicles in the ovary grow early in the cycle.

## Oestrogen
Made as follicles grow, rising oestrogen helps an egg develop and thickens the womb lining. It also makes cervical mucus wetter, clearer and more slippery, which helps sperm travel.

## Luteinising hormone (LH)
Also from the pituitary. An LH surge triggers the release of an egg, usually within about a day and a half. Ovulation tests look for this surge in urine.

## Progesterone
After ovulation, progesterone prepares the womb lining for a possible pregnancy. It also raises resting body temperature slightly, which is why temperature charts can confirm that ovulation has happened.

## The end of a cycle
If no pregnancy starts, oestrogen and progesterone fall. Very low levels of both signal the body to begin a period.''',
  ),
  Article(
    id: 'fertile-window',
    title: 'The Fertile Window',
    category: ArticleCategory.fertility,
    icon: AppIcons.fertile,
    readMinutes: 4,
    standfirst: 'When pregnancy is possible, and why it is hard to pin down.',
    body:
        '''The fertile window is usually described as **six days**: the five days before ovulation and the day of ovulation itself.

## Why six days
Sperm can survive inside the body for several days (the NHS says up to 7) while an egg lives for only 12 to 24 hours. Pregnancy is most likely from sex in the three days before and on the day of ovulation.

## It moves more than calendars assume
In a well-known study of 696 cycles, the fertile window fell entirely within days 10 to 17 for only about **30%** of women. On every day from day 6 to day 21 there was at least a 10% chance of being in the fertile window, even for people with regular cycles.

## Signs that ovulation may be near
- Discharge becoming thinner, clearer and stretchy, like raw egg white
- A positive ovulation (LH) test
- For some people, a twinge of pain on one side of the lower tummy

## An important limitation
A calendar estimate is not contraception. Natural family planning is 91 to 99% effective only when it is taught by an expert and followed exactly, and about 76% effective when it is not.''',
  ),
  Article(
    id: 'bbt',
    title: 'Basal Body Temperature',
    category: ArticleCategory.fertility,
    icon: AppIcons.temperature,
    readMinutes: 5,
    standfirst: 'A daily reading that confirms ovulation after it happens.',
    body:
        '''Basal body temperature (BBT) is your temperature at rest, taken first thing in the morning before any activity.

## What to look for
After ovulation, progesterone raises BBT by about **0.2 to 0.5 °C** (roughly 0.4 to 0.9 °F). A rise is usually counted once three readings in a row sit above the previous six by at least 0.2 °C.

## When the rise happens
The rise usually appears between one day before and two days after ovulation, though it can vary more than this.

## The honest limitation
BBT confirms that ovulation has **already** happened. It cannot tell you in advance that your fertile days are starting, so on its own it is not a way to avoid pregnancy.

## Getting readable data
- Measure at the same time each morning, before getting up
- Read the trend over several days rather than any single number
- Note anything that may have disturbed a reading, so you can discount it

If you use fertility awareness to avoid pregnancy, it needs to be learned from an expert and usually combines temperature with other signs.''',
  ),
  Article(
    id: 'cervical-mucus',
    title: 'Cervical Mucus as a Signal',
    category: ArticleCategory.fertility,
    icon: AppIcons.water,
    readMinutes: 4,
    standfirst: 'A fertility sign that changes before ovulation, not after.',
    body:
        '''Cervical mucus changes through the cycle in response to oestrogen and progesterone. Unlike temperature, it changes **before** ovulation.

## The pattern
- Early in the cycle, before oestrogen rises, mucus is thick and does not help sperm move
- As oestrogen rises, fertile types of mucus are made
- Near ovulation it becomes clear, slippery and stretchy, like raw egg white
- After ovulation, progesterone makes it thick and less fertile again

## The peak day
The last day of clear, slippery, stretchy mucus is most often the day of ovulation, and almost always within 4 days of it. Chances of conceiving are highest on days with this kind of mucus.

## How to observe
You can notice it as discharge at the vulva or as the feeling when you wipe. A few cycles of notes will show you your own pattern.

## When it is not your cycle
Discharge that smells fishy, looks green, yellow or frothy, is thick and white like cottage cheese, or comes with itching, soreness or pain can be a sign of an infection. A doctor, pharmacist or sexual health clinic can help.''',
  ),
  Article(
    id: 'lh-tests',
    title: 'Ovulation Tests and the LH Surge',
    category: ArticleCategory.fertility,
    icon: AppIcons.science,
    readMinutes: 4,
    standfirst: 'How strips work, and where they can mislead.',
    body:
        '''Ovulation tests detect a rise in luteinising hormone (LH) in urine. A positive result means ovulation is likely within the next **24 to 36 hours**, though this is not true for everyone.

## Getting a usable result
- Start testing a few days before you expect to ovulate; with a 28-day cycle that is around day 11
- Follow the kit's instructions; most LH strips do not need first-morning urine
- Avoid drinking a lot just before testing, which dilutes the sample
- The surge counts from your **first** positive test

## Where tests can mislead
- An LH surge usually leads to ovulation, but not always, and ovulation can happen without a surge being detected
- You can miss a short surge if you skip a day
- Irregular cycles make the surge harder to catch
- Hormonal contraception, hormone therapy and some fertility medicines change LH levels

Because LH tests only show the last day or two of the fertile window, some people pair them with cervical mucus observations or temperature to confirm ovulation.

If you have been trying to conceive for a while, or your tests never turn positive, a doctor can help.''',
  ),
  Article(
    id: 'cramps',
    title: 'Why Cramps Happen',
    category: ArticleCategory.symptoms,
    icon: AppIcons.cramps,
    readMinutes: 5,
    standfirst: 'What causes period pain, and what tends to help.',
    body:
        '''More than half of people who have periods get some pain around their period. It happens when the womb tightens to shed its lining, and a hormone-like substance made in the womb, **prostaglandin**, is thought to play a role.

## What it feels like
Pain usually starts just before or at the start of a period and lasts up to 3 days. It can be a dull ache or sharp cramps that spread to the back and thighs.

## Things that can help
- A warm bath, or a heat pad or wrapped hot water bottle on your tummy
- Exercise. Studies of people who exercised about three times a week found less period pain, though the evidence is low quality
- Massaging your tummy and back
- Anti-inflammatory painkillers such as ibuprofen help about half of people, against about 1 in 5 on a dummy pill. Ask a pharmacist first if you have asthma, stomach, kidney or heart problems, take blood thinners, or are or might be pregnant
- Cutting down on alcohol and not smoking

## When pain has another cause
Pain that develops later, after years of ordinary periods, can be linked to conditions such as endometriosis, adenomyosis, fibroids or pelvic inflammatory disease. A copper IUD can also cause period pain, especially in its first months.

>! Get medical advice today if pelvic or period pain is severe or worse than usual and painkillers have not helped.

See a doctor if pain stops your usual activities, if periods become more painful or heavier, or if you have pain during sex or when peeing or pooing.''',
  ),
  Article(
    id: 'pms-pmdd',
    title: 'PMS and PMDD',
    category: ArticleCategory.symptoms,
    icon: AppIcons.pms,
    readMinutes: 5,
    standfirst: 'Where premenstrual symptoms cross into a disorder.',
    body:
        '''Premenstrual syndrome (PMS) is the name for symptoms in the week or two before a period. More than 90% of women report some premenstrual symptoms.

## Common PMS symptoms
- Mood swings, irritability, low mood or anxiety
- Tiredness or trouble sleeping
- Bloating, breast tenderness and headaches
- Spotty skin, greasy hair and food cravings

## PMDD
Premenstrual dysphoric disorder (PMDD) is a more severe form, where symptoms make it hard to work, socialise or maintain relationships. A 2024 meta-analysis found confirmed PMDD in about **3%** of people studied; the figure is higher when it is not confirmed by daily tracking.

## Track before you talk
Keep a diary of symptoms for at least **2 cycles** and take it to a doctor. Daily logging shows whether symptoms follow your cycle in a way memory cannot.

## What can help
- Regular exercise and plenty of sleep
- A balanced diet, which some people find easier as smaller meals every 2 to 3 hours
- Yoga or meditation to reduce stress
- Not smoking and not drinking too much alcohol

A doctor can discuss treatments such as hormonal medicines, cognitive behavioural therapy or antidepressants.

>! If premenstrual weeks bring thoughts of harming yourself, contact a doctor or a crisis line straight away. Research links PMDD with a higher risk of suicidal thoughts, and help is available.''',
  ),
  Article(
    id: 'cycle-headaches',
    title: 'Cycle Headaches and Migraine',
    category: ArticleCategory.symptoms,
    icon: AppIcons.headache,
    readMinutes: 4,
    standfirst: 'When migraine follows your period.',
    body:
        '''Migraine attacks that happen just before or during a period are called **menstrual migraines**. They are often longer and more severe than attacks at other times.

## Patterns worth logging
- The cycle day each headache starts
- How long it lasts and how severe it is
- Any warning signs before it (aura)
- What you tried, and whether it helped

Logged headaches next to your periods show whether they follow your cycle.

## When to see a doctor
- You regularly get migraine before or during your period
- You get attacks more than once a week, or find them hard to control
- Aura symptoms last longer than 1 hour

## Contraception and aura
The combined pill, patch and ring are not recommended if you get migraine with aura, because of the risk of stroke. If you have aura and use one of them, contact your prescriber promptly.

>! Call your local emergency number for a headache that comes on suddenly and is extremely painful. Get urgent medical advice if an attack lasts longer than 72 hours.

Try not to take painkillers for headaches on more than 2 days a week, as this can make migraine harder to treat.''',
  ),
  Article(
    id: 'eating-with-cycle',
    title: 'Eating Well Through Your Cycle',
    category: ArticleCategory.nutrition,
    icon: AppIcons.nutrition,
    readMinutes: 4,
    standfirst: 'What the evidence supports, and where it runs out.',
    body:
        '''This article sticks to what health guidance supports: a varied, balanced diet, with attention to iron if your periods are heavy.

## Iron
Women aged 19 to 49 need about **14.8 mg** of iron a day. Good sources include red meat, beans such as kidney beans, edamame and chickpeas, nuts, dried fruit such as apricots, fortified breakfast cereals and soy bean flour. People with heavy periods are at higher risk of iron deficiency anaemia.

## Before a period
Many people get appetite changes or food cravings before a period. Some find that eating smaller meals every 2 to 3 hours helps with PMS.

## Supplements
Supplements such as vitamin B6, calcium, vitamin D and magnesium are sometimes suggested for PMS, but there is not much evidence that they work. Check with a doctor or pharmacist before taking supplements regularly, especially alongside other medicines.

## When to get advice
If you have symptoms of low iron, such as tiredness, shortness of breath or palpitations, or a history of restrictive eating, talk to a doctor or a registered dietitian rather than relying on a general article.''',
  ),
  Article(
    id: 'iron-energy',
    title: 'Iron, Blood Loss and Energy',
    category: ArticleCategory.nutrition,
    icon: AppIcons.bloodTest,
    readMinutes: 4,
    standfirst: 'Why heavy periods and exhaustion often travel together.',
    body:
        '''Iron deficiency anaemia is often caused by blood loss, and heavy periods are a common reason. Clinical guidelines on heavy menstrual bleeding recommend checking for iron deficiency.

## Signs of low iron
- Tiredness and lack of energy
- Shortness of breath
- Noticeable heartbeats (palpitations)
- Paler skin than usual
- Headaches
- Less often: hair loss, a sore tongue, restless legs, or wanting to eat non-food items such as ice

## Testing comes first
A doctor can check with a blood test. Ferritin, the body's iron store, is commonly measured too. If iron is low, treatment is usually iron tablets for around 6 months, alongside treating the cause.

## Food and absorption
Iron-rich foods include red meat, beans, nuts, dried fruit and fortified cereals. Guidelines note that tea and coffee can block iron absorption, and the NHS suggests orange juice may help when taking iron tablets.

>! Do not take high-dose iron supplements without advice. Doses over 20 mg can cause stomach side effects, and very high doses can be fatal to children, so keep supplements out of their reach.

Logged flow levels help a clinician judge whether bleeding explains your tiredness.''',
  ),
  Article(
    id: 'bloating-fluid',
    title: 'Bloating Before a Period',
    category: ArticleCategory.nutrition,
    icon: AppIcons.bloating,
    readMinutes: 3,
    standfirst: 'Common, usually temporary, and occasionally worth checking.',
    body:
        '''Some people feel bloated around the time of their period, and bloating is one of the most common symptoms of PMS. It usually improves once a period starts.

## What can help
- Exercising regularly, which helps digestion
- Eating smaller, more frequent meals instead of large ones
- Drinking plenty of water, and fewer fizzy drinks, alcohol and caffeine
- Foods high in soluble fibre, such as oats or linseed, if you are constipated
- Asking a pharmacist about remedies for constipation or trapped wind

## When bloating is not your cycle
Bloating can also come from constipation, food intolerances, coeliac disease or irritable bowel syndrome. Bloating that does not go away can occasionally be a sign of something more serious, such as ovarian cancer. That is a reason to get it checked, not to panic.

## See a doctor if
- You feel bloated regularly, or it does not go away
- You have bloating with weight loss you did not try for
- You have changed your diet and still keep feeling bloated

>! Call your local emergency number or go to an emergency department if bloating comes with a swollen stomach and severe tummy pain that started suddenly, or you are vomiting blood.''',
  ),
  Article(
    id: 'pcos',
    title: 'PMOS (formerly PCOS): The Basics',
    category: ArticleCategory.conditions,
    icon: AppIcons.conditions,
    readMinutes: 6,
    standfirst: 'A common hormone condition with a new name.',
    body:
        '''Polycystic ovary syndrome (PCOS) is now called **polyendocrine metabolic ovarian syndrome (PMOS)**, following an international expert consensus published in May 2026. The NHS now uses the new name. The condition and existing diagnoses have not changed.

## Why the name changed
The old name pointed to cysts on the ovaries, which are not always present. The new name reflects effects across several hormone systems and on metabolic health, such as blood sugar and heart risk.

## How common it is
The 2023 international guideline puts prevalence at about **10 to 13%** of reproductive-aged women.

## Common symptoms
- Irregular periods or long gaps between periods
- Excess hair growth, or hair loss
- Oily skin and acne
- Weight gain or difficulty losing weight
- Difficulty getting pregnant
- Depression or anxiety, and tiredness

## How it is assessed
A doctor may arrange blood tests to check hormone levels and insulin resistance, and an ultrasound of the ovaries if you are over 18. The 2023 guideline added an AMH blood test as an alternative to ultrasound in adults. Because the symptoms are common to other conditions, these tests also help rule them out.

## Managing it
There is no cure, but treatment helps. Options include hormonal contraception to regulate periods, medicines for hair growth, acne or fertility, and support with weight and mood. PMOS can raise the risk of type 2 diabetes, high blood pressure and heart disease, so regular check-ups matter.

A year of logged start dates is strong evidence of long or irregular cycles, and shows whether a treatment is helping.''',
  ),
  Article(
    id: 'endometriosis',
    title: 'Endometriosis: The Basics',
    category: ArticleCategory.conditions,
    icon: AppIcons.pain,
    readMinutes: 6,
    standfirst: 'When period pain has another cause.',
    body:
        '''Endometriosis is where cells similar to the lining of the womb grow in other parts of the body, most often around the ovaries, fallopian tubes and pelvis. It may affect more than **11%** of American women aged 15 to 44.

## Symptoms
- Period pain severe enough to stop normal activities
- Heavy periods
- Pain in the lower tummy and back at any time
- Pain when peeing or pooing, or during or after sex
- Extreme tiredness
- Difficulty getting pregnant, and low mood or anxiety

## Why diagnosis is slow
Symptoms overlap with adenomyosis, fibroids, pelvic inflammatory disease and irritable bowel syndrome. A recent systematic review found reported times to diagnosis ranging from a few months up to **12 years**. Tests can include an ultrasound, an MRI scan or a laparoscopy, a keyhole procedure. A normal scan does not rule endometriosis out.

## Treatment
There is no cure, but treatment can manage symptoms. Painkillers and hormone treatments are often tried first. Surgery can remove areas of endometriosis and may be offered when other treatments have not worked. Support for long-term pain, fatigue, fertility and mental health is part of care too.

## Bring your record
A doctor will ask about your symptoms in detail. A log of pain scores by cycle day, and what the pain stopped you doing, makes that conversation concrete.

See a doctor if you think you may have endometriosis, or if treatment has not helped. Asking for a referral or a second opinion is reasonable.''',
  ),
  Article(
    id: 'thyroid-cycle',
    title: 'Thyroid and Your Cycle',
    category: ArticleCategory.conditions,
    icon: AppIcons.speed,
    readMinutes: 4,
    standfirst: 'A small gland that can change your periods.',
    body:
        '''Thyroid problems are among the medical conditions that can make periods irregular or stop them.

## Underactive thyroid (hypothyroidism)
Symptoms can include irregular or heavy periods, extreme tiredness, feeling cold, weight gain, constipation, and dry skin, dry hair or hair loss. Hashimoto's disease, a common cause, is most common in women and usually starts between the ages of 30 and 50.

## Overactive thyroid (hyperthyroidism)
It is about 10 times more common in women than men and typically starts between 20 and 40. Symptoms can include nervousness, anxiety and irritability, tiredness, sensitivity to heat and weight loss.

## Why it gets checked
Missed or irregular periods with other symptoms, such as weight change, tiredness or skin changes, are a reason to see a doctor. A blood test can check how well your thyroid is working, and both conditions can be treated.''',
  ),
  Article(
    id: 'sleep-cycle',
    title: 'Sleep Across Your Cycle',
    category: ArticleCategory.wellbeing,
    icon: AppIcons.sleep,
    readMinutes: 4,
    standfirst: 'Why the same routine can sleep differently before a period.',
    body:
        '''Many studies find that sleep problems are reported more often around a period: the last few days before it and the first few days of bleeding. Not every study finds this, and individual experiences vary.

## What may be going on
Changes in progesterone and oestrogen late in the cycle, rather than their absolute levels, may matter for sleep quality. After ovulation, body temperature runs about 0.3 to 0.7 °C higher, and the usual drop in temperature overnight is smaller. People with irregular cycles report more sleep difficulties.

## Habits that help any week
- Aim for the 7 to 9 hours most adults need
- Go to bed and wake up at around the same time each day
- Avoid caffeine late in the day; the NHS suggests no tea or coffee in the 6 hours before bed
- Make your bedroom comfortable, and put your phone away before bed
- Treat period pain before bed rather than after it wakes you

If you regularly find it hard to fall asleep, stay asleep or wake too early, talk to a doctor.''',
  ),
  Article(
    id: 'movement-cycle',
    title: 'Exercise and Your Cycle',
    category: ArticleCategory.wellbeing,
    icon: AppIcons.exercise,
    readMinutes: 4,
    standfirst: 'Consistency matters more than perfect timing.',
    body:
        '''Gentle exercise such as walking, swimming, yoga or cycling is one of the things the NHS suggests for easing period pain, and regular exercise is recommended for PMS.

## How much
Adults are advised to do at least **150 minutes** of moderate activity or 75 minutes of vigorous activity a week, plus strengthening activities on at least 2 days.

## Listen to your own pattern
Energy and motivation can feel different across a cycle. Logging how sessions feel alongside your cycle for a few months shows your own pattern, which is more useful than a general template.

## A signal to take seriously
Exercising too much is one of the causes of missed or late periods. If your periods stop while you are training hard, see a doctor. It is not a sign of fitness.

## On heavy or painful days
Walking and gentle movement are legitimate training, and may ease cramping.''',
  ),
  Article(
    id: 'stress-late',
    title: 'Stress and a Late Period',
    category: ArticleCategory.wellbeing,
    icon: AppIcons.wellbeing,
    readMinutes: 4,
    standfirst: 'A common reason for a late period, but not the only one.',
    body:
        '''Stress is one of the common causes of a late or missed period. In large datasets, most of the variation in cycle length comes from the time **before** ovulation, so a cycle where ovulation comes later ends with a later period.

## Other common causes
- Pregnancy
- The start of perimenopause, usually between 45 and 55
- PMOS (formerly PCOS) or thyroid problems
- Sudden weight loss, being overweight, or exercising too much
- Some hormonal contraception, and breastfeeding

## If pregnancy is possible
A pregnancy test is the quickest way to rule out the most common explanation.

## When to see a doctor
- You have missed your period 3 times in a row
- You have missed a period and also have weight changes, tiredness, facial hair growth, or dry or oily skin
- Your periods have become irregular

## Easing the load
Being active, breathing exercises and talking to people you trust can help with stress. If stress is affecting your daily life, talk to a doctor. Talking therapies can help too.''',
  ),
  Article(
    id: 'real-world-cycles',
    title: 'What 600,000 Cycles Showed',
    category: ArticleCategory.basics,
    icon: AppIcons.chart,
    readMinutes: 4,
    standfirst:
        'A large study of real app data, and why 28 days is not the rule.',
    body:
        '''A 2019 study in **npj Digital Medicine** analysed 612,613 ovulatory cycles logged by 124,648 users of a fertility app that tracks temperature and LH tests.

## The 28-day cycle is not the norm
The average cycle was **29.3 days**, and only **13%** of cycles were exactly 28 days long.

## Most of the variation is before ovulation
The phase before ovulation averaged 16.9 days and ranged widely, roughly from 10 to 30 days. The phase after ovulation averaged 12.4 days, roughly from 7 to 17 days.

## Cycles change with age
From age 25 to 45, the average cycle got about 0.18 days shorter each year, mostly because the phase before ovulation shortened. Variation between cycles rose markedly after 40.

## What this means for you
Estimates built on your own logged cycles are more useful than a textbook 28 days, and they should come with a range. A separate study found the fertile window fell entirely within days 10 to 17 for only about 30% of women.

The full paper is linked below.''',
  ),
  Article(
    id: 'irregular-periods',
    title: 'When Your Cycle Is Irregular',
    category: ArticleCategory.basics,
    icon: AppIcons.calendarRange,
    readMinutes: 4,
    standfirst:
        'Some variation is normal. Here is when it is worth a closer look.',
    body:
        '''The NHS describes periods as irregular when the gap between them is less than 21 days or more than 35 days. Irregular periods are not usually a sign of a problem.

## Common reasons a cycle shifts
- Puberty, and the approach to menopause
- Pregnancy. A missed period is often an early sign
- Hormonal contraception such as the progestogen-only pill, injection or IUS
- Losing or gaining a lot of weight
- Stress and anxiety, or exercising too much
- Conditions such as PMOS (formerly PCOS) or thyroid problems

## When to see a doctor
- Your periods are irregular, or your usual pattern changes
- Your periods last longer than 7 days
- You also have weight gain, tiredness, facial hair growth, or dry or oily skin
- You bleed between periods
- Your periods are irregular and you are struggling to get pregnant

## Trying for a baby
Irregular cycles can make it harder to know when you ovulate. The NHS suggests having sex every 2 or 3 days through the cycle if you are trying to conceive.

## How logging helps
A record of start dates turns "my periods are all over the place" into a pattern a clinician can read.''',
  ),
  Article(
    id: 'heavy-periods',
    title: 'Heavy Periods',
    category: ArticleCategory.symptoms,
    icon: AppIcons.waves,
    readMinutes: 5,
    standfirst:
        'How to tell if your flow is heavy, and why it is worth checking.',
    body:
        '''Many people have heavy periods, also called menorrhagia, and they may be normal for you. Clinically, heavy bleeding is defined by its effect on you: bleeding that interferes with your physical, social, emotional or material quality of life.

## Signs a period may be heavy
- Changing a pad or tampon every 1 to 2 hours, or emptying a menstrual cup more often than recommended
- Using two types of period product together
- A period lasting more than 7 days
- Clots larger than about 2.5 cm
- Bleeding through to clothes or bedding
- Avoiding daily activities or taking time off because of your period
- Feeling tired or short of breath a lot

## Possible causes
Heavy periods can happen around puberty, after pregnancy or near menopause. They can also be linked to fibroids, endometriosis, adenomyosis, PMOS, pelvic inflammatory disease, bleeding disorders such as von Willebrand disease, and some medicines. Rarely, they can be a sign of womb cancer.

## Treatment
Treatment is not always needed, but it can help. Options include an IUS or the combined pill, tranexamic acid, and anti-inflammatory painkillers. Heavy bleeding can lead to iron deficiency, so a blood test may be suggested.

See a doctor if heavy periods affect your life, you have had them for some time, you have severe pain, or you bleed between periods or after sex.

## When bleeding needs help today
>! Get medical help today if you soak through a pad or tampon every hour for more than 2 hours in a row. Get emergency help if you soak two or more an hour, feel faint, confused or short of breath, or are or could be pregnant.''',
  ),
  Article(
    id: 'perimenopause',
    title: 'Perimenopause: The Years Before Menopause',
    category: ArticleCategory.lifeStages,
    icon: AppIcons.goalPerimenopause,
    readMinutes: 5,
    standfirst: 'How cycles change in the lead-up to menopause.',
    body:
        '''Menopause is when you have not had a period for **12 months**. Perimenopause is the time before that, when hormone levels fall and periods change. It usually affects people between 45 and 55, but can start earlier.

## How cycles change
One of the first signs is usually a change in periods: they may come more or less often, and bleeding may get heavier or lighter. The STRAW+10 staging system describes the early transition by cycles whose length differs by **7 days or more** from one to the next, and the late transition by gaps of **60 days or more** without a period.

## Other common symptoms
- Hot flushes and night sweats
- Sleep problems
- Mood changes, poor memory or brain fog
- Vaginal dryness, and more urinary infections
- Joint pain, headaches and palpitations

Symptoms usually last 7 to 9 years, sometimes longer, and can change over that time.

## You can still get pregnant
Ovulation does not stop at once. The NHS advises using contraception until 2 years after your last period if you are under 50, or 1 year after if you are over 50.

## When to see a doctor
- You think you have symptoms and want to know your options
- Your bleeding pattern has changed and you are bleeding more, not less
- You have any bleeding after 12 months without a period

Logging cycle changes and symptoms here makes that conversation easier.''',
  ),
  Article(
    id: 'contraception-basics',
    title: 'Contraception: The Main Types',
    category: ArticleCategory.contraception,
    icon: AppIcons.pill,
    readMinutes: 5,
    standfirst: 'An overview of the options, to make a clinic visit easier.',
    body:
        '''There are many kinds of contraception, and the right one depends on your health, your plans and what you find easy to use. This is an overview, not advice on which to choose.

## Hormonal methods
The combined pill, progestogen-only pill, patch, vaginal ring, injection, implant and hormonal coil (IUS). Some, such as the combined pill, patch and injection, work by stopping ovulation.

## Non-hormonal methods
The copper coil (IUD), external and internal condoms, and diaphragms and caps. Condoms also help protect against sexually transmitted infections.

## Long-acting methods
The implant, IUS and IUD last for years once fitted and do not depend on remembering anything day to day. Each is over 99% effective.

## Fertility awareness
Tracking temperature, discharge and cycle days to avoid sex on fertile days. It must be learned from an expert and takes 2 to 3 cycles to learn properly.

## Choosing
How well many methods work depends on how they are used. See "How Well Contraception Works" for the figures. A sexual health clinic, doctor or pharmacist can help you compare options.''',
  ),
  Article(
    id: 'fertility-awareness',
    title: 'Fertility Awareness and Cycle Apps',
    category: ArticleCategory.contraception,
    icon: AppIcons.fertile,
    readMinutes: 4,
    standfirst:
        'Why a predicted fertile window is not a method of contraception.',
    body:
        '''Fertility awareness means recording your body temperature, your vaginal discharge and your cycle every day to see when you are most likely to be fertile.

## What CycleCare's fertile window is
It is an **estimate** based on your past cycle lengths. It does not measure ovulation, and ovulation moves from cycle to cycle. In a large study, the phase before ovulation varied far more than the phase after it.

## Why that matters for contraception
- When taught by an expert and followed exactly, fertility awareness is 91 to 99% effective
- When instructions are not followed exactly, it is about 76% effective: around 24 in 100 people get pregnant in a year
- It may not be suitable if your periods are irregular
- No app or fertility monitor is officially recommended by the NHS for this

## What the estimate is good for
- Getting to know your own pattern
- Planning around likely symptoms
- A starting point if you are trying to conceive

If you want to avoid pregnancy, a sexual health clinic or doctor can help you find a method that suits you, or a trained fertility awareness practitioner can teach the method properly.''',
  ),
]);
