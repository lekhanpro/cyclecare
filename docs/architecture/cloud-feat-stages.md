# Life stage tools (branch `cloud/feat-stages`)

Built from `origin/cloud/ios-base` (9bebef3) following `docs/architecture/builder-brief.md`. Everything new lives in
`lib/features/stages/`. The existing pregnancy and modes screens were not changed: the new pages are reached through
routes and providers that those screens, settings and onboarding can link to.

This report describes Flutter code and tests on this branch. The screenshots under `build/shots/stages-*` are renders
from widget tests (`test/shots/stages_shots_test.dart`). They are not proof of behaviour on a device. Nothing here has
been run on a phone or reviewed by a clinician.

## What works

1. **Baby movements diary** (`/baby-movements`). Available from 16 completed weeks while a pregnancy is active
   (`movementDiaryAvailableProvider`). The NHS advice is the first thing on the page: call the midwife or maternity unit
   straight away if movements are fewer, stop or change, do not wait until tomorrow, do not use a home doppler. It also
   offers a call button for the saved maternity number, or a link to `/pregnancy-help`. One large button notes a
   session: how it felt next to what is usual for this baby (usual, less, different, not sure), what kind of movements
   (optional) and a note. Any answer except "usual" shows the call advice in the sheet at once, and keeps it at the top
   of the page for 24 hours. "What is usual for your baby" describes the last 14 days of sessions noted as usual in
   words only (times of day, kinds of movement). There is no count, target, average or reassurance. When a pregnancy
   ends, for any reason, the page shows a neutral "Nothing to show here now" titled "Put away", with no mention of a
   baby. Sessions from an earlier pregnancy are kept but never shown with a new one.
2. **Checklist and questions** (`/pregnancy-checklist`). The person picks the UK (NHS), India (MoHFW) or US (ACOG)
   schedule. Nothing is guessed from the locale. Shows the appointment for this week or the next one, then every
   appointment with lines to tick and questions to ask. The packing list reuses the NHS hospital bag lines already in
   `pregnancyListsProvider` (ticked in the same store, so nothing is kept twice) and adds a few lines for each region.
   **Foods** (`/pregnancy-foods`): 23 foods to avoid, limit or prepare with care. They can be searched by name or by
   other names (brie, sushi, coffee) and each one names its source.
3. **Fertility chart** (`/fertility-chart`). One cycle per page with temperature, ovulation tests, mucus and sex on the
   same days. Swipe (`SwipePages`) or use the 48 px arrows to move between cycles. There is also a list view. The cover
   line and the three shift readings come from `sustainedTemperatureRise` in `ovulation_signals.dart`. The cover line is
   drawn on the highest of the six readings before the rise. They are drawn only while `estimatePolicy.fertility` is on.
   The share button saves the chart card as a PNG at 3x and opens the system share sheet (`share_plus`, already a
   dependency). The page is hidden while "Hide private" is on, and put away during pregnancy, after a birth or loss,
   and in first period mode. **Waiting to test** (`/two-week-wait`): estimated ovulation and period day (both called
   estimates, with a range), how many days until a test is reliable, the existing `pregnancyTestAdvice` lines, what is
   known about implantation, and an explicit refusal to read symptoms.
4. **First period mode** (`/first-period`). Covers signs a first period may be coming, what to keep in a bag, pads,
   period pants, tampons (with toxic shock), cups, how to tell someone, why uneven cycles are usual, and when to see a
   doctor. It says nothing about fertility, sex or pregnancy, and a test checks this. The switch on the page is the
   public API (below). While the mode is on, `resolveEstimatePolicy` gives no fertility, no late notices and no phase
   names, whatever the goal. It also gives no period estimate until 4 period starts are recorded. A pregnancy or
   postpartum state still takes priority.
5. **After the birth** (`/after-birth`). For a birth in the last year (`afterBirthToolsProvider`). Never shown after a
   loss or during a pregnancy. Feeds have optional timers (left, right, both, bottle), or can be noted without timing.
   The minutes on screen update once a minute, and the timer is cancelled when the widget goes. A timer left running
   for 3 hours is closed with no time. Nappies (wet, dirty, both) are shown as today's facts, with the NHS day-5 guide
   as information, not a goal. The recovery check covers 10 areas (getting better, about the same, worse). Any area
   marked worse shows its NHS or WHO warning sign: either "get help now" first on the page, or "tell your midwife,
   health visitor or GP soon". Mood is signposting to a health visitor only. The Edinburgh Postnatal Depression Scale
   is not reproduced.

