# Cloud RC report (cloud/rc, from upgrade/2026-12 @ b9f51e2)

Flutter 3.41.6 (sha256 checked), JDK 17, platform 36, build-tools 36.0.0, NDK 28.2.13676358, Node 24. 4 cores, no device. Maven Central answered 429, so Gradle used Google's Central mirror through an init script outside the repo.

## Numbers

| Check | Before | After |
| --- | --- | --- |
| Analyze | 0 errors, 0 warnings | 0 errors, 0 warnings, 151 infos |
| Full suite | 29 failed, then hung (`tracking_disclosure_test`) | 1745 pass, 303 skipped, 0 fail |
| Shots (`SHOTS=true`) | 4 failed | 303 pass, 350 PNGs |
| Date suites, NY, London, Kolkata, Auckland | – | 1445 pass in each |
| Journeys | 97 | 102 pass (UTC, NY, Auckland) |
| Partner DB checks and end-to-end | pass | pass |
| Universal APK | 79.9 MB | 78.7 MB |
| Split APKs | 28.7 / 27.4 / 30.3 MB | arm64 28.3, armv7 27.0, x86_64 29.9 MB |
| AAB | 56.4 MB | 56.1 MB |

`verify_apk.sh` passes on all four APKs and the AAB.

## Fixed in the app

- The companion named a phase moved by a private LH test.
- Onboarding showed "20 to 20 December" for an old start: `isBeyondRange` never fired once ranges rolled forward.
- Until settings loaded, the app could show estimates the person had turned off. The splash now waits for settings.
- A paint stroke that ran past today dropped the days up to today.
- Water amounts and the garden ignored ounces.
- Searching "notes" found nothing in the Log.
- Two time-zone databases shipped, and reminders mixed them. The app now loads the complete one only.
- `storage_registry`: 4 keys were missing and 2 were listed twice.
- At 320 points and 200% text: the year view overflowed, the Log foot row overflowed, Log links lost their first letter, and Settings titles broke mid-word.
- Copy: "Up to 7 to 9 days".
- Removed dead trend and rig helpers, and stopped bundling unused images.

## Fixed in tests (deliberate redesigns, intent kept)

- The shot harness could deadlock on companion art and now preloads it.
- Selectors updated for the painted calendar, the new Log, Insights and dial, the Home companion card, and the renamed hormone section.
- The cycle-length test no longer depends on the date.
- `robot.dart` has new steps. New journeys cover painting period days, ending a period, quick log with undo, no companion, and a garden visit.

## Checked, no change needed

- The Log tab opens on today.
- Future days are refused.
- Hide removes the companion and garden.
- No streak, XP or guilt text in the UI.
- After a loss, the postpartum view and baby copy stay off.

## Remaining

- Dates are written three ways ("Dec 25", "25 December", "3 Dec").
- `loggingStreak` is still computed and tested, though not shown.
- `amenorrhea_result.dart` and `app_constants.dart` are unused (they predate the merges).
- At 320 points and 200% text, the partner tab bar wraps to two rows.
- "Pregnancy" stays in More tools after a loss.
- Native libraries make up 72 MB of the universal APK. Options: drop x86_64, or `--split-debug-info`. Both are product calls.

## Unverified

- No phone or emulator. Shots render the frosted tier only.
- Release signing was not exercised; all builds are debug-signed.
- I looked at about 12 of the 350 shots: Home in light, dark and 320 at 200%, after loss, after birth, Care, Log, Insights, Settings, and the partner dashboard. The rest were not reviewed.
- Journeys use the mock store.
