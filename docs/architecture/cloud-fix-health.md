# CycleCare 3.1: health safety and estimate fixes (findings 0 to 12)

Branch `cloud/fix-health`, from `origin/cloud/ios-fixbase` (c7178d9). Flutter 3.41.6 stable.
Every finding in `review-3.1.json` from 0 to 12 was reproduced before it was fixed. Each fix has a test
that failed on the code before the fix and passes after it. To check that, the old source file was
restored next to the new test, or the test was copied into a worktree of the base commit. The exceptions
are noted under the finding. Nothing here is a clinical validation. It describes what the Flutter code
does and what the automated tests show. These are widget and unit tests, not device runs. No
screenshots were used as evidence.

## Summary

| # | Finding | Real? | Fixed in |
|---|---------|-------|----------|
| 0 | Home quick bleeding picks: no advice in sight (blocker) | Yes, all three scenarios | `home_logged.dart`, `home_insight.dart`, `home_screen.dart` |
| 1 | Symptom strength and bleeding symptoms ignored by advice | Yes | `urgent_advice.dart`, `log_day_page.dart` |
| 2 | "May be pregnant" only on the day of the positive test | Yes | new `mayBePregnantProvider`, used by every advice path |
| 3 | An older "Not now" hid a new positive test from the stories | Yes | `openPositiveTest` in `conceive_guidance.dart` |
| 4 | Fertility article cards while fertility details are off | Yes | `pickArticles(fertility:)`, `storiesFor` |
| 5 | "What usually comes next" ignored the policy | Yes, and also while late | `symptomOutlookProvider`, `symptomOutlook(leaveOut:)` |
| 6 | Ovulation marks and averages on pill and excluded cycles | Yes | `PredictionContext.onHormones`, `CycleGlance`, `buildInsightCycles` |
| 7 | Pregnancy cards invented "Week 4" | Yes | `storiesFor`, `stories_provider.dart` |
| 8 | After a loss, Learn and the assistant still offered cycle topics | Yes | `offeredNow` and `kAfterLossArticleIds`, `assistantSuggestions` |
| 9 | Day panel and ring named phases Home would not | Yes, all three scenarios | `dayPlaceProvider`, `markedStatusProvider` |
| 10 | Partner snapshot shared estimates when timing unknown or late | Yes | `partner_snapshot_builder.dart` |
| 11 | Home and Insights disagreed on "usual" | Partly. The two range functions were already unified in the base (both use `DeviationThresholds.usualCycleDays`, 24 to 38). The rest was real: a green "usual" from two cycles | `UsualLengths` reads the irregular-cycles check |
| 12 | The regularity band ignored hormones and age | Yes. The band already used the age range in the base; the note and the hormone case did not | `RegularitySection(report:)` |

## Per finding

### 0. Advice from Home's quick picks (blocker)
- **Fix.** `HomeLogged` shows an `UrgentAdviceSlot` for the chosen day, right under the picks.
  - When advice appears because of a tap (not when the page opens on a day that already has some), the
    page scrolls so the whole card is visible above the tab bar. It jumps instead of animating when
    reduced motion is on.
  - `HomeInsight` leaves out today's advice while the log is on today, so the card is not shown twice.
    It shows today's advice at the top while the strip is on another day.
  - The positive-test page now has `HomeInsight(notes: false)` for that case.
- **Test.** `test/widget/home_urgent_advice_test.dart`, using the real app at 390 x 844. Each check
  requires the card to be fully on screen above the tab bar:
  - very heavy on a past strip day;
  - very heavy today, which also checks the card is under the picks;
  - "Light" on the positive-test page;
  - light bleeding two days after a positive test (finding 2 from Home).
- **Before the fix.** All four failed on the base: "Found 0 widgets".

