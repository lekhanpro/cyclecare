# cloud/feat-words: Tell CycleCare, and Bring your history

Branch `cloud/feat-words`, from `origin/cloud/ios-base` (9bebef3). Flutter 3.41.6, Dart 3.11.4.
No new packages. Everything runs on the phone: no network, no account.

This report describes the Flutter implementation on this branch. The screenshots in `build/shots`
come from widget tests. They are not proof of how it behaves on a real phone, and nothing here
was run on a device.

## 1. Tell CycleCare (`lib/features/quick_words/`)

### What works
- Somebody types, or dictates with the keyboard's microphone, a sentence such as "bad cramps since
  morning, sad, heavy flow, slept 6 hours, took ibuprofen". As they type, they see:
  - the entries it understood as `ItemPill`s, each with its catalogue symbol and group tone. A strength
    shows as dots. Tapping a pill leaves it out, and tapping again puts it back.
  - the day it is for: today, "yesterday", "day before yesterday", "2 days ago" or "on Monday"
    (the latest Monday, today included). "Last night" counts as today, and "since yesterday" and
    "than yesterday" do not change the day. "Tomorrow", or two different days in one text, blocks
    saving with a message.
  - converted amounts written out, such as "Water 1500 ml: from 6 glasses at 250 ml", and misspellings
    that were read as a word ("Read "diarhhea" as Diarrhea").
  - "Not recorded, you said no: Headache" for negated words.
  - "Not understood": each phrase it did not know, with a reason where there is one (for example,
    "period: Say how heavy: spotting, light, medium or heavy"), and a "Keep as a note" pill that
    adds those words to the day's note.
  - urgent advice first, using the existing `UrgentAdviceCard` and get-help sheet.
- One Save writes everything as a single `patchLog` through the tracker's queue, on top of the day as
  it is stored. It shows an undo toast. Undo replays the inverse `LogEdit`s and any `PeriodChange` the
  flow caused.
- The parser (`domain/quick_words_parser.dart`, `domain/quick_words_lexicon.dart`) is pure Dart. It
  reads against the logging catalogue and builds `LogEdit`s.
  - Covered: about 1,000 phrases with synonyms, American, British and Indian English ("hot flushes",
    "knackered", "poorly", "loose motions", "acidity", "hair fall", "giddy", "tension", "pranayama",
    "Crocin", "Dolo 650", "Meftal Spas") and listed misspellings. A word one letter away from exactly
    one known word of 6 letters or more is also read, and marked as read.
  - Plurals and negation: "no", "not", "didn't" and similar before a word, and "gone" or "stopped"
    after it, within one part of the sentence.
  - Strength words before or after a symptom, giving 1 to 3.
  - Numbers in figures and in words ("six and a half", "half an hour"), with units: hours and minutes
    (sleep or movement, by context); ml, litres, glasses, cups and US fl oz of water; °C and °F (a bare
    number is accepted only where C and F cannot overlap); kg, lb and stone; mg as a dose beside a
    medicine; pain "7/10".
- It never guesses:
  - An amount of flow is recorded only when it is said.
  - A number without its subject, a bare weight without a unit, and values outside the validator's
    ranges are "not understood", with a reason.
  - Two answers for one single-choice field are both left out and listed.
  - More than 8 moods are cut to 8, and the rest are listed.
  - Medicine names and doses are added to what is already written, never put in its place.
- Urgent:
  - `urgentAdviceForText` (self-harm, assault, chest and breathing, pregnancy, toxic shock, sudden
    headache, soaking pads every hour).
  - Fainting, blacking out and collapse, which lead to the existing emergency card (NHS "Fainting" is
    named in the code).
  - `urgentAdviceFor` on the day that would be saved (very heavy flow, pain 9 or more, bleeding in
    pregnancy).
- Hide private: entries from `privateLogGroups` are left out and counted while it is on.

### Public API
- `QuickWordsCard({bool autofocus = false, bool showTitle = true})`, a widget to drop on any page.
- `QuickWordsScreen` at route `/quick-words` (`QuickWordsScreen.route`).
- `parseQuickWords(text, today:, hidePrivate:, pregnant:) → QuickWordsResult`, with `entries`
  (`QuickEntry.editsOn(latest)`), `unknown`, `leftOut`, `day`, `dayProblem` and `urgent`.
