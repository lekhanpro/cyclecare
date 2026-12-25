# Cloud review report: upgrade/2026-12 (a1554e1)

Independent review of the 3.0 branch against `main`. This covers code and tests only: no device, no live backend. Four failures already exist on a1554e1 and are unrelated (tracker_controller, storage_registry, partner_entry, contextual_tips).

## Confirmed and fixed (each has a test that failed before)

1. **Partner sharing restarted by itself after a pregnancy.** In `partner_share_settings.dart` `heldFor`, consent was compared only with the current stage. Scenario: consent while cycling, then pregnancy, then birth or loss. When a period is recorded or estimates are restarted, the stage is "cycles" again and uploads resume without asking. The hold is now persisted (`stageHeld`) and cleared only by `agree`/`confirmStage`. Test: `partner_live_controller_test.dart` "review: cycles returning…".
2. **The home-screen widget ignored `EstimatePolicy`.** `home_widget_snapshot.dart:188` checked only the pregnancy goal. After a loss it showed "Period estimate was N days ago", phases and fertile days. It also ignored hormonal contraception and predictions off. The sync now waits for the stage to load and passes the policy. Test: `test/unit/home_widget_policy_test.dart`.
3. **No urgent advice for bleeding in pregnancy.** The only caller of `UrgentAdviceSlot`, `bleeding_detail_sheet.dart:202`, never passed `pregnant`. The slot now reads `pregnancyProvider`. Test: `test/widget/urgent_advice_pregnancy_test.dart`.

Added: `validate.mjs` attacks a pending and an active link with a stranger's session. It held.

## Confirmed, not fixed

- **App lock with privacy set to Full.** Notifications are `NotificationVisibility.public` (`notification_actions.dart:147-151`), so reminder text shows on the lock screen, unlike widgets, which go discreet under the lock. Left as is because it is the user's explicit choice. Consider capping it at `private` while the lock is on.
- **iOS has no recents cover and ignores Hidden/Discreet notification visibility** (`privacy_screen_bridge.dart`, `DarwinNotificationDetails()`).
- **`pain_tab.dart:36`** shows advice only at pain 9 or more, even in pregnancy.
- **`pregnancy_content.dart` week 26** calls discomfort under the ribs normal, with no call note. Pain under the ribs is a pre-eclampsia sign.

## Reported in protected areas (not edited)

- **`tracking/presentation/home_screen.dart:222-260`** reads `data.prediction` with no policy check. After a loss (`app_router.dart:182`), with hormonal contraception or with predictions off, Home can show late alerts, a countdown and fertile days. I found this by reading only and did not reproduce it.
- **`log_screen.dart`** shows no urgent advice when bleeding or pain is logged.

## Suspected

- A snoozed pill notification survives "Taken" recorded in the app (`notification_service.dart:389-397`).
- Partner reminders are not limited to `snapshot.expiresAt` (`partner_reminder.dart:91-101`).
- A reminder time inside the DST gap keeps repeating an hour late. The `DateTime` to `TZDateTime.from` round trip mixes two time-zone databases. The DST test runs only under UTC.
- The per-address limit falls back to a client-supplied `X-Forwarded-For` when the edge sends no `cf-connecting-ip`. Unlimited anonymous identities would then make guessing cheaper. Approval and the safety number still gate access.
- An erase hook that runs past the 12 s `runAll` timeout keeps writing while the local erase runs.
- `flutter_local_notifications` stores scheduled titles in plain preferences.
- `PostpartumState.birth` defaults to true when the flag is missing.
- A 2.4 lock that used biometrics without a PIN can only be reset through the phone's screen lock.

## Areas that held up

- **Encrypted store:** migration with verification, interrupted writes and `.prev` healing, key-missing blocking, erase ordering, `close()` before destroy.
- **App lock:** tries counted before the check, serialised entry, the clock going backwards, nothing built under the lock before the first unlock.
- **Partner crypto:** commitment order, the low-order and reflected-key checks, AAD binding link, kind and revision, and revisions never going back.
- **Partner SQL:** every attack failed.
- **Snapshot builder:** no field for intimacy, tests, notes, `painContext`, medicines or contraception. Pause and stop withdraw the stored update.

## Could not check

Real devices and background isolates, Android Keystore and iOS Keychain behaviour, the real Supabase proxy headers and GoTrue, pg_cron, runs under non-UTC time zones, and the iOS build.
