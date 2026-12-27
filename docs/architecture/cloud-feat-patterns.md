# cloud/feat-patterns: What goes together, Compare cycles, Your year

Branch `cloud/feat-patterns`, from `origin/cloud/ios-base`. Flutter 3.41.6.
Everything here is Flutter code in this repository, checked by unit and
widget tests and looked at in test screenshots (`build/shots/patterns-*.png`).
The screenshots are taken with the test renderer and show layout, not
behaviour on a phone; nothing was run on a device.

## What works

**What goes together** (`/patterns`, `PatternsScreen`). Links in the person's
own records between symptoms, moods, strong pain, short or restless sleep, low
energy, low water, movement, medicine taken and cycle position (period days,
the 7 days before a recorded period). Only links that hold up after the
correction for many questions are shown, each as a sentence with its counts,
for example "On days after under 6 hours of sleep you logged headache 31 times
out of 67, otherwise 34 out of 218.", with two bars of the same counts and the
two pictures (`AppSymbol`). Split into "More often together" and "Less often
together". Fewer than 60 logged days: "Nothing to look at yet" with the count.
Nothing survives: "Nothing clear yet", said as a fair answer. A "How this is
worked out" card states the method in plain words. No sentence says cause,
and none suggests a treatment (a test checks the words).

**Compare cycles** (`/compare-cycles`, `CompareCyclesScreen`). Any two finished
cycles, this cycle, or the usual, picked from two sideways rows of pills.
Default: this cycle against the usual (or the two newest). Shows length,
period days, days logged and strongest pain; temperature as two lines (solid
and dashed, so they differ by more than colour); every symptom and mood with
its `AppSymbol` and the cycle days it came on each side; then every cycle day
with flow, pain, symptom and mood pictures and the same in words. The two sides
sit next to each other and stack when the text is large or the screen is
narrow. Every row has one screen reader label that reads both sides
("Day 3. This cycle: Light flow, pain 4 out of 10, Cramps. Usual: Period.").
In pregnancy and after a pregnancy ends it says it is resting. "Usual" is the
median length of finished cycles counted for estimates, and on each day what
was logged in at least half of the finished cycles that logged that day (and
at least two). A recorded period day with no flow logged is a period day of
unknown amount, never "no flow".

**Your year** (`/your-year`, `YourYearScreen`). A full-screen story with
6 to 8 pages, in the style of `lib/features/stories` (bars, tap the sides,
arrow keys, Escape, Back and Next buttons with a screen reader, nothing moves
by itself). Pages: a sky with a star for each month (bigger for more days
logged), the year as dots (one per day, period days in rose), cycles as moons,
the usual length with a line per finished cycle, the three most logged moods
and symptoms with their pictures and day counts, the year as a garden (a
flower per logged day), and a closing page. The counts come from
`buildCycleStory` (cycle_story.dart). There are no grades, streaks or
comparisons with other people (a test checks the words). In pregnancy or after
a pregnancy ends there are no cycle pages and no period days in the drawings.
After a loss the cover is plainer. With "Hide private" on, tags the person
wrote are left out. Notes never appear.

The existing `StoryReader` takes one picture for every page and no share
button, so it did not fit. `YourYearScreen` copies its layout and controls
instead, and the closing page reuses `StoryPicture(StoryArt.hills)`.

**Share.** The share button opens a sheet with a preview of the picture and
two switches, "The drawing" and "The words and numbers". Both start off, so
by default the picture is a plain sky (no stars by month) and "My year". The
picture is the preview (`RepaintBoundary.toImage`, 3x), handed to
`share_plus` as a PNG.

**Cards for other pages:** `PatternsCard`, `CompareCyclesCard` and
`YourYearCard`. Each opens its page. `CompareCyclesCard` draws nothing in
pregnancy or after a pregnancy ends.

## The method (What goes together)

Code: `lib/features/patterns/domain/` (`pattern_items.dart`,
`exact_tests.dart`, `pattern_finder.dart`). Pure Dart, no Flutter.

1. **Days.** From the first to the last logged day. A day that was not logged
   is left out, never counted as a day without anything. On a logged day,
   something not logged counts as "not logged that day", and every sentence
   says "logged". A measure counts only on the days it was recorded: sleep,
   sleep quality, energy, water and pain. The cut points are fixed in advance
   so that no threshold is picked because it gave a link: sleep under 6 hours,
   Restless or Interrupted sleep, energy Low, water under 1.5 litres, pain 5 or
   more out of 10. The 10 most logged symptoms and 6 most logged moods are
   used. Tags the person wrote count only while "Hide private" is off.