### 1. Symptoms and strength
- **Fix.** `urgentAdviceFor` reads symptoms when the person may be pregnant:
  - "Bleeding" and "Spotting" count as bleeding.
  - A strong (level 3) "Cramps", "Stomach pain", "Pelvic discomfort", "Pelvic pressure", "Ovulation pain",
    "Back pain", "Lower back tension", "Shoulder pain", "Headache" or "Migraine" counts as strong pain.
  - "Shoulder pain" counts at any strength.
  - Older spellings are read through `canonicalOption`.
- **Outside pregnancy (decision).** A strong symptom on its own does not raise the severe-pain card. On a
  three-step scale, "strong" covers what the 0 to 10 scale records as 7 to 10, and the existing rule asks
  for 9. This is written as a comment in the code and is listed for a clinician below.
- **Log placement.** `urgentSections` tells the log which parts raised the advice ('flow', 'pain',
  'symptoms'). `LogDayPage._place` puts the card beside the piece just answered, or else beside the first
  of those parts.
- **Tests.**
  - `test/unit/health/urgent_advice_pregnancy_signs_test.dart`: the rules.
  - `test/widget/urgent_advice_symptoms_test.dart`: strong Cramps from the log in pregnancy (card on
    screen), and the "Bleeding" symptom from Home in pregnancy.
- **Before the fix.** Both widget tests failed on the base: "Found 0 widgets".

### 2. One "may be pregnant" rule
- **Fix.** `mayBePregnantProvider` returns `bool Function(DateTime day)`, from the pure `mayBePregnantOn`
  in `health/domain/may_be_pregnant.dart`.
  - It is true while a pregnancy is followed or the goal is pregnancy.
  - It is also true from a positive test for 60 days (the span Home already uses), in any goal, and
    whether or not the test was put away with "Not now".
  - It stops from the day a pregnancy is recorded as ended on or after the test.
  - Bleeding after the test does not end it, even when that bleeding is recorded as a period. That
    bleeding is the case the advice is for.
- **One path to the advice.** `shownUrgentAdvice(ref, log)` combines the rule, `urgentAdviceFor` and the
  "closed" list. Every place uses it, or `UrgentAdviceSlot`, which calls it: the log, Home's log, the
  calendar day panel, the bleeding sheet, the pain tab, the log search sheet and the companion check-in.
  The `pregnant:` argument some callers pass is only added on top.
- **Test.** The unit tests above (positive on Monday, light bleeding on Wednesday), plus the Home widget
  test in finding 0.

### 3. Positive test and "Not now"
- **Fix.** `openPositiveTest(periods, logs, today, dismissed)` is one helper, used by the stories, Home and
  the conceive dashboard.
- **Test.** `test/unit/stories/stories_provider_test.dart`. The stories-set test failed with the old
  `stories_provider.dart`.

### 4. Fertility cards while fertility details are off
- **Fix.**
  - `pickArticles(fertility:)` drops fertility-category picks, and "ovulation-pain" unless it was logged
    (`pickSpeaksOfFertility`).
  - `articlePicksProvider` passes `policy.fertility` and the quiet days, so Care and Learn agree.
  - `storiesFor` drops such picks when `!facts.fertility`.
- **Test.** `test/unit/stories/story_fertility_test.dart`. The rail test failed with the old
  `story_rules.dart`.

### 5. "What usually comes next"
- **Fix.** The list is empty when `!policy.period` or `policy.pause != none` (hormonal, pregnancy,
  postpartum, predictions off).
  - It is also empty while the forecast is late. This was found while testing; the reviewer did not list
    it. A late day 37 still named "Cramps" from older long cycles.
  - "Ovulation pain" (`ovulationSigns`) is left out when fertility is not estimated, ovulation is hidden,
    or it is a quiet day.
- **Test.** `test/unit/tracking_outlook_policy_test.dart` (7 tests). All five policy tests failed with the
  old provider. The late case was shown to say "Cramps" with the old code.

