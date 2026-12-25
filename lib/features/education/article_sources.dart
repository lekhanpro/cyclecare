// ─────────────────────────────────────────────────────────────────────────────
// Article sources
//
// Every source here was fetched and read during the December 2026 content
// review, and every factual sentence in an article is supported by at least
// one source attached to that article. The full bibliography, with what each
// source was used for, is in docs/research/article-sources.md.
//
// Rules:
//  • `url` answered 200 with the page or paper itself (redirects resolved to
//    the canonical address, so NHS pages that moved are listed where they now
//    live).
//  • Research titles, journals and years come from the paper's own page.
//  • `pdfUrl` is only ever the address the paper's own page declares.
//  • Guidance pages carry no publication year. Where the page shows its own
//    "Page last reviewed" date, it is recorded in [ArticleSource.pageReviewed]
//    exactly as the page states it; nothing is estimated.
//  • Sources that could not be fetched and read in the review (WHO fact
//    sheets that render client-side, ACOG pages that refuse automated reads)
//    were removed rather than kept on trust.
// ─────────────────────────────────────────────────────────────────────────────

/// What kind of evidence a source is. The reader labels research and news
/// differently from clinical guidance.
enum ArticleSourceType {
  /// Patient guidance from a health service or public health body.
  guidance,

  /// A peer-reviewed paper or an official clinical guideline publication.
  research,

  /// Reporting from a health system's newsroom, used only for very recent
  /// changes that guidance pages have not fully caught up with.
  news,
}

class ArticleSource {
  const ArticleSource({
    required this.title,
    required this.publisher,
    required this.url,
    this.year,
    this.pdfUrl,
    this.type = ArticleSourceType.guidance,
    this.pageReviewed,
  });

  final String title;

  /// Journal for a paper, organisation for a guidance page.
  final String publisher;
  final int? year;
  final String url;
  final String? pdfUrl;
  final ArticleSourceType type;

  /// The guidance page's own "Page last reviewed" date, as printed on it.
  final String? pageReviewed;

  /// A peer-reviewed paper or guideline publication, as opposed to guidance.
  bool get isPaper => type == ArticleSourceType.research;

  /// "NHS · last reviewed 26 June 2026", "BMJ · 2000".
  String get attribution {
    final when =
        year?.toString() ??
        (pageReviewed == null ? null : 'page reviewed $pageReviewed');
    return when == null ? publisher : '$publisher · $when';
  }
}

// ── NHS guidance ─────────────────────────────────────────────────────────────

