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
[Release notes](docs/releases/2.4.0.md) ·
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

- **Your records stay on your phone.** Tracking works offline with no account.
  Nothing is uploaded unless you turn on a feature that needs it.
- **Estimates are shown as estimates.** The next period is a date range with a
  confidence level, never a single "guaranteed" day.
- **Sharing is your decision.** Partner sharing starts with explicit consent,
  shares the minimum by default and can be paused or stopped at any time.
- **Sources you can check.** Every article in the library cites the
  guidance it is based on.

## Features

### Tracking
- Periods with flow, start-only logging and reversible "exclude this cycle"
  for unusual months.
- Daily log across mood, symptoms, pain (with location and impact on your
  day), discharge, sleep, water, weight, temperature, LH and pregnancy tests,
  intimacy, medication, notes and custom tags. Hide or reorder categories
  without ever hiding recorded data.
- Journal: a searchable timeline of every logged day and period start.
- CSV export and a plain-text cycle-health report for your clinician, with
  sensitive fields left out unless you include them.

### Estimates and insights
- Next-period range with a confidence level, from a recency-weighted model.
- Fertile window and ovulation estimate that learns your luteal phase from LH
  tests and temperature rises.
- Cycle review over twelve months with four non-diagnostic pattern checks:
  irregular, infrequent, prolonged bleeding and persistent spotting.
- Symptom patterns by cycle day, and a retrospective accuracy check that
  replays the estimator against your own history.

### Partner sharing
- Guided setup with a consent step, privacy-first defaults (phase and period
  estimate only) and per-category choices for mood, symptoms and fertility.
- Choose how much history to share, preview exactly what your partner sees,
  pause, or stop with one tap. Intimacy, tests and notes can never be shared.
- Your partner gets a Today view with the estimated period range and
  supportive tips.

### Modes and wellbeing
- Five tracking modes: track periods, trying to conceive, pregnancy,
  perimenopause, and symptoms and wellbeing. Switching modes never deletes
  records.
- Pregnancy: week-by-week guide, kick counter, appointments and a contraction
  timer.
- Birth-control tracking, reminders, paced breathing and comfort ideas, a
  water goal, and an optional companion that grows with real logging.

### Learn
- 45 offline articles on cycles, fertility, symptoms and conditions, each
  with its sources, a review date, bookmarks and reading progress.
- Optional assistant that answers from the article library, or from an AI
  provider you configure yourself. No provider key is bundled.

### Design
- Liquid Glass throughout: clear, lit glass panels, a fluid tab bar, and
  glass sheets and dialogs that blur the page behind them.
- One icon family ([Lucide](https://lucide.dev)) with custom health glyphs.
- Light and dark themes, large-text layouts, reduced motion and a Reduce
  transparency setting.

### Android
- Home-screen widgets with a discreet mode, launcher shortcuts, local
  reminders and a privacy mode that hides the app from the recent-apps
  preview. App lock with PIN or biometrics.

## Privacy

| Data | Where it lives |
| --- | --- |
| Periods, daily logs, settings | On your device (SharedPreferences). Backup files only when you export them. |
| App-lock PIN | Hashed in Android secure storage. |
| Partner sharing | Only the categories you choose, and only after you consent. Live sync sends that filtered snapshot to the configured Supabase project; one-off codes stay on your devices. |
| Assistant | The article helper runs offline. A remote AI provider is used only if you add your own. |
| Sign-in | Optional. Signing in does not upload your records. |

There are no ads and no analytics SDKs. See [SECURITY.md](SECURITY.md) to
report a vulnerability.

## How estimates work

CycleCare weights recent cycles more heavily and reports the next period as a
range that should contain about 80% of starts, with a confidence level based
on how much history you have and how variable it is. The fertile window runs
from five days before the estimated ovulation day to that day. Ovulation is
estimated from a 13-day luteal phase, which is learned from your positive LH
tests or a sustained temperature rise. Pattern-check thresholds match Apple
HealthKit's cycle-deviation definitions.

On synthetic replay data, mean error is 3.29 days and 60% of estimates fall
within two days. These figures describe simulated cycles, not clinical
accuracy. Method and criteria: [prediction evaluation](docs/prediction-evaluation.md).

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

1. Download `cyclecare-v2.4.0.apk` from the
   [latest release](https://github.com/lekhanpro/cyclecare/releases/latest).
2. Optionally check it against `SHA256SUMS.txt` from the same release:
   `sha256sum -c SHA256SUMS.txt`.
3. Open the file on your phone and allow installs from your browser or file
   manager when Android asks.

Requires Android 7.0 (API 24) or later. Release builds are signed with the
same key every version, so updates install over the previous version and
keep your records.

## Build from source

Requires Flutter 3.41.6 (Dart 3.11.4), Java 17 and the Android SDK.

```sh
git clone https://github.com/lekhanpro/cyclecare.git
cd cyclecare
flutter pub get --enforce-lockfile
flutter run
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
  APP --> STORE["Local storage<br/>SharedPreferences, secure storage"]
  APP -. opt-in .-> PARTNER["Partner sync<br/>Supabase with row-level security"]
  APP -. opt-in .-> AI["Assistant provider<br/>user-configured"]
  UI --> KIT["Design system<br/>lib/core/theme, lib/widgets"]
```

| Path | Contents |
| --- | --- |
| `lib/features/` | One folder per feature (`tracking`, `partner`, `education`, `pregnancy`, ...), split into `domain`, `application` and `presentation` |
| `lib/core/` | Router, theme tokens, Liquid Glass materials, icons, platform bridges and services |
| `lib/widgets/` | Shared components: glass panels, page scaffold, buttons, chips, sheets |
| `shaders/` | The Liquid Glass refraction shader |
| `supabase/migrations/` | Partner-sync schema and row-level security |
| `test/` | Unit, widget and opt-in screenshot tests |
| `tool/` | Icon-font and brand asset generators, device seeding |

Stack: Flutter, Riverpod, go_router, SharedPreferences, flutter_secure_storage,
flutter_local_notifications, fl_chart and Supabase for partner sync.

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

- Verify the Liquid Glass refraction shader, privacy mode and widgets on
  physical devices.
- QR pairing and "last viewed" for partner sharing.
- Full-feature backups (today's backup covers periods, daily logs and cycle
  settings).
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