### 6. Pill and excluded cycles
- **Fix.** `PredictionContext.onHormones(start)` is the one rule, and the forecast now uses it too.
  - `CycleGlance` places no egg or fertile days in a finished cycle that began on hormones or is excluded
    from predictions. `UsualLengths` leaves pill bleeds out of the cycle and period averages.
  - `buildInsightCycles(context:)` marks those cycles `hormonal`. They are not counted, get no estimated
    ovulation, and show "On hormones" with a one-line reason.
  - Insights regularity is worked out without them.
  - Home and Insights pass `tracker.context`.
- **Not changed.** The running cycle is left to the forecast, which already knows the span.
- **Test.** `test/unit/cycle_hormone_span_test.dart`.
  - The excluded-cycle test failed on the base.
  - The hormone-span tests use the new `context` parameter, so on the base they fail to compile rather
    than on an assertion.

### 7. Pregnancy week
- **Fix.** `pregnancyWeek` is passed only for a followed pregnancy with a due date.
- **Without dates,** the rail shows four cards, with no week and no trimester called current:
  - "Bleeding, pain and when to call";
  - "Add your dates";
  - vaccines;
  - the trimesters, under "Good to know".
- **Weeks 0 to 3 with dates:** no "Week 4". The cards are when to call, early signs, vaccines, and the
  trimesters under "First trimester".
- **Test.** `test/unit/stories/pregnancy_week_stories_test.dart`. Three tests failed on the old code.

### 8. After a loss
- **Fix.** `kAfterLossArticleIds`: when-to-get-help, heavy-periods, period-products, iron-energy,
  sleep-cycle, stress-late.
  - `offeredNow(article, afterLoss:)` decides for picks, shelves, subject chips, the list behind a chosen
    subject, and related articles. Typed search still finds everything.
  - A low mood is no longer picked as "PMS and PMDD" when `policy.phases` is false.
  - The assistant's suggested questions come from `assistantSuggestionsProvider` (policy and loss). After
    a loss, in pregnancy or postpartum, they are "When should I see a doctor?", "How can I sleep better?"
    and "Why do I feel so tired?".
- **Test.** `test/unit/education/after_loss_library_test.dart`.
  - The provider and Learn screen tests failed with the old provider and screen.
  - The existing `learn_test.dart` after-loss test still passes unchanged.

### 9. Day panel and ring
- **Fix.** `DayPlace.of(..., ovulation:)` names ovulation as follicular where it may not be named. It
  names no phase in the current cycle while the forecast is late.
  - `dayPlaceProvider` reads the fertile-window and ovulation settings and quiet days. The day panel uses
    it.
  - `markedStatusProvider` turns `ovulation` into `fertile` when the ovulation day is hidden. This also
    fixes Home's ring words ("Estimated fertile day").
- **Test.** `test/widget/day_phase_names_test.dart`. All three scenarios (panel with the fertile window
  off, ring with ovulation hidden, panel while late) failed in a base worktree.

### 10. Partner snapshot
- **Fix.**
  - With `isTimingUnknown`, only the cycle day and cycle start are shared.
  - While late, nothing is shared about the phase, phase starts, fertile window or ovulation. The days
    late are still shared, as the owner sees them.
- **Test.** `test/unit/partner/partner_snapshot_estimates_test.dart`. Two tests failed with the old
  builder.

### 11. One "usual"
- **Fix.** `UsualLengths` (used by Home and Insights) takes the spread from `checkIrregularCycles` itself,
  with pill bleeds left out.
  - "In the usual range" only when that check has its six cycles and found nothing.
  - "Varies more than usual" when it found something, or when three or more recent lengths are already
    far apart.
  - Otherwise "Not enough cycles yet to say more", shown in neutral with an hourglass.
  - Shorter and longer are still judged on the average against 24 to 38 (21 to 45 under 18).
  - The pattern-checks switch was already respected in the base.
