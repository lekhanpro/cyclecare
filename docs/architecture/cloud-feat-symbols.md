# cloud/feat-symbols: the last missing symbols

Branch `cloud/feat-symbols`, from `origin/cloud/ios-fixbase` (c7178d9). Flutter 3.41.6.

This is about the Flutter implementation. Contact sheets and `build/shots` pictures are design checks: they show how the
symbols draw, not that a feature works.

## What was drawn

There are 35 new sources in `tool/symbols/svg`, compiled by `tool/symbols/build_symbols.py` into
`lib/core/theme/app_symbols.g.dart`. The set now has 312 symbols. They follow DESIGN.md "Symbols": flat colours from
`palette.py`, no outlines, a pale disc, and the same woman and body as `self_care`, `cramps` and `tender_breasts`. Where it
hurts is shown with `hurt1` to `hurt3`. Objects sit whole inside the disc.

I worked in four rounds, plus a fifth for two symbols. Each round was rendered light and dark with `sheet.py` and judged at
pill size (32 px). In round 2 I redrew mini_pill (its centre read as a © sign), period_products, breastfeeding, nappy (it
read as a bowl), discreet, pain_map and fertility_chart. Round 3 redrew baby_movements and breastfeeding again, and round 4
gave baby_movements a bare bump. Round 5 took the coin out of large_clots and made cycle_varies simpler (see below).

## Where they are used

| Symbol | Used in | Replaces |
|---|---|---|
| `mini_pill` | `BirthControlMethod.progestinPill.symbol` (birth control picker, reminders) | `pill_pack`, shared with the combined pill |
| `height` | Height tile in log numbers and log search (`logFieldSymbol`) | a line icon (`ruler`) |
| `lower_belly_pain` | `painLocation|Lower belly` in `map/body.json`, and so in the pain diary | `cramps` |
| `thigh_pain` | Pain diary place "Thighs" (`painPlaceSymbol`) | nothing |
| `tens_machine` | Relief method "TENS machine" (`reliefSymbol`) | nothing |
| `birth_plan` | Pregnancy home, "Birth preferences" row | `ToneDisc` with a notes line icon |
| `breastfeeding` | Postpartum "Feeding" card heading, and the "Breast or chest milk" pill | `goal_postpartum` / nothing |
| `bottle_feeding` | Postpartum "Formula" pill | nothing |
| `care_other` (existing) | Postpartum "Another way" pill | nothing |
| `large_clots` | Postpartum bleeding "Large clots" pill (`BleedingAmount.symbol`) | nothing |
| `week_baby` | Pregnancy week guide, "Your baby" card | `pregnancy_week` (calendar) |
| `condition_adenomyosis` | Library article "Adenomyosis" | `pelvic_discomfort` |
| `condition_fibroids` | Library article "Fibroids" | `conditions` |
| `period_products` | Library article "Period Products and Toxic Shock Syndrome" | `bleeding` |
| `help_with_chores` | Partner idea "Help with chores" (share toggles, partner view) | home line icon |
| `someone_to_listen` | Partner idea "Someone to listen" | chat line icon |
| `some_space` | Partner idea "Some space" | `peaceful` (dove) |
| `a_message` | Partner category "A message from you", and the note in the partner preview | `journal` |
| `cycle_varies` | First run, "It varies a lot" | `late_period` |

`helpIdeaSymbol` now returns a non-null `String`. `helpIdeaIcon` is gone, along with the line-icon fallback in the partner
`_Word` pill. `tool/symbols/map/app.json` lists the new uses.

These are drawn but not placed yet, because no screen asks for them on this branch: `steps`, `health_connect`,
`quick_words`, `relax_sounds`, `course`, `fact_or_myth`, `patterns`, `compare_cycles`, `widgets`, `discreet`, `pain_map`,
`first_period`, `baby_movements`, `fertility_chart`, `two_week_wait` and `foods_to_avoid`. `baby_kicks` still marks "Your
baby's movements".

## Doubtful

- **baby_movements**: a bare bump in profile with a small foot and kick arcs. At 32 px it can read as just "a belly". It is
  not placed yet.
- **breastfeeding**: close to `goal_postpartum` (the woman holding a baby). The difference is that the baby is held at the
  chest. It is readable, but I can't call it clear.
- **cycle_varies**: three bars of different lengths, each starting with a drop. Abstract, but it reads as "lengths differ".
- **some_space**: a door with a "do not disturb" hanger showing a moon. The moon may read as sleep.
- **first_period**: a drop with sparkles. Nothing in it says "first" except the celebration.
- **"Both" feeding pill**: no picture on purpose, because either drawing would show only half of it. It sits among pills
  that do have pictures.
- **large_clots**: has no size reference. A coin would match the NHS threshold for heavy periods, but the postpartum card
  says "larger than an egg", so a coin there would mislead.

## Shared files touched

- `lib/features/birth_control/domain/birth_control_method.dart`: the symbol getter
- `lib/features/tracking/presentation/log_tiles.dart`: height
- `lib/features/health/domain/pain_entry.dart`: thighs and TENS
- `lib/features/pregnancy/presentation/{pregnancy_home,postpartum_view,week_guide}.dart` and
  `pregnancy/application/postpartum_records_controller.dart`: birth plan, feeding, clots, your baby
- `lib/features/education/domain/library_articles.dart`: 3 symbols
- `lib/features/onboarding/onboarding_pages.dart`: 1 symbol
- `lib/features/partner/{partner_kit,partner_view,partner_share_toggles}.dart`
- `tool/symbols/map/{body,app}.json`, the generated `app_symbols.g.dart` and `log_symbols.g.dart`
- New test: `test/unit/last_symbols_test.dart` (4 tests)

## Checks, exact results

- `python3 tool/symbols/build_symbols.py`: `312 symbols, 429 KB`. `--check` passes.
- `flutter analyze`: 169 issues, the same 169 as the base commit (compared line by line). That includes 3 warnings, all
  unused imports in files this branch does not touch (`splash_screen.dart`, `glass.dart`, `phase_timeline.dart`). No errors.
  The rest are infos.
- `flutter test` (whole suite): `+1959 ~452 -1`. The one failure is
  `test/widget/health_screen_smoke_test.dart: medicines have a way in before there is one` (`Bad state: No element`). It
  fails the same way on the base commit, which gave `+1955 ~452 -1`. The 4 extra passes are the new tests.
- Shots run with `SHOTS=true`: `life_stage`, `partner_redesign`, `health`, `first_run_settings` and `log` all pass. I looked
  at the first-run numbers page, after birth and the partner "Us" page.