- `quickWordsSaverProvider` → `QuickWordsSaver.save(result, note:)` / `.undo(saved)`.
- Barrel file: `lib/features/quick_words/quick_words.dart`.

### Storage
No new keys. It writes daily logs through `CycleTrackerController.patchLog`.

## 2. Bring your history (import)

### What works
- Reads the following files. The format is detected from the content: a ZIP header, JSON shape,
  `<HealthData`, or a `com.samsung` first line.

  | Format | What it reads |
  |---|---|
  | Clue `measurements.json` | flow, spotting, BBT, fluid as mucus |
  | Clue legacy `.cluedata` | flow |
  | Flo data export JSON | period start and end dates found anywhere in the file |
  | Apple Health `export.xml` | menstrual flow, intermenstrual bleeding as spotting, basal body temperature (degC/degF, earliest of the day), cervical mucus quality. Read as a stream (see below). |
  | Samsung Health CSV | data-type line, prefixed headers, epoch-millisecond times |
  | Period Tracker and other CSV | through the existing `parsePeriodCsv` |

- The Apple Health export is read as a stream and only the unfinished tag is held in memory. A
  60 MB generated export is in the tests. Size limits: 20 MB for text files and 4 GB for a stream.
- A broken file never crashes:
  - Every reader is wrapped and returns an error message instead.
  - A ZIP, a CycleCare backup, cut-short JSON or XML, binary files and unknown JSON each get their
    own message.
  - Dates in the future and dates before 1950 are rejected and counted. Unknown options and
    out-of-range temperatures are skipped, with a reason.
- The page `PeriodImportScreen`, now titled "Bring your history", shows:
  - the format, the date range, and counts of periods, flow days, temperatures and mucus days;
  - the periods to add;
  - the day details to add, filled only on days where that field is empty;
  - clashes with what is recorded, with examples, and a Keep mine / Use theirs choice (Keep mine
    by default). Use theirs changes only the listed clashes;
  - what is already recorded the same way;
  - skipped lines;
  - steps for getting the file out of Clue, Flo, Apple Health, Samsung Health, Period Tracker and a
    spreadsheet.
- Import is one action, with progress. Undo comes from the toast, or from "Undo last import" pinned in
  the bottom bar, which also works after a restart.
  - Undo takes back day fields only where they still hold the imported value.
  - It removes added periods, including any the tracker made from bleeding days, and restores the
    dates of replaced or stretched periods.
  - Older imports made by the first importer can still be undone as before.
- `csvTextPickerProvider` is kept. If a test overrides it, `importFilePickerProvider` reads that text.
  The existing smoke test passes unchanged.

### Public API
- `readHistoryStream(bytes, today:, order:)`, `readHistoryText(...)` → `HistoryFile`
  (`lib/features/tracking/domain/history_import.dart`).
- `HistoryPlan(file, periods:, logs:, today:)` (`history_import_plan.dart`).
- `historyImporterProvider` → `HistoryImporter.run(plan, useTheirs:)` / `.undo(record)`, and
  `lastHistoryImportProvider` (`application/history_importer.dart`).
- `importFilePickerProvider` and `ImportPick` (`period_import_screen.dart`).
- `parseCsvRows(text)` (`period_csv_import.dart`).

### Storage
`cc.import.last_undo.v1` holds the last import's undo record as JSON. It is listed in the storage
registry as backup, json, so it is in the full backup and in erase.

## Shared files touched
- `lib/core/router/app_router.dart`: 2 lines (import and the `/quick-words` route).
- `lib/core/storage/storage_registry.dart`: 1 line (`cc.import.last_undo.v1`).
- `lib/features/tracking/domain/period_csv_import.dart`: added `parseCsvRows`, 7 lines. Nothing
  existing was changed.
- `lib/features/tracking/presentation/period_import_screen.dart`: rewritten, as the task asked. The
  keys `import-choose`, `import-add`, `import-undo`, the "To add" group and the "Undo import" confirm
  are kept.
- No existing tests were changed.