All pages use `GlassPageScaffold`, `CareCard`, `SourceLinks`, `ItemPill` and `ListRow`. Headers use `PaperArt`
(`PictureHeader`: notebook, bowl, moonHills, flower, blanket), and lines and buttons use `AppSymbol`. No new symbols or
scenes were added (that would regenerate shared generated files). Feeds, nappies and parts of the recovery check use
the nearest existing symbols, so a designer may want dedicated ones.

## Public API

```dart
// lib/features/stages/application/first_period_controller.dart
firstPeriodModeProvider             // AsyncNotifier<FirstPeriodMode>
  .notifier.turnOn({DateTime? firstPeriod, DateTime? today})
  .notifier.turnOff()               // keeps the first period date
  .notifier.setFirstPeriod(DateTime?)
firstPeriodModeOnProvider           // Provider<bool>
FirstPeriodMode.stageWith(recordedPeriods:) // notYet / firstYears

// lib/features/tracking/domain/life_stage.dart (additive)
EstimatePolicy.firstPeriods
resolveEstimatePolicy(..., firstPeriods: false, recordedPeriodStarts: 0)
firstPeriodStartsBeforeEstimates    // 4

// Availability, for links from other screens
movementDiaryAvailableProvider      // pregnancy active and >= 16 weeks
afterBirthToolsProvider             // birth in the last year, not pregnant, not after a loss
fertilityChartAllowed(EstimatePolicy)

// Records
movementSessionsProvider, currentMovementSessionsProvider
antenatalChoicesProvider (setRegion, toggle, clearTicks)
feedsProvider (start, stop, note, remove), nappiesProvider (add, remove), recoveryChecksProvider (add, remove)

// Routes
StageRoutes.*, stageRoutes          // lib/features/stages/stage_routes.dart
```

Suggested hooks for the owners of other screens (not done here): a settings or onboarding row that calls
`turnOn`/`turnOff`; links from the pregnancy screen to `/baby-movements`, `/pregnancy-checklist` and
`/pregnancy-foods`; from the conceive dashboard to `/fertility-chart` and `/two-week-wait`; from the after-birth
dashboard to `/after-birth`. In first period mode, the log screen could also hide the intimacy and tests groups. That
is not done here because the log is shared.

## Routes

| Path | Screen |
|---|---|
| `/baby-movements` | `BabyMovementsScreen` |
| `/pregnancy-checklist` | `PregnancyChecklistScreen` |
| `/pregnancy-foods` | `PregnancyFoodsScreen` |
| `/fertility-chart` | `FertilityChartScreen` |
| `/two-week-wait` | `TwoWeekWaitScreen` |
| `/first-period` | `FirstPeriodScreen` |
| `/after-birth` | `AfterBirthScreen` |

## Storage keys

All are `StorageKind.backup`, versioned JSON through `JsonRecordStore`. They are in the full backup and are deleted by
erase through the registry. A value written by a newer version is read-only.

| Key | Holds | Merge |
|---|---|---|
| `cc.stages.movements.v1` | `sessions` | nestedRowsById |
| `cc.stages.antenatal.v1` | `region`, `done` ids | keepMine |
| `cc.stages.first_period.v1` | `on`, `firstPeriod`, `since` | keepMine |
| `cc.stages.feeds.v1` | `feeds` | nestedRowsById |
| `cc.stages.nappies.v1` | `nappies` | nestedRowsById |
| `cc.stages.recovery.v1` | `checks` | nestedRowsById |

The existing keys are unchanged: `cc.preg.movement.v1` (movement notes) and `cc.preg.lists.v1`, which the packing list
reads and toggles through the existing notifier.

## Shared files touched