2. **Questions.** Every pair on the same day. On the next day, every ordered
   pair (both directions) in which one side is a day measure (sleep, water,
   energy, movement, medicine, pain). Symptom to symptom and mood to mood on
   the next day are left out, because each extra question raises the bar for
   all the others. Cycle position is asked against everything on the same day,
   and never in pregnancy or after a pregnancy ends.
3. **Allowing for the cycle.** Days are split by cycle position, worked out from
   recorded periods only: period days 1 to 2, later period days, the 7 days
   before a recorded start, and the rest. The p-value is the exact conditional
   test of no association across these strata (Mantel and Haenszel; the exact
   form is Gart 1970, as in R `mantelhaen.test(exact = TRUE)`). With one
   stratum it is Fisher's exact test, and it is checked against R values.
4. **Days that run in spells.** Consecutive days are not independent. The test
   also works out a normal approximation whose variance is widened by
   (1 + r)/(1 − r), where r is the product of the two series' lag-1
   autocorrelations (Bartlett 1935; Bayley and Hammersley 1946). It keeps the
   larger of the two p-values, so this step can only make a link harder to
   show. Before this step, fully-null simulated people saw a false
   cycle-position link 5% of the time. After it, 1.2%.
5. **Minimum days.** At least 60 logged days in total, about two months. Each
   question needs at least 10 days with A and 10 without, and B logged on at
   least 6 of the compared days and not logged on at least 6. Below 10 days
   per side, a single day moves a share by more than 10 points. Below 6, a
   question cannot reach significance after the correction, so asking it
   would only raise the bar for the others. The filter looks only at the
   margins of each table, never at the association itself, so it does not
   bias the test (Bourgon, Gentleman and Huber 2010).
6. **Many questions.** Benjamini–Hochberg is run separately on two families,
   cycle position and pairs, each at 2.5%, so the two together stay within a
   5% false discovery rate. With one family, the strong and common
   cycle-position links lowered the bar for pairs: 9% of cycle-driven
   simulated people saw a false pair link. With two families, 1.0%.
7. **Worth a sentence.** A link has to differ by at least 10 percentage points
   between the two shares. It is also dropped if the cycle-adjusted direction
   disagrees with the raw counts in the sentence.

The finder runs on another isolate (`compute`) when there are 120 logs or
more (`patternsRunnerProvider`). A year of logs takes milliseconds: 500
simulated people take about 3 seconds in total.

### Measured false discovery rate and power

The simulated people are in `test/unit/patterns/simulated_people.dart`.
Their logs are made to look like real records: cramps, pain, medicine,
fatigue and low energy follow the first period days, and bloating, tender
breasts, acne and irritability follow the days before a period. Symptoms run
in spells, sleep and water drift from day to day, 55–95% of days are logged,
and each field is logged on only some days. Histories are 120 to 414 days
long. The numbers below are the output of `pattern_finder_test.dart` from the
final run.

| Simulated people | Result |
|---|---|
| 500 with no links at all (nothing follows the cycle either) | **6 of 500 (1.2%)** saw any link; 6 false links in total |
| 500 where things follow the cycle but are not linked to each other | **5 of 500 (1.0%)** saw a false link between two things; 5 false links next to 1,591 true cycle-position links (0.3% of all links shown were false) |