- **Changed expectations in existing tests.** These encoded the behaviour the reviewer called wrong:
  - `cycle_glance_test.dart`: usual now needs 6 cycles; 2 cycles give `notYet`.
  - `insights_summary_test.dart`: `[26, 36]` gives `notYet`; the teenage case has 7 cycles.
  - `insights_screen_test.dart`: 5 cycles now show "Not enough cycles yet to say more".
- **New tests.** "far apart lengths are never called usual" and "pattern checks off".

### 12. Regularity band
- **Fix.** `RegularitySection(report:)`. When the checks are paused, there is no band, no "Usual range"
  line, and no judging note; the pause sentence is shown instead.
  - Under 18 the note uses the check's own wording, "21 to 45 days is usual", plus the care sentence only
    if the check found cycles outside it.
  - The chart keeps its scale; `TrendLine(showBand:)` only hides the band.
- **Test.** `test/widget/regularity_section_test.dart`. The hormonal and teenage tests failed in a base
  worktree.

## Found beyond the listed findings (sweep)
Each has a test that failed on the code before its fix.

| Where | What was wrong | Test |
|-------|----------------|------|
| Log search sheet | Advice for what was recorded there appeared only after closing the sheet | `urgent_advice_symptoms_test.dart` |
| Companion check-in card | Records symptoms into the day log, had no advice slot | same file (no "before" failure: its current symptoms cannot raise advice on their own) |
| Pattern checks (`cycleDeviationReportProvider`) | Counted pill bleeds as cycles after the pill was stopped | `deviation_hormone_span_test.dart` |
| Home screen widget (`home_widget_snapshot.dart`) | Phase, fertile and PMS words on hormonal contraception and while late, a date when timing is unknown, and "estimate was N days ago" in perimenopause | `home_widget_estimates_test.dart` |
| Log week strip | Used raw statuses: fertile and ovulation marks while late, and a hidden ovulation day | `day_phase_names_test.dart` |
| Assistant shared records (`ai_service.dart`) | Sent the fertile window while late, and a countdown when timing is unknown | `ai_context_estimates_test.dart` |
| Conceive dashboard and chart | Fertile days and shading while late or timing unknown | `conceive_late_test.dart` |
| Companion | Stone colours for the current cycle while late or unknown; next-period note when unknown | `companion/companion_estimates_test.dart` (the phase test already passed on the base because of the cycle-length guard) |
| Appointment report (PDF and text) | Gave a date when none can be estimated, and a moved date for a late period | `report_estimates_test.dart` |
| Tracking-mode summary card | "Estimated between ..." while late or unknown | `mode_summary_estimate_test.dart` |

One existing test (`home_widget_policy_test.dart`, "ordinary cycles still get their countdown") used a
history whose last period was seven months old. With the widget fix that history correctly gets no date.
The test now uses recent cycles and asserts "Period in". Its intent is unchanged.

Checked and fine in the sweep: the reminder planner, calendar month and year cells, Insights' own
current-cycle marks, the perimenopause dashboard, the partner view (it reads only the snapshot), the
postpartum page, and the self-care cards.

Postpartum bleeding (`postpartum_view.dart`) keeps its own, already sourced "This may need a call" sheet
for heavy bleeding or large clots. It is not routed through `urgentAdviceFor`, because the cycle advice
words do not fit lochia.

## Shared files touched
- **Advice.** `health_screen` was not touched.
  - `urgent_advice_card.dart`, `pain_tab.dart`, `log_day_page.dart` (the advice part and `_place`).
  - `home_logged.dart`, `home_insight.dart`, `home_screen.dart` (the `_insight` helper and the positive
    branch).
  - `calendar_day_sheet.dart` (`dayPlaceProvider`, `markedStatusProvider`).
  - `log_screen.dart` (one line), `log_search_sheet.dart`, `check_in_card.dart`.