- `lib/core/router/app_router.dart`: 1 import and `...stageRoutes,` (2 lines).
- `lib/core/storage/storage_registry.dart`: one block of 6 keys.
- `lib/features/tracking/application/life_stage_provider.dart`: 1 import and 2 arguments.
- `lib/features/tracking/domain/life_stage.dart`: the `firstPeriods` field, its parameters, the rule, the constant, the
  `phases` and `explanation` changes. This is larger than one or two lines because the brief asks for the policy
  itself to treat first period mode safely, and `dart format` re-indented the `explanation` switch. No enum gained a
  value, so no exhaustive switch elsewhere changes.

## Test results

Run on Flutter 3.41.6 (Dart 3.11.4).

- `flutter test test/features/stages`: **35 passed, 0 failed** (25 rule tests, 10 screen tests).
- `flutter test --dart-define=SHOTS=true test/shots/stages_shots_test.dart`: **21 passed** (7 pages in light, dark,
  and 320 wide at 200% text). I looked at movements, chart, after birth, first period and checklist. One fix came from
  this: the packing header overflowed at large text.
- `flutter analyze`: **0 errors, 0 warnings**. 200 infos in total, against 168 on the base branch. The new ones are
  `no_adjacent_strings_in_list` in content lists, the same style the existing content files use.
- Whole suite, `flutter test`: **1984 passed, 426 skipped (shot tests without `SHOTS=true`), 2 failed**. Both
  failures also happen on the untouched base branch `origin/cloud/ios-base` (checked in a separate worktree), so this
  branch did not cause them:
  - `test/widget/tracking_disclosure_test.dart`, "Insights answers every question on one page": "Cycle review" is not
    found. It fails the same way on the base branch.
  - `test/widget/first_run_test.dart`, "someone already set up goes straight to Home, with no tips": it times out
    after 10 minutes. It also hangs on the base branch.

## Sources

NHS
- Your baby's movements: https://www.nhs.uk/pregnancy/keeping-well/your-babys-movements/
- Your antenatal appointments: https://www.nhs.uk/pregnancy/your-pregnancy-care/your-antenatal-appointments/ (read for this work)
- Vaccinations in pregnancy: https://www.nhs.uk/pregnancy/keeping-well/vaccinations/
- Foods to avoid in pregnancy: https://www.nhs.uk/pregnancy/keeping-well/foods-to-avoid/ (read for this work; pâté is now "keep chilled")
- Doing a pregnancy test: https://www.nhs.uk/pregnancy/trying-for-a-baby/doing-a-pregnancy-test/
- Signs and symptoms of pregnancy: https://www.nhs.uk/pregnancy/trying-for-a-baby/signs-and-symptoms-of-pregnancy/
- Planning your pregnancy: https://www.nhs.uk/pregnancy/trying-for-a-baby/planning-your-pregnancy/
- Ectopic pregnancy: https://www.nhs.uk/conditions/ectopic-pregnancy/
- Starting periods: https://www.nhs.uk/conditions/periods/starting-periods/
- Periods: https://www.nhs.uk/conditions/periods/
- Toxic shock syndrome: https://www.nhs.uk/conditions/toxic-shock-syndrome/
- Is my baby getting enough milk: https://www.nhs.uk/baby/breastfeeding-and-bottle-feeding/breastfeeding/enough-milk/
- Your post-pregnancy body: https://www.nhs.uk/conditions/baby/support-and-services/your-post-pregnancy-body/
- Your 6-week postnatal check: https://www.nhs.uk/conditions/baby/support-and-services/your-6-week-postnatal-check/
- Postnatal depression: https://www.nhs.uk/mental-health/conditions/post-natal-depression/overview/
- Hospital bag checklist (existing list, reused): https://assets.nhs.uk/campaigns-cms-prod/documents/Hospital_bag_checklist-Best_Start_in_Life_NHS.pdf

MoHFW (India)
- Maternal health guidelines, National Health Mission (four antenatal visits; gestational diabetes guidelines 2018): https://nhm.gov.in/index1.php?lang=1&level=3&sublinkid=822&lid=218
- Pradhan Mantri Surakshit Matritva Abhiyan: https://nhm.gov.in/images/pdf/programmes/maternal-health/guidelines/Pradhan_Mantri_Surakshit_Matritva_Abhiyan.pdf
- Anemia Mukt Bharat: https://anemiamuktbharat.info/