Power, 200 "steady" people each: logs 9 days in 10, sleep on 90% of them at
about 6.5 hours, water on 80% at about 1.7 litres. Planted: the chance of a
headache on the day after a night under 6 hours, and of bloating on a day
under 1.5 litres of water, each raised by the number of points shown (base
rates 4–22% before the cycle's effect).

| History | +20 points: sleep → headache next day | +20: water → bloating | +30: sleep → headache | +30: water → bloating |
|---|---|---|---|---|
| 180 days | 3/200 (2%) | 6/200 (3%) | 12/200 (6%) | 30/200 (15%) |
| 365 days | 21/200 (11%) | 32/200 (16%) | 89/200 (45%) | 132/200 (66%) |
| 730 days | 110/200 (55%) | 138/200 (69%) | 185/200 (93%) | 193/200 (97%) |

In plain words, the method is strict. A link the size of "a headache after
40% of short nights instead of 13%" is usually seen within one to two years
of steady logging, and rarely within six months. The next-day sleep link is
harder to see than the same-day water link, because sleep drifts over several
days and the spell adjustment widens its test. The tests fail if the null
rates go above 2.5%, or if power at 365 days (+30, water) falls below 50% or
at 730 days (+30) below 50% for sleep and 85% for water.

## Public API

`lib/features/patterns/patterns.dart` exports:

- `PatternsCard`, `CompareCyclesCard`, `YourYearCard`: `ConsumerWidget`s with
  no parameters. Each is an `AppCard` with a `ListRow(showChevron: true)` that
  pushes its route.
- `PatternRoutes.patterns` (`/patterns`), `PatternRoutes.compareCycles`
  (`/compare-cycles`), `PatternRoutes.yourYear` (`/your-year`), and
  `patternRoutes` (the `GoRoute`s).

Also available inside the feature:

- Providers: `patternsProvider` (`FutureProvider<PatternReport?>`),
  `patternsRunnerProvider` (replace it in widget tests with a synchronous
  runner, because an isolate never answers under the fake clock),
  `compareSourceProvider`, `yourYearProvider`, and `yearSharerProvider`
  (replaceable in tests).
- Pure functions: `findPatternsFor(PatternInput)`, `CompareSource`,
  `buildYearStory`, and `cyclesAreQuiet(EstimatePolicy)`.

## Storage keys

None. Nothing new is stored. Every page is worked out from the existing
records each time, so there is nothing to add to the storage registry, the
backup or the erase.

## Shared files touched

- `lib/core/router/app_router.dart`: 2 lines, one import of
  `features/patterns/presentation/pattern_routes.dart` and `...patternRoutes,`
  at the end of the route list.

Nothing else outside `lib/features/patterns/` and the new tests was changed.
The Insights files were not touched, and no card was placed on an existing
screen: whoever owns those screens can add `PatternsCard`,
`CompareCyclesCard` and `YourYearCard`.

New tests: `test/unit/patterns/` (finder, simulated people, compare, year),
`test/widget/patterns_screens_test.dart`, `test/shots/patterns_shots_test.dart`.

## Test results (final run)

- `flutter analyze`: no errors and no warnings. 168 infos remain in other
  files, none in this feature.
- `flutter test test/unit/patterns`: **29 passed**.
- `flutter test test/widget/patterns_screens_test.dart`: **6 passed**.
- `flutter test --dart-define=SHOTS=true test/shots/patterns_shots_test.dart`:
  **11 passed**, 28 pictures. Pages were checked in light and dark at 390 wide,
  and Patterns, Compare and Your year (with its share sheet) at 320 wide with
  200% text.
- Whole suite, `flutter test`: **1984 passed, 416 skipped (shots), 2 failed**.
  Both failures happen in the same way on the untouched base branch
  `origin/cloud/ios-base`, checked in a separate worktree:
  - `test/widget/tracking_disclosure_test.dart`: "Insights answers every
    question on one page"
  - `test/widget/first_run_test.dart`: "someone already set up goes straight
    to Home, with no tips" (times out after 10 minutes)

## What is unsure

- **The method has only been tested on simulated people.** Real records may
  have stronger spells, different logging habits (for example, logging a
  symptom only on bad days), or cycle effects finer than four strata. Any of
  these could raise the real false-link rate above the measured 1%.
- **Power is modest.** Most people will see "Nothing clear yet" for months.
  This is deliberate, but the thresholds (60 days, 10 per side, 2.5% per
  family) could be tuned once there is feedback.
- **Cycle position uses recorded periods.** Days in the current cycle cannot
  be "before a period" until the next period is recorded, so they count as
  "the rest". A period with no recorded end is its start day plus the flow
  days logged after it.
- **"Usual" in Compare cycles** is a simple majority rule. With many cycles
  it is noisy for symptoms that come often (several scattered days can pass
  half).
- **The share picture** was checked in a widget test (it makes a PNG) and in
  screenshots, not through a real Android share sheet.
- **The drawings** were judged only from test screenshots, which use the test
  renderer. Glass, the lens and real fonts on a phone were not checked.
- **Pull down to close.** The Your year reader closes with its close button,
  Escape and system back, but not with a pull down as `StoryReader` does.