const _nhsPeriods = ArticleSource(
  title: 'Periods',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/conditions/periods/',
  pageReviewed: '5 January 2023',
);
const _nhsFertilityCycle = ArticleSource(
  title: 'Periods and fertility in the menstrual cycle',
  publisher: 'NHS',
  url:
      'https://www.nhs.uk/conditions/periods/fertility-in-the-menstrual-cycle/',
  pageReviewed: '5 January 2023',
);
const _nhsStartingPeriods = ArticleSource(
  title: 'Starting periods',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/conditions/periods/starting-periods/',
  pageReviewed: '5 January 2023',
);
const _nhsPeriodProblems = ArticleSource(
  title: 'Period problems',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/conditions/periods/period-problems/',
  pageReviewed: '5 January 2023',
);
const _nhsIrregular = ArticleSource(
  title: 'Irregular periods',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/symptoms/irregular-periods/',
  pageReviewed: '26 June 2026',
);
const _nhsMissed = ArticleSource(
  title: 'Missed or late periods',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/symptoms/missed-or-late-periods/',
  pageReviewed: '12 June 2026',
);
const _nhsHeavy = ArticleSource(
  title: 'Heavy periods',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/conditions/heavy-periods/',
  pageReviewed: '19 September 2024',
);
const _nhsPain = ArticleSource(
  title: 'Period pain',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/symptoms/period-pain/',
  pageReviewed: '18 March 2026',
);
const _nhsPms = ArticleSource(
  title: 'PMS (premenstrual syndrome)',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/conditions/pre-menstrual-syndrome/',
  pageReviewed: '18 June 2024',
);
const _nhsPmos = ArticleSource(
  title: 'Polyendocrine metabolic ovarian syndrome (PMOS)',
  publisher: 'NHS',
  url:
      'https://www.nhs.uk/conditions/'
      'polyendocrine-metabolic-ovarian-syndrome-pmos/',
  pageReviewed: '30 June 2026',
);
const _nhsEndo = ArticleSource(
  title: 'Endometriosis',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/conditions/endometriosis/',
  pageReviewed: '27 August 2024',
);
const _nhsAdeno = ArticleSource(
  title: 'Adenomyosis',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/conditions/adenomyosis/',
  pageReviewed: '14 October 2026',
);
const _nhsFibroids = ArticleSource(
  title: 'Fibroids',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/conditions/fibroids/',
  pageReviewed: '17 March 2026',
);
const _nhsOvulationPain = ArticleSource(
  title: 'Ovulation pain',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/symptoms/ovulation-pain/',
  pageReviewed: '17 July 2026',
);
const _nhsDischarge = ArticleSource(
  title: 'Vaginal discharge',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/symptoms/vaginal-discharge/',
  pageReviewed: '15 February 2024',
);
const _nhsBloating = ArticleSource(
  title: 'Bloating',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/symptoms/bloating/',
);
const _nhsMenopause = ArticleSource(
  title: 'Symptoms of menopause and perimenopause',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/conditions/menopause-and-perimenopause/symptoms/',
  pageReviewed: '19 May 2026',
);
const _nhsEarlyMenopause = ArticleSource(
  title: 'Early or premature menopause',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/conditions/early-or-premature-menopause/',
);
const _nhsHrtAbout = ArticleSource(
  title: 'About hormone replacement therapy (HRT)',
  publisher: 'NHS',
  url:
      'https://www.nhs.uk/medicines/hormone-replacement-therapy-hrt/'
      'about-hormone-replacement-therapy-hrt/',
);
const _nhsHrtRisks = ArticleSource(
  title: 'Benefits and risks of hormone replacement therapy (HRT)',
  publisher: 'NHS',
  url:
      'https://www.nhs.uk/medicines/hormone-replacement-therapy-hrt/'
      'benefits-and-risks-of-hormone-replacement-therapy-hrt/',
);
const _nhsContraception = ArticleSource(
  title: 'Contraception guide',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/contraception/',
);
const _nhsNfp = ArticleSource(
  title: 'Natural family planning',
  publisher: 'NHS',
  url:
      'https://www.nhs.uk/contraception/methods-of-contraception/'
      'natural-family-planning/',
  pageReviewed: '9 February 2024',
);
const _nhsCombinedPill = ArticleSource(
  title: 'Combined pill',
  publisher: 'NHS',
  url:
      'https://www.nhs.uk/contraception/methods-of-contraception/'
      'combined-pill/',
);
const _nhsEmergency = ArticleSource(
  title: 'Emergency contraception',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/contraception/emergency-contraception/',
  pageReviewed: '31 January 2024',
);
const _nhsPregnancyTest = ArticleSource(
  title: 'Doing a pregnancy test',
  publisher: 'NHS',
  url:
      'https://www.nhs.uk/pregnancy/trying-for-a-baby/'
      'doing-a-pregnancy-test/',
  pageReviewed: '9 February 2022',
);
const _nhsPregnancySigns = ArticleSource(
  title: 'Signs and symptoms that might mean you are pregnant',
  publisher: 'NHS',
  url:
      'https://www.nhs.uk/pregnancy/trying-for-a-baby/'
      'signs-and-symptoms-that-might-mean-youre-pregnant/',
  pageReviewed: '31 July 2026',
);
const _nhsPregnancyBleeding = ArticleSource(
  title: 'Vaginal bleeding in pregnancy',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/pregnancy/common-symptoms/vaginal-bleeding/',
);
const _nhsEctopic = ArticleSource(
  title: 'Ectopic pregnancy',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/conditions/ectopic-pregnancy/',
);
const _nhsWeekByWeek = ArticleSource(
  title: 'Week-by-week guide to pregnancy',
  publisher: 'NHS',
  url:
      'https://www.nhs.uk/best-start-in-life/pregnancy/'
      'week-by-week-guide-to-pregnancy/',
);
const _nhsBodyAfterBirth = ArticleSource(
  title: 'Your body after the birth',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/pregnancy/labour-and-birth/your-body/',
  pageReviewed: '25 April 2024',
);
const _nhsSexAfterBirth = ArticleSource(
  title: 'Sex and contraception after birth',
  publisher: 'NHS',
  url:
      'https://www.nhs.uk/baby/support-and-services/'
      'sex-and-contraception-after-birth/',
  pageReviewed: '7 February 2024',
);
const _nhsIronAnaemia = ArticleSource(
  title: 'Iron deficiency anaemia',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/conditions/iron-deficiency-anaemia/',
  pageReviewed: '26 January 2024',
);
const _nhsIronNutrient = ArticleSource(
  title: 'Vitamins and minerals: iron',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/conditions/vitamins-and-minerals/iron/',
  pageReviewed: '3 August 2020',
);
const _nhsTss = ArticleSource(
  title: 'Toxic shock syndrome',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/conditions/toxic-shock-syndrome/',
  pageReviewed: '6 June 2023',
);
const _nhsSti = ArticleSource(
  title: 'Sexually transmitted infections (STIs)',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/conditions/sexually-transmitted-infections-stis/',
  pageReviewed: '13 May 2024',
);
const _nhsChlamydia = ArticleSource(
  title: 'Chlamydia',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/conditions/chlamydia/',
);
const _nhsCervicalScreening = ArticleSource(
  title: 'Cervical screening',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/tests-and-treatments/cervical-screening/',
);
const _nhsMigraine = ArticleSource(
  title: 'Migraine',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/conditions/migraine/',
);
const _nhsUnderactiveThyroid = ArticleSource(
  title: 'Underactive thyroid (hypothyroidism)',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/conditions/underactive-thyroid-hypothyroidism/',
);
const _nhsOveractiveThyroid = ArticleSource(
  title: 'Overactive thyroid (hyperthyroidism)',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/conditions/overactive-thyroid-hyperthyroidism/',
);
const _nhsActivity = ArticleSource(
  title: 'Physical activity guidelines for adults aged 19 to 64',
  publisher: 'NHS',
  url:
      'https://www.nhs.uk/live-well/exercise/'
      'physical-activity-guidelines-for-adults-aged-19-to-64/',
);
const _nhsSleep = ArticleSource(
  title: 'Sleep',
  publisher: 'NHS Every Mind Matters',
  url: 'https://www.nhs.uk/every-mind-matters/mental-health-issues/sleep/',
);
const _nhsStress = ArticleSource(
  title: 'Stress',
  publisher: 'NHS Every Mind Matters',
  url: 'https://www.nhs.uk/every-mind-matters/mental-health-issues/stress/',
);

