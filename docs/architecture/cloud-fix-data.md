# Fixing review 3.1 findings 13 to 26: data, privacy, gestures and speed

Branch `cloud/fix-data`, started from `origin/cloud/ios-fixbase` (c7178d9). Flutter 3.41.6 stable, Dart 3.11.4.
No pull request. Every change below is in the Flutter (and one Kotlin) source and is covered by an automated test.
Nothing here was run on a phone: the Android edge swipe exclusion is checked through its platform channel
only, and the Kotlin was not compiled (no Android SDK in this environment).

All 14 findings were real. Each was first reproduced with a test that failed, then fixed at its root, then
the test passed. The new tests are in `test/fixes/` (63 tests in total).

## Results

| Check | Before this branch | After |
| --- | --- | --- |
| `flutter analyze` | 169 issues, 0 errors, 3 warnings | 169 issues, 0 errors, the same 3 warnings (unused imports in `splash_screen.dart`, `glass.dart`, `phase_timeline.dart`, not touched here) |
| `flutter test` (whole suite) | not run on the base as a whole | **2018 passed, 452 skipped, 1 failed** |
| `flutter test test/fixes` | not applicable | **63 passed** |

The one failure, `test/widget/health_screen_smoke_test.dart: medicines have a way in before there is one`,
also fails on `origin/cloud/ios-fixbase` with the same error (`home-medicines` is not found: `Bad state: No
element` in `ensureVisible`). It is outside these findings and was left alone. The 452 skipped tests are the
screenshot tests, which only run with `--dart-define=SHOTS=true`.

## The findings

"Before" means the new test run against the code as it was. "After" means the same test with the fix.

### 13. Saving "Edit period dates" deleted a period recorded while editing (important, data loss)

Real. `_PaintSession` copied the recorded days once and Save replaced the whole range with that copy.

- Fix: `PeriodBook.paintDays(added, removed, from, to)` (domain) and `CycleTrackerController.paintPeriodDays`.
  The session sends only the days painted on and off, and they are applied to the periods stored at the moment of
  writing, inside the tracker's write queue. The session also follows stored changes: `_PaintSession.rebase` runs
  from a listener on the tracker's periods, so a period recorded through the log shows on the grid at once.
  `recordPeriodDays` now takes `added` and `removed`.
- Test: `test/fixes/calendar_edit_session_test.dart`, group "finding 13" (4 tests: period recorded during the
  session survives Save, grid shows it, a day removed in the session stays removed with the rest kept, and a
  unit test of `paintDays`).
- Before: the 3 widget tests failed (`Expected: contains all of [2026-06-06, 2026-06-20]`, and twice
  `Expected: DayStatus.period, Actual: DayStatus.normal`). The unit test did not compile, because `paintDays`
  did not exist yet. After: 4/4 pass, and `test/widget/calendar_redesign_test.dart` still passes (27 together).

### 14. "Did your period start today?" was lost when the log closed (important, data loss)

Real. The question lived only in the log screen's state and a one-time event.

- Fix: `LogAutosaveState.offers` keeps unanswered questions by day. They are set by the write that raises them
  (unless a newer flow tap is still waiting), cleared by a new flow value, and cleared by
  `LogAutosaveController.settleOffer` once answered. `LogScreen` reads them from there. `openLog` waits for the
  log to close, flushes, and asks a newly raised start question over the page underneath. The sheet is Home's,
  moved to `askPeriodStart` in `period_start_prompt.dart` and used by both. If the sheet is put away unanswered,
  the question waits in the log for that day.
- Test: `test/fixes/log_period_question_test.dart` (5 tests).
- Before: "closing at once asks over the page underneath" and "a question put aside is still in the log when it
  opens again" failed (`Found 0 widgets with text "Is this a period?"`). The two tests for answers and flow
  changes passed. "kept with no log on screen" did not compile (no `offers`). After: 5/5 pass, and
  `log_autosave_test.dart`, `log_open_test.dart` and `home_visuals_test.dart` still pass.

### 15. Own tags and the positive-test story shown with "Hide private" on (important, privacy)

Real.

- Fix: one helper, `isCustomTag` (in `logging_catalog.dart`) together with `visibleLog`/`visibleLogs` (in
  `logging_catalog_groups.dart`). They drop the person's own tags, and their levels, while private sections are
  hidden. The days are read through them in `QuickChoices.of` (Today), `symptomOutlookProvider`, `insightsProvider`
  (which covers every lane, timing row, cycle detail and finding in Insights), `cycleStoryProvider` (the cycle
  review, which the reviewer did not list) and the story inputs. `storiesProvider` skips the positive-test story
  while hidden.
