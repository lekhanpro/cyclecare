# Brief for anyone building a feature

CycleCare 3.1: a private, offline period tracker for Android (Flutter 3.41.6, Riverpod, GoRouter) that should feel like the
best iOS trackers. Read `DESIGN.md` ("Nothing is folded", "Symbols", Glass, Motion) and `AGENTS.md` first.

## Product rules
- Works offline with no account and no server. No ads, tracking, paywall, streak pressure, points or guilt.
- Records are private: sections in `privateLogGroups` stay hidden when "Hide private" is on, wherever they appear.
- Estimates only through `estimatePolicyProvider`, always called estimated, with a range. Nothing about cycles, fertility or
  babies after a loss; nothing cyclic in pregnancy. Never contraception advice, a diagnosis, "safe days" or "abnormal".
- Missing is never "none". Existing records stay readable. New keys start with `cc.`, are listed in
  `core/storage/storage_registry.dart`, and are in the full backup and in erase.
- Calendar dates only through `core/utils/calendar_day.dart`; today only through `todayProvider`.
- Health statements need a named source in the code (NHS, WHO, ACOG, NICE or a paper), in our own plain words. Warning
  signs lead to getting help at once. If a fact cannot be sourced, leave it out.
- "They" for a partner or anyone unknown. Copy is short, warm and adult, sentence case, no em dashes, no filler.

## Pieces to use, not copy
`AppSymbol` (277 pictures: `tool/symbols/svg`, contact sheet `tool/symbols/sheet.py`, uses in `tool/symbols/map/app.json`),
`ItemPill`, `ItemDisc`, `PictureCard`, `Rail`, `PaperArt` (lib/widgets/art), `SegmentedTabs`, `SwipePages`, `AppCard`,
`GlassPageScaffold`, `showAppSheet`, `ListRow(showChevron:)` for rows that open a page, `openLog`. `AppTone` for colour.
A new symbol follows DESIGN.md "Symbols"; add its svg, then run `tool/symbols/build_symbols.py`.

## Way of working
- Mostly new files under a feature folder of your own. Other people are changing the existing screens right now: touch
  shared files with one or two lines at most (a route in `core/router/app_router.dart`, a key in the storage registry) and
  list every one in your report.
- Commit often as `lekhanpro <lekhan2007@gmail.com>`, plain messages, no attribution or co-author lines.
- No new packages unless your task says so. No secrets, no live services, no deploys, no merges, no tags, no pull requests.
- Look at your screens: `flutter test --dart-define=SHOTS=true test/shots/...` writes pictures to `build/shots`. Light and
  dark, 390 wide, and 320 wide at 200% text. Fix what is cut off, crowded or plain, and look again.
- Tests for the rules of your feature and one widget test of each screen. `flutter analyze` without errors or warnings, and
  the whole suite once at the end.
- 48 px targets, a screen reader label and state on every control, reduced motion respected, lists lazy, no ticker or timer
  left running.