## Tests (exact results on this branch)
- `test/features/quick_words/quick_words_parser_test.dart`: **228 passed**. That is 214 real
  sentences (including 20 that must record nothing) plus 14 rule tests: every parse is valid for
  `DailyLogValidator`, merging with a stored day, hide private, pregnancy and pain advice, weekdays,
  typo limits, long and empty text, and determinism.
- `test/features/quick_words/quick_words_card_test.dart`: **3 passed** (type, remove, keep as note,
  save, undo; urgent card with save blocked for tomorrow; 320 wide at 200%, dark).
- `test/unit/history_import_test.dart`: **22 passed**, using hand-written sample files in
  `test/fixtures/history/` for each format, a 60 MB streamed export, chunk sizes, every sample cut at
  random points, and the plan.
- `test/widget/history_import_screen_test.dart`: **4 passed** (keep mine and undo after restart; use
  theirs and toast undo; broken file; 320 at 200%).
- `test/widget/health_screen_smoke_test.dart`: **18 passed**, unchanged.
- Shots (`--dart-define=SHOTS=true`): `test/shots/quick_words_shots_test.dart` and
  `test/shots/history_import_shots_test.dart`, **3 + 3 passed**. They write `quick-words-*` and
  `history-import-*` to `build/shots` (light, dark, and 320 at 200%). I looked at them: nothing is
  cut off.
- `flutter analyze`: no errors or warnings. The 168 infos are all in files this branch does not
  touch (the router's `unnecessary_import` predates it).
- Whole suite (`flutter test`): **+2206, ~411 skipped, -2.** Both failures are one test,
  `test/widget/first_run_test.dart` "someone already set up goes straight to Home, with no tips",
  which times out after 10 minutes. It fails the same way on `origin/cloud/ios-base` without these
  changes.

## Sources
- Clue: Clue help centre, "What about the data on my current tracker?" (export is JSON in a password
  ZIP). Format details from the Clue importers in simonvanlierde/tide PR #44 and
  naviadepu/clutch-mobile PR #2 on GitHub. Legacy `.cluedata` from
  isosphere/Clue-Period-Tracker-Backup-Converter (`clue-to-excel.py`).
- Flo: Flo help centre, "How do I export my data?". Field handling from simonvanlierde/tide PR #44
  (flow kept as a JSON string, so only dates are taken) and BOBER3r/flo-export-mcp.
- Apple Health: Apple Developer documentation for `HKCategoryTypeIdentifier`,
  `HKCategoryValueMenstrualFlow` and `HKCategoryValueCervicalMucusQuality`. Record layout as read by
  the Go package opendroid/hk.
- Samsung Health: Samsung Health help, "Download personal data".
- Fainting as an emergency: NHS, "Fainting". The rest of the urgent wording is the existing
  `urgent_advice.dart`, with its own sources.

## What is unsure
- None of the formats were checked against a real export from the app. They come from public
  documentation and from open-source readers that say the same. In particular:
  - The exact `measurements.json` option names, and Clue's BBT and fluid type names.
  - Flo's key names: any `period_start_date`-like key is accepted.
  - Samsung Health's cycle file names, column names and flow codes. Any non-zero flow is read as
    bleeding, and only dates are kept.
  - Period Tracker's export.
- The in-app steps for each app follow their help pages, but menus change between versions. The page
  says so.
- Apple Health: "Unspecified" flow makes a period day with no amount recorded. `HKMenstrualCycleStart`
  is not used; periods are consecutive bleeding days, with one missing day allowed.
- Day details are imported for the last 400 days only. Periods come from every year. Each day is one
  `patchLog`, which rewrites every log, and there is no batch API to use without touching the shared
  controller. This keeps an import to seconds, but the timing was not measured on a phone.
- If an undo restores a period that had been removed, it keeps the period's dates but not its notes.
- Quick words:
  - "and" ends the reach of a negation: "no headache and cramps" records cramps.
  - "sex" is recorded as Partnered (a private field).
  - "fine" and "okay" are recorded as the Normal mood.
  - A glass or cup counts as 250 ml.
  - Dictation uses only the keyboard's own microphone; there is no speech recognition in the app.
- Nothing in the app links to `/quick-words` or places `QuickWordsCard` yet. Others are changing Home
  and Log right now, so the entry point is left for them: one `QuickWordsCard()` or a route push.