- Test: `test/fixes/private_tags_test.dart` (9 tests).
- Before: with the helper tests left out, all 4 "hidden: true" tests failed (outlook, Insights, cycle review and
  positive-test story) and the 3 "hidden: false" tests passed. After: 9/9 pass.

### 16. Undo on Today's quick pills lost a symptom's strength (important, data loss)

Real.

- Fix: `_HomeLoggedState._write` builds both directions from `LogEdit`, as the log does. The undo is the
  `inverse()` of the day as stored when the tap is written, so the level comes back. Flow and moods use the same
  path, so an undo no longer writes a stale captured value over a later change.
- Test: `test/fixes/quick_pill_undo_test.dart` (3 tests).
- Before: 2 of 3 failed (`Expected: {'Cramps': 3, 'Headache': 1}, Actual: {'Headache': 1}` and
  `Expected: {'Cramps': 2}, Actual: {}`). After: 3/3 pass, and `home_visuals_test.dart` still passes.

### 17. At midnight an open log moved to the new, empty day (minor)

Real, but it depends on timing. If the tracker's midnight refresh finishes before the next frame (as it usually
does in tests), the log ignores the change. If a write is still on its way (on a phone the platform writes the
file), the screen redraws for the new day first and then follows the selection.

- Fix: `LogScreen` listens to `todayProvider`. A change of the selected day that only follows today rolling
  over, while the log is on the old today, is not followed.
- Test: `test/fixes/log_midnight_test.dart` (3 tests). The third holds a log write open over midnight with a slow
  repository.
- Before: the slow-write test failed (`Expected: contains all of ['Calm', 'Happy'], Actual: ['Calm']`). The plain
  midnight test and "a day chosen elsewhere is still followed" passed. After: 3/3 pass.

### 18. A new medicine named like a medicine reminder hid that reminder's ticks (minor)

Real.

- Fix: `MedicinesNotifier.save`. A new medicine with no reminder of its own, named like a medicine reminder that
  no medicine owns, takes the reminder over with the id `reminder:<id>`. This is the same as editing the
  reminder-only entry.
- Test: `test/fixes/medicine_takeover_test.dart` (3 tests).
- Before: 1 of 3 failed (`Expected: 'reminder:custom_1', Actual: 'med_new'`). After: 3/3 pass, and
  `test/features/health` still passes (17 together).
- Left as it was: adding a medicine with "remind me" on still creates a second reminder beside the old
  one. Nothing is hidden in that case, but there are two "Iron" entries.

### 19. The log's list never got the finger back after a pull (important)

Real.

- Fix: `_RisingScrollPosition.applyUserOffset`. While the screen is held, upward movement first brings it back up.
  Then `RisingScreenRoute.handBack()` lets go, and the rest of the movement, and the fling, go to the list.
- Test: `test/fixes/rising_pull_back_test.dart`. It pulls down 100 px and then up 400 px in one touch, with
  timestamps.
- Before: failed (`Expected: a value greater than <300>, Actual: <0.0>`). After: passes, and `log_open_test.dart`
  still passes.

### 20. A selection made elsewhere while the week strip glided was dropped (important)

Real. There was a second cause besides the `_byHand` flag: during a glide, page changes are reported in the
animation tick before the build that brings the outside choice in, so they overwrote it.

- Fix in `week_strip.dart`:
  - Days passed during a glide are reported after the frame, and an outside choice in that frame cancels them.
  - A selected day the strip did not report counts as chosen elsewhere: it stops the glide and is brought to the
    middle.
  - A strip that chooses (not `tapsOnly`) comes to rest on the chosen day, checked one frame after the scroll
    ends.
- Test: `test/fixes/week_strip_glide_test.dart` ("Back to today" at 60, 200 and 400 ms into a glide, and a
  `tapsOnly` strip may rest anywhere).
- Before: the three glide tests failed (`Expected: 2026-06-20, Actual: 2026-06-07`). After: 4/4 pass, and
  `week_strip_test.dart` still passes (9 together).

### 21. Story pages opened scrolled to where the last one was left (important)

Real.

- Fix: the story's scroll view has a controller, and `_go` jumps it to 0.
- Test: `test/fixes/story_reader_fixes_test.dart` "21" (360x800 at 2x text).
- Before: failed (`Expected: <0>, Actual: <492.86>`). After: passes.

### 22. An edge back swipe threw away an unsaved period edit (important, data loss)

Real.

