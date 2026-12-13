# Prediction implementation and evaluation

CycleCare estimates period, ovulation and fertile-window dates locally, from
what the person logged. Estimates are never a probability of pregnancy, never
a contraceptive guide and never "safe days". This document records the v2.4
method, the evidence it rests on, and a reproducible comparison with the v2.3
method. The comparison uses synthetic data and supports engineering choices
only; it is not a real-world accuracy claim.

## Evidence the method follows

| Finding | Source | Used for |
| --- | --- | --- |
| 612,613 ovulatory cycles: mean cycle 29.3 days, only 13% exactly 28; mean follicular 16.9 d (population range 10-30), mean luteal 12.4 ± 2.4 d (range 7-17); cycle-length differences come mainly from the follicular phase; 18% of cycles had a luteal phase under 11 days. | Bull et al. 2019, *npj Digital Medicine* 2:83 ([PMC6710244](https://pmc.ncbi.nlm.nih.gov/articles/PMC6710244)) | Ranges instead of dates; luteal default below 14; luteal learning |
| 75,981 LH-dated cycles: in 28-day cycles ovulation fell on day 15 (27%), 16 (21%) and only then 14 (20%); luteal 12.77 ± 1.86 d; follicular length correlates with cycle length (r = 0.77), luteal only weakly (r = 0.37); 52% of users' cycles varied by 5+ days; predictions stabilised by about the fourth cycle. Ovulation taken as the day after the LH surge. | Soumpasis, Grace & Johnson 2020, *Hum Reprod Open* hoaa011 ([PubMed 32328534](https://pubmed.ncbi.nlm.nih.gov/32328534/)) | LH → ovulation + 1 day; low confidence before ~4 cycles; self-reported length only as a seed |
| Only about 30% of women have a fertile window entirely within days 10-17; at least a 10% chance of being fertile on every day from 6 to 21, even with regular cycles. | Wilcox, Dunson & Baird 2000, *BMJ* 321:1259 ([PMC27529](https://pmc.ncbi.nlm.nih.gov/articles/PMC27529)) | Fertile window widens with uncertainty; no fixed day-14 assumption |
| Apple Cycle Tracking: six-day fertile window = next start minus a 13-day luteal phase (calendar method); a positive LH test shifts the window so its fifth day falls on the first positive. Four on-device deviation checks over six months (irregular ≥17-day spread; 1-2 periods; bleeding ≥10 days twice; spotting in ≥2 cycles). | [Apple HT210407](https://support.apple.com/en-us/HT210407), [HealthKit docs](https://developer.apple.com/documentation/healthkit/hkcategorytypeidentifier/irregularmenstrualcycles) | 13-day default; LH re-anchoring; `cycle_deviations.dart` thresholds |

Caveats carried from the research: Bull 2019 was funded by Natural Cycles and
Soumpasis 2020 by SPD/Clearblue; both cohorts are self-selected app or test
users with ovulation inferred from BBT or LH, not ultrasound. No source
validates one particular estimation algorithm, which is why the estimator
below was chosen by replay against a documented synthetic cohort.

## The v2.4 method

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

## Evaluation

Reproduce with:

```sh
flutter test --no-pub test/unit/prediction_benchmark_test.dart
```

### Synthetic cohort (`syntheticCohort`, seed 20261212)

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

### Forecast after a positive LH test (300 synthetic people)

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

### Historical replay of the person's own records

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
