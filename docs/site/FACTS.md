# Facts to confirm before release

Internal. Not published: `build.py --list` leaves it out and `docs/_config.yml` excludes it.
"CI" means `docs/site/check.py` fails when the fact stops being true. Everything else needs a person.

## Before each release

1. Fill `docs/site/site.json`: version, effectiveDate, playUrl or apkUrl, apkSize, articles.
2. Put new captures in `docs/site/shots/` and run `encode_shots.py`.
3. Go through the tables below against the release build.
4. `python3 docs/site/build.py && python3 docs/site/check.py`, commit the result.

## Privacy claims

| Claim | Where on the site | Proven by |
| --- | --- | --- |
| No analytics, ads or crash reporting in the app | home, privacy | CI for declared packages. Also: list the release APK and search for `measurement`, `firebase`, `gms/ads`; merged manifest has no `AD_ID` |
| Works offline, reminders never leave the phone | home, privacy | Network capture on a cold start, onboarding, logging, a day idle: no requests |
| No account | everywhere | No sign-in route in `lib/app` |
| Records encrypted on the phone, key in Android secure storage | home, privacy | `lib/core/storage/encrypted_preferences_store.dart`, `store_key_vault.dart` and their tests. On a device: no readable record in `shared_prefs` after an upgrade from 2.4.0 |
| Home-screen widget data does not contradict the line above | home, privacy | Read what `cyclecare_home_widget` stores. If it is readable, say so in the privacy policy |
| Backup file, optional passphrase, nobody can recover it | home, privacy, support | Backup screen and round-trip test on a second device |
| Android cloud backup off | home, privacy | CI: `allowBackup="false"` |
| Permission list is complete | privacy | CI against the source manifest. Also compare the merged release manifest |
| "Erase everything" exists in Settings, clears every store and ends partner links | home, delete-data | `data_erase_screen.dart`, `erase_service.dart`, `partner_erase.dart` and their tests |
| AI provider is optional, own key, 18 or over, sent directly to the provider | home, privacy, terms | `ai_connection.dart`. If removed, set `aiProvider` to false and every mention goes |
| Health Connect is off by default, stays on the phone, and can be forgotten and taken out again | privacy | `health_connect_controller_test.dart`. On a phone: the list at the end of `docs/play-store/health-connect.md` |
| Links open in the outside browser | privacy | `launchUrl` uses `externalApplication` |
| The app announces policy changes and asks first | privacy | Owner promise |

## Partner sharing

| Claim | Where | Proven by |
| --- | --- | --- |
| The live server runs migrations 004 and 005 and rejects 2.4 functions | partner, privacy | Owner applies it. Until then partner sharing does not work as described and the section must not go live |
| Encrypted before sending, the server has no key, six digits to compare | home, partner, privacy | `partner_crypto.dart`, `004_partner_private_pairing.sql`, a run on two phones |
| Code works once, 24 hours, owner approves | partner, support | Migration 004, `cc_partner_create_code`, `cc_partner_respond` |
| Update expires after 35 days, connection after 90 days without updates | privacy, delete-data | Migration 004, `cc_partner_publish` |
| Ended links gone within 7 days, replies after 35 days, attempt counts after 2 days | privacy, delete-data | Migration 005, `cc_private.cleanup()`. Only certain when **pg_cron is enabled** on the project; otherwise cleanup waits for the next new code |
| The space for two: off until both turn it on, unreadable for the server, answers gone after about ten days, a wish at midnight, all of it when it is turned off or ended | privacy | `shared_space_test.dart`, `partner_space_controller_test.dart`, the end-to-end test. Needs migration 005 on the live project |
| First name removed after the owner answers | partner, privacy | `cc_partner_respond` and `end_link` clear `partner_name` |
| Suggested: phase and day, period estimate, support ideas. All else off | home, partner | `PartnerShareSettings.suggestedCategories` |
| Never shared: notes, intimacy, protection, tests, temperature, weight, medication | home, partner, privacy | `PartnerShareSettings.neverShared` and the snapshot builder test |
| Partner sees "no update" and no reason after pause or stop | partner | Partner screen for paused and ended links |
| Partner can end a connection from their phone | delete-data | Unlink on the partner's connection screen |
| Someone who tracks can also have a partner view | partner | Space switcher |