- Fix:
  - System back with unsaved days now asks "Discard your changes?" (Keep editing / Discard) through
    `showAppSheet`. Without changes it just leaves edit mode, as before.
  - While editing, the calendar body is wrapped in the new `EdgeSwipeGuard` (`lib/widgets/edge_swipe_guard.dart`).
    It sends the area's rectangle, in physical pixels, on the channel `com.lekhanpro.cyclecare/gestures`
    (`setExclusion`), and an empty list when editing ends.
  - `MainActivity.kt` sets `window.decorView.systemGestureExclusionRects` on Android 10 and later.
  - Android honours at most 200 dp of height per edge, so a swipe lower on the screen can still mean back. The
    question above is what keeps the days safe then.
- Test: `test/fixes/calendar_edit_session_test.dart`, group "finding 22" (4 tests: Keep editing keeps the days and
  Save stores them; Discard leaves the records alone and stays on the calendar; no changes, no question; the
  channel receives a rectangle covering the grid while editing and an empty list after Cancel).
- Before: 3 of 4 failed (no question, no channel call). "without changes" passed. After: 4/4 pass. The Kotlin was
  not compiled or run here.

### 23. A pull to close a story could not be taken back (minor)

Real.

- Fix: the story's scroll view uses `_PullScrollController`. Its position gives a pull down at the top to the page,
  and spends upward movement on the pull before the words scroll. On lift the reader closes only on a long pull or
  a flick down, never while the finger was last moving up. The old overscroll-notification handling is gone.
- Test: `story_reader_fixes_test.dart` "23" (3 tests).
- Before: "a pull taken back up does not close" (at 2x text, where the words scroll further than the pull) and
  "lifting while moving up does not close" failed: the reader closed. "a long pull still closes" passed. After:
  3/3 pass, and `story_reader_test.dart` still passes.

### 24. A switch's lens landed before the knob travelled after a drag (minor)

Real, in `DragSwitch` and `GlassSlider`.

- Fix:
  - `_dragEnd` and `_end` send the knob first and lower the lens after.
  - The switch's pointer up no longer lowers the lens during a drag (`_dragging`).
- Test: `test/fixes/controls_touch_test.dart` "24". It checks that while the drop is still moving after lift, its
  lift stays above 0.85, for the switch and for a slider with two steps.
- Before: both failed (`Expected: true, Actual: false` on the lift check). After: both pass.

### 25. Home's glass was drawn under a fully open story (minor, speed)

Real.

- Fix: `_StoryRoute.opaque` is true unless pulled, so when the rise completes the page behind is offstage and
  not painted. `setPulled` makes the route see-through again on the first pull, and opaque again when the pull
  returns to 0. Overlay changes are never made during a build.
- Test: `story_reader_fixes_test.dart` "25". `HomeScreen` is offstage while the reader is up, onstage while it is
  pulled, offstage again after, and back when the reader closes.
- Before: failed (`Found 1 widget with type "HomeScreen"`). After: passes.

### 26. Pointer events after a control left the tree drove disposed animations (minor)

Real.

- Fix: `mounted` checks in `LiquidTrack` (`_pointerMove`, `_pointerUp`, `_pointerCancel`, `_letGo`),
  `DragSwitch._held`, `GlassSlider._held`, the pressables' `pressMove` and `pressUp`, and the tab bar's peek in
  `main_shell.dart`.
- Second real crash found the same way: when a pressable is disposed mid-touch, its tap recognizer is rejected
  during unmount, and `_letGo` looked up `Motion.of(context)` on an element being deactivated. The pressables now
  keep the reduced-motion flag from `didChangeDependencies`.
- Test: `controls_touch_test.dart` "26" removes a switch, a segmented control on a liquid track and a pressable
  under a finger. Each is checked with a lift and with a cancel.
- Before: all three failed:
  - `AnimationController.stop() called after AnimationController.dispose()`
  - `Looking up a deactivated widget's ancestor is unsafe`
  - `This widget has been unmounted`

  After: 3/3 pass, and `kit_motion_test.dart`, `kit_controls_test.dart`, `liquid_lens_test.dart`,
  `responsive_shell_test.dart` and `large_navigation_test.dart` still pass (99 together).

## The same kinds of mistake elsewhere

A search of `lib/` for the five patterns turned up the following. Each one fixed here has its own test in
`test/fixes/sweep_*`, which failed before the fix and passes after.

**Fixed:**

- **Undo import deleted the person's own period (data loss).** `PeriodBook.put` merged a new period that overlaps
  a recorded one under the new id, so "Undo import" (`deletePeriod('import-…')`) removed the original. A new period
  joining a recorded one now keeps the recorded id. `sweep_period_import_test.dart`: before, 2/2 failed (`Actual:
  'import-1-0'` and `Actual: []`); after, 2/2 pass, and all 1282 unit tests pass.
