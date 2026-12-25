# Cloud RC report (cloud/rc, from upgrade/2026-12 @ b9f51e2)

Flutter 3.41.6 (sha256 checked), JDK 17, platform 36, build-tools 36.0.0, NDK 28.2.13676358, Node 24. No device. Maven Central answered 429, so Gradle used Google's Central mirror through an init script outside the repo.

## Numbers

| Check | Before | After |
| --- | --- | --- |
| Analyze | 0 errors, 0 warnings | same, 151 infos |
| Full suite | 29 failed, then hung | 1745 pass, 303 skipped, 0 fail |
| Shots (`SHOTS=true`) | 4 failed | 303 pass |
| Date suites, 4 zones | – | 1445 pass each |
| Journeys | 97 | 102 pass |
| Partner DB checks and end-to-end | pass | pass |
| Universal APK | 79.9 MB | 78.7 MB |
| Split APKs | 28.7 / 27.4 / 30.3 MB | 28.3 / 27.0 / 29.9 MB |
| AAB | 56.4 MB | 56.1 MB |

Split APKs are arm64 / armv7 / x86_64. `verify_apk.sh` passes on every APK and the AAB.

## Fixed in the app

- The companion named a phase moved by a private LH test.
- Onboarding showed "20 to 20 December": `isBeyondRange` never fired once ranges rolled forward.
- Until settings loaded, the app could show estimates that were turned off. The splash now waits for settings.
- A paint stroke past today lost the days up to today.
- Water amounts and the garden ignored ounces.
- Searching "notes" in the Log found nothing.
- Two time-zone databases shipped and reminders mixed them. Only the complete one ships now.
- `storage_registry`: 4 keys were missing and 2 were duplicated.
- At 320 points and 200% text: the year view and the Log foot row overflowed, Log links were clipped, and Settings titles broke mid-word.
- Copy: "Up to 7 to 9 days".
- Removed dead helpers and two folders bundled but never used.

## Fixed in tests (redesigns, intent kept)

- The shot harness could deadlock on companion art; it now preloads it.
- Selectors updated for the painted calendar, the new Log, Insights and dial, and the Home companion card.
- One test depended on the date; it no longer does.
- New journeys cover painting period days, ending a period, quick log with undo, no companion, and a garden visit.

## Checked, no change needed

- The Log opens on today.
- Future days are refused.
- Hide removes the companion everywhere.
- There is no streak, XP or guilt text.
- After a loss, no baby view appears.

## Remaining

- Dates are written three ways ("Dec 25", "25 December", "3 Dec").
- `loggingStreak` is still computed and tested, though not shown.
- `amenorrhea_result.dart` and `app_constants.dart` are unused; both predate the merges.
- At 320 points and 200% text the partner tab bar wraps to two rows.
- "Pregnancy" stays in More tools after a loss.
- Native libraries are 72 MB of the universal APK. Dropping x86_64 or adding `--split-debug-info` would cut that; both are product calls.

## Unverified

- Nothing ran on a phone or emulator. Shots render the frosted tier only.
- Builds are debug-signed; release signing was not exercised.
- About 12 of the 350 shots were looked at: Home (light, dark and 320 large), after loss, after birth, Care, Log, Insights, Settings and the partner dashboard.
