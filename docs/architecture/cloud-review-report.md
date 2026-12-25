# Cloud review report: upgrade/2026-12 (a1554e1)

Independent review against `main`. Code and tests only: no device, no live backend. Four failures already exist on a1554e1 and are unrelated (tracker_controller, storage_registry, partner_entry, contextual_tips).

## Confirmed and fixed (each test failed before its fix)

1. **Partner sharing restarted after a pregnancy.** `partner_share_settings.dart` `heldFor` compared consent only with the current stage. Scenario: cycles, then pregnancy, then birth or loss, then a period is recorded. Uploads resumed without asking. The hold is now persisted (`stageHeld`). Test: `partner_live_controller_test.dart` "review: cycles returning…".
2. **The home widget ignored `EstimatePolicy`.** `home_widget_snapshot.dart:188` checked only the pregnancy goal. After a loss it showed "Period estimate was N days ago" and fertile days, and it ignored hormonal contraception and predictions off. Test: `test/unit/home_widget_policy_test.dart`.
3. **No urgent advice for bleeding in pregnancy.** `bleeding_detail_sheet.dart:202` never passed `pregnant`. The slot now reads `pregnancyProvider`. Test: `test/widget/urgent_advice_pregnancy_test.dart`.

Added: `validate.mjs` attacks pending and active links with a stranger's session. It held.

## Confirmed, not fixed

- **Lock-screen text:** with the app lock on and privacy set to Full, notifications are public (`notification_actions.dart:147-151`). This is the user's own choice; consider capping it at `private` while locked.
- **iOS:** no recents cover, and the Hidden/Discreet notification choices have no effect.
- **Pain advice:** `pain_tab.dart:36` advises only at pain 9 or more, even in pregnancy.
- **Week 26 content:** `pregnancy_content.dart` calls discomfort under the ribs normal with no warning, though it can be a pre-eclampsia sign.

## Protected areas (reported, not edited)

- **Home:** `tracking/presentation/home_screen.dart:222-260` shows estimates with no policy check, so after a loss, with hormones or with predictions off it can show a countdown or late alerts. Read, not reproduced.
- **Log screen:** `log_screen.dart` shows no urgent advice.

## Suspected

- **Snoozed pill:** a snoozed reminder survives "Taken" recorded in the app (`notification_service.dart:389-397`).
- **Partner reminders:** not limited to `snapshot.expiresAt` (`partner_reminder.dart:91-101`).
- **DST:** a reminder in the DST gap keeps firing an hour late, and the time-zone round trip mixes two databases. The DST test runs only under UTC.
- **Code guessing:** the IP limit falls back to a client-supplied `X-Forwarded-For` when `cf-connecting-ip` is missing. Approval and the safety number still gate access.
- **Erase:** a hook that outlives the 12 s timeout keeps writing during the local erase.
- **Notification storage:** the notification plugin stores scheduled titles in plain text.
- **Postpartum default:** `PostpartumState.birth` defaults to true.
- **2.4 lock:** a biometric-only lock from 2.4 has no PIN.

## Held up

- **Encrypted store:** verified migration, interrupted writes, `.prev` healing, key loss blocking, erase order.
- **App lock:** tries counted before the check, serialised entry, clock set back.
- **Partner crypto:** commitment, low-order key check, AAD binding link, kind and revision, monotonic revisions.
- **SQL:** every attack was refused.
- **What leaves the phone:** the snapshot has no field for intimacy, tests, notes, `painContext`, medicines or contraception. Pause and stop withdraw the stored update.

## Could not check

Devices and background isolates, Keystore and Keychain, real Supabase headers and GoTrue, pg_cron, non-UTC test runs, iOS.
