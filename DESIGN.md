# CycleCare UI/UX direction

Current Flutter implementation status and test boundaries are documented in
[`docs/release-verification.md`](docs/release-verification.md). The browser
handoff below remains the visual contract; its original implementation-status
notes are historical snapshots. In particular, expanded logging and interactive
Home controls now have Flutter implementations, while natural-mesh/film companion
integration was absent from v2.2.0. Native companion work is now in the
[unreleased review build](docs/preview-review.md); its approval and verification
status are recorded separately. The companion described there has since been
replaced; see **Companion and garden** below.

The approved redesign lives in [`redesign/`](redesign/). Migrate the Flutter application to this UI/UX with **all existing elements and the complete redesigned screen inventory**. This includes the Home phase bar and phase/window details, grouped logging, all secondary pages, reminders, and fluid motion.

Home now also requires the interactive cycle circle and linked educational hormone-pattern graph in `redesign/home-precision.js`. Preserve the existing phase bar and every phase/window section alongside them. The graph must remain explicitly illustrative; never imply the app has measured a user's hormones. Keep the companion outside the cycle circle, in its own card. Honor reduced motion by default, and allow an explicit motion preference. Support direct graph scrubbing, hormone focus, phase zoom and chart expansion.


**Companion:** see [Companion and garden](#companion-and-garden). The films,
the browser reference in `redesign/NATURAL_PET_MOTION.md` and the Rive studies
are history, not a contract.

**Icon family (2026-12-12):** one professional family everywhere — Lucide
(ISC licence, `tool/icons/LUCIDE_LICENSE`) compiled with a few CycleCare
body-specific drawings into the bundled `CycleCareIcons` font. Call sites use
semantic `AppIcons` names only. To add or remap a meaning, edit
`tool/icons/lucide_map.json`, then run `py -3 -I tool/icons/import_lucide.py
<lucide-static>/icons` and `py -3 tool/icons/build_icon_font.py`. Material
`Icons.*` and emoji are forbidden in `lib/` and enforced by
`test/unit/icon_family_guard_test.dart`.

**Glass, motion and components:** see the sections at the end of this file.

**Secondary pages:** pushed pages use `GlassPageScaffold` (clear top bar that
turns to chrome glass under scrolled content, responsive gutter, 720pt reading
width, optional pinned action) and `GlassGroup` inset-grouped lists. Modals use
`showAppSheet` (blurred glass sheet) and `showGlassDialog` (blurred, dimmed
page behind a glass alert); never raw `showDialog`.

Every future feature, screen, dialog, dropdown, state and project addition must retain the same typography, colours, spacing, components, icon family and motion language. Extend this design system instead of creating a new visual style for each addition.

Before implementing UI, read:

1. [`redesign/IMPLEMENTATION_PLAN.md`](redesign/IMPLEMENTATION_PLAN.md) — mandatory visual, motion, accessibility and implementation-order requirements.
2. [`redesign/SCREEN_INVENTORY.md`](redesign/SCREEN_INVENTORY.md) — existing routes, nested pages and required states.
3. [`redesign/logging-catalog.json`](redesign/logging-catalog.json) — all logging fields/options and their implementation status.
4. [`redesign/REDESIGN.md`](redesign/REDESIGN.md) — preview, screenshots, assets and research evidence.

**Implement missing features first at the domain, local storage, validation and migration layers. Then connect them to this same UI/UX.** A planned control in the preview does not mean the Flutter feature is implemented. Preserve existing data and behaviour, make absence/none/unknown distinct, and never silently drop old records during migration.

Keep tracking offline-first, sign-in optional, sharing explicit, estimates honest and private data private. Support reduced motion, text scaling and accessible targets throughout. The current browser prototype and screenshot exports are design artifacts; they are not a completed Flutter migration.

---

# Nothing is folded

The owner's rule from 3.1, and how the leading iOS trackers work.

- No accordions, expansion tiles, dropdowns, popup menus or "Show more" links.
  A guard test bans the widgets.
- Every choice is in sight: a card of `ItemPill`s, wrapped, one card per
  category, in the category's `AppTone`. Three to five short answers use
  `SegmentedTabs`. A long page gets a pinned category rail, not folds.
- Things to browse (stories, articles, phases) run sideways in a `Rail` whose
  last card is cut by the screen edge.
- Something long and separate is its own page, opened by a row with an arrow.
  An arrow means a page or a sheet of its own and nothing else: `ListRow` draws
  one only with `showChevron: true`. A row that picks shows a tick (`selected:`).
- A few answers that matter are `PictureChoice` cards in a `PictureGrid`. A
  number is a `ValueWheel` on the page; until somebody turns it, it is faint and
  counts as not answered.
- Log opens over the current screen from the round button beside the tab bar and
  closes back to the same place. It is not a tab. Open it with `openLog`.
- Another task that rises over a page uses `risingScreenPage`: the page behind
  steps back, and a pull on the header or on a list at its top closes it.
- Tones group; they do not state facts, and the accent stays the colour of
  actions.

# Symbols

`AppSymbol` draws what a person records; `AppIcons` is the interface.

- A symbol shows the thing itself: where on the body it hurts, what the face is
  doing, the object. If somebody who cannot see the word would guess something
  else, it is redrawn. No two meanings share one.
- Flat shapes in natural colours, no outlines, on a pale disc. This is how every
  leading tracker draws them; thick outlines in one tint read as diagrams.
- People look like people: skin, hair, clothes, one woman and one body throughout.
  Bodies run off the disc like a portrait. Objects and faces fit inside it whole.
- Where it hurts is three soft red circles (`hurt1`, `hurt2`, `hurt3`).
- A thing with an amount (flow, energy) shows the amount.
- `ListRow`, `SwitchRow`, `PictureChoice`, `PictureCard`, `ItemPill` and
  `ItemDisc` take `symbol:`. A line icon in a list has a round disc as well.
- Nothing covers a symbol: the tick sits on the pill's corner.
- Colours come from `tool/symbols/palette.py`, sources are `tool/symbols/svg`. Look
  with `tool/symbols/sheet.py`, then run `tool/symbols/build_symbols.py`.

# Glass

Rules, in the order they matter.

1. **Glass floats, content is painted.** `GlassSurface` reads what is behind it
   and is only for the tab bar, a save shelf, sheets, toasts and buttons over
   scrolling content. Cards, lists, chips and buttons on the page use
   `AppCard`, `GlassPanel` or `GlassDecoration`, which read nothing.
2. **One accent, for actions.** The accent fills one button per screen and
   marks what is selected. Rose, sage and violet belong to cycle data and are
   never decoration, which is why the wallpaper has none of them.
3. **One surface that reads the backdrop per screen, two while something is
   opening.** Never glass inside refractive glass.
4. **Never fade a blur that shares a capture** (flutter#196726) and never animate
   a blur's strength.
5. **Ink on floating chrome is full ink**, not muted, and accent ink there comes
   from `GlassTokens.chromeAccentInk`. Anything can scroll underneath.

## Tiers

| Tier | Draws | Used |
|---|---|---|
| `refractive` | The lens: frost, a bend at the edge and a lit rim in one pass | Automatic, where the renderer supports shader filters |
| `frosted` | The same frost behind a painted rim. An ordinary blur without shader filters | By choice, and Android 9 and older |
| `painted` | A heavier fill. Reads nothing | Automatic, on phones that measured too slow. The "Simple" choice |
| `solid` | Opaque, a hairline | Reduce Transparency and high contrast |

`GlassPreferences.tierOf(context)` is the only question a widget asks.
`glassQualityProvider` decides: accessibility first, then
`--dart-define=GLASS=solid|painted|frosted|refractive`, then the choice in
Settings > Appearance (`cc.glass_quality`), then measurement. Outside debug
builds, automatic mode watches raster times and goes to painted after two slow
windows of 60 frames, or one very slow one. The result is kept for 30 days in
`cc.glass_measured`. It never steps up while the app is open.

The lens is `shaders/glass_lens.frag`, run by `lib/widgets/refractive_pane.dart`.

## What glass may cost

A render pass is the unit that matters on a phone. Budget: six per frame while
a page scrolls, three on the painted tier.

- A read of the backdrop is about three passes with the lens and six or more
  with a blur. Only `GlassBackdrop` and the alert may do it, and a test
  (`glass_cost_guard_test.dart`) says so.
- A first-visit tip and the tour have a strip of their own under the page. They
  never lie over it.
- The selection of a tab bar or segmented control is `LiquidTrack`: a painted
  pill at rest, a second lens (`shaders/liquid_lens.frag`) only while it is held
  or travelling.
- The knob of a switch or slider is a painted capsule at rest. Its lens
  (`knob_lens.dart`) is in the tree only while it is up.
- Shadows of cards, chips and buttons are painted once into a small image and
  stretched (`soft_shadow.dart`). So is the wallpaper. Never put a `MaskFilter`
  or a clip in something a page repeats.
- A pane's face is one gradient fill and one rim stroke.
- No `ShaderMask`, `ColorFiltered`, `ImageFiltered` or `saveLayer` in `lib/`.
- The three other tabs are built ahead in quiet moments (`TabGate`).

Measure with `tool/dev/frame_timeline.dart` on a profile build.

## Glass checks

Widget tests and shots run without Impeller, so they show the blurred fallback.
`flutter test --enable-impeller` draws the real lens on a computer with Vulkan;
`test/shots/knob_shots_test.dart` is made for it.
The lens has been checked on an emulator, which always uses OpenGL ES: the right
way up, on its pane, in both appearances. Still to do on real phones:

- [ ] Vulkan, on Adreno and on Mali: the same picture.
- [ ] Ten seconds of scrolling on each tab on a mid-range phone: 90 percent of
      raster times under 9 ms at 60 Hz.
- [ ] Page push, edge swipe, sheet drag, rotation: the rim never lags the shape.

If the lens is wrong on any phone, set `kRefractiveByDefault` to false in
`glass_quality.dart`. Everybody starts at frosted, which uses the same shader, so
also return early from `LensProgram.ensureLoaded` if the frost is wrong too.

# Motion

Anything a finger starts, holds or can interrupt runs on a spring from
`AppSprings`. Curves are for colour, opacity and entrances nobody is touching.

- A control answers the touch, not the recognised tap, and lets go if a scroll
  takes over.
- Growth is in points: buttons +8, round buttons +6, chips +4, cards and rows -4.
- Interrupting keeps the speed. Never restart an animation from rest.
- Movement is a transform on a layer. It must not rebuild or lay out a screen;
  `test/widget/kit_motion_test.dart` counts builds, paints and layers.
- Haptics confirm a change, never a touch. `Haptics.scrub()` for each step of a
  drag; it limits itself.
- Under reduced motion nothing travels, scales or shimmers. State still changes.

# Page layout under the tab bar

The shell extends pages under the floating tab bar and passes its height down as
bottom padding. Every scroll view on the four tabs ends with it:

```dart
ListView(
  padding: EdgeInsets.fromLTRB(
    gutter, AppSpacing.md, gutter,
    AppSpacing.xxl + MediaQuery.paddingOf(context).bottom,
  ),
  children: sections,
)
```

A `ListView` or `GridView` nested in that page needs `padding: EdgeInsets.zero`.
Left out, Flutter gives it the page's bottom padding and it grows by the height
of the tab bar.

A docked bar goes in the page's own `bottomNavigationBar` inside a `SafeArea`,
with `extendBody: true`; the padding above then counts both.

# Components

Import `widgets/widgets.dart`. Every one has its semantics, a 48 point target,
200% text at 320 points, dark mode and reduced motion built in.

**SpringPressable** makes any surface a control. `Pressable` is the older name
for it with a `scale`.

```dart
SpringPressable(
  onTap: openEntry,
  semanticLabel: 'Open entry',
  growth: -4, // a card sinks
  borderRadius: BorderRadius.circular(AppRadii.card),
  child: entryCard,
)
```

**GlassButton**, `GlassIconButton`, `GlassFab`. One `primary` per screen.
`destructive` only inside a confirmation. A busy button draws in to a circle and
keeps its place.

```dart
GlassButton(
  label: 'Save',
  icon: AppIcons.check,
  expand: true,
  state: saving
      ? GlassButtonState.loading
      : saved ? GlassButtonState.success : GlassButtonState.idle,
  onPressed: dirty ? save : null,
)
GlassButton(label: 'Edit', kind: GlassButtonKind.tonal, onPressed: edit)
GlassIconButton(icon: AppIcons.search, semanticLabel: 'Search', onTap: search)
GlassFab(icon: AppIcons.plus, label: 'Log', semanticLabel: 'Log today',
    extended: atTop, onPressed: log)
```

**DragSwitch** (`AppToggle`) and **SwitchRow**.

```dart
SwitchRow(
  title: 'Period reminder',
  description: 'Two days before the estimate',
  value: on,
  onChanged: setOn, // null disables it
)
```

**DragSegmented** (`SegmentedTabs`), two to four short options.

```dart
DragSegmented<Range>(
  semanticLabel: 'Range',
  segments: const [
    SegmentOption(value: Range.month, label: 'Month'),
    SegmentOption(value: Range.year, label: 'Year'),
  ],
  value: range,
  onChanged: setRange,
)
```

**GlassSlider** and **NumberStepper**. A null stepper value reads "Not set".

```dart
GlassSlider(
  value: pain, max: 10, divisions: 10,
  semanticLabel: 'Pain', semanticValue: (v) => '${v.round()} of 10',
  onChanged: setPain,
)
NumberStepper(
  value: glasses, max: 20, initial: 1,
  semanticLabel: 'Glasses of water',
  onChanged: (v) => setGlasses(v.toInt()),
)
```

**ChoiceChipGroup**, `ChoiceTile`, `LevelIcon`. `level` fills the icon from the
bottom. Tapping the selected option clears it: not logged is not "none".

```dart
ChoiceChipGroup<Flow>(
  columns: 4, single: true,
  semanticLabel: 'Flow',
  choices: const [
    Choice(Flow.light, 'Light', icon: AppIcons.flow, level: .35),
    Choice(Flow.heavy, 'Heavy', icon: AppIcons.flow, level: 1),
  ],
  selected: {if (flow != null) flow},
  onChanged: (next) => setFlow(next.firstOrNull),
)
```

**SectionHeader**, **StatTile**, **InlineBanner**, **EmptyState**.

```dart
const SectionHeader(title: 'Your cycle', actionLabel: 'See all', onAction: open),
const StatGrid(columns: 3, children: [ // fewer across as text grows
  StatTile(label: 'Average cycle', value: '28', unit: 'days'),
  StatTile(label: 'Variation', value: 'Not enough yet'),
]),
const InlineBanner(title: 'Estimated', message: 'Two more cycles narrow this.'),
EmptyState(title: 'Nothing here yet', message: 'Log a day to start.',
    actionLabel: 'Log today', onAction: log),
```

**ProgressRing** and **RangeBar**. An estimate is a range, never a point.
Positions are 0 to 1; the caller does the dates.

```dart
ProgressRing(value: 5 / 8, semanticLabel: '5 of 8 glasses', child: Text('5/8'))
RangeBar(
  start: .45, end: .75, likely: .6, marker: today,
  startLabel: 'Dec 14', endLabel: 'Dec 18',
  semanticLabel: 'Estimated between December 14 and 18',
)
```

**Sheets.** `showAppSheet` for most. The sheet follows a finger on its title, or
on its content once that is at the top. `PopScope` inside it is respected. Long
content has two stops, tall and half the screen, where the page behind stays
bright; `startsHalf: true` opens it there. With a pinned `action` it has one.

```dart
showAppSheet<void>(
  context: context,
  title: 'Edit period',
  action: GlassButton(label: 'Save', expand: true, onPressed: save),
  child: form,
)
```

**Undo instead of asking.** Six seconds, longer with a screen reader. Keep
`confirmAction` for what cannot be undone.

```dart
await deleteEntry(entry);
if (context.mounted) {
  showUndoToast(context, message: 'Entry deleted', onUndo: () => restore(entry));
}
```

**SkeletonShimmer** shares one sweep across a page of blocks.

```dart
const SkeletonShimmer(
  child: Column(children: [ShimmerBlock(width: 180), ShimmerBlock(height: 83)]),
)
```

**PaperArt** draws a small cut-paper scene in a tone: `ArtScene.teaCup`,
`moonHills`, `childsPose` and others, in `lib/widgets/art/`. It fills its box,
stands on the bottom edge and is silent to a screen reader. `PictureShelf` is a
heading with "See all" over a rail of cards, `PictureGrid` a few cards side by
side, and `PictureHeader` the picture at the top of a page.

```dart
PictureShelf(
  title: 'Comfort now',
  onSeeAll: openAll,
  itemCount: ideas.length,
  itemBuilder: (context, i) => PictureCard(
    title: ideas[i].title,
    tone: AppTone.honey,
    picture: const PaperArt(ArtScene.teaCup, tone: AppTone.honey),
    width: PictureShelf.width,
    height: PictureShelf.height,
    onTap: open,
  ),
)
```

# Companion and garden

The Care tab. The companion keeps a garden, and the garden is the person's
records: each recorded day grows one plant in this cycle's bed.

**The art is fixed.** Luna, Miso, Maple and Pip are the approved soft clay
characters. `lib/features/pet/rig` moves the original artwork: it is cut into
layers, bent as one mesh and driven by springs. Do not redraw them, replace them
with realistic or furry versions, or show film clips. The originals are in
`tool/pets/original`; the app ships the rigs, a small still of each, and the
garden art (`assets/pets`).

**What it may never do**

- No XP, level, streak, hunger, countdown, total or empty place on a shelf.
- No sad or needy state, no "missed", no request to come back, no notification.
- No reward that is announced before it is found. Touch gives delight, not goods.
- Nothing about a person without a record behind it, and always with the count.
- Everything visible is worked out from `CompanionRecord`. Private fields are not
  in it, so they cannot show. Never pass a `DailyLog` further into this feature.
- No phase, period or cycle word in pregnancy, after a birth or after a loss.
  After a loss: no cheer, no finds, no suggestions.

**Three ways to have it.** Show, Quiet (Care only, no notes) and Hide. Hidden
means no character, garden or pet word outside its own settings. A screen that
draws a companion asks `CompanionState.visibility` first.

**Motion.** `PetActor` owns the only ticker. Anything else that moves in a scene
listens to `PetController.frame`. It stops when still, covered, on another tab,
in the background or scrolled away. Still scenery is a `BakedScenery`: painted
once, kept as one image. Reduced motion and Pause stop everything that moves by
itself; a touch still changes the face, at once. The pause button stays on the
scene.

```dart
final pet = PetController(); // Dispose it with the widget.
PetActor(
  type: state.type,
  controller: pet,
  width: 220,
  still: companionHoldsStill(context, state.motion),
  semanticLabel: '${state.name}, resting in the garden.',
)
pet.answerRecord(gentle: day.gentle); // A hop, or a lean on a hard day.
```

**The scene** is a page from a picture book: sky by the hour, two hills, a path,
light from the upper left, shapes shaded with `clay()`. The estimated phase tints
it by 10 to 14 percent and is always written out as well. Words on the sky use
`ScenePalette.ink`; everything else sits on a surface.

**Serif.** Fraunces is used here and only here: the companion's name, its notes,
bed titles and the breathing words.