// ── Other public health guidance ─────────────────────────────────────────────

const _owhCycle = ArticleSource(
  title: 'Your menstrual cycle',
  publisher: "US Office on Women's Health",
  url: 'https://www.womenshealth.gov/menstrual-cycle/your-menstrual-cycle',
);
const _owhPms = ArticleSource(
  title: 'Premenstrual syndrome (PMS)',
  publisher: "US Office on Women's Health",
  url: 'https://www.womenshealth.gov/menstrual-cycle/premenstrual-syndrome',
);
const _owhPeriodProblems = ArticleSource(
  title: 'Period problems',
  publisher: "US Office on Women's Health",
  url: 'https://www.womenshealth.gov/menstrual-cycle/period-problems',
);
const _owhEndo = ArticleSource(
  title: 'Endometriosis',
  publisher: "US Office on Women's Health",
  url: 'https://www.womenshealth.gov/a-z-topics/endometriosis',
);
const _medlineOvulationTest = ArticleSource(
  title: 'Ovulation home test',
  publisher: 'MedlinePlus (US National Library of Medicine)',
  url: 'https://medlineplus.gov/ency/article/007062.htm',
);
const _medlineDysmenorrhea = ArticleSource(
  title: 'Painful menstrual periods',
  publisher: 'MedlinePlus (US National Library of Medicine)',
  url: 'https://medlineplus.gov/ency/article/003150.htm',
);
const _niceHmb = ArticleSource(
  title: 'Heavy menstrual bleeding: assessment and management (NG88)',
  publisher: 'NICE',
  url: 'https://www.nice.org.uk/guidance/ng88/chapter/Recommendations',
);

// ── Research and guideline publications ─────────────────────────────────────

