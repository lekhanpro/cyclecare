# Prediction method and evaluation

CycleCare estimates periods, ovulation and fertile days on the phone, from
what the person logged. Estimates are never a probability of pregnancy, never
a contraceptive guide and never "safe days".

Every accuracy figure here comes from **synthetic people**. The figures
support engineering choices. They are not a claim about real accuracy, and
the app must not make one.

## Evidence

| Finding | Source | Used for |
| --- | --- | --- |
| 186,106 people. Predicting at the start of a cycle, a neural network and a skip-aware model (error 7.40 and 7.38 days) barely beat a mean (7.50). By day 40 the skip-aware model had about half the error (11.77 against 21.92). Cycle order made no significant difference. | Li et al. 2022, [PMC8714275](https://pmc.ncbi.nlm.nih.gov/articles/PMC8714275) | Updating the estimate every day; allowing for unlogged periods; weak recency weighting |
| 43,683 people. Length modelled as log-normal with one, two or three cycles per interval; about 4% of records flagged as possible missed logs. | Duttweiler et al. 2025, [arXiv 2508.05845](https://arxiv.org/html/2508.05845v1) (preprint) | The shape of the model |
| 165,668 cycles. Mean 28.7 days (SD 6.1); length, spread and share of long cycles by age. | Li et al. 2023, [PMC10226714](https://pmc.ncbi.nlm.nih.gov/articles/PMC10226714/) | Starting beliefs by age |
| 612,613 cycles. Luteal phase 12.4 ± 2.4 days, shorter in short cycles (8.0 at 15-20 days, 12.9 from 31). Bleeding 4.0 ± 1.5 days. | Bull et al. 2019, [PMC6710244](https://pmc.ncbi.nlm.nih.gov/articles/PMC6710244) | Luteal length by cycle length; period length |
| 75,981 LH-dated cycles. Luteal 12.77 ± 1.86 days with ovulation taken as the day after the surge. | Soumpasis et al. 2020, [PMC7164578](https://pmc.ncbi.nlm.nih.gov/articles/PMC7164578) | The app's dating convention |
| The urinary LH surge came 0.81 days before ultrasound ovulation. | Johnson et al. 2015, [PubMed 25720077](https://pubmed.ncbi.nlm.nih.gov/25720077/) (abstract) | How far a positive test can date ovulation |
| A positive test gave a 50-60% chance of ovulation within 24 hours. | Leiva et al. 2017, [PMC5712333](https://pmc.ncbi.nlm.nih.gov/articles/PMC5712333) (abstract) | A positive test does not close the fertile window |
| Temperature shift about 0.36 °C; missing readings degrade but do not prevent estimation. | Symul et al. 2019, [PMC6635432](https://pmc.ncbi.nlm.nih.gov/articles/PMC6635432) | Reading temperatures with gaps |
| Every day from 6 to 21 has at least a 10% chance of being fertile. | Wilcox et al. 2000, [PubMed 11082086](https://pubmed.ncbi.nlm.nih.gov/11082086/) (abstract) | A wide fertile window when little is known |
| Cycles stayed longer through the ninth cycle after stopping the pill. | Gnoth et al. 2002, [PubMed 12396560](https://pubmed.ncbi.nlm.nih.gov/12396560/) (abstract) | Wider ranges after hormones |

## The v3 method

Code: `cycle_length_model.dart` (the length model), `ovulation_signals.dart`
(luteal length, LH and temperature), `day_probabilities.dart`, and
`cycle_prediction_service.dart`, which joins them. All under
`lib/features/tracking/domain/`.

**1. Length.** A recorded interval is one ordinary cycle, a cycle from a long
tail, or two or three cycles with a period that was not logged. The model
holds 1,120 combinations of typical length (15 to 100 days) and spread, and
four rates of unlogged periods. Each recorded cycle makes some combinations
likelier. Older cycles count half as much after twelve. The length in settings
is a clue that recorded cycles can overrule, sooner when it is 28, which is
also what is stored when nobody chose anything. The result is a probability for every length from 10 to 200
days, so nothing is clamped to 21-45 days any more.

**2. Today.** Lengths already ruled out are removed and the rest rescaled, so
no estimate is ever in the past. If the person says "not yet", today goes too.
The first estimate for the cycle is kept: the period is **late** only after
the end of its first 80% range, and days late count from its middle.

**3. A period that may not have been logged.** The longer the wait, the
likelier it is that the period came unrecorded. At 50% the app stops counting
and asks (`isTimingUnknown`). Past gaps that look like two cycles are listed in
`missedPeriodGaps`, to ask about, never to edit.

**4. Ovulation.** Every pairing of a next start and a luteal length is
weighted by this cycle's LH tests and temperatures. A dated ovulation
therefore replaces the calendar guess. In v2.4 the two were averaged, which
could put a period a day after ovulation. 5% of belief is kept for a false
positive test, and a later surge outweighs an earlier one.

**5. What is shown.** The middle is the median. The range is the shortest run
of days holding 80%. The fertile window runs from five days before the early
end of the 80% range for ovulation to its late end, and
`likelyFertileStart`/`End` are the best six days in it.

**Special situations.** Bleeds on hormonal contraception are not used as
cycles. For nine cycles afterwards, with PCOS, and in perimenopause, the
spread and the long tail start wider. An 80% range wider than 21 days is
called unpredictable instead of getting a date.

**Choices, not evidence.** The spread between people (0.12 on the log scale),
the tail share (8%), the missed-log rates, the half-life, the special-situation
factors and the temperature noise (0.15 °C) are engineering choices. The age
table comes from published data but has only been tested on people drawn from
the same table.

## v3 against v2.4

```sh
flutter test --no-pub test/unit/prediction_skip_aware_benchmark_test.dart
```

Each cell is **v2.4 / v3**. Lower is better except coverage, which should be
near 80%. The log score and CRPS judge the whole distribution: they punish
both a wrong estimate and a false certainty.

- **A**: the v2.4 benchmark's recipe (500 people).
- **B**: built differently from the model on purpose. Gamma follicular phase,
  normal luteal phase, each person with their own rate of long cycles and
  unlogged periods, and an inexact length in settings (700 people). *Drifting*
  moves half a day per cycle in one direction. *60-day* and *20-day* have those
  typical lengths.
- **C**: drawn from the Li et al. 2023 age tables. The model starts from the
  same tables, so C checks calibration and is not a fair contest.

A is scored on the next recorded start, B and C on the next true start.

| Cohort | Group | Forecasts | MAE | Median | P90 | 80% coverage | Width | Log score | CRPS |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A | all | 7894 | 3.34 / 3.20 | 2 / 2 | 7 / 6 | 79.0 / 81.4% | 8.8 / 8.6 | 3.20 / 2.71 | 2.65 / 2.45 |
| A | 0 cycles | 500 | 3.77 / 3.77 | 3 / 3 | 7 / 7 | 71.4 / 78.8% | 9.0 / 10.0 | 3.27 / 2.96 | 2.87 / 2.70 |
| A | 1-2 cycles | 1000 | 4.23 / 3.53 | 3 / 2 | 10 / 8 | 62.8 / 78.4% | 7.0 / 9.1 | 4.10 / 2.87 | 3.47 / 2.71 |
| A | 3-5 cycles | 1500 | 3.32 / 3.12 | 2 / 2 | 7 / 6 | 80.9 / 81.4% | 9.7 / 8.7 | 3.20 / 2.71 | 2.64 / 2.40 |
| A | 6+ cycles | 4894 | 3.12 / 3.11 | 2 / 2 | 6 / 6 | 82.5 / 82.2% | 8.8 / 8.4 | 3.01 / 2.65 | 2.47 / 2.39 |
| B | all | 8600 | 4.10 / 3.49 | 2 / 2 | 9 / 7 | 74.7 / 80.0% | 9.6 / 9.0 | 3.54 / 2.79 | 3.25 / 2.68 |
| B | 0 cycles | 700 | 4.54 / 4.16 | 3 / 3 | 9 / 8 | 69.3 / 77.7% | 9.0 / 10.3 | 3.64 / 3.02 | 3.59 / 3.20 |
| B | 1-2 cycles | 1400 | 5.05 / 3.58 | 3 / 2 | 13 / 7 | 56.9 / 79.2% | 7.0 / 9.2 | 4.65 / 2.84 | 4.25 / 2.74 |
| B | 3-5 cycles | 1977 | 4.28 / 3.51 | 2 / 2 | 10 / 7 | 76.0 / 79.5% | 10.6 / 8.8 | 3.50 / 2.80 | 3.38 / 2.71 |
| B | 6+ cycles | 4523 | 3.66 / 3.35 | 2 / 2 | 8 / 7 | 80.5 / 80.8% | 10.0 / 8.8 | 3.19 / 2.73 | 2.84 / 2.57 |
| B | regular | 2217 | 3.00 / 2.43 | 1 / 1 | 6 / 4 | 82.0 / 88.2% | 7.4 / 7.4 | 2.95 / 2.37 | 2.43 / 1.95 |
| B | typical spread | 4287 | 3.92 / 3.37 | 2 / 2 | 8 / 6 | 75.6 / 80.7% | 9.3 / 8.8 | 3.53 / 2.78 | 3.12 / 2.59 |
| B | irregular | 2096 | 5.63 / 4.85 | 4 / 4 | 12 / 10 | 65.2 / 69.8% | 12.5 / 11.0 | 4.17 / 3.25 | 4.38 / 3.64 |
| B | often unlogged | 1212 | 5.52 / 3.81 | 3 / 2 | 14 / 8 | 67.5 / 78.7% | 11.0 / 9.6 | 4.10 / 2.88 | 4.41 / 2.91 |
| B drifting | all | 2912 | 4.46 / 4.20 | 3 / 3 | 10 / 8 | 70.6 / 72.0% | 10.0 / 9.7 | 3.69 / 3.06 | 3.49 / 3.16 |
| B drifting | 0 cycles | 250 | 4.29 / 3.89 | 3 / 2 | 10 / 8 | 69.2 / 78.4% | 9.0 / 10.3 | 3.54 / 3.01 | 3.39 / 3.04 |
| B drifting | 1-2 cycles | 500 | 5.00 / 3.58 | 3 / 2 | 12 / 7 | 55.4 / 76.6% | 7.0 / 9.2 | 4.63 / 2.89 | 4.17 / 2.74 |
| B drifting | 3-5 cycles | 702 | 4.56 / 4.02 | 3 / 2 | 11 / 9 | 72.6 / 72.8% | 10.9 / 9.2 | 3.58 / 2.98 | 3.55 / 3.08 |
| B drifting | 6+ cycles | 1460 | 4.26 / 4.56 | 3 / 3 | 8 / 9 | 75.1 / 68.9% | 10.8 / 10.1 | 3.46 / 3.17 | 3.25 / 3.37 |
| B drifting | regular | 858 | 3.53 / 3.43 | 2 / 2 | 8 / 6 | 76.8 / 78.2% | 8.4 / 8.6 | 3.35 / 2.82 | 2.83 / 2.60 |
| B drifting | typical spread | 1240 | 3.91 / 3.69 | 3 / 3 | 7 / 7 | 73.4 / 74.0% | 9.8 / 9.5 | 3.38 / 2.97 | 2.98 / 2.76 |
| B drifting | irregular | 814 | 6.30 / 5.79 | 4 / 4 | 14 / 12 | 59.8 / 62.4% | 12.0 / 11.4 | 4.54 / 3.45 | 4.95 / 4.37 |
| B drifting | often unlogged | 493 | 5.04 / 4.24 | 3 / 3 | 13 / 8 | 65.3 / 72.6% | 10.1 / 10.0 | 3.95 / 3.08 | 3.99 / 3.17 |
| B 60-day | all | 2373 | 15.83 / 3.67 | 15 / 2 | 21 / 8 | 1.6 / 90.0% | 8.9 / 14.9 | 12.07 / 2.90 | 14.26 / 2.88 |
| B 60-day | 0 cycles | 200 | 15.79 / 6.90 | 15 / 6 | 22 / 13 | 0.5 / 93.5% | 9.0 / 32.8 | 11.92 / 3.63 | 14.10 / 5.23 |
| B 60-day | 1-2 cycles | 400 | 15.75 / 3.82 | 15 / 2 | 21 / 8 | 1.0 / 92.8% | 7.1 / 17.4 | 13.16 / 3.04 | 14.45 / 3.02 |
| B 60-day | 3-5 cycles | 561 | 15.87 / 3.35 | 15 / 2 | 21 / 8 | 1.6 / 87.5% | 9.4 / 13.9 | 11.64 / 2.91 | 14.18 / 2.66 |
| B 60-day | 6+ cycles | 1212 | 15.84 / 3.24 | 15 / 2 | 21 / 7 | 1.9 / 89.6% | 9.2 / 11.5 | 11.93 / 2.72 | 14.27 / 2.55 |
| B 60-day | regular | 683 | 16.19 / 2.70 | 15 / 1 | 19 / 6 | 0.0 / 93.3% | 6.9 / 13.1 | 13.38 / 2.60 | 15.06 / 2.27 |
| B 60-day | typical spread | 1074 | 15.55 / 3.29 | 15 / 2 | 20 / 7 | 0.0 / 91.6% | 8.5 / 14.3 | 12.53 / 2.84 | 14.08 / 2.58 |
| B 60-day | irregular | 616 | 15.92 / 5.42 | 15 / 4 | 24 / 11 | 6.0 / 83.4% | 11.9 / 17.8 | 9.81 / 3.33 | 13.70 / 4.08 |
| B 60-day | often unlogged | 441 | 15.82 / 3.31 | 15 / 2 | 21 / 7 | 0.7 / 90.9% | 8.6 / 14.6 | 12.23 / 2.82 | 14.28 / 2.64 |
| B 20-day | all | 2391 | 4.03 / 3.46 | 2 / 2 | 9 / 7 | 74.8 / 77.5% | 9.1 / 8.0 | 3.47 / 2.76 | 3.16 / 2.63 |
| B 20-day | 0 cycles | 200 | 4.11 / 4.87 | 2 / 4 | 7 / 8 | 77.0 / 63.5% | 9.0 / 9.0 | 3.30 / 3.27 | 3.21 / 3.68 |
| B 20-day | 1-2 cycles | 400 | 5.45 / 3.88 | 3 / 3 | 17 / 7 | 57.5 / 73.5% | 7.0 / 8.2 | 4.70 / 2.96 | 4.66 / 3.00 |
| B 20-day | 3-5 cycles | 562 | 4.16 / 3.16 | 2 / 2 | 10 / 6 | 76.5 / 78.8% | 10.6 / 7.9 | 3.27 / 2.67 | 3.20 / 2.39 |
| B 20-day | 6+ cycles | 1229 | 3.50 / 3.23 | 2 / 2 | 7 / 7 | 79.3 / 80.6% | 9.1 / 7.8 | 3.18 / 2.66 | 2.65 / 2.44 |
| B 20-day | regular | 571 | 2.78 / 2.56 | 2 / 2 | 5 / 5 | 83.2 / 86.0% | 7.3 / 6.8 | 2.91 / 2.42 | 2.20 / 1.95 |
| B 20-day | typical spread | 1150 | 3.88 / 3.18 | 2 / 2 | 8 / 6 | 73.6 / 77.4% | 9.0 / 8.0 | 3.44 / 2.75 | 3.04 / 2.39 |
| B 20-day | irregular | 670 | 5.35 / 4.70 | 3 / 3 | 13 / 10 | 69.7 / 70.6% | 10.7 / 9.1 | 3.98 / 3.09 | 4.20 / 3.59 |
| B 20-day | often unlogged | 400 | 4.52 / 3.26 | 3 / 2 | 12 / 7 | 73.5 / 78.8% | 9.5 / 8.4 | 3.55 / 2.70 | 3.51 / 2.39 |
| C | all | 8505 | 3.74 / 3.33 | 2 / 2 | 9 / 7 | 76.8 / 83.0% | 9.4 / 9.8 | 3.32 / 2.70 | 2.93 / 2.49 |
| C | 0 cycles | 700 | 4.09 / 3.94 | 3 / 3 | 8 / 8 | 68.1 / 81.0% | 9.0 / 11.4 | 3.46 / 2.97 | 3.15 / 2.91 |
| C | 1-2 cycles | 1400 | 4.59 / 3.43 | 2 / 2 | 12 / 7 | 61.6 / 83.9% | 7.0 / 10.3 | 4.47 / 2.77 | 3.85 / 2.60 |
| C | 3-5 cycles | 1987 | 3.98 / 3.34 | 2 / 2 | 10 / 7 | 77.2 / 81.3% | 10.4 / 9.7 | 3.28 / 2.73 | 3.07 / 2.51 |
| C | 6+ cycles | 4418 | 3.31 / 3.19 | 2 / 2 | 8 / 7 | 82.7 / 83.8% | 9.8 / 9.5 | 2.95 / 2.63 | 2.53 / 2.39 |
| C | under 25 | 2183 | 4.15 / 3.66 | 2 / 2 | 10 / 8 | 73.6 / 81.6% | 9.7 / 10.1 | 3.64 / 2.84 | 3.29 / 2.77 |
| C | 25 to 44 | 4144 | 2.71 / 2.37 | 2 / 1 | 6 / 5 | 83.1 / 85.4% | 8.2 / 7.7 | 2.83 / 2.42 | 2.10 / 1.78 |
| C | 45 and over | 2178 | 5.27 / 4.81 | 3 / 3 | 13 / 11 | 67.8 / 79.9% | 11.4 / 13.5 | 3.92 / 3.10 | 4.14 / 3.57 |

**Better.** Overall and with any amount of history, in every cohort except the
cases below. The gain is largest with one or two cycles (B: 5.05 to 3.58 days,
coverage 56.9% to 79.2%), when periods go unlogged (5.52 to 3.81), and for
cycles outside 21-45 days, where v2.4 could not reach the right answer at all.

**Little changed.** Regular logging with six or more cycles: 3.12 to 3.11 days
in A. No method using dates alone gets past natural variation.

**Worse.** Two cases, both kept visible in the benchmark:

- Cycles that keep moving in one direction, with six or more recorded: 4.26 to
  4.56 days, and only 68.9% inside the range. v3 follows a trend more slowly.
  Halving the memory to six cycles recovered less than 0.1 days, so the longer
  one stayed.
- A 20-day cycle before any cycle is recorded: 4.11 to 4.87 days. v3 trusts the
  length in settings less. It is ahead from the first recorded cycle.

**Coverage is not even.** Very regular people get ranges a little too wide
(88%), irregular people a little too narrow (70%).

### While the period has not come

Three or more earlier cycles, evening of the day, cohort B.

| Days past the first estimate | Forecasts | MAE | 80% coverage | Range wholly past |
| --- | --- | --- | --- | --- |
| 0 | 1780 | 5.15 / 3.52 | 67.0 / 78.4% | 0 / 0% |
| 2 | 969 | 8.27 / 4.65 | 39.4 / 81.1% | 17 / 0% |
| 4 | 550 | 11.98 / 6.02 | 14.4 / 79.6% | 62 / 0% |
| 7 | 308 | 16.88 / 7.48 | 5.2 / 81.2% | 86 / 0% |

### The day after a positive LH test

250 people, forecasts from the fourth cycle, through the whole service.

| After a positive LH test | Forecasts | MAE | P90 | 80% coverage | Width |
| --- | --- | --- | --- | --- | --- |
| All | 1750 | 1.72 / 1.46 | 3 / 3 | 82.7 / 85.4% | 5.7 / 5.3 |
| Ovulation 5+ days late | 160 | 4.19 / 1.72 | 10 / 3 | 48.8 / 86.9% | 5.8 / 7.0 |

The day of ovulation fell inside the fertile window shown in 77.8% of these
forecasts with v2.4 and 97.3% with v3. The v3 window is wider: it no longer
ends on the estimated day.

### Speed

`test/unit/tracking_performance_test.dart` opens, saves and draws ten years of
daily logs (3,650 days, 130 periods). See the test output for the timings on
the machine at hand. Not measured on a phone.

## The v2.4 method (kept for comparison)

Code: `lib/features/tracking/domain/cycle_prediction_service.dart`
(`estimateCycleLength`, `buildPrediction`) and `ovulation_signals.dart`.

**Next cycle length.** From the last 12 included cycles (excluded cycles and
intervals outside 15-90 days never count):

1. From four cycles on, cycles further than `max(6, 3 × 1.4826 × MAD)` days
   from the median are set aside for the estimate (a missed log or an unusual
   cycle). They stay in the record, in Insights and in variation figures.
2. Estimate `L = Σ wᵢ·xᵢ / Σ wᵢ` with `wᵢ = 0.5^(i/6)` for the i-th newest
   kept cycle (half-life six cycles), rounded and held to 21-45 days.
3. Predictive spread `σ = s·√(1 + 1/n)`, `s` = sample SD of the kept cycles
   (at least 1 day). With no history `σ = 3.0` (the onboarding length is only
   a seed); with one or two cycles `σ = 2.3`.

**Range.** `rangeDays = clamp(max(m, ⌈1.2816·σ⌉), 1, 10)`, a nominal 80%
interval; `m = 2` while fewer than six cycles inform a calendar-only estimate,
otherwise 1. The next period is shown as *earliest–latest* with the most
likely day, and a confidence word: *Learning* (<2 cycles), *Low* (<4 cycles
without a dated signal, or range > 4 days), *Moderate* (≤4), *High* (≤2).

**Luteal length.** Typical value 13 days (Apple's calendar value; published
means 12.4-12.8). If the person set a value in Settings it is the prior
instead. Each completed, non-excluded cycle with a positive LH test or a
sustained temperature rise adds an observation `luteal = next start − dated
ovulation`, kept when 6-18 days. Estimate
`L_lut = round((prior·2 + Σ obs) / (2 + n))`, held to 9-17, so one odd cycle
cannot swing it and three or four consistent cycles move most of the way.

**Ovulation signals.**

- LH: ovulation = the day after the first positive test in the cycle
  (cycle days 1-3 ignored as belonging to the previous cycle's records).
- Temperature: on consecutive daily *undisturbed* readings (context present
  and all "Usual conditions"), the first of three readings ≥ 0.1 °C above the
  highest of the previous six starts the rise; ovulation = the day before.
  Disturbed readings and gaps never establish a rise.
- Retrospective estimates for past cycles come from the same rules
  (`estimateOvulations`) and are labelled estimates, never confirmation.

**Fusing a current-cycle signal.** If the cycle in progress has a dated
ovulation `O`, the signal predicts `S = (O − start) + L_lut` with
`σ_S = √(spread_lut² + 1)` (luteal spread 2 d by default, the person's own
when learned; +1 for LH dating). The calendar `C` and `S` are combined by
inverse variance: `(C/σ_C² + S/σ_S²) / (1/σ_C² + 1/σ_S²)`, with
`σ = √(1 / (1/σ_C² + 1/σ_S²))`.

**Fertile window.** Ovulation = dated signal, else next start − `L_lut`. The
window is the five days before ovulation and the day itself, widened on both
sides by `w = clamp(round(1.2816·σ_ov) − 2, 0, 3)`, where
`σ_ov = √(σ² + spread_lut²)` (or 1 day for a dated signal, which is not
widened). Three cycles ahead, each range grows with `√k`.

**Unchanged.** Late estimates stay anchored to the last recorded period; no
start is invented. Exclusions are reversible. Everything runs offline.

**Migration.** `CyclePreferences.lutealPhaseLengthChosen` is new. Records
without it stored 14 as the untouched default, so a stored 14 is read as "not
chosen" (now 13) and any other stored value as the person's choice. A person
who deliberately picked exactly 14 before v2.4 cannot be told apart and will
see 13 until they set it again; Settings shows the value in use.

### v2.4 against v2.3

Reproduce with:

```sh
flutter test --no-pub test/unit/prediction_benchmark_test.dart
```

#### Synthetic cohort (`syntheticCohort`, seed 20261212)

2,000 people, 8-24 cycles each. Person mean ~ N(29.0, 2.6²) held to 22-38;
within-person SD log-normal (median 2.4 d, so about half see a 5+ day spread
over four cycles, as in Soumpasis 2020); the mean random-walks 0.25 d per
cycle; 4% of cycles run 8-25 days long and 1% double (an unlogged period).
Walk-forward: each forecast uses only earlier cycles and needs at least two.

| Estimator | Forecasts | MAE | Median AE | P90 | ≤1 d | ≤2 d | ≤3 d | Bias | MAE by person | 80% range coverage | Mean range width |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Legacy weighted mean (v2.3) | 27,810 | 3.56 | 2 | 8 | 36.4% | 54.6% | 67.9% | +0.04 | 3.58 | — | — |
| Trimmed linear-weighted median | 27,810 | 3.36 | 2 | 7 | 40.1% | 59.2% | 72.1% | −0.92 | 3.38 | — | — |
| Trimmed median of last 6 | 27,810 | 3.31 | 2 | 7 | 40.3% | 59.5% | 72.4% | −0.61 | 3.32 | — | — |
| Trimmed exp. mean, half-life 3 | 27,810 | 3.30 | 2 | 7 | 41.0% | 59.9% | 72.8% | −0.71 | 3.32 | — | — |
| **Trimmed exp. mean, half-life 6 (shipped)** | 27,810 | **3.29** | 2 | **7** | **41.1%** | **60.2%** | **73.0%** | −0.71 | **3.31** | **80.8%** | 9.0 days |

The shipped estimator meets the gate below on this cohort: lower mean and
by-person error than v2.3, a lower 90th percentile, and a nominal 80% range
whose empirical coverage is 80.8%. The negative bias comes from setting aside
long outlier cycles; the median error is unchanged. The linear-weighted median
was rejected: with three cycles its newest cycle holds half the weight, so a
single short cycle could become the forecast.

#### Forecast after a positive LH test (300 synthetic people)

Luteal person mean ~ N(12.6, 1.4²) held to 9-16 with a cycle-to-cycle SD of
0.9 days; follicular person mean ~ N(16.5, 2.5²), within-person SD log-normal
around 2.2. A positive LH test is logged the day before ovulation in every
cycle; the forecast is made the day after the positive test from cycle 4 on,
using only records up to that day, through the real `buildPrediction`.

| Forecast made the day after a positive LH test | Forecasts | MAE | ≤1 d | ≤2 d |
| --- | --- | --- | --- | --- |
| v2.3 calendar (weighted mean, luteal 14, no signal) | 2,100 | 2.29 | 43.6% | 64.4% |
| v2.4 calendar only | 2,100 | 2.24 | 43.5% | 65.7% |
| **v2.4 with LH test and learned luteal** | 2,100 | **1.02** | **76.0%** | **93.4%** |

A learned luteal length was in use for all 2,100 forecasts. This shows the
mechanism works as designed when tests are logged consistently; real-world
benefit depends on how often and how accurately people test.

#### Historical replay of the person's own records

`PredictionEvaluation.run` (used by Insights) walks forward through the
person's recorded starts using the same live service, only earlier starts,
earlier end dates and earlier logs. It now reports mean, median and 90th
percentile absolute error, signed bias, counts within N days and the
empirical coverage of the forecast ranges. Exclusion and preference values
are their current values (their edit history is not stored), so this is a
reproducible replay, not an audit of forecasts the person actually saw.

## Gate for any later estimator

Keep the shipped estimator until a candidate has all of the following:

1. A versioned, consented or synthetic dataset manifest and fixed replay
   code; no personal records committed to Git. Same chronological splits for
   candidate and baseline, with no future starts or measurements in training.
2. Report people, completed cycles, excluded/filtered intervals and
   missing-history cases; separate results by training count, observed
   variation and gap lengths.
3. Report mean and median absolute error, signed error, the 90th percentile
   absolute error and counts within one, two and three days, by cycle and by
   person.
4. Predeclare the acceptance threshold: lower mean absolute error than the
   baseline, no worse 90th percentile, no material regression in a
   prespecified subgroup.
5. For any interval, state nominal coverage and test empirical coverage and
   width separately. Never relabel the confidence word as a probability.
   Preserve late anchoring, reversible exclusions, offline operation, backup
   migration and shared Home/Calendar/Insights dates.

These are engineering release criteria, not clinical validation. Regression
tests (`prediction_v24_test.dart`, `cycle_prediction_engine_test.dart`,
`cycle_prediction_exclusions_test.dart`) establish deterministic behaviour and
data preservation, not real-world accuracy.