- **Undoing "Delete this day" wrote the stale day back.** It replaced everything recorded for that day since. The
  undo now lays the deleted day under the newer record (`mergeLogEdits`). `sweep_log_delete_undo_test.dart`:
  before, `Expected: <750>, Actual: <null>` (water lost); after, passes.
- **The bleeding detail sheet kept a stale copy and wrote it back.** It saved all ten bleeding fields from the day
  as it opened, and wiped a flow that had not loaded yet. It now saves through `saveLog(draft, base:)` with the
  copy it opened with. `sweep_bleeding_sheet_test.dart`: before, `Expected: FlowIntensity.heavy, Actual: <null>`;
  after, passes, and the existing bleeding detail smoke test passes.
- **Own tags left the phone.**
  - With the symptoms shared with a partner: `partner_snapshot_builder.dart`.
  - In the assistant's summary of records: `ai_service.dart`.

  Both now drop `isCustomTag` entries. `sweep_private_tags_shared_test.dart`: before, 3/3 failed; after, 3/3 pass,
  and `private_fields_test.dart`, the partner flows and the partner integration test still pass.
- **Private entries were shown by name while hidden:**
  - The conceive dashboard, which is also on Home, named a positive test, drew the LH, mucus and sex lanes, and
    gave test-based advice. `sweep_conceive_private_test.dart`: before, 2 failed; after, 3/3 pass.
  - Pregnancy's "How you are doing" named own tags. `sweep_pregnancy_private_test.dart`: before, 1 failed;
    after, 2/2 pass.
  - The Journal showed notes and own tags and offered private search. `sweep_journal_private_test.dart`:
    before, 1 failed; after, 2/2 pass.
  - The Pain tab showed pain context ("During or after sex") and diary notes. `sweep_pain_private_test.dart`:
    before, 1 failed; after, 2/2 pass.
- **A gesture never gave the finger back.** From its lower stop, a sheet took every upward movement until lift,
  even when fully open. The same fix as 19 is now in `_SheetScrollPosition`. `sweep_sheet_pull_test.dart`:
  before, `Expected: > 100, Actual: 0.0`; after, passes, and `kit_motion_test.dart` still passes.
- **Two post-frame callbacks had no mounted check:**
  - `LogDayPage` opening at a section
  - the partner code paste handler

  These are one-line fixes. They have no dedicated test.

**Found but not changed** (outside these findings, or larger than a focused fix; left for a follow-up):

- `birth_control_screen.dart`: the "done" undo and `_ScheduleSheet._save` write a whole `MethodSchedule` from a
  copy, so a check-in made from a notification in between can be lost.
- `home_care.dart`: a pill undo records "unrecorded" rather than what was there, and a medicine undo rewrites the
  dose under the current name.
- `reminder_editor.dart` and `medicine_editor.dart`: they replace the whole reminder from the copy they opened
  with (`enabled` and `startDate` can be reverted). The medicine undo appends rather than restoring the order.
- `calendar_period_editor.dart`: it saves notes and symptoms from the period as it opened, and can bring back a
  period that was merged meanwhile.
- `predictions_settings_page.dart` and `reminders_screen.dart`: they save settings from the last build. The
  reminders screen also uses `context` after `showTimePicker` without a check.
- `partner_shell.dart`: `_ReminderGroup.save` uses `ref` after a permission prompt without `context.mounted`.
- `health_report_screen.dart`: it lists own tags as choices on screen before anything is exported. This is the
  report's own choice list and was left alone.

## Shared files touched

The domain and core changes are small additions, kept in one place each:

- `period_editing.dart`: `paintDays`, and `put` keeping the recorded id
- `cycle_tracker_controller.dart`: `paintPeriodDays`
- `logging_catalog.dart`: `isCustomTag`
- `logging_catalog_groups.dart`: `visibleLog` and `visibleLogs`
- `log_autosave_controller.dart`: `offers` and `settleOffer`
- `rising_screen.dart`: `roomUp` and `handBack`
- `glass_sheet.dart`: `openness`
- `MainActivity.kt`: the gestures channel

New file: `lib/widgets/edge_swipe_guard.dart`. It is not exported from `widgets.dart`, to keep the barrel
untouched.

The full list of changed source files is in `git diff --name-only origin/cloud/ios-fixbase`. Commit 37bdf1e only
undoes a formatter run that had reformatted untouched files in `lib/features/tracking`. The branch's net diff
contains only the changes above.

No storage keys, packages, routes or copy rules were added or changed. The new copy is "Discard your changes?",
"The period days you changed have not been saved.", "Keep editing" and "Discard". The question over the page after
the log closes reuses Home's "Is this a period?" sheet.