const _paperRealWorldCycles = ArticleSource(
  title:
      'Real-world menstrual cycle characteristics of more than 600,000 '
      'menstrual cycles',
  publisher: 'npj Digital Medicine',
  year: 2019,
  type: ArticleSourceType.research,
  url: 'https://pmc.ncbi.nlm.nih.gov/articles/PMC6710244/',
  pdfUrl:
      'https://pmc.ncbi.nlm.nih.gov/articles/PMC6710244/pdf/'
      '41746_2019_Article_152.pdf',
);
const _paperFertileWindow = ArticleSource(
  title:
      'The timing of the "fertile window" in the menstrual cycle: day '
      'specific estimates from a prospective study',
  publisher: 'BMJ',
  year: 2000,
  type: ArticleSourceType.research,
  url: 'https://pmc.ncbi.nlm.nih.gov/articles/PMC27529/',
);
const _paperFigo2023 = ArticleSource(
  title:
      'Contemporary evaluation of women and girls with abnormal uterine '
      'bleeding: FIGO Systems 1 and 2',
  publisher: 'International Journal of Gynecology & Obstetrics',
  year: 2023,
  type: ArticleSourceType.research,
  url: 'https://pmc.ncbi.nlm.nih.gov/articles/PMC10952771/',
);
const _paperFigo2018 = ArticleSource(
  title:
      'The two FIGO systems for normal and abnormal uterine bleeding '
      'symptoms and classification of causes of abnormal uterine bleeding '
      'in the reproductive years: 2018 revisions',
  publisher:
      'International Journal of Gynecology & Obstetrics '
      '(accepted manuscript, University of Edinburgh)',
  year: 2018,
  type: ArticleSourceType.research,
  url:
      'https://www.pure.ed.ac.uk/ws/files/75445783/'
      'Munro_et_al_2018_International_Journal_of_Gynecology_26_Obstetrics.pdf',
);
const _paperStraw = ArticleSource(
  title:
      'Executive summary of the Stages of Reproductive Aging Workshop + '
      '10: addressing the unfinished agenda of staging reproductive aging',
  publisher: 'Menopause',
  year: 2012,
  type: ArticleSourceType.research,
  url: 'https://pmc.ncbi.nlm.nih.gov/articles/PMC3340903/',
);
const _paperOvulationTracking = ArticleSource(
  title:
      'Current ovulation and luteal phase tracking methods and technologies '
      'for fertility and family planning: a review',
  publisher: 'Seminars in Reproductive Medicine',
  year: 2024,
  type: ArticleSourceType.research,
  url: 'https://pmc.ncbi.nlm.nih.gov/articles/PMC11837971/',
);
const _paperTemperature = ArticleSource(
  title: 'Temperature regulation in women: effects of the menstrual cycle',
  publisher: 'Temperature',
  year: 2020,
  type: ArticleSourceType.research,
  url: 'https://pmc.ncbi.nlm.nih.gov/articles/PMC7575238/',
);
const _paperPcosGuideline = ArticleSource(
  title:
      'Recommendations from the 2023 International Evidence-based '
      'Guideline for the Assessment and Management of Polycystic Ovary '
      'Syndrome',
  publisher: 'The Journal of Clinical Endocrinology & Metabolism',
  year: 2023,
  type: ArticleSourceType.research,
  url: 'https://pmc.ncbi.nlm.nih.gov/articles/PMC10505534/',
);
const _paperEndoDiagnosis = ArticleSource(
  title:
      'Time to Diagnose Endometriosis: Current Status, Challenges and '
      'Regional Characteristics — A Systematic Literature Review',
  publisher: 'BJOG',
  year: 2025,
  type: ArticleSourceType.research,
  url: 'https://pmc.ncbi.nlm.nih.gov/articles/PMC11625652/',
);
const _paperPmsRhythms = ArticleSource(
  title:
      'Biological rhythms in premenstrual syndrome and premenstrual '
      'dysphoric disorder: a systematic review',
  publisher: "BMC Women's Health",
  year: 2024,
  type: ArticleSourceType.research,
  url: 'https://pmc.ncbi.nlm.nih.gov/articles/PMC11457342/',
);
const _paperIronHmb = ArticleSource(
  title:
      'A Review of Clinical Guidelines on the Management of Iron '
      'Deficiency and Iron-Deficiency Anemia in Women with Heavy Menstrual '
      'Bleeding',
  publisher: 'Advances in Therapy',
  year: 2021,
  type: ArticleSourceType.research,
  url: 'https://pmc.ncbi.nlm.nih.gov/articles/PMC7695235/',
  pdfUrl:
      'https://pmc.ncbi.nlm.nih.gov/articles/PMC7695235/pdf/'
      '12325_2020_Article_1564.pdf',
);
const _paperSleep = ArticleSource(
  title: 'The Menstrual Cycle and Sleep',
  publisher: 'Sleep Medicine Clinics',
  year: 2023,
  type: ArticleSourceType.research,
  url: 'https://pmc.ncbi.nlm.nih.gov/articles/PMC11562818/',
  pdfUrl:
      'https://pmc.ncbi.nlm.nih.gov/articles/PMC11562818/pdf/'
      'nihms-2004993.pdf',
);

