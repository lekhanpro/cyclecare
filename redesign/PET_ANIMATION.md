# CycleCare companions — articulated, useful motion

**Superseded motion study.** The current November 1 revision is [NATURAL_PET_MOTION.md](NATURAL_PET_MOTION.md): continuous original-image meshes, 36 local MP4 clips and distinct live finger responses. The cutout puppets described below are retained for history and are no longer the visible companion motion on the pet page. The current source PNGs remain unchanged.

Updated November 1, 2026. This is a design prototype and animation handoff, not a completed Flutter feature.


## Current pet appearance — preserve the original clay artwork

The approved appearance is the original soft 3D clay PNG collection: the same faces, proportions, material grain, shading and scarf palettes. **The flatter vector redraw is rejected as the product appearance.** Do not substitute it during implementation.

The current browser loads `assets/pets/textured-rigs/rig-manifest.json`. Resting pose shows the untouched original PNG. Activity poses use that original face texture, source-matched generated torso cleanplates and clean limb mattes in a layered texture puppet. Motion's physical springs and the useful action/next-step controls remain. The hidden-surface and limb assets are generated reference edits, not claimed to be unseen original pixels. No source hero PNG was overwritten. The SVG is only a clipping/joint container; it does not repaint the pet as flat vector shapes.

Current original-bitmap Rive exports are in [`rive-companions/textured-exports/`](rive-companions/textured-exports/README.md). These embed the original PNG bytes into real weighted meshes. All four compile and render; their idle/breathe/listen/small-reach catalogue is a conservative handoff, not parity with all eight browser actions or a verified Flutter integration. The earlier vector `.riv` exports and `assets/pets/rigs/` are archived studies and are not the desired appearance.

To try it: open `?screen=pet&motion=on&activity=checkin&revision=original-clay-7`, choose Water break / Daily check-in / Breathe together, and use Resting pose to compare with the exact original. The separate review board is `?board=pet-motion&motion=on`. The recording is `motion/pets-helpful-articulated.webm`.

## What to open