- **Estimates.**
  - Stories: `stories_provider.dart`, `story_rules.dart`.
  - Learn: `article_picks.dart`, `article_picks_provider.dart`, `library_rules.dart`,
    `education_screen.dart`, `article_reader.dart` (one line).
  - Assistant: `ai_chat_screen.dart`, `ai_service.dart`.
  - Conceive and modes: `conceive_guidance.dart`, `conceive_dashboard.dart`, `mode_screens.dart`.
  - Partner and companion: `partner_snapshot_builder.dart`, `companion_day.dart`, `companion_notes.dart`.
  - Cycle domain: `cycle_prediction_service.dart` (`onHormones`), `cycle_glance.dart`,
    `insights_summary.dart`, `symptom_outlook.dart`.
  - Insights: `insights_controller.dart`, `insights_screen.dart`, `insights_cycles.dart`,
    `insights_charts.dart` (`showBand`), `insights_section.dart`, `home_my_cycles.dart`.
  - Reports and widgets: `cycle_review_providers.dart`, `cycle_report.dart`, `cycle_health_report.dart`,
    `home_widget_snapshot.dart`.
- **New files.**
  - `health/application/urgent_advice_provider.dart`, `health/domain/may_be_pregnant.dart`,
    `ai/assistant_suggestions.dart`.
  - Test helper: `test/support/seeded_container.dart`.
- No storage keys, routes or packages were added.

## Results
Run on the final tree with Flutter 3.41.6 (Dart 3.11.4).

- **`flutter analyze`: 172 issues, 0 errors.**
  - 3 warnings, all unused imports in `lib/features/splash/splash_screen.dart`, `lib/widgets/glass.dart`
    and `lib/widgets/phase_timeline.dart`. They are present in the base commit and are in files this work
    did not touch.
  - The rest are infos. Most are older lints such as `no_adjacent_strings_in_list` in the existing
    advice texts.
- **`flutter test` (whole suite, `--reporter=failures-only`): +2035 passed, ~452 skipped, -1 failed.**
  - The skipped tests are the screenshot tests, which run only with `--dart-define=SHOTS=true`.
  - The one failure is `test/widget/health_screen_smoke_test.dart`: "medicines have a way in before
    there is one". It fails the same way on the untouched base commit (`ensureVisible` finds no element),
    in the medicines area, outside findings 0 to 12. It is left for its owner.
  - A test warning found by analyze (an unused local in `day_phase_names_test.dart`) was fixed after
    that run. That file was rerun on its own: +7, all passed.
- **Baseline.** The base commit gave +1955 passed, ~452 skipped, -1 failed, the same failure.

## For a clinician to look at
1. **Pregnancy signs from symptoms.** In someone who may be pregnant, these raise "Get medical advice
   now":
   - "Bleeding" or "Spotting" at any strength;
   - "Shoulder pain" at any strength;
   - strong (top of three steps) cramps, stomach, pelvic, back, headache or migraine.

   Is shoulder pain at any strength right, or too broad? Should strong "Dizziness" count?
2. **Outside pregnancy, a strong symptom alone raises no card.** The severe-pain card needs 9 or more on
   the 0 to 10 scale. Should strong stomach or pelvic pain show the "Pain this strong should be checked"
   card anyway?
3. **How long a positive test counts.** It counts for 60 days without a followed pregnancy, and is ended
   only by a recorded end of pregnancy. A later negative test, or a period, does not end it. Days before
   the test are not covered. Is 60 days right, and should days just before a positive test count?
4. **After a loss, Learn offers six articles:** when to get help, heavy periods, period products and toxic
   shock, iron, sleep, and stress and a late period. Sleep and stress mention cycles in places. Please
   confirm the list.
5. **Assistant questions after a loss or in pregnancy:** "When should I see a doctor?", "How can I sleep
   better?" and "Why do I feel so tired?". They are answered from the library on the phone.
6. **Pregnancy cards without dates** say "A dating scan, or your midwife or doctor, can give you one"
   (NHS dating scan).
7. **Postpartum bleeding** keeps its own advice sheet, not the cycle advice. Please confirm its
   thresholds (heavy, large clots).