// ── News ─────────────────────────────────────────────────────────────────────

const _newsPmosRename = ArticleSource(
  title: 'PCOS is renamed PMOS: what you need to know',
  publisher: 'Yale Medicine',
  year: 2026,
  type: ArticleSourceType.news,
  url:
      'https://www.yalemedicine.org/news/'
      'pcos-is-renamed-pmos-what-you-need-to-know',
);

// ── Added for the December 2026 safety review ────────────────────────────────

const _cdcContraceptionEligibility = ArticleSource(
  title: 'Combined hormonal contraceptives: medical eligibility criteria',
  publisher: 'US CDC',
  url:
      'https://www.cdc.gov/contraception/hcp/usmec/'
      'combined-hormonal-contraceptives.html',
);
const _cdcEmergencyContraception = ArticleSource(
  title: 'Emergency contraception: selected practice recommendations',
  publisher: 'US CDC',
  url:
      'https://www.cdc.gov/contraception/hcp/usspr/'
      'emergency-contraception.html',
);
const _cdcMaternalWarningSigns = ArticleSource(
  title: 'Urgent maternal warning signs',
  publisher: 'US CDC',
  url: 'https://www.cdc.gov/hearher/maternal-warning-signs/index.html',
);
const _clevelandHeavy = ArticleSource(
  title: 'Menorrhagia (heavy menstrual bleeding)',
  publisher: 'Cleveland Clinic',
  url:
      'https://my.clevelandclinic.org/health/diseases/'
      '17734-menorrhagia-heavy-menstrual-bleeding',
);
const _cochraneExercise = ArticleSource(
  title: 'Exercise for dysmenorrhoea',
  publisher: 'Cochrane Database of Systematic Reviews',
  year: 2019,
  type: ArticleSourceType.research,
  url: 'https://www.cochrane.org/evidence/CD004142_exercise-dysmenorrhoea',
);
const _cochraneNsaids = ArticleSource(
  title: 'Nonsteroidal anti-inflammatory drugs for dysmenorrhoea',
  publisher: 'Cochrane Database of Systematic Reviews',
  year: 2015,
  type: ArticleSourceType.research,
  url:
      'https://www.cochrane.org/CD001751/'
      'MENSTR_nonsteroidal-anti-inflammatory-drugs-dysmenorrhoea',
);
const _paperPhaseExercise = ArticleSource(
  title:
      'The Effects of Menstrual Cycle Phase on Exercise Performance in '
      'Eumenorrheic Women: A Systematic Review and Meta-Analysis',
  publisher: 'Sports Medicine',
  year: 2020,
  type: ArticleSourceType.research,
  url: 'https://pmc.ncbi.nlm.nih.gov/articles/PMC7497427/',
);
const _paperPhaseMuscle = ArticleSource(
  title:
      'Menstrual cycle phase does not influence muscle protein synthesis or '
      'whole-body myofibrillar proteolysis in response to resistance exercise',
  publisher: 'The Journal of Physiology',
  year: 2025,
  type: ArticleSourceType.research,
  url: 'https://pmc.ncbi.nlm.nih.gov/articles/PMC11870050/',
);
const _paperPhaseCognition = ArticleSource(
  title: 'Menstrual cycle effects on cognitive performance: A meta-analysis',
  publisher: 'PLOS ONE',
  year: 2025,
  type: ArticleSourceType.research,
  url: 'https://pmc.ncbi.nlm.nih.gov/articles/PMC11913300/',
);
const _paperSeedCycling = ArticleSource(
  title:
      'Efficacy of Seed Cycling as an Integrative Therapy for Premenstrual '
      'Syndrome and Polycystic Ovary Syndrome in Reproductive-Aged Women: A '
      'Systematic Review',
  publisher: 'Cureus',
  year: 2025,
  type: ArticleSourceType.research,
  url: 'https://pmc.ncbi.nlm.nih.gov/articles/PMC12461132/',
);
const _paperIrregularByAge = ArticleSource(
  title: 'Obesity and Polycystic Ovary Syndrome',
  publisher: 'Journal of Obesity & Metabolic Syndrome',
  year: 2024,
  type: ArticleSourceType.research,
  url: 'https://pmc.ncbi.nlm.nih.gov/articles/PMC11704221/',
);

