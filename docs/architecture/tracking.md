# Tracking core

How recorded periods, daily logs and estimates fit together, and the API that
screens use.

## Public API

`cycleTrackerControllerProvider` (`application/cycle_tracker_controller.dart`).
Every method below is queued, reads the latest storage, writes, then publishes
a new state with a rebuilt forecast. None of them changes the selected day
except `selectDate`.

| Method | Use it for |
| --- | --- |
| `saveLog(log, {base})` → `LogSaveResult` | Saving a form. Always pass `base`, the day as it was when editing began: only what changed is written over the latest stored day. |
| `patchLog(date, (latest) => ...)` → `LogSaveResult` | One quick change (water, a chip). A day left empty is removed. |
| `deleteLog(date)` | Removing a day. |
| `startPeriod(date, {decision, flow})` → `PeriodChange` | "Period started". Continues the current period when that is what it is. |
| `endPeriod(date)` → `PeriodChange` | "Period ended", today or an earlier day. |
| `setPeriodDay(date, on, {decision})` → `PeriodChange` | One tap on a calendar day. |
| `replacePeriodDays(days, {from, to, decision})` → `PeriodChange` | Painting. `days` is every painted day in the range; `from` and `to` are the first and last day that could be painted. |
| `undoPeriodChange(change)` → `bool` | Undo for any `PeriodChange`. False when the period was edited again since. |
| `upsertPeriod(...)`, `deletePeriod(id)` → `PeriodChange` | The date editor. |
| `confirmNoPeriodYet()` | "Not yet" on a late period. Rules today out and stops the missed-log question for three days. |
| `confirmCycleLength(periodId)` | "It really was that long" for an entry of `prediction.missedPeriodGaps`. To add the missing period instead, call `startPeriod` with its date. |
| `acknowledgePeriodMerges()`, `undoPeriodMerges()` | The one-time notice about merged starts. |
| `selectDate`, `updatePreferences`, `completeOnboarding`, `exportJson`, `deleteAllData` | As named. |

`PeriodChange.outcome` says what happened and `.message` is a toast sentence.
Two outcomes need the screen:

- `needsDecision`: nothing was saved. Ask "Is this the same period?" about
  `change.nearby`, then call again with `PeriodDecision.samePeriod` or
  `.newPeriod`. `recordPeriodStart(context, ref, date)` in
  `presentation/period_start_prompt.dart` does all of this with an undo toast.
- `inFuture`: the day has not happened yet.

`LogSaveResult.periodChange` is set when logged bleeding started or extended a
period (say so, with undo). `LogSaveResult.offer` is set when there is
something to ask: `PeriodOfferKind.start` or `.removeDay`.
`showPeriodChangeToast` and `showPeriodOfferToast` in the same file show both.

`CycleTrackerState`:

| Member | Meaning |
| --- | --- |
| `periods`, `logs`, `preferences`, `prediction`, `selectedDate`, `today` | The data. |
| `logFor(day)`, `hasLogFor(day)`, `periodFor(day)` | Indexed lookups. A blank entry is not a log. |
| `activePeriod` | `ActivePeriod?`: `day` ("Period day N"), `recordedToday`, `endRecorded`, `askIfEnded`, `expectedDays`. |
| `isExpectedPeriodDay(day)` | Expected, not recorded. Draw it as an estimate. |
| `merges` | Show `merges.merges` while `merges.seen` is false. |
| `estimateChange` | Why the estimate last moved: `summary` and `because`, one sentence each. Null when it has not. Hide it when the policy hides periods. |
| `context` | What the forecast was told besides the records. Pass it to anything that calls `CyclePredictionService` itself. |
| `unreadable` | Records this version could not read. Kept and exported. |

`CyclePrediction` (`state.prediction`), beyond the dates it always had:

| Member | Meaning |
| --- | --- |
| `nextPeriodStart`, `nextPeriodEarliest`, `nextPeriodLatest` | Middle and 80% range. Never in the past, and not symmetric: write "between A and B", not "plus or minus". |
| `isTimingUnknown`, `timingUnknownReason` | No date can be given. Show the sentence, not a countdown. |
| `isLate`, `daysLate`, `originalPeriodStart` | Late begins after the first range ends. Days late count from the first expected day. |
| `missedPeriodGaps`, `missedLogProbability` | Ask about these. Never edit from them, never share them. |
| `fertileWindowStart`/`End`, `likelyFertileStart`/`End` | The whole window, and the best six days in it. |
| `days` | `DayProbabilities?`: `startsOn`, `startsWithin`, `periodOn`, `fertileOn`, `ovulationOn`. Show numbers only through `DayProbabilities.percent`. |

