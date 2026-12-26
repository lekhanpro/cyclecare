<div align="center">

<img src="assets/brand/cyclecare-wordmark.png" alt="CycleCare" width="360">

### Your cycle, your way.

A private, offline-first period, fertility and wellbeing tracker for Android, built with Flutter.

[![Latest release](https://img.shields.io/github/v/release/lekhanpro/cyclecare?label=release&color=7A3E5A)](https://github.com/lekhanpro/cyclecare/releases/latest)
[![CI](https://github.com/lekhanpro/cyclecare/actions/workflows/ci.yml/badge.svg)](https://github.com/lekhanpro/cyclecare/actions/workflows/ci.yml)
[![Build & Release](https://github.com/lekhanpro/cyclecare/actions/workflows/build-release.yml/badge.svg)](https://github.com/lekhanpro/cyclecare/actions/workflows/build-release.yml)
[![Flutter](https://img.shields.io/badge/Flutter-3.41.6-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Android](https://img.shields.io/badge/Android-7.0%2B-3DDC84?logo=android&logoColor=white)](#install)
[![License: MIT](https://img.shields.io/badge/License-MIT-9B7FE8)](LICENSE)

[**Download for Android**](https://github.com/lekhanpro/cyclecare/releases/latest) ·
[Release notes](docs/releases/3.0.0.md) ·
[Website](https://cyclecare.lekhanhr.online) ·
[Changelog](CHANGELOG.md) ·
[Report a bug](https://github.com/lekhanpro/cyclecare/issues/new/choose)

<br>

<img src="docs/screenshots/home.png" width="200" alt="Today: cycle dial with the next-period estimate as a range">&nbsp;
<img src="docs/screenshots/calendar.png" width="200" alt="Calendar with recorded periods and estimated fertile days">&nbsp;
<img src="docs/screenshots/log.png" width="200" alt="Daily log with category bar">&nbsp;
<img src="docs/screenshots/insights.png" width="200" alt="Insights with cycle statistics">

</div>

## Contents

- [Why CycleCare](#why-cyclecare)
- [Features](#features)
- [Privacy](#privacy)
- [How estimates work](#how-estimates-work)
- [Screenshots](#screenshots)
- [Install](#install)
- [Build from source](#build-from-source)
- [Architecture](#architecture)
- [Documentation](#documentation)
- [Roadmap](#roadmap)
- [Contributing](#contributing)
- [License](#license)

## Why CycleCare

- **Your records stay on your phone, encrypted.** Tracking works offline with
  no account. Nothing is sent unless you turn on a feature that needs it.
- **Estimates are shown as estimates.** The next period is a date range, never
  a single "guaranteed" day, and it updates every day.
- **Sharing is your decision.** Your partner gets their own dashboard from a
  short code, sees only what you choose, and you can stop at any time.
- **Sources you can check.** Every article cites the guidance it is based on.

## Features

### Tracking
- Today shows where you are and what is next. Flow, symptoms and mood are one
  tap, with undo. The full log saves itself and can be searched.
- Tap or drag days on the calendar to record a period, now or years back.
- Mood, symptoms, pain, bleeding detail, discharge, sleep, water, weight,
  temperature, tests, intimacy, medication, notes and your own tags. Hide what
  you do not use; hidden never means deleted.
- Journal, CSV export and import, and a PDF or plain-text report for your
  clinician. Sensitive fields stay out unless you add them.

### Estimates and insights
- A probability for every day, from a model that allows for periods you did
  not log, learns your own variation and keeps updating while a period is late.
- Ovulation from LH tests and temperature when you add them.
- Findings in plain words with their counts, symptom timing, pain and what
  helped, and how close past estimates came.
- Estimates pause in pregnancy and after it, fertile days are hidden with
  hormonal contraception, and predictions can be switched off.

### Partner sharing
- Send an eight-character code, approve the person, and they get a separate
  dashboard: Today, Calendar, Learn and Us.
- Phase, period estimate and support ideas are suggested; everything else is
  off until you choose it. Intimacy, tests, medication and private notes cannot
  be shared.
- Updates are encrypted on your phone before they are sent. Pause removes them
  from the server.
- Live sharing needs a [configured server](docs/partner/connection-setup.md).
  Without one, the app offers a one-off snapshot code.

### Every stage
- Track periods, try to conceive, follow a pregnancy, recover after a birth or
  a loss, or understand perimenopause.
- Week guide, appointments, movement notes, contraction timer and warning
  signs in pregnancy. Contraception schedules and reminders.
- Help numbers by country, one tap away.

### Companion and care
- Four clay characters live in a garden that grows a plant for each day you
  record. No levels, no streaks, no nagging. Hide it and nothing else changes.
- Guided breathing, comfort ideas and 48 offline articles with sources.
- An assistant that answers from the library, or from an AI provider you
  connect with your own key.

### Design and Android
- Liquid Glass with automatic quality levels, spring motion, eight palettes,
  light and dark, large text, reduced motion and reduced transparency.
- Home-screen widgets, shortcuts, discreet reminders with Taken and Snooze,
  and app lock with PIN or fingerprint.

## Privacy

| Data | Where it lives |
| --- | --- |
| Periods, logs, notes, settings | On your phone, encrypted (AES-256-GCM, key in Android's secure storage). |
| Backups | A file you save yourself, with an optional passphrase. Android cloud backup is off. |
| App-lock PIN | Salted Argon2id hash in secure storage. |
| Partner sharing | Only the categories you choose, encrypted before they are sent. |
| Assistant | The library helper is offline. A remote provider is used only with your own key. |
| Widget and scheduled reminders | The text they show, unencrypted in private storage. Discreet mode removes cycle details. |

There are no accounts, no ads and no analytics. Versions before 3.0 contained
Google Analytics. See [SECURITY.md](SECURITY.md) to report a vulnerability.

## How estimates work

The model holds many possible cycle lengths and spreads and lets your own
records decide between them. An interval may also hide a period that was not
logged. Lengths already ruled out by today are removed, so an estimate is never
in the past. The range is the shortest run of days holding 80% of the chance.

On simulated people the average error is 3.49 days, against 4.10 for version
2.4, and 80% of starts fall inside the 80% range. It is slightly worse than 2.4
for people whose cycle length keeps drifting. These are simulations, not
clinical accuracy. Method and results:
[prediction evaluation](docs/prediction-evaluation.md).

> [!IMPORTANT]
> CycleCare is for tracking and education. It is not a contraceptive, does
> not confirm ovulation and does not diagnose any condition. Talk to a
> clinician about anything that worries you.

## Screenshots

Actual Flutter renders with fictional records, captured by the screenshot test
suite. Dark and 200% text versions of every screen are in
[docs/screenshots](docs/screenshots).

| Today | Partner | Journal | Cycle review |
| :---: | :---: | :---: | :---: |
| <img src="docs/screenshots/home-dark.png" width="190" alt="Today in dark mode"> | <img src="docs/screenshots/partner.png" width="190" alt="Partner sharing hub"> | <img src="docs/screenshots/journal.png" width="190" alt="Journal timeline"> | <img src="docs/screenshots/cycle-review.png" width="190" alt="Cycle review with pattern checks"> |
| **Learn** | **Self-care** | **Pregnancy** | **Settings** |
| <img src="docs/screenshots/education.png" width="190" alt="Article library"> | <img src="docs/screenshots/self-care.png" width="190" alt="Paced breathing"> | <img src="docs/screenshots/pregnancy.png" width="190" alt="Pregnancy mode"> | <img src="docs/screenshots/settings-dark.png" width="190" alt="Settings in dark mode"> |

## Install

1. Download the CycleCare 3.0.0 APK from the
   [latest release](https://github.com/lekhanpro/cyclecare/releases/latest).
2. Optionally check it against `SHA256SUMS.txt` from the same release:
   `sha256sum -c SHA256SUMS.txt`.
3. Open the file on your phone and allow installs from your browser or file
   manager when Android asks.

Requires Android 7.0 (API 24) or later. The release notes say which key an
APK is signed with: only builds with the CycleCare release key install over an
earlier version. Make a backup first.

## Build from source

Requires Flutter 3.41.6 (Dart 3.11.4), Java 17 and the Android SDK.

```sh
git clone https://github.com/lekhanpro/cyclecare.git
cd cyclecare
flutter pub get --enforce-lockfile
flutter run -P cyclecareRun=true # The app's icons are aliases, which Flutter cannot start by itself.
```

Checks that CI runs on every pull request:

```sh
flutter analyze lib test --no-pub --no-fatal-infos --no-fatal-warnings
flutter test --no-pub
flutter test --no-pub --dart-define=SHOTS=true test/shots/release_screens_shots_test.dart
npm ci --prefix test/backend/partner-db && node test/backend/partner-db/validate.mjs
```

The screenshot suite writes to `build/shots/` and is skipped in ordinary test
runs. No `.env` file or backend account is needed for local tracking. Never
commit service credentials or signing keys.

**Releases.** Pushing a `vX.Y.Z` tag that matches `pubspec.yaml` runs
[Build & Release](.github/workflows/build-release.yml): analysis, tests, layout
checks, a signed APK and app bundle, signature verification and checksums,
then a GitHub release using `docs/releases/X.Y.Z.md` as notes.

## Architecture

```mermaid
flowchart LR
  UI["Screens<br/>lib/features/*/presentation"] --> APP["Controllers<br/>Riverpod providers"]
  APP --> DOMAIN["Domain<br/>models, validation, prediction, analytics"]
  APP --> STORE["Encrypted storage<br/>AES-256-GCM files, key in secure storage"]
  APP -. opt-in .-> PARTNER["Partner sharing<br/>encrypted updates"]
  APP -. opt-in .-> AI["Assistant provider<br/>user-configured"]
  UI --> KIT["Design system<br/>lib/core/theme, lib/widgets"]
```

| Path | Contents |
| --- | --- |
| `lib/features/` | One folder per feature (`tracking`, `partner`, `education`, `pregnancy`, ...), split into `domain`, `application` and `presentation` |
| `lib/core/` | Router, theme tokens, Liquid Glass materials, icons, platform bridges and services |
| `lib/widgets/` | Shared components: glass panels, page scaffold, buttons, chips, sheets |
| `supabase/migrations/` | Partner-sync schema and row-level security |
| `test/` | Unit, widget and opt-in screenshot tests |
| `tool/` | Icon-font and brand asset generators, device seeding |

Stack: Flutter, Riverpod, go_router, SharedPreferences, flutter_secure_storage,
flutter_local_notifications, fl_chart and cryptography.

## Documentation

| Document | What it covers |
| --- | --- |
| [DESIGN.md](DESIGN.md) | Liquid Glass design system, tokens, icons and motion |
| [Redesign plan](redesign/IMPLEMENTATION_PLAN.md) and [screen inventory](redesign/SCREEN_INVENTORY.md) | Scope every UI change must cover |
| [Prediction evaluation](docs/prediction-evaluation.md) | Estimator method, metrics and replacement criteria |
| [Article sources](docs/research/article-sources.md) | Bibliography behind the article library |
| [Partner setup](docs/partner/connection-setup.md) | Configuring the Supabase backend for live sharing |
| [Release verification](docs/release-verification.md) | What each release was checked against |
| [Release notes](docs/releases) | Notes for every published version |

## Roadmap

- Test glass, smoothness, reminders and fingerprint unlock on physical phones.
- Clinician review of the health text, and an outside review of the partner
  encryption.
- Health Connect, more languages and a Wear OS tile.
- iOS release.

Ideas and bug reports are welcome in
[issues](https://github.com/lekhanpro/cyclecare/issues).

## Contributing

Read [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request. UI
changes must follow [DESIGN.md](DESIGN.md) and keep every existing screen
element. This project follows a [code of conduct](CODE_OF_CONDUCT.md).
Report security issues privately as described in [SECURITY.md](SECURITY.md).

## License

[MIT](LICENSE). Icons are from [Lucide](https://lucide.dev) (ISC, see
[tool/icons/LUCIDE_LICENSE](tool/icons/LUCIDE_LICENSE)). Bundled fonts keep
their SIL Open Font Licenses. Reference material under `redesign/references`
belongs to its original owners and is not shipped in the app.
