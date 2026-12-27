# 3.2 "Together": brief for the four builders

Read first: `builder-brief.md`, `DESIGN.md`, and in `~/.cache/repo-upgrade-tools/cyclecare/`:
`partner-apps.md`, `partner-evidence.md`, `partner-protocol.md`, `partner-safety.md`.
Where they disagree, **safety wins**, then this file.

## Decisions
1. One phone first. Everything in part A works offline with no server, no code and no link, for
   the tracking person and for a partner. Released builds have no partner server: whatever needs
   two phones is absent there, not greyed out and not promised.
2. No streaks, scores, points, counts of use, "days connected", read receipts, last seen, "waiting
   for", "has answered", clock times about the other person, chat, notes, photos, location, sexual
   prompts, nudges to the other phone, or anything picked by cycle phase.
3. Never on any card: sex, bodies, weight, babies, children, family plans, fertility, money, exes,
   past hurt, "who loves more", husband/wife/boyfriend/girlfriend/he/she, periods or hormones as a
   reason for a feeling. "They" and the typed name. No claim that any of it improves a relationship.
4. Bonding never reads the tracker, and the tracker, reports, widgets, search in logs and assistant
   never read bonding. Bonding content never changes because of the owner's stage or records, since
   a sudden change on the partner's phone would reveal it. Because of rule 3 every card is fit for
   every stage, including after a loss.
5. First period mode, or a recorded birth year under 18: no partner page, no codes, no Together.
   Turning first period mode on holds existing sharing.
6. Skip is always as easy as Next. "Finish" always in sight. No "Are you sure?" on leaving.
7. Copy is ours, plain and short. Never a rival's wording. Every option has its own picture
   (`AppSymbol`; if one is missing, draw it in `tool/symbols/svg` in the same flat style with the
   palette, and rebuild; look at it with `sheet.py`). Nothing folded. Glass as everywhere.

## Parts and who owns which files
- **A, together on one phone.** `lib/features/together/**` and its tests, routes `/together` and
  below, `cc.us.v1` in the storage registry (`StorageKind.backup`, label "Together").
  Exposes `TogetherSection({required String name})`, a column that both Us and Home can hold.
- **B, privacy.** `partner/domain/**`, `partner_calendar.dart`, `partner_policy.dart`,
  `partner_reminder.dart`, `partner_choose_screen.dart`, `partner_share_toggles.dart`,
  `partner_join_screen.dart`, new `partner/safety/**`. Fixes L1 to L9 with a test for each.
- **C, two phones.** `partner/data/**`, `partner_live_controller.dart`, new `partner/space/**`,
  migration 005, `test/backend`, fake server, Supabase docs. Space version 1 carries answers,
  skips, plans, marks, requests, replies and take-backs only: no notes, no mood, no taps.
  Never exposes to the interface that the other person has answered while mine is missing, nor when.
  Exposes `SpaceSection({required String linkId, required String name})`, empty when not possible.
- **D, the dashboard.** `partner_shell.dart`, `partner_view.dart`, `partner_hub_screen.dart`,
  `partner_kit.dart`, the partner reading list, entry points in Home and Care, the partner shots.
  Until A and C land it codes against the two widget names above with local stand-ins that the
  merge removes.
If you need a change in somebody else's file, make the smallest one and list it in your report.

## Working rules
Own worktree and branch only. flutter/dart only through `~/.cache/repo-upgrade-tools/cyclecare/run.sh`
after `source ~/.cache/repo-upgrade-tools/env.sh` (two at a time; run only the tests you touch, never
the full suite, no gradle, no emulator). Laptop memory is short. No push, no pull request, no live
service. Commits by `lekhan <lekhan2007@gmail.com>`, plain messages, no co-author or tool lines.
Commit as you go. Render your screens (test/shots pattern, `--dart-define=SHOTS=true`), look at the
pictures in light, dark, 320 px and large text, and fix what is ugly. The companions' art and motion
stay as they are. Report: what works, what does not, files touched outside your part, tests run.

## The dashboard design must cover (added 27 December)
Content that is written and waiting on `cc/t-dash` (read it in `../t-dash/lib/features/partner/domain/`):
12 offers with a question to say aloud, four steps and one line for taking a no (`partner_offers.dart`);
ten topics of 4 or 5 cards, always all listed in the same order (`partner_topics.dart`); "About me", up to ten
short lines the tracking person typed (`partner_about.dart`), which a partner can also fill in on their own
phone by asking. New paper scenes: `twoCups`, `sofa`, `laundry`. The design must fit the real text lengths.
Every one of these needs a drawn or fully specified state:
- a first visit without a code: today the join screen has no way past it, and Together must be reachable there;
- one identical look for paused, held, stopped, expired and offline;
- "No estimate right now"; a one-off snapshot only; nothing chosen under "What helps me"; no "About me";
- help lines (from the app's list by country) in sight from every topic card, urgent wording for pain and bleeding;
- the partner's own notes for "About me";
- the way in for the tracking person from the partner hub, Home and Care, without connecting.

## Realism (owner's words, 27 December: "the animations and the ui can be made even better and realistic")
The flat cut-paper objects next to the soft, lit, three-dimensional companions look like two different apps.
The room, the window, the things on the sill and every hero picture of the partner pages and Together become
one set of real 3D objects, modelled by us, rendered with real light and materials, shipped as layered images,
and moved by code: steam, flame, light that travels with the hour, cloth, glass that bends, weight and springs.
Cute and cosy, never uncanny: no realistic people, faces or hands. The companions stay exactly as they are and
set the style. Small symbols in lists stay flat. Art and motion files: `~/.cache/repo-upgrade-tools/cyclecare/real/`.

## The look is chosen (27 December, afternoon)
**Real materials miniature**: `~/.cache/repo-upgrade-tools/cyclecare/real/miniature/look/t6_day.png` and `t6_night.png`
(knitted wool, glazed mugs, oiled wood, linen, brass, a lake outside, the companion on the sill). Every hero picture of
the partner pages, Together and the website is made from this set. `dash/final/SPEC.md` gives layout, states and words;
where its pictures are flat, the miniature replaces them. The critic's list is in the journal of that design round:
objects re-lit for day, golden hour, dusk and night; a deep sill with things in front of each other.

Shared contract, so that art and app are built at the same time. Art lands in `real/final/` with `manifest.json`:
`{"rooms": {id: {"size":[w,h], "layers":[{"name","file","z","parallax"}], "light":["day","golden","dusk","night"]}},
"objects": {id: {"size","anchor":[x,y] on its foot,"shadow","files":{light: file}, "offer"|"use"}}}`, WebP, at most 6 MB.
The app must run with any entry missing (it falls back to the paper art), so neither waits for the other.

## Website: owner's decision, 27 December, late afternoon
"The website theme should not be the partner sharing theme, it should be everything about the complete app, and the app theme."
The room stays in the app's partner pages only. The website shows the whole app in the app's own look.