ACOG, AAFP, FDA (US)
- Routine tests during pregnancy: https://www.acog.org/womens-health/faqs/routine-tests-during-pregnancy
- Group B strep and pregnancy: https://www.acog.org/womens-health/faqs/group-b-strep-and-pregnancy
- Vaccines during pregnancy: https://www.acog.org/womens-health/experts-and-stories/the-latest/vaccines-during-pregnancy
- Nutrition during pregnancy: https://www.acog.org/womens-health/faqs/nutrition-during-pregnancy
- Your first period: https://www.acog.org/womens-health/faqs/your-first-period
- Committee Opinion 651, Menstruation in girls and adolescents: https://www.acog.org/clinical/clinical-guidance/committee-opinion/articles/2015/12/menstruation-in-girls-and-adolescents-using-the-menstrual-cycle-as-a-vital-sign
- AAFP 2023, Prenatal care: an evidence-based approach: https://www.aafp.org/pubs/afp/issues/2023/0800/prenatal-care.html
- FDA and EPA, Advice about eating fish: https://www.fda.gov/food/consumers/advice-about-eating-fish
- FDA, Food safety for pregnant women: https://www.fda.gov/food/people-risk-foodborne-illness/food-safety-pregnant-women-and-their-unborn-babies

WHO and papers
- WHO recommendations on maternal and newborn care for a positive postnatal experience (2022): https://www.who.int/publications/i/item/9789240045989
- Wilcox, Baird, Weinberg. Time of implantation of the conceptus and loss of pregnancy. NEJM 1999;340:1796-9: https://www.nejm.org/doi/full/10.1056/NEJM199906103402304
- Temperature shift rule: the existing `ovulation_signals.dart` (classic three-over-six heuristic; see docs/prediction-evaluation.md)

**FOGSI was not used.** I could not read a public FOGSI antenatal schedule from here, and the brief says to leave out
what cannot be sourced. The India schedule is from MoHFW only. Of the ACOG pages, only the URLs were confirmed: the
FAQ pages refused automated reading. The US timings (glucose 24 to 28 weeks, Tdap 27 to 36, RSV vaccine 32 to 36 from
September to January, GBS 36 to 37 weeks) are standard ACOG and CDC guidance, and a secondary chart citing ACOG agreed
with them. They still need checking against the live pages.

## What a clinician should check

- **Movements:** the diary opens from 16 weeks to match `PregnancyState.showsMovement`. Is 16 right for a diary, or
  should it open at 24? Does the doppler line ("A heartbeat does not mean your baby is well") match current NHS and
  Tommy's wording? Is the 24-hour window for keeping a "call now" banner up right?
- **Schedules:** the UK weeks are checked against the NHS page as read today, but RSV (from 28 weeks) and whooping
  cough (from 16 weeks) are worded from the NHS vaccinations page. For India, check the MoHFW visit windows, the Td,
  IFA (from the fourth month), calcium (after the first trimester) and gestational diabetes test timings, and whether
  JSY and PMSMA are named correctly. For the US, check every timing above against current ACOG pages. The visit
  frequency is the traditional schedule, and ACOG now supports tailored schedules.
- **Foods:** the UK and US differences (eggs, deli meats, pâté), the caffeine and fish limits, and the herbal tea
  wording.
- **Fertility chart:** whether drawing the cover line on the highest of six (rather than at +0.05 or +0.1) is the
  wording a fertility awareness educator would use. The rule also ignores disturbed readings entirely.
- **Two week wait:** the 6 to 12 day implantation wording, and whether the ectopic warning belongs on this page.
- **First periods:** the age wording ("10 to 15 common, 8 to 16"), the see-a-doctor list (ACOG CO 651, including
  "changing every 1 to 2 hours" and "more than 45 days apart"), the tampon wording (4 to 8 hours, lowest absorbency),
  and whether 4 recorded period starts is enough before estimates appear.
- **After birth:** each recovery warning sign, especially the bleeding wording ("soaking a pad in an hour or less,
  passing large clots"), which differs slightly from the existing CDC-based "clots larger than an egg" in
  `help_guidance.dart`. Also the NHS day-5 nappy numbers, the 3-hour forgotten-timer rule, and the mood signposting
  (no EPDS items are reproduced).