`cycleDeviationReportProvider` gives six checks. `DeviationStatus.worthNoting`
sits between `notDetected` and `detected`; `report.worthNoting` lists them.

Other providers:

- `dayStatusProvider`: `DayStatus Function(DateTime)` for calendars and strips.
  It applies `estimatePolicyProvider`. Do not call `state.statusFor` directly.
- `estimatePolicyProvider`: whether estimates may be shown at all.
- `todayProvider`: today, updated at midnight and on resume.

## Home and Calendar

| Piece | Use it for |
| --- | --- |
| `HomeStatus.of(state, policy)` (`presentation/home_status.dart`) | The one sentence Home says, its range and its state. Pure. |
| `markedStatusProvider` (`presentation/calendar_day_sheet.dart`) | How a day is drawn: `dayStatusProvider` plus the likely days around an estimate, and no fertile days once a period is late. Calendar and week strip use it. |
| `periodLikelihoodProvider` | Chance of period bleeding on a day, or null where it may not be shown. |
| `showDaySheet(context, ref, day)` | Everything about one day, and the ways to change it. |
| `calendarEditRequestProvider` | Set it to a day and go to the calendar to edit period days there. |
| `recordPeriodStart`, `recordPeriodDay`, `recordPeriodEnd`, `recordPeriodDays` (`presentation/period_start_prompt.dart`) | Period edits from a screen, with the "same period?" question and an undo. |
| `DayMarks.paint` (`widgets/cycle_calendar.dart`) | The day marks. The grid, the strip and the key all use it. |
## Daily log

The Log screen holds no copy of the day. It draws
`logAutosaveProvider.view(day, stored)` and sends `LogEdit`s, small changes to
one field that are replayed over whatever is stored when they are written.

- `LogAutosaveController.edit(day, edits)` queues one step and writes it
  450 ms later through `patchLog`. It returns the issue, and queues nothing,
  when the result would not be a valid day.
- `undo(day)` takes back the last step, unless the field has been changed
  somewhere else since. `flush()` writes now; it runs when the tab, the day or
  the app is left. Failed writes stay queued with a retry.
- `domain/logging_catalog_groups.dart` decides what is offered first: families
  of moods and symptoms, the order of sections for a goal and conditions, usual
  picks, "same as yesterday" and search.

## Insights

`insightsProvider` runs `buildInsightsSummary` once per change to the records,
in pieces with frames in between, and only while the tab is showing. The
widgets say what `InsightsSummary` holds and count nothing themselves.

Everything is counted in cycles, against the cycles that have something logged
on the same days. Something "repeats" from 3 cycles and 6 in 10 of them; parts
of the cycle are compared from 5 logged days in each. Parts use recorded
period dates, never estimated ovulation.

## Rules

- Days are calendar days. Use `core/utils/calendar_day.dart`. The suite runs
  under `TZ=America/New_York`, `Europe/London` and `Asia/Kolkata`.
- A record is something the person said. `endDate == null` means the end is
  unknown; `confirmedThrough` is the latest day bleeding was recorded.
- Two starts under 10 days apart are never two cycles unless the person says
  so (`PeriodBook` in `domain/period_editing.dart`).
- Light or heavier bleeding in the daily log joins or starts a period.
  Bleeding within 18 days of the last start is asked about. Spotting never
  starts a period, and bleeding never does in pregnancy.
- `cyclePhaseOnDay` is the only place a phase is worked out, and
  `prediction.nextPeriodEarliest`/`nextPeriodLatest` the only range.

## Storage

Existing keys are unchanged: `cyclecare.periods.v1`,
`cyclecare.daily_logs.v1`, `cyclecare.preferences.v1`. Added
(`TrackingKeys.all`):

| Key | Holds |
| --- | --- |
| `cc.tracking.quarantine.v1` | Rows that could not be read, exactly as stored. Retried on every start. |
| `cc.tracking.period_merges.v1` | Merged starts with their originals. |
| `cc.tracking.estimate.v1` | The last estimate and why it changed. |
| `cc.tracking.not_yet.v1` | The day of the last "not yet" answer. |
| `cc.life.hormones_from`, `cc.life.hormones_until` | The last span on hormonal contraception (`hormoneSpanProvider`, not in `TrackingKeys`). |
| `cc.log.favourites.v1` | Options starred in the log's search, as `fieldId\|label` (`LogPreferenceKeys`). |
| `cc.log.hide_private.v1` | Whether the log's private sections are hidden. |

Period records gained two optional fields, `confirmedThrough` and
`lengthConfirmed`, written only when set.