## Product claims

| Claim | Where | Proven by |
| --- | --- | --- |
| Android 7.0 or later | home | `minSdk 24` in the built APK |
| Article count and the seven titles | home | CI. The page may not claim more than the app has; set the exact number |
| Every article lists its sources | home | `test` for article sources |
| Range rule in the demo (half-life 6, 1.2816 sigma, 1 to 10 days, confidence words) | home, `js/site.js` | `cycle_prediction_service.dart` in the release. The text says this is a demo |
| Eight colour themes | home | `AppPalette.values` |
| Estimates stop in pregnancy, after birth or loss, with hormonal contraception (fertility), or when turned off | home, support | `life_stage.dart` tests |
| Hidden log categories keep their records | home | Log preferences test |
| Garden: one plant per recorded day, nothing wilts, hiding it removes nothing else | home | Companion garden in the release |
| Perimenopause: hot flushes and night sweats can be logged | home | Log catalogue |
| Discreet reminder text can be chosen in Reminders | support | `ReminderPrivacy.discreet` |
| Report to share, chosen contents | home | Health report screen |
| Free, no subscription | home, terms | Owner decision |

## Claims new with the app-theme site

| Claim | Where | Proven by |
| --- | --- | --- |
| Every answer in the log has its own picture | home | CI: every option in `tool/symbols/options.json` is in `tool/symbols/map`. The wall shows the ones that are not about sex, protection or tests, and counts them itself |
| A second tap makes a symptom stronger | home | Log, `symptoms` capture |
| Six courses with these titles, seven sounds, six widgets, eight colours, names Calendar, Notes, Weather and Moon | home | CI |
| Sounds play with the screen off, two or more at once, with a sleep timer | home | `relax_courses_shots_test.dart`, tested on the emulator for 3.1 |
| The three sounds on the page are the app's own files | home | Same files as `assets/sounds`, made by `tool/sounds/make_sounds.py`; the `.m4a` twins are for browsers that cannot play Ogg |
| Widgets, Health Connect kinds off until turned on | home | `health_connect_controller_test.dart` |
| Import from Clue, Flo, Apple Health, Samsung Health, CSV, read on the phone, shown before saving | home | `history_import` tests |
| A first period: no estimates until there is something to estimate from | home | `EstimatePolicy.firstPeriods`, first period tests. The page is not written for children: see the age question below |
| Pain map, product timer, medicines, discreet reminder words | home | `period_care` and reminder tests |
| The day beads fold into the app's own month | home | `demo.json`; `kept()` in `pieces.py` gives each day what the app's calendar gives it |
| "28 small flowers", "one plant for each day you record" | home | Companion garden in the release |
| Nothing is drawn while the page rests | not claimed, but promised to the owner | `window.__cc.frames` stops within three seconds |

The version in `site.json` may be newer than `pubspec.yaml` on this branch. Publish the site with that release, not before.

## Pictures made by the site itself

`make_walls.py` (wallpaper in eight colours, from the app's own rules), `make_symbols.py` (the wall of pictures), `stage/build.mjs`
(the 3D stage), then `posters.mjs` and `posters.py` (its stills), `social.mjs` (sharing pictures). After a change in `stage/`, run them in that order.

## Only the owner can confirm

- Developer name as shown in Google Play, and a postal address if Play or local law asks for one.
- `codecrafters@lekhanhr.online` receives mail, and a 30 day reply is realistic.
- Supabase project: region, data processing agreement, log retention, pg_cron on, not on a plan that pauses when idle.
- Minimum age 13 for the app and adults only for partner sharing, matching the Play target audience.
- Legal review of privacy policy and terms, including governing law, which the terms leave out.
- GitHub: Settings, Pages, Source set to "GitHub Actions".
