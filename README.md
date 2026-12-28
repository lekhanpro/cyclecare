<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/readme/hero-dark.webp">
  <img src=".github/readme/hero-light.webp" width="100%" alt="CycleCare. The period tracker that minds its own business. Encrypted on your phone. No account, no ads, nothing to buy.">
</picture>

<br><br>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/readme/badges-dark.svg">
  <img src=".github/readme/badges-light.svg" alt="Version 3.3.1, Android 7.0 or later, Flutter 3.41.6, 2,875 tests passed, MIT license">
</picture>

[**Website**](https://cyclecare.lekhanhr.online) &nbsp;·&nbsp;
[**Get the app**](#get-the-app) &nbsp;·&nbsp;
[**Features**](#what-it-does) &nbsp;·&nbsp;
[**Privacy**](#what-stays-private) &nbsp;·&nbsp;
[**Build it**](#build-it-yourself) &nbsp;·&nbsp;
[**Changelog**](CHANGELOG.md)

</div>

CycleCare is a period, fertility and wellbeing tracker for Android. It works without internet and without an account,
keeps every record encrypted on the phone, and is honest about what it cannot know: the next period is a range of
dates, never a promise.

- **It says "about".** Estimates come with a range that gets wider when your cycles vary, and stops when a date would make no sense.
- **It fits your life.** First periods, everyday cycles, trying for a baby, pregnancy, after a birth or a loss, perimenopause.
- **It leaves you alone.** No streaks, no levels, no nagging. The garden never wilts.
- **It asks before it shares.** A partner sees only what you switch on, and is never told that a period is late.

> [!IMPORTANT]
> CycleCare is for tracking and education. It is not birth control, does not confirm ovulation and does not diagnose
> anything. Talk to a clinician about anything that worries you.

## What it does

### Every day

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/readme/everyday-dark.webp">
  <img src=".github/readme/everyday-light.webp" width="100%" alt="Four screens: Today with the cycle ring, the log with picture answers, a sentence turned into a log, and the calendar">
</picture>

- **Today** answers one question first: where you are, and what is next.
- **Log** has 12 kinds of record and 214 answers, each with its own picture. It saves by itself, with undo.
- **Say it in your own words.** "Bad cramps, sad, slept 6 hours" becomes a log to check, read on the phone.
- **Calendar** keeps recorded days solid and estimated days dotted. Tap or draw across days to put a period right.

### Insights and health

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/readme/insights-dark.webp">
  <img src=".github/readme/insights-light.webp" width="100%" alt="Four screens: Insights with a finding in words, links between symptoms, a report for an appointment, and a pain map of the body">
</picture>

- **One finding in plain words** comes first, then cycle lengths, symptom timing, temperature and patterns.
- **How close estimates came:** the app checks itself against your own past cycles.
- **A report for your appointment,** as a PDF or text. You choose what goes in.
- **Pain map, medicines, period products with a timer, contraception and Health Connect.**
- **Bring your history** from Clue, Flo, Apple Health, Samsung Health or a CSV file. You see it before it is added, and can undo it.

### Every stage of life

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/readme/stages-dark.webp">
  <img src=".github/readme/stages-light.webp" width="100%" alt="Four screens: trying to conceive, week 24 of a pregnancy, after a birth, and perimenopause">
</picture>

- **Trying for a baby:** fertile days, ovulation tests, a fertility chart, and calm help while you wait.
- **Pregnancy:** a week guide, visits, movements, a contraction timer and warning signs one tap away.
- **After a birth or a loss** the app changes at once. After a loss, everything about a baby is gone.
- **Perimenopause and first periods** have their own pages and words.

### Care

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/readme/care-dark.webp">
  <img src=".github/readme/care-light.webp" width="100%" alt="Four screens: the garden, relaxing sounds, a breathing exercise with Luna the rabbit, and an article">
</picture>

- **Seven sounds to mix,** with a sleep timer, that play with the screen off.
- **Breathing, six short courses, and 48 articles** that all name their sources.
- **Luna, Miso, Maple and Pip** look after a garden that grows a plant for each day you record. Or hide them.

### For two

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/readme/two-dark.webp">
  <img src=".github/readme/two-light.webp" width="100%" alt="Four screens: choosing what to share, the partner's room with a window over a lake, Together, and a question card">
</picture>

- **You choose each thing.** Notes, sex, tests, weight and medicines have no switch, so they cannot be shared.
- **A one-off code** shows a partner today's chosen facts for 7 days. No server needed.
- **Your partner gets their own app:** a small 3D room whose light follows the clock, with practical ways to help.
- **Together** holds cards, games and quiet things to do on one phone.

### Your phone, your look

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/readme/yours-dark.webp">
  <img src=".github/readme/yours-light.webp" width="100%" alt="The Today screen in five of the eight colours: rose, lavender, ocean, mint and peach">
</picture>

- **Liquid glass** that bends what is behind it, in eight colours, light and dark. Simpler glass for older phones.
- **Six widgets,** a quick settings tile, and reminders with Done and Snooze.
- **App lock** with a PIN or fingerprint, and a secret icon: Calendar, Notes, Weather or Moon.
- **Large text, reduced motion and reduced transparency** follow your phone's settings.

## How it works out a date

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/readme/range-dark.webp">
  <img src=".github/readme/range-light.webp" width="100%" alt="Next period for three made-up people. Cycles that hardly vary: 4 days wide. Vary a bit: 6 days. Vary a lot: 13 days.">
</picture>

Every coming day gets a chance. The range is the shortest run of days that should hold four in five period starts.
Your own cycles teach it, it allows for a period you forgot to log, and each day that passes is ruled out, so an
estimate is never in the past. Ovulation tests and temperature count for more than the calendar.

On computer-made people the average error is 3.49 days, against 4.10 in version 2.4. It is slightly worse than 2.4 for
people whose cycle length keeps drifting. These are simulations, not a claim about real accuracy. See the
[method and all results](docs/prediction-evaluation.md).

## What stays private

| | Where it lives |
| --- | --- |
| **Periods, logs, notes, settings** | On your phone, encrypted with AES-256-GCM. The key is held by Android's secure storage. |
| **Backup** | One file you save yourself. With a passphrase, nobody can open it without that passphrase. Android's cloud backup is off. |
| **PIN** | Kept only as a salted Argon2id hash. |
| **One-off partner code** | Holds only what you chose. It is not encrypted, so send it like a postcard: to one person. |
| **Live partner updates** | Encrypted on your phone before they are sent. The server cannot read them. |
| **AI assistant** | Off until you add your own key. Your questions go to that provider. If you also switch on sharing records, so do recent estimates, flow, most moods and symptoms, pain and sleep. Anything about sex, contraception, tests or notes stays on the phone. |
| **Widgets and planned reminders** | The words they show are stored readable on the phone. Discreet mode removes cycle details. |

There are no accounts, no ads and no analytics. Versions before 3.0 contained Google Analytics, although this README
said they did not. Found a hole? [SECURITY.md](SECURITY.md) says how to report it.

## Get the app

1. Download `cyclecare-v3.3.1.apk` from the [latest release](https://github.com/lekhanpro/cyclecare/releases/latest).
2. If you like, check it with `sha256sum -c SHA256SUMS.txt`.
3. Open the file and allow the install when Android asks. It needs Android 7.0 or later.

It is signed with the CycleCare key and updates 2.4.0 and earlier in place. If you used "CycleCare Preview", it installs
beside it: move your records with a backup.

**On an iPhone** it is a web app that you add to the home screen: [how to get it](https://cyclecare.lekhanhr.online/iphone/). It is
not in the App Store. [What is different](docs/web-app.md) and [how it keeps records](docs/web-storage.md).

**Where 3.3.1 stands**

| | |
| --- | --- |
| Ready | Everything above on one phone, tested by 2,875 automated tests and on an Android 16 emulator |
| Needs a server | Live updates between two phones. Built and tested, and hidden until a [partner server](docs/partner/connection-setup.md) is set up |
| Not done yet | A run on a real phone, a clinician reading the health texts, and an outside review of the partner encryption |

## Build it yourself

You need Flutter 3.41.6, Java 17 and the Android SDK.

```sh
git clone https://github.com/lekhanpro/cyclecare.git
cd cyclecare
flutter pub get --enforce-lockfile
flutter run -P cyclecareRun=true   # the app's icons are aliases, which Flutter cannot start by itself
```

No `.env` file and no backend account are needed. Never commit signing keys or service credentials.

<details>
<summary><b>Tests and checks</b></summary>

<br>

```sh
flutter analyze lib test --no-pub --no-fatal-infos --no-fatal-warnings
flutter test --no-pub
flutter test --no-pub --dart-define=SHOTS=true test/shots/release_screens_shots_test.dart   # draws the screens
npm ci --prefix test/backend/partner-db && node test/backend/partner-db/validate.mjs        # partner database rules
```

Screens are written to `build/shots/`. Picture tests are skipped in an ordinary run.

</details>

<details>
<summary><b>Making a release</b></summary>

<br>

Push a tag `vX.Y.Z` that matches `pubspec.yaml`. [Build & Release](.github/workflows/build-release.yml) tests the code,
builds a signed APK and app bundle, checks the signature and prepares a draft release with checksums. The notes come from
`docs/releases/X.Y.Z.md`. Try the files, then press Publish.

</details>

## How it is built

```mermaid
flowchart LR
  UI["Screens"] --> STATE["Controllers<br/>Riverpod"]
  STATE --> RULES["Rules<br/>estimates, patterns, safety"]
  STATE --> STORE["Encrypted store<br/>on the phone"]
  STORE --> KEY["Key in Android's<br/>secure storage"]
  STATE -. only if chosen .-> PARTNER["Partner server"]
  STATE -. only if chosen .-> AI["Your AI provider"]
  STATE --> NATIVE["Kotlin<br/>widgets, sounds, Health Connect"]
```

| Path | What is in it |
| --- | --- |
| `lib/features/` | One folder for each feature, such as `tracking`, `partner`, `pregnancy` and `together` |
| `lib/core/` | Storage, routes, theme, reminders and links to Android |
| `lib/widgets/` | Glass, buttons, sheets and the tab bar |
| `android/app/src/main/kotlin/` | Widgets, the sound engine, the secret icon and Health Connect |
| `supabase/migrations/` | The partner server: tables, access rules and clean-up |
| `docs/site/` | Source of the [website](https://cyclecare.lekhanhr.online) |
| `test/` | 271 test files, from single rules to whole journeys |

> [!WARNING]
> Do not move `flutter_secure_storage` to version 11, or let version 10 convert old keys. Either can lock people out of
> their own records. [device_secrets.dart](lib/core/storage/device_secrets.dart) explains why, and a test guards it.

<details>
<summary><b>More to read</b></summary>

<br>

| | |
| --- | --- |
| [DESIGN.md](DESIGN.md) | The glass design system, type, icons and motion |
| [Prediction evaluation](docs/prediction-evaluation.md) | How estimates are made and measured |
| [Article sources](docs/research/article-sources.md) | What the articles are based on |
| [Partner setup](docs/partner/connection-setup.md) | Running the partner server |
| [Release notes](docs/releases) | Every published version |
| [Third-party notices](THIRD_PARTY_NOTICES.md) | Other people's work in the app and on the website |

</details>

## What is next

- A run on real phones: glass, reminders, fingerprint and battery.
- A clinician reading the health texts, and an outside review of the encryption.
- A closed test on Google Play.
- Later: more languages and a Wear OS tile.

Ideas and bug reports are welcome in [issues](https://github.com/lekhanpro/cyclecare/issues). Please read
[CONTRIBUTING.md](CONTRIBUTING.md) before a pull request. This project follows a [code of conduct](CODE_OF_CONDUCT.md).

<div align="center">
<br>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/readme/end-dark.webp">
  <img src=".github/readme/end-light.webp" width="100%" alt="A garden of pink flowers under a glass dome">
</picture>

**Know your cycle. Keep it yours.**

[MIT license](LICENSE) &nbsp;·&nbsp; Icons from [Lucide](https://lucide.dev) &nbsp;·&nbsp; Fonts under the SIL Open Font License &nbsp;·&nbsp; Screenshots show made-up people

</div>
