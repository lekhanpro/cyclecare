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
