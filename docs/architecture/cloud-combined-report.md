# Cloud combined report (cloud/combined, from upgrade/2026-12 @ a1554e1)

**Setup:** Flutter 3.41.6 (sha256 verified), JDK 17, platform 36, build-tools 36.0.0, NDK 28.2.13676358, Node 24.

**Results.** `pub get --enforce-lockfile` ok. Analyze: 0 errors, 0 warnings, 170 infos. Full suite: before 1,576 pass, 231 skipped, 6 fail; after 1,584 pass, 230 skipped, 0 fail (one new test). Shots with `SHOTS=true` (test/shots + test/journeys): 326 pass. Partner database checks: all pass. `test/unit` (1,091 tests) passes under TZ America/New_York, Europe/London, Asia/Kolkata, Pacific/Auckland.

**Fixed (causes)**
- Glass quality keys (`cc.glass_quality`, `cc.glass_measured`) were unclassified: registered as deviceOnly.
- Tip close button merged into a screen-wide semantics node (a real accessibility bug above the navigator): the tip card is now its own semantics boundary.
- Robot finders and flows updated for the new landing, first run and pregnancy dates sheet. `partner_entry_test` now expects Home after onboarding, because the new first run deliberately dropped the mode introduction and tour offer. Judgement call: review it.
- `tracker_controller_test` ended with a goal write in flight; it now waits for it.
- Load-before-write overwrites: education bookmarks/read list, dismissed advice, partner share settings (consent could revert to defaults), pregnancy start.
- Reminders: the birth control schedule is the one source for patch, ring and injection. A stored reminder switched on with a date and no schedule becomes a schedule once (injection interval snaps to 8/12/13 weeks). The old reminder stays stored but never posts when a schedule exists. Done-taps also advance the schedule. New test covers it.
- Release APK was 82 MB against the 80 MB budget (libapp.so grew). `--split-debug-info=build/symbols` added to ci.yml and build-release.yml: APK 77 MB, AAB 61.7 MB, `verify_apk.sh` passes on both. Symbols are not yet uploaded anywhere.
- Removed unused `lib/widgets/cycle_summary_card.dart`.

**Remains**
- Dead `CyclePreferences` fields `remindersEnabled`, `reminderHour`, `reminderMinute` (cycle_models.dart, left for the tracking builders).
- `lib/features/pet/pet_character.dart` and `pet_painter.dart` are unimported (forbidden area). `AppRoutes.pregnancyHelp` is only used by tests; screens push the page directly.
- Reminders screen still lists patch/ring/injection rows; with a schedule they say "Reminded from your schedule". Existing tests pin those rows.
- Settings toggles checked: all have a reader. App settings setters and glass quality can briefly show a stale value if used before load (not data loss).

**Unverified:** workflows have not run on GitHub; no device run; reminders carry-over only tested with a fake notification gateway; release signing not exercised. Maven Central answered 429 repeatedly; the build needed about 8 retries.
