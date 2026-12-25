# CycleCare UI/UX direction

Current Flutter implementation status and test boundaries are documented in
[`docs/release-verification.md`](docs/release-verification.md). The browser
handoff below remains the visual contract; its original implementation-status
notes are historical snapshots. In particular, expanded logging and interactive
Home controls now have Flutter implementations, while natural-mesh/film companion
integration was absent from v2.2.0. Native companion work is now in the
[unreleased review build](docs/preview-review.md); its approval and verification
status are recorded separately.

The approved redesign lives in [`redesign/`](redesign/). Migrate the Flutter application to this UI/UX with **all existing elements and the complete redesigned screen inventory**. This includes the Home phase bar and phase/window details, grouped logging, all secondary pages, reminders, and fluid motion.

Home now also requires the interactive cycle circle and linked educational hormone-pattern graph in `redesign/home-precision.js`. Preserve the existing phase bar and every phase/window section alongside them. The graph must remain explicitly illustrative; never imply the app has measured a user's hormones. Keep the pet outside the cycle circle in its separate companion section. Provide visible pet play/pause controls, honor reduced motion by default, and allow an explicit motion preference. Support direct graph scrubbing, hormone focus, phase zoom and chart expansion.


The current companion motion reference is [`redesign/NATURAL_PET_MOTION.md`](redesign/NATURAL_PET_MOTION.md): restrained continuous-image mesh motion, local MP4 action clips and distinct live finger responses. This supersedes the cutout puppet movement in `PET_ANIMATION.md`. Preserve the separate companion section, visible motion controls, reduced-motion defaults and honest links to logging/reminders. The supplementary Rive files are earlier verified studies with a smaller state catalogue, not the current browser renderer.


**Pet appearance:** preserve the approved original soft 3D clay PNG look. Flat SVG redraws and visibly rotating image cutouts are superseded. The browser reference uses `redesign/pet-natural.js` and the local films in `redesign/assets/pets/films/`, retaining original character faces/material through a continuous mesh. Head strokes, holds, ear touches and paw taps must respond differently and interrupt playback. Do not reintroduce the rejected vector appearance or large cutout rotations in new features. Native review work uses `lib/features/pet/pet_companion.dart` and `assets/pets/films/`; see the review document before claiming production verification.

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

# Glass

Rules, in the order they matter.

1. **Glass floats, content is painted.** `GlassSurface` reads what is behind it
   and is only for the tab bar, a save shelf, sheets, toasts and buttons over
   scrolling content. Cards, lists, chips and buttons on the page use
   `AppCard`, `GlassPanel` or `GlassDecoration`, which read nothing.
2. **One accent, for actions.** The accent fills one button per screen and
   marks what is selected. Rose, sage and violet belong to cycle data and are
   never decoration, which is why the wallpaper has none of them.
3. **At rest: at most two refractive surfaces and three that read the backdrop
   per screen.** Never glass inside refractive glass.
4. **Never fade a blur that shares a capture** (flutter#196726), never animate a
   blur's strength, never wrap refractive glass in `Opacity`.
5. **Ink on floating chrome is full ink**, not muted, and accent ink there comes
   from `GlassTokens.chromeAccentInk`. Anything can scroll underneath.

## Tiers

| Tier | Draws | Used |
|---|---|---|
| `refractive` | `liquid_glass_widgets` lens, a veil under the text | Automatic, where the renderer supports shader filters |
| `frosted` | One blur with saturation, a painted rim | The fallback, and Android 9 and older |
| `painted` | A heavier fill, no blur | Automatic, on phones that measured too slow |
| `solid` | Opaque, a hairline | Reduce Transparency, high contrast, or chosen |

`GlassPreferences.tierOf(context)` is the only question a widget asks.
`glassQualityProvider` decides: accessibility first, then
`--dart-define=GLASS=solid|painted|frosted|refractive`, then the person's choice
(`GlassQuality.auto`, `clear`, `frosted`, `solid`, saved as `cc.glass_quality`),
then measurement. In release builds, automatic mode watches raster times and
steps down after two slow windows of 120 frames. The result is kept for 30 days
in `cc.glass_measured`. It never steps up while the app is open.

Only `lib/widgets/refractive_pane.dart` imports the lens package. It is pinned
exactly; read its changelog before moving it.

## Glass checks

Widget tests and shots run without Impeller, so they prove the frosted tier only.
Before calling refraction verified, in a profile build:

- [ ] Emulator (always OpenGL ES): tab bar, a sheet, a round button over content,
      light and dark, nothing missing or upside down.
- [ ] A real phone on Vulkan, Adreno and Mali: the same picture.
- [ ] Ten seconds of scrolling on each tab on a mid-range phone: 90 percent of
      raster times under 9 ms at 60 Hz.
- [ ] Page push, edge swipe, sheet drag, rotation: the rim never lags the shape.
- [ ] Images still load after glass appears (an Adreno 6xx on OpenGL).

If refraction is wrong on any phone, set `kRefractiveByDefault` to false in
`glass_quality.dart`. Everybody starts at frosted and Clear stays a choice.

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
bottom padding. Every scroll view on the five tabs ends with it:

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
on its content once that is at the top. `PopScope` inside it is respected.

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