/// Behind the period-pain notes beside "What helped".
const kReliefSources = [_nhsPain, _cochraneExercise, _cochraneNsaids];

/// Every source in the library, for the bibliography test and export.
const kAllArticleSources = <ArticleSource>[
  _nhsPeriods,
  _nhsFertilityCycle,
  _nhsStartingPeriods,
  _nhsPeriodProblems,
  _nhsIrregular,
  _nhsMissed,
  _nhsHeavy,
  _nhsPain,
  _nhsPms,
  _nhsPmos,
  _nhsEndo,
  _nhsAdeno,
  _nhsFibroids,
  _nhsOvulationPain,
  _nhsDischarge,
  _nhsBloating,
  _nhsMenopause,
  _nhsEarlyMenopause,
  _nhsHrtAbout,
  _nhsHrtRisks,
  _nhsContraception,
  _nhsNfp,
  _nhsCombinedPill,
  _nhsEmergency,
  _nhsPregnancyTest,
  _nhsPregnancySigns,
  _nhsPregnancyBleeding,
  _nhsEctopic,
  _nhsWeekByWeek,
  _nhsBodyAfterBirth,
  _nhsSexAfterBirth,
  _nhsIronAnaemia,
  _nhsIronNutrient,
  _nhsTss,
  _nhsSti,
  _nhsChlamydia,
  _nhsCervicalScreening,
  _nhsMigraine,
  _nhsUnderactiveThyroid,
  _nhsOveractiveThyroid,
  _nhsActivity,
  _nhsSleep,
  _nhsStress,
  _owhCycle,
  _owhPms,
  _owhPeriodProblems,
  _owhEndo,
  _medlineOvulationTest,
  _medlineDysmenorrhea,
  _niceHmb,
  _paperRealWorldCycles,
  _paperFertileWindow,
  _paperFigo2023,
  _paperFigo2018,
  _paperStraw,
  _paperOvulationTracking,
  _paperTemperature,
  _paperPcosGuideline,
  _paperEndoDiagnosis,
  _paperPmsRhythms,
  _paperIronHmb,
  _paperSleep,
  _newsPmosRename,
  _cdcContraceptionEligibility,
  _cdcEmergencyContraception,
  _cdcMaternalWarningSigns,
  _clevelandHeavy,
  _cochraneExercise,
  _cochraneNsaids,
  _paperPhaseExercise,
  _paperPhaseMuscle,
  _paperPhaseCognition,
  _paperSeedCycling,
  _paperIrregularByAge,
];

