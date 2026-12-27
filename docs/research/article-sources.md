# Education library: sources and verification record

Review completed 12 December 2026. This document lists every source behind the
in-app education library (`lib/features/education/`), what each was used for,
and what the review changed. It describes the Flutter app's shipped article
content; it is not a design artifact.

## Method

- Every source was fetched and read during the review (HTML pages through a
  text extractor; the FIGO 2018 paper as a PDF). Nothing was cited from memory
  or from a search snippet alone.
- Every factual sentence in an article is supported by at least one source
  attached to that article in `article_sources.dart`. Advice phrased as general
  self-care ("note anything that disturbed a reading") is not a factual claim.
- Guidance pages carry no publication year. Where the page prints its own
  "Page last reviewed" date it is recorded exactly; nothing is estimated.
- Several NHS pages had moved; sources point to the canonical URL the old
  address redirected to (for example `/symptoms/irregular-periods/`).
- Content stays non-diagnostic: it describes, says when and how urgently to get
  help, and gives no doses. `test/unit/education_sources_test.dart` checks that
  every article has an https source, a review date and body copy, and guards
  against diagnostic phrasing and dosing instructions.

## Library at a glance

- 48 articles: the original 26 (ids unchanged, so bookmarks and reading
  progress survive) plus 22 new ones.