- [Companion in the app preview](http://127.0.0.1:4178/?screen=pet&motion=on&revision=pet-support-6)
- [All four characters and action demonstrations](http://127.0.0.1:4178/?board=pet-motion&motion=on)
- [Actual browser recording](motion/pets-helpful-articulated.webm)
- [Browser interaction checks](motion/pet-support-checks.json)
- [Four native Rive exports and their verification evidence](rive-companions/README.md)

## Tool and skill choice

The installed `animate` skill recommends physics-based springs for interruptible, characterful movement. The relevant `animation-performance` guidance favors local transform/opacity updates and avoiding a framework render on every frame. The prototype therefore uses **Motion 14.9.0 `springValue`** with named mass, stiffness and damping presets, bundled locally under `vendor/` with its MIT license and source checksums. It makes no network request for an animation library at runtime.

| Workflow | Decision and evidence |
| --- | --- |
| SVG + Motion | Used in the live browser: editable articulated vector artwork, independently moving joints, real spring responses, velocity-preserving interruption and immediate app interaction. [Official springValue API](https://motion.dev/docs/spring-value). |
| Rive | Best production authoring/runtime fit for this Flutter app. The official Windows CLI was actually installed in an isolated tools directory and used to compile four real `.riv` files. Rive supports rigging, constraints and state machines. The delivered files use named joint hierarchies and authored timelines; see the precise state/physics limits in [the Rive handoff](rive-companions/README.md). [Official character workflow](https://rive.app/use-cases/character-animation). |
| Blender | Appropriate for a future 3D character/lighting pipeline. It is not needed to make these existing 2D vector companions articulate. Blender was not used or installed, and these assets are not presented as 3D renders. |
| GSAP Physics2D | Useful for ballistic effects, but not a skeletal or collision engine. No extra GSAP dependency was needed. [Official scope](https://gsap.com/docs/v3/Plugins/Physics2DPlugin/). |

No third-party animation plugin was silently installed into the user's agent configuration. Rive CLI is outside the repository; the preview's pinned library is local and reviewable. No account login, cloud upload, paid subscription or publishing operation was performed.

## Earlier vector rig study (superseded appearance)

The original 1280px transparent PNG hero illustrations remain available. They are not cut apart or claimed to contain rigged limbs. Four new shaded vector counterparts retain the source species, soft faces and scarf palettes:

- [Luna bunny SVG](assets/pets/rigs/luna-bunny.svg)
- [Miso cat SVG](assets/pets/rigs/miso-cat.svg)
- [Maple bear SVG](assets/pets/rigs/maple-bear.svg)
- [Pip fox SVG](assets/pets/rigs/pip-fox.svg)

Each has 18 named parts including the body, head, two ears, two arms, palms, feet, tail, scarf, pupils, eyes, blink lines, mouth and shadow. [The rig manifest](assets/pets/rigs/rig-manifest.json) records exact pivots and palettes. The 320 × 340 viewBox is the common coordinate space. IDs are uniquified per inline instance so gradients and face masks work when the same character appears twice.

The SVG artboard stays still. Motion happens around anatomical pivots. Feet stay planted during the shoulder pause; the head, ears, scarf and tail settle at different rates. Gaze follows a nearby pointer on a fine pointer device. The eyes blink independently. Gentle head interaction releases back through a spring. Cup motion includes a separately damped liquid counter-rotation. These are a stylized articulated character simulation, not a full rigid-body/collision/fluid or cloth solver.

Six [separate SVG props](assets/pets/props/manifest.json) are included: glass, notebook, pencil, warm pack, biscuit and blanket. Held objects are parented to the gripping paw or body layer. Active arms move into the foreground so food and writing tools do not disappear behind the head.

## Helpful action contract

| Action | What the character does | Useful next step |
| --- | --- | --- |
| Breathe | Paws on belly, chest expansion/relaxation, closed eyes, changing inhale/exhale cue | Optional 30-second guide; Finish stops it. Follow at your own pace. |
| Water | Reaches for a glass and holds it with both paws, with liquid settling | Opens the hydration group of the logger. No intake is logged automatically. |
| Check-in | Presents a notebook, looks down and moves a pencil over the paper | Opens the daily check-in. |
| Comfort | Cradles a soft warm-pack prop with a quieter expression | Opens the pain diary; it does not diagnose or prescribe care. |
| Pause | Slowly opens the arms into an outward shoulder stretch, then relaxes | Returns to Home when the user chooses. |
| Rest | Settles under a blanket with closed eyes and softer breathing | Opens Reminders for the user to configure. No reminder is scheduled by the animation. |
| Treat | Paw lifts a visible biscuit to the mouth; eyes and mouth respond | Returns to resting after the small interaction. |
| Cuddle | Paws come together; head leans in with closed eyes and soft follow-through | Returns to resting; no real XP is granted by this browser demo. |

Useful context and the next-step button remain available after the short action presentation. Switching actions interrupts the pose through spring values instead of resetting every joint. Use Resting pose to cancel. The original growth/badges and companion choice remain in the design.

## Motion, privacy and implementation requirements

- Respect system reduced motion by default. Static poses and useful actions remain available. Explicit Play opts into movement; Pause freezes it. Stop animation work when a rig is offscreen or the document is hidden; clean up removed actors.
- Keep the Home companion outside the cycle circle. Reuse these assets and motion rules in future features rather than reintroducing whole-PNG bobbing.
- These demonstration helpers are user-triggered. They do not infer a diagnosis, send a notification, save health records, share data or require an account. Production reminders, logging, XP and persistence need their actual domain implementations.
- Port the common action contract into Flutter and test it on-device. The four `.riv` files currently contain idle, breathing, water and check-in states; browser-only comfort/stretch/rest/treat/cuddle states need additional Rive authoring before claiming parity. Native Rive timeline overshoot is not the same as the browser's real Motion spring simulation.
- Preserve the same design tokens, accessibility targets, opt-in sharing, offline tracking and honest forecast behavior required by `DESIGN.md` and `IMPLEMENTATION_PLAN.md`.

## Files and verification

`pet-support.js` owns rig instances, props, action states and helpful routes. `pet-support.css` owns the companion screen and review board. `build_pet_rigs.py` regenerates vector art; `vendor_motion.py` reproduces the pinned dependency download; `verify_pet_support.py` checks visible articulated actions, actual helper routes, reduced-motion behavior, unique inline IDs, compact-width layout and Home placement, and captures screenshots/video.

Rive build/inspection/native-render evidence lives separately under `rive-companions/`. Those four files compile with zero errors/warnings and their rendered states differ visibly. This does not certify Flutter integration or frame performance on a physical device.