/// Sources by article id. Every article has an entry; a source is attached
/// only where the article's text relies on it.
const kArticleSources = <String, List<ArticleSource>>{
  // ── The original 26, re-verified ──
  'cycle-phases': [
    _nhsFertilityCycle,
    _owhCycle,
    _paperRealWorldCycles,
    _paperOvulationTracking,
  ],
  'cycle-length': [_nhsIrregular, _nhsMissed, _paperFigo2023, _nhsPeriods],
  'reading-flow': [_nhsPeriods, _nhsHeavy, _nhsDischarge],
  'hormones-101': [
    _nhsFertilityCycle,
    _owhCycle,
    _paperOvulationTracking,
    _paperTemperature,
  ],
  'fertile-window': [
    _paperFertileWindow,
    _nhsFertilityCycle,
    _owhCycle,
    _nhsOvulationPain,
    _nhsNfp,
  ],
  'bbt': [_paperOvulationTracking, _paperTemperature, _nhsNfp],
  'cervical-mucus': [
    _paperOvulationTracking,
    _nhsDischarge,
    _nhsFertilityCycle,
  ],
  'lh-tests': [_medlineOvulationTest, _paperOvulationTracking, _owhCycle],
  'cramps': [
    _nhsPain,
    _cochraneNsaids,
    _cochraneExercise,
    _medlineDysmenorrhea,
    _owhPeriodProblems,
    _nhsEndo,
  ],
  'pms-pmdd': [_nhsPms, _owhPms, _paperPmsRhythms],
  'cycle-headaches': [
    _nhsMigraine,
    _nhsCombinedPill,
    _cdcContraceptionEligibility,
  ],
  'eating-with-cycle': [_nhsIronNutrient, _nhsPms, _nhsIronAnaemia],
  'iron-energy': [_nhsIronAnaemia, _nhsIronNutrient, _paperIronHmb],
  'bloating-fluid': [_nhsBloating, _nhsPms],
  'pcos': [_nhsPmos, _paperPcosGuideline, _newsPmosRename],
  'endometriosis': [_nhsEndo, _owhEndo, _paperEndoDiagnosis],
  'thyroid-cycle': [_nhsUnderactiveThyroid, _nhsOveractiveThyroid, _nhsMissed],
  'sleep-cycle': [_paperSleep, _paperTemperature, _nhsSleep],
  'movement-cycle': [_nhsActivity, _nhsPain, _nhsMissed],
  'stress-late': [_nhsMissed, _nhsStress, _paperRealWorldCycles],
  'real-world-cycles': [_paperRealWorldCycles, _paperFertileWindow],
  'irregular-periods': [_nhsIrregular, _paperRealWorldCycles],
  'heavy-periods': [_nhsHeavy, _niceHmb, _paperIronHmb, _clevelandHeavy],
  'perimenopause': [_nhsMenopause, _paperStraw, _nhsHrtAbout],
  'contraception-basics': [_nhsContraception, _nhsNfp],
  'fertility-awareness': [_nhsNfp, _paperRealWorldCycles, _paperFertileWindow],
  // ── Added in the December 2026 library expansion ──
  'normal-period': [_paperFigo2023, _paperFigo2018, _nhsPeriods, _nhsHeavy],
  'predictions-are-ranges': [
    _paperRealWorldCycles,
    _paperFertileWindow,
    _nhsFertilityCycle,
  ],
  'adenomyosis': [_nhsAdeno],
  'fibroids': [_nhsFibroids],
  'missed-periods': [_nhsMissed, _nhsPregnancyTest, _paperStraw],
  'spotting': [
    _nhsOvulationPain,
    _nhsPregnancySigns,
    _nhsHeavy,
    _nhsIrregular,
    _paperFigo2023,
  ],
  'ovulation-pain': [_nhsOvulationPain],
  'discharge': [_nhsDischarge, _paperOvulationTracking],
  'menopause-hrt': [
    _nhsMenopause,
    _nhsHrtAbout,
    _nhsHrtRisks,
    _nhsEarlyMenopause,
  ],
  'contraception-effectiveness': [_nhsContraception, _nhsNfp],
  'emergency-contraception': [_nhsEmergency, _cdcEmergencyContraception],
  'pregnancy-tests': [_nhsPregnancyTest],
  'early-pregnancy': [_nhsPregnancySigns, _nhsPregnancyBleeding, _nhsEctopic],
  'pregnancy-week-guide': [_nhsWeekByWeek],
  'after-birth': [
    _nhsBodyAfterBirth,
    _nhsSexAfterBirth,
    _nhsNfp,
    _cdcMaternalWarningSigns,
  ],
  'cycle-syncing': [
    _paperPhaseExercise,
    _paperPhaseMuscle,
    _paperPhaseCognition,
    _paperSeedCycling,
  ],
  'first-three-years': [
    _paperIrregularByAge,
    _paperPcosGuideline,
    _nhsStartingPeriods,
    _nhsMissed,
  ],
  'periods-at-school': [
    _nhsStartingPeriods,
    _nhsPain,
    _nhsPeriodProblems,
    _nhsEndo,
    _nhsTss,
  ],
  'first-periods': [_nhsStartingPeriods, _nhsPeriodProblems, _nhsMissed],
  'period-products': [_nhsPeriods, _nhsStartingPeriods, _nhsTss, _owhCycle],
  'sexual-health': [
    _nhsSti,
    _nhsChlamydia,
    _nhsCervicalScreening,
    _nhsContraception,
  ],
  'when-to-get-help': [
    _nhsPain,
    _nhsHeavy,
    _nhsIrregular,
    _nhsMissed,
    _nhsMenopause,
    _nhsTss,
    _nhsPregnancyBleeding,
    _nhsEctopic,
    _nhsMigraine,
    _nhsPeriodProblems,
    _nhsPms,
  ],
};