- 74 sources: research and guideline publications, guidance pages (NHS, NICE,
  CDC, US Office on Women's Health, MedlinePlus, Cleveland Clinic) and 1
  health-system news report.
- Categories: cycle basics, fertility, symptoms, nutrition, conditions,
  wellbeing, contraception, pregnancy, life stages, sexual health.

## Corrections to the original articles

| Article | Before | After | Source |
| --- | --- | --- | --- |
| `reading-flow` | 30 to 80 ml lost per period | 20 to 90 ml | NHS Periods |
| `fertile-window` | sperm survive up to 5 days | up to 7 days (NHS); window still described as 6 days | NHS fertility in the cycle; Wilcox 2000 |
| `cycle-phases` | ovulation "around day 14", luteal 11 to 15 days | luteal averages 12.4 days (NHS: 10 to 16); only 13% of cycles are 28 days | Bull 2019; NHS |
| `cervical-mucus` | ovulation "within a day either side" of peak day | peak day most often ovulation day, almost always within 4 days | Wegrzynowicz 2024 |
| `pcos` | "PCOS", prevalence 8 to 13% | renamed PMOS (Lancet consensus, May 2026; NHS uses it); prevalence 10 to 13% | NHS PMOS; Yale Medicine; 2023 guideline |
| `pms-pmdd` | PMDD 3 to 8% | confirmed PMDD 3.2% (provisional 7.7%), 2024 meta-analysis | BMC Women's Health 2024 |
| `cycle-length` | adolescent range 21 to 45 days | removed (ACOG source could not be read); FIGO 24 to 38 days and 7 to 9 day regularity added | Jain et al. 2023 |
| `bbt` | 0.4 to 1 °F; "two decimal places", "3 hours sleep" | 0.2 to 0.5 °C (about 0.4 to 0.9 °F); three-over-six rule | Wegrzynowicz 2024; Baker 2020 |
| `lh-tests` | "late morning to early afternoon"; PCOS repeated positives | removed; most strips do not need first-morning urine; surge counts from first positive | Wegrzynowicz 2024; MedlinePlus |

Claims removed because no fetched source supported them: libido as a fertile
sign; menstrual migraine being "usually without aura"; phase-specific
micronutrient advice (zinc, antioxidants, magnesium for cramps); the
renin-angiotensin explanation of bloating; the hypothalamic (GnRH) mechanism of
stress; RED-S detail; "1 in 10" for endometriosis (replaced with the US Office
on Women's Health figure, more than 11% of American women aged 15 to 44).

## New articles

`normal-period`, `predictions-are-ranges`, `missed-periods`, `spotting`,
`ovulation-pain`, `discharge`, `adenomyosis`, `fibroids`, `first-periods`,
`menopause-hrt`, `contraception-effectiveness`, `emergency-contraception`,
`pregnancy-tests`, `early-pregnancy`, `pregnancy-week-guide`, `after-birth`,
`period-products`, `sexual-health`, `when-to-get-help`.

## Sources that could not be used

- **WHO fact sheets** (endometriosis, PCOS, contraception, menopause, STIs,
  anaemia): the pages return 200 but render their content client-side, so the
  text could not be read in this review. Previously attached WHO sources were
  removed.
- **ACOG patient FAQs** (heavy bleeding, PMS, dysmenorrhoea, first period,
  fertility awareness, emergency contraception, adolescent cycle as a vital
  sign): requests were refused. Previously attached ACOG sources were removed.
- **CDC contraception pages** (403), **Mayo Clinic** (403), **NCBI Bookshelf /
  StatPearls** (browser check), **Fertility UK** (404), **RCOG patient leaflet**
  (404).
- The 2023 PCOS guideline's full diagnostic table was not in the readable text,
  so the "two of three" Rotterdam rule is not stated; the article describes the
  assessed features and the verified update that an AMH test can replace
  ultrasound in adults.

These can be added when they are read and checked, not before.

## Research and clinical guideline publications

| Source | Publisher | Date | Used by |
| --- | --- | --- | --- |
| [Real-world menstrual cycle characteristics of more than 600,000 menstrual cycles](https://pmc.ncbi.nlm.nih.gov/articles/PMC6710244/) | npj Digital Medicine | 2019 | `cycle-phases`, `stress-late`, `real-world-cycles`, `irregular-periods`, `fertility-awareness`, `predictions-are-ranges` |
| [The timing of the "fertile window" in the menstrual cycle: day specific estimates from a prospective study](https://pmc.ncbi.nlm.nih.gov/articles/PMC27529/) | BMJ | 2000 | `fertile-window`, `real-world-cycles`, `fertility-awareness`, `predictions-are-ranges` |
| [Contemporary evaluation of women and girls with abnormal uterine bleeding: FIGO Systems 1 and 2](https://pmc.ncbi.nlm.nih.gov/articles/PMC10952771/) | International Journal of Gynecology & Obstetrics | 2023 | `cycle-length`, `normal-period`, `spotting` |
| [The two FIGO systems for normal and abnormal uterine bleeding symptoms and classification of causes of abnormal uterine bleeding in the reproductive years: 2018 revisions](https://www.pure.ed.ac.uk/ws/files/75445783/Munro_et_al_2018_International_Journal_of_Gynecology_26_Obstetrics.pdf) | International Journal of Gynecology & Obstetrics (accepted manuscript, University of Edinburgh) | 2018 | `normal-period` |
| [Executive summary of the Stages of Reproductive Aging Workshop + 10: addressing the unfinished agenda of staging reproductive aging](https://pmc.ncbi.nlm.nih.gov/articles/PMC3340903/) | Menopause | 2012 | `perimenopause`, `missed-periods` |
| [Current ovulation and luteal phase tracking methods and technologies for fertility and family planning: a review](https://pmc.ncbi.nlm.nih.gov/articles/PMC11837971/) | Seminars in Reproductive Medicine | 2024 | `cycle-phases`, `hormones-101`, `bbt`, `cervical-mucus`, `lh-tests`, `discharge` |
| [Temperature regulation in women: effects of the menstrual cycle](https://pmc.ncbi.nlm.nih.gov/articles/PMC7575238/) | Temperature | 2020 | `hormones-101`, `bbt`, `sleep-cycle` |
| [Recommendations from the 2023 International Evidence-based Guideline for the Assessment and Management of Polycystic Ovary Syndrome](https://pmc.ncbi.nlm.nih.gov/articles/PMC10505534/) | The Journal of Clinical Endocrinology & Metabolism | 2023 | `pcos` |
| [Time to Diagnose Endometriosis: Current Status, Challenges and Regional Characteristics — A Systematic Literature Review](https://pmc.ncbi.nlm.nih.gov/articles/PMC11625652/) | BJOG | 2025 | `endometriosis` |
| [Biological rhythms in premenstrual syndrome and premenstrual dysphoric disorder: a systematic review](https://pmc.ncbi.nlm.nih.gov/articles/PMC11457342/) | BMC Women's Health | 2024 | `pms-pmdd` |
| [A Review of Clinical Guidelines on the Management of Iron Deficiency and Iron-Deficiency Anemia in Women with Heavy Menstrual Bleeding](https://pmc.ncbi.nlm.nih.gov/articles/PMC7695235/) | Advances in Therapy | 2021 | `iron-energy`, `heavy-periods` |
| [The Menstrual Cycle and Sleep](https://pmc.ncbi.nlm.nih.gov/articles/PMC11562818/) | Sleep Medicine Clinics | 2023 | `sleep-cycle` |

## Clinical and public health guidance

| Source | Publisher | Date | Used by |
| --- | --- | --- | --- |
| [Periods](https://www.nhs.uk/conditions/periods/) | NHS | page reviewed 5 January 2023 | `cycle-length`, `reading-flow`, `normal-period`, `period-products` |
| [Periods and fertility in the menstrual cycle](https://www.nhs.uk/conditions/periods/fertility-in-the-menstrual-cycle/) | NHS | page reviewed 5 January 2023 | `cycle-phases`, `hormones-101`, `fertile-window`, `cervical-mucus`, `predictions-are-ranges` |
| [Starting periods](https://www.nhs.uk/conditions/periods/starting-periods/) | NHS | page reviewed 5 January 2023 | `first-periods`, `period-products` |
| [Period problems](https://www.nhs.uk/conditions/periods/period-problems/) | NHS | page reviewed 5 January 2023 | `first-periods`, `when-to-get-help` |
| [Irregular periods](https://www.nhs.uk/symptoms/irregular-periods/) | NHS | page reviewed 26 June 2026 | `cycle-length`, `irregular-periods`, `spotting`, `when-to-get-help` |
| [Missed or late periods](https://www.nhs.uk/symptoms/missed-or-late-periods/) | NHS | page reviewed 12 June 2026 | `cycle-length`, `thyroid-cycle`, `movement-cycle`, `stress-late`, `missed-periods`, `first-periods`, `when-to-get-help` |
| [Heavy periods](https://www.nhs.uk/conditions/heavy-periods/) | NHS | page reviewed 19 September 2024 | `reading-flow`, `heavy-periods`, `normal-period`, `spotting`, `when-to-get-help` |
| [Period pain](https://www.nhs.uk/symptoms/period-pain/) | NHS | page reviewed 18 March 2026 | `cramps`, `movement-cycle`, `when-to-get-help` |
| [PMS (premenstrual syndrome)](https://www.nhs.uk/conditions/pre-menstrual-syndrome/) | NHS | page reviewed 18 June 2024 | `pms-pmdd`, `eating-with-cycle`, `bloating-fluid`, `when-to-get-help` |
| [Polyendocrine metabolic ovarian syndrome (PMOS)](https://www.nhs.uk/conditions/polyendocrine-metabolic-ovarian-syndrome-pmos/) | NHS | page reviewed 30 June 2026 | `pcos` |
| [Endometriosis](https://www.nhs.uk/conditions/endometriosis/) | NHS | page reviewed 27 August 2024 | `cramps`, `endometriosis` |
| [Adenomyosis](https://www.nhs.uk/conditions/adenomyosis/) | NHS | page reviewed 14 October 2026 | `adenomyosis` |
| [Fibroids](https://www.nhs.uk/conditions/fibroids/) | NHS | page reviewed 17 March 2026 | `fibroids` |
| [Ovulation pain](https://www.nhs.uk/symptoms/ovulation-pain/) | NHS | page reviewed 17 July 2026 | `fertile-window`, `spotting`, `ovulation-pain` |
| [Vaginal discharge](https://www.nhs.uk/symptoms/vaginal-discharge/) | NHS | page reviewed 15 February 2024 | `reading-flow`, `cervical-mucus`, `discharge` |
| [Bloating](https://www.nhs.uk/symptoms/bloating/) | NHS | — | `bloating-fluid` |
| [Symptoms of menopause and perimenopause](https://www.nhs.uk/conditions/menopause-and-perimenopause/symptoms/) | NHS | page reviewed 19 May 2026 | `perimenopause`, `menopause-hrt`, `when-to-get-help` |
| [Early or premature menopause](https://www.nhs.uk/conditions/early-or-premature-menopause/) | NHS | — | `menopause-hrt` |
| [About hormone replacement therapy (HRT)](https://www.nhs.uk/medicines/hormone-replacement-therapy-hrt/about-hormone-replacement-therapy-hrt/) | NHS | — | `perimenopause`, `menopause-hrt` |
| [Benefits and risks of hormone replacement therapy (HRT)](https://www.nhs.uk/medicines/hormone-replacement-therapy-hrt/benefits-and-risks-of-hormone-replacement-therapy-hrt/) | NHS | — | `menopause-hrt` |
| [Contraception guide](https://www.nhs.uk/contraception/) | NHS | — | `contraception-basics`, `contraception-effectiveness`, `sexual-health` |
| [Natural family planning](https://www.nhs.uk/contraception/methods-of-contraception/natural-family-planning/) | NHS | page reviewed 9 February 2024 | `fertile-window`, `bbt`, `contraception-basics`, `fertility-awareness`, `contraception-effectiveness`, `after-birth` |
| [Combined pill](https://www.nhs.uk/contraception/methods-of-contraception/combined-pill/) | NHS | — | `cycle-headaches` |
| [Emergency contraception](https://www.nhs.uk/contraception/emergency-contraception/) | NHS | page reviewed 31 January 2024 | `emergency-contraception` |
| [Doing a pregnancy test](https://www.nhs.uk/pregnancy/trying-for-a-baby/doing-a-pregnancy-test/) | NHS | page reviewed 9 February 2022 | `missed-periods`, `pregnancy-tests` |
| [Signs and symptoms that might mean you are pregnant](https://www.nhs.uk/pregnancy/trying-for-a-baby/signs-and-symptoms-that-might-mean-youre-pregnant/) | NHS | page reviewed 31 July 2026 | `spotting`, `early-pregnancy` |
| [Vaginal bleeding in pregnancy](https://www.nhs.uk/pregnancy/common-symptoms/vaginal-bleeding/) | NHS | — | `early-pregnancy`, `when-to-get-help` |
| [Ectopic pregnancy](https://www.nhs.uk/conditions/ectopic-pregnancy/) | NHS | — | `early-pregnancy`, `when-to-get-help` |
| [Week-by-week guide to pregnancy](https://www.nhs.uk/best-start-in-life/pregnancy/week-by-week-guide-to-pregnancy/) | NHS | — | `pregnancy-week-guide` |
| [Your body after the birth](https://www.nhs.uk/pregnancy/labour-and-birth/your-body/) | NHS | page reviewed 25 April 2024 | `after-birth` |
| [Sex and contraception after birth](https://www.nhs.uk/baby/support-and-services/sex-and-contraception-after-birth/) | NHS | page reviewed 7 February 2024 | `after-birth` |
| [Iron deficiency anaemia](https://www.nhs.uk/conditions/iron-deficiency-anaemia/) | NHS | page reviewed 26 January 2024 | `eating-with-cycle`, `iron-energy` |
| [Vitamins and minerals: iron](https://www.nhs.uk/conditions/vitamins-and-minerals/iron/) | NHS | page reviewed 3 August 2020 | `eating-with-cycle`, `iron-energy` |
| [Toxic shock syndrome](https://www.nhs.uk/conditions/toxic-shock-syndrome/) | NHS | page reviewed 6 June 2023 | `period-products`, `when-to-get-help` |
| [Sexually transmitted infections (STIs)](https://www.nhs.uk/conditions/sexually-transmitted-infections-stis/) | NHS | page reviewed 13 May 2024 | `sexual-health` |
| [Chlamydia](https://www.nhs.uk/conditions/chlamydia/) | NHS | — | `sexual-health` |
| [Cervical screening](https://www.nhs.uk/tests-and-treatments/cervical-screening/) | NHS | — | `sexual-health` |
| [Migraine](https://www.nhs.uk/conditions/migraine/) | NHS | — | `cycle-headaches`, `when-to-get-help` |
| [Underactive thyroid (hypothyroidism)](https://www.nhs.uk/conditions/underactive-thyroid-hypothyroidism/) | NHS | — | `thyroid-cycle` |
| [Overactive thyroid (hyperthyroidism)](https://www.nhs.uk/conditions/overactive-thyroid-hyperthyroidism/) | NHS | — | `thyroid-cycle` |
| [Physical activity guidelines for adults aged 19 to 64](https://www.nhs.uk/live-well/exercise/physical-activity-guidelines-for-adults-aged-19-to-64/) | NHS | — | `movement-cycle` |
| [Sleep](https://www.nhs.uk/every-mind-matters/mental-health-issues/sleep/) | NHS Every Mind Matters | — | `sleep-cycle` |
| [Stress](https://www.nhs.uk/every-mind-matters/mental-health-issues/stress/) | NHS Every Mind Matters | — | `stress-late` |
| [Your menstrual cycle](https://www.womenshealth.gov/menstrual-cycle/your-menstrual-cycle) | US Office on Women's Health | — | `cycle-phases`, `hormones-101`, `fertile-window`, `lh-tests`, `period-products` |
| [Premenstrual syndrome (PMS)](https://www.womenshealth.gov/menstrual-cycle/premenstrual-syndrome) | US Office on Women's Health | — | `pms-pmdd` |
| [Period problems](https://www.womenshealth.gov/menstrual-cycle/period-problems) | US Office on Women's Health | — | `cramps` |
| [Endometriosis](https://www.womenshealth.gov/a-z-topics/endometriosis) | US Office on Women's Health | — | `endometriosis` |
| [Ovulation home test](https://medlineplus.gov/ency/article/007062.htm) | MedlinePlus (US National Library of Medicine) | — | `lh-tests` |
| [Painful menstrual periods](https://medlineplus.gov/ency/article/003150.htm) | MedlinePlus (US National Library of Medicine) | — | `cramps` |
| [Heavy menstrual bleeding: assessment and management (NG88)](https://www.nice.org.uk/guidance/ng88/chapter/Recommendations) | NICE | — | `heavy-periods` |

## News

| Source | Publisher | Date | Used by |
| --- | --- | --- | --- |
| [PCOS is renamed PMOS: what you need to know](https://www.yalemedicine.org/news/pcos-is-renamed-pmos-what-you-need-to-know) | Yale Medicine | 2026 | `pcos` |

## Safety review, 25 December 2026

New articles: `cycle-syncing`, `first-three-years`, `periods-at-school`.

| Article | Change | Source |
| --- | --- | --- |
| `cycle-headaches` | Pill, patch and ring "not recommended" with aura, was "may not be suitable" | [CDC US MEC](https://www.cdc.gov/contraception/hcp/usmec/combined-hormonal-contraceptives.html), category 4 |
| `heavy-periods` | Levels that need help today or an emergency | [Cleveland Clinic](https://my.clevelandclinic.org/health/diseases/17734-menorrhagia-heavy-menstrual-bleeding). The faintness and pregnancy triggers are cautious practice, not quoted from it |
| `emergency-contraception` | What to ask the pharmacist | [CDC US SPR](https://www.cdc.gov/contraception/hcp/usspr/emergency-contraception.html) |
| `after-birth` | Warning signs for a year after birth | [CDC](https://www.cdc.gov/hearher/maternal-warning-signs/index.html) |
| `cramps` | Exercise and painkiller evidence with its quality | [Cochrane 2019](https://www.cochrane.org/evidence/CD004142_exercise-dysmenorrhoea), [Cochrane 2015](https://www.cochrane.org/CD001751/MENSTR_nonsteroidal-anti-inflammatory-drugs-dysmenorrhoea) |
| `cycle-syncing` | New | [Sports Medicine 2020](https://pmc.ncbi.nlm.nih.gov/articles/PMC7497427/), [J Physiol 2025](https://pmc.ncbi.nlm.nih.gov/articles/PMC11870050/), [PLOS ONE 2025](https://pmc.ncbi.nlm.nih.gov/articles/PMC11913300/), [Cureus 2025](https://pmc.ncbi.nlm.nih.gov/articles/PMC12461132/) |
| `first-three-years` | New | [J Obes Metab Syndr 2024, table 1](https://pmc.ncbi.nlm.nih.gov/articles/PMC11704221/), NHS |
| All | UK-only phone numbers and services replaced with neutral wording. Numbers live in `lib/features/health/domain/help_lines.dart`, each with its source and check date | |

These pages were read through a summarising fetch tool. A clinician has not
reviewed the wording.
