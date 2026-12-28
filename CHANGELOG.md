# Changelog

All notable changes to CycleCare are documented here. Format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versioning
follows [Semantic Versioning](https://semver.org/).

## [Unreleased]

## [3.3.1] — 2026-12-28

Release notes: [docs/releases/3.3.1.md](docs/releases/3.3.1.md).

### Fixed
- The assistant sent moods and symptoms about sex although it promised not to. It and partner sharing now use one list,
  `lib/features/tracking/domain/never_shared.dart`.
- Bleeding saved from typed words never asked whether a period had started, and was always saved for today.
- With a secret icon, reminders, the sound player, the opening and lock screens and saved files still said CycleCare.
- "I gave birth" in setup did not open the after-birth tools. The after-birth page and Settings kept saying that
  estimates were paused once periods were back.
- After a loss, Today asked for a period and promised an estimate, and the support page was hard to find.
- Gentle movement was offered in pregnancy. Antenatal ticks and contraction timings carried over to a new pregnancy.
  Pregnancy weight ignored the unit setting.
- The website told people with a forgotten PIN to uninstall.

### Changed
- Packages brought up to date as far as Flutter 3.41 allows. Riverpod 3 and permission_handler 13 wait for a newer
  Flutter or Android SDK.
- Secrets on the phone keep their format: flutter_secure_storage 10 would convert them on the first start, and a phone
  that stops the app during that loses the key to the records (`lib/core/storage/device_secrets.dart`).

### Added
- A light and dark switch in the header of the website.

## [3.3.0] — 2026-12-27

Release notes: [docs/releases/3.3.0.md](docs/releases/3.3.0.md).

### Added
- The partner pages as a rendered room with light by the hour
  (`lib/features/partner/room`), and "Just look around" without a code.

### Fixed
- Opening a partner's code no longer changes the start screen of a person who
  tracks.

## [3.2.0] — 2026-12-27

Release notes: [docs/releases/3.2.0.md](docs/releases/3.2.0.md).

### Security
- Partner updates and snapshot codes no longer carry sexual moods, intimate
  symptoms, ovulation (unless chosen), a late period or an exact time.

### Added
- Together on one phone, offers with steps, ten subjects for partners, About me,
  Sharing safely, and an encrypted space for two (needs a partner server and
  migration 005).

### Fixed
- Care no longer jumps by a line when a feeling is picked.
- The privacy policy names the background playback and wake lock permissions.

## [3.1.0] — 2026-12-26

Release notes: [docs/releases/3.1.0.md](docs/releases/3.1.0.md).

### Added
- Glass panes that bend the page's wallpaper, and a tab bar lens that reads the
  screen live (`liquid_pane.dart`, `liquid_lens.dart`).
- 340 symbols drawn for the app (`tool/symbols`), one for every option in the log.
- Quick words, import from other apps, Relax, courses, fact or myth, patterns,
  compare cycles, your year, period products, heaviness, pain map, first period
  mode, fertility chart, baby's movements, antenatal checks, after-birth log,
  widgets, quick settings tile, shortcuts, discreet icon, Health Connect.
- Symptom strength, several medicines a day, daily stories, symptom outlook.

### Changed
- Log opens over the page instead of being a tab. No folds anywhere.

### Fixed
- Reminders are put back after the phone restarts (R8 removed a type they need).
- 27 findings of the 3.1 review; see docs/architecture/cloud-fix-*.md.

## [3.0.0] — 2026-12-26

Release notes: [docs/releases/3.0.0.md](docs/releases/3.0.0.md).

### Added
- Partner sharing by code: an eight-character code, approval by the owner, and
  a separate partner app with Today, Calendar, Learn and Us. Updates are
  encrypted on the phone before they are sent. Live sharing appears only in
  builds that are configured for a partner server.
- A companion garden: the four clay characters, now animated, live in a garden
  that grows one plant for each recorded day. It can be hidden everywhere.
- Encrypted storage, a full `.cyclecare` backup with optional passphrase,
  preview, merge and undo, and Erase everything.
- After-birth and after-loss modes, scan and IVF dating, warning signs for
  pregnancy and the year after, and a combined trying-to-conceive chart.
- A PDF report, pain history with "what helped", bleeding detail, a
  premenstrual check-in, condition packs, urgent-advice checks and help numbers
  by country.
- Period editing by tapping or dragging days, quick logging with undo,
  autosave, search across everything that can be logged, and period import.
- Reminders for contraception, medicine, tests and late periods, with discreet
  text, quiet hours, Taken and Snooze.

### Changed
- New prediction model with a probability for every day. It allows for periods
  that were not logged, updates while a period is late, and lets a positive
  ovulation test replace the calendar guess.
- Today, Calendar, Log, Insights, first run and Settings redesigned.
- Liquid Glass drawn in a single pass, with automatic quality levels and a
  choice in Settings, and spring motion for every press, switch, sheet and tab.
- Targets Android 16 (API 36).

### Removed
- Google Analytics, Firebase, Google sign-in and 60 other packages. Earlier
  versions contained Google Analytics although the README said they did not.
- Companion levels, experience points, streaks and films.

### Fixed
- Logging a period on its second day no longer creates another period.
- Fingerprint unlock works.
- Dates no longer slip when the clocks change.
- Reminders reach people who never opened the Reminders page, and stop in
  pregnancy.
- Pregnancy text no longer describes blurred vision as normal.

## [2.4.0] — 2026-12-13

Includes the unpublished 2.3.0 preview. Release notes:
[docs/releases/2.4.0.md](docs/releases/2.4.0.md).

### Added
- One professional icon family across the app: Lucide (ISC) compiled into the
  bundled `CycleCareIcons` font with semantic `AppIcons` names, replacing 147
  mixed Material icons and the hand-drawn set. Emoji removed from the
  companion models. A guard test keeps `Icons.*` and emoji out of `lib/`.
- Journal: a searchable timeline of every logged day and period start
  (notes, symptoms, moods, tags; private details only when switched on).
- Self-care: paced breathing (box, 4-7-8, calm; reduced-motion aware) and
  NHS-sourced comfort ideas.
- Contraction timer in pregnancy mode, with last-hour averages, history,
  copy-to-clipboard and care-team guidance (not medical advice).
- Cycle review: twelve months of records plus four non-diagnostic pattern
  checks (irregular, infrequent, prolonged, persistent spotting), paused in
  pregnancy and on hormonal contraception.
- CSV export of daily logs and periods; notes and private observations are
  opt-in per export.
- Water card on Today with one-tap amounts and undo; optional daily goal.
- Settings: Reduce transparency, discreet home-screen widgets, pattern-check
  visibility, water goal, and links to the new screens.
- The "Period started" launcher shortcut now asks for confirmation and records
  today's start; widget, shortcut and notification taps open their screens.
- Liquid Glass engine: a fragment-shader refraction lens (edge lensing,
  dispersion, specular rim) on floating chrome when Impeller supports shader
  filters, falling back to frosted blur; a fluid, stretching selection for the
  tab bar and segmented controls; lit content panes; a drifting backdrop that
  stops under reduced motion. Not yet verified on a physical device.
- Partner sharing rebuilt: guided setup with explicit consent, privacy-first
  per-category defaults, history window, preview of what the partner sees,
  pause and one-tap stop, and a partner Today view with an estimated period
  range and supportive tips. Private fields cannot be shared at all.
- Predictions as honest ranges: recency-weighted estimate with an 80% range
  and confidence, luteal default 13 days that learns from LH tests and BBT
  rises, and a fertile window derived from the ovulation estimate.
- Education library: 45 articles (26 corrected, 19 new) traced to 63 fetched
  sources, with review dates and tappable source cards.
- Customise logging: hide and reorder categories without ever hiding recorded
  data.
- New brand identity: an open-ring mark with a "today" position marker and a
  heart in the counter, generated from one set of geometry constants in
  `tool/brand/`. Ships as launcher icons, favicons, PWA icons and a social
  preview for every platform target.
- 19 real app screenshots (light and dark) captured from a running build and
  used throughout the README.
- Repository essentials: `CONTRIBUTING.md`, `CODE_OF_CONDUCT.md`,
  `SECURITY.md`, issue templates, a pull request template, and Dependabot
  configuration for both pub and GitHub Actions.

### Changed
- Sheets and alerts are real Liquid Glass: the page behind is blurred through
  the pane (`showAppSheet`, `showGlassDialog`); top bars across 18 screens use
  the glass app bar.
- Privacy mode now sets FLAG_SECURE to keep the app out of the app-switcher
  preview (verified through the platform channel in tests; not yet checked on
  a device); Reduce transparency is applied app-wide.
- Today: the dial no longer repeats the cycle day over the ring, the two
  actions share the row, and the reference figures and hormone explorer sit
  on one glass card.
- Cycle-health report rebuilt on the design system.
- Home reorganised around the next-period range; Log, Calendar, Insights and
  the remaining secondary screens moved fully onto the glass components.
  Calendar fertile and ovulation days are drawn as estimates, not facts.

### Fixed
- One-off partner share codes containing "-" were rejected as malformed
  (about 197 of 200 codes in a probe).
- Updated all GitHub Actions to their current major versions
  (`actions/checkout@v7`, `actions/setup-node@v7`, `actions/setup-java@v6`,
  `actions/upload-artifact@v7`, `actions/configure-pages@v6`,
  `actions/upload-pages-artifact@v5`, `actions/deploy-pages@v5`); releases are
  published with the GitHub CLI. Clears the Node 20 deprecation warnings.
- Enabled secret scanning with push protection and Dependabot security updates
  on the repository.

## [2.2.0] — 2026-11-03

Release notes: [docs/releases/2.2.0.md](docs/releases/2.2.0.md).

### Added
- Reversible forecast exclusions with optional reasons, and a retrospective
  accuracy check that replays the estimator on records available at the time.
- Offline cycle-health report with date and symptom selection, preview, copy
  and plain-text sharing; sensitive fields are off by default.
- Pain activity impact, symptom counts across recorded cycles and NHS-linked
  care prompts.
- Temperature measurement context, and LH and cervical observations kept as
  observations.

### Changed
- Reminders use estimated dates with advance notice, contextual permission
  requests, retry, and an approximate fallback when exact alarms are
  restricted.
- Start-only period logging keeps the end date unknown until you record it.
- Structured offline article reader with all 26 articles, bookmarks and
  reading progress preserved.
- Release builds verify signatures and publish checksums.

### Fixed
- Compact and large-text layouts for Home controls and the calendar.

## [2.1.0] — 2026-09-01

### Fixed
- The pet screen's XP and happiness meters rendered empty at every value: the
  fill used `FractionallySizedBox(widthFactor: ...)` with no `heightFactor`
  inside an `Align`, and `DecoratedBox` has no intrinsic size, so the fill
  collapsed to zero height.
- The health screen's pain-diary summary crashed during layout: a `Row` with
  `CrossAxisAlignment.stretch` inside a scrollable view has no bounded height,
  so `stretch` forced infinite constraints. Wrapped in `IntrinsicHeight`.
- Dropped a stale `index` field on a Health section header left behind by an
  automated fix that removed the constructor parameter but not the field.

### Changed
- **Toolchain**: raised the minimum SDK to Dart 3.10 / Flutter 3.38 and moved
  CI to Flutter 3.41.6, so the project resolves and builds on current stable
  Flutter rather than the previously pinned 3.24.5.
- Applied the Flutter 3.27+ Material renames required for the new SDK floor:
  `CardTheme` → `CardThemeData`, `DialogTheme` → `DialogThemeData`,
  `TabBarTheme` → `TabBarThemeData`.
- Raised `google_fonts` to `^8.1` (6.3.0 fails constant evaluation on Dart 3.11).
- Dropped 10 dependencies nothing in the codebase imports: `custom_lint`,
  `riverpod_lint`, `riverpod_generator`, `riverpod_annotation`, `build_runner`
  (no `@riverpod` annotations or generated sources exist in this codebase),
  `table_calendar`, `lottie`, `flutter_svg`, `cached_network_image`,
  `cupertino_icons`.
- Regenerated `GeneratedPluginRegistrant` for the reduced plugin set.

### Documentation
- Rewrote the README with accurate, verified claims: corrected the test count
  (43, not 12), clarified that the AI assistant and cloud sync are not wired to
  a live backend, and removed a partner-dashboard/invite-code claim that had
  already been removed from the app.

## [2.0.1] — 2026-05-14

Full rebuild of the Android app from the original Kotlin codebase to Flutter.

### Added
- Material 3 design system with 8 selectable colour palettes.
- Cycle tracking with a weighted moving-average prediction engine.
- Daily health log: flow, mood, symptoms, BBT, sleep, water, weight.
- Virtual pet companion with XP and achievements.
- Firebase Auth and FCM push notifications.
- Offline-first local storage with optional Supabase cloud sync path.
- Birth control tracker, pregnancy mode, and partner sharing.
- AI chat via a Groq-backed Supabase Edge Function, keeping the API key
  server-side.

## [1.0.3] and earlier — Kotlin era

Native Android (Kotlin) releases prior to the Flutter rebuild. See
[flutter-v1.0.3](https://github.com/lekhanpro/cyclecare/releases/tag/flutter-v1.0.3),
[flutter-v1.0.2](https://github.com/lekhanpro/cyclecare/releases/tag/flutter-v1.0.2),
and [flutter-v1.0.0](https://github.com/lekhanpro/cyclecare/releases/tag/flutter-v1.0.0)
for details.

[Unreleased]: https://github.com/lekhanpro/cyclecare/compare/v2.4.0...HEAD
[2.4.0]: https://github.com/lekhanpro/cyclecare/compare/v2.2.0...v2.4.0
[2.2.0]: https://github.com/lekhanpro/cyclecare/compare/v2.1.0...v2.2.0
[2.1.0]: https://github.com/lekhanpro/cyclecare/compare/v2.0.1...v2.1.0
[2.0.1]: https://github.com/lekhanpro/cyclecare/compare/flutter-v1.0.3...v2.0.1
