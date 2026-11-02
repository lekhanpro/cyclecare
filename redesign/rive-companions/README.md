# Rive companion handoff — actual vector exports

**Appearance superseded:** the user rejected these flat vector redraws. Use [the original clay bitmap-mesh assets](textured-exports/README.md) as the visual direction. The files below remain an earlier technical study.

Four **real, locally compiled `.riv` files** are in [`exports/`](exports/). They are derived from the original layered SVG characters in [`../assets/pets/rigs/`](../assets/pets/rigs/), not flattened PNGs or stock placeholders. This is a supplemental Rive handoff; the live browser prototype uses its separate SVG/Motion physics implementation.

| Character | Runtime asset | Size | Source project |
| --- | --- | --- | --- |
| Luna bunny | [`exports/luna.riv`](exports/luna.riv) | 12,030 bytes | [`luna/scene.rml`](luna/scene.rml) |
| Miso cat | [`exports/miso.riv`](exports/miso.riv) | 12,689 bytes | [`miso/scene.rml`](miso/scene.rml) |
| Maple bear | [`exports/maple.riv`](exports/maple.riv) | 11,881 bytes | [`maple/scene.rml`](maple/scene.rml) |
| Pip fox | [`exports/pip.riv`](exports/pip.riv) | 13,100 bytes | [`pip/scene.rml`](pip/scene.rml) |

## State contract

Each file has an artboard named after its character, the default state machine `CompanionActions`, and a modern view model `Companion`. Its numeric property **`action`** selects the following states. The initial value is `0`.

| `action` | Timeline | What actually moves |
| --- | --- | --- |
| `0` | Idle | Slow body breathing, independent ear motion and an occasional eyelid blink |
| `1` | Breathe | Larger, slow chest expansion and relaxation with independent blinking |
| `2` | Bring water | Both articulated arms reach around a glass, the head responds and the glass appears |
| `3` | Help check in | Arms present a small notebook while the head makes a gentle encouraging movement |

The host changes `action` to interrupt one state with another. The transition blends for 180 ms; each timeline keys its affected joints back to a defined pose. Set `action=0` when an activity ends. These demonstration actions loop while selected. They do not record water intake, save a symptom entry, deliver a reminder or grant real XP.

Names are a public runtime contract. Preserve `CompanionActions`, `Companion` and `action` when refining the assets. The SVG layer names are retained as named pivot groups, including head, ears, arms, palms, eyes and scarf. The same artwork hierarchy can be refined in RML.

## Physics and animation distinction

These four Rive files use **articulated transform hierarchies and authored timelines**. Their reach gesture uses an elastic interpolator for mild overshoot. It is **not** a runtime mass–spring simulation, weighted mesh skinning, collision system or physically simulated cloth. The live browser's Motion spring implementation owns its real stiffness, damping and mass behavior.

The official Rive CLI supports actual bones and two-bone IK. A separate local feasibility proof outside the repository verified `RootBone`, `Bone` and `IKConstraint` with moving native renders. This handoff preserves the delivered SVG's named joint hierarchy rather than pretending it is already a weighted skeletal mesh.

## How this was built

Official CLI **Rive 1.8.0**, Windows x64. The binary was downloaded and extracted into `D:/DevData/cyclecare-tools/rive/`, outside the project. The official installer was inspected but not executed, so it did not alter User PATH. No Rive login, account upload, publishing, subscription or paid operation was used.

- Download: `https://releases.rive.app/cli/v1.8.0/rive-windows-x64.tar.gz`
- Official release manifest: `https://releases.rive.app/cli/latest/manifest.json` (resolved to 1.8.0 during this session)
- Verified archive SHA-256: `2443817a7ccdf1ba79ac1135306373b384da917c0d3f8c61686a35e2b7b5da81`

Run from the CycleCare repository root:

```powershell
py -3 redesign/rive-companions/build_rive_companions.py --cli 'D:/DevData/cyclecare-tools/rive/rive.exe'
py -3 redesign/rive-companions/render_states.py
```

For one project:

```powershell
$riveCli = 'D:/DevData/cyclecare-tools/rive/rive.exe'
& $riveCli 'D:/cyclecare/redesign/rive-companions/luna' --verify
& $riveCli inspect 'D:/cyclecare/redesign/rive-companions/luna' --summary
& $riveCli 'D:/cyclecare/redesign/rive-companions/luna' --once
& $riveCli 'D:/cyclecare/redesign/rive-companions/luna' --screenshot='D:/cyclecare/redesign/rive-companions/luna/water.png' --data=action=2 --advance=70
```

`--once` creates the unsigned runtime binary locally. The build script writes per-character verification and inspection logs. The render script saves the exported runtime files under `exports/` and native renderer frames for idle, blink, breathing, water and check-in.

## Evidence

- [`build-report.json`](build-report.json): source SVG SHA-256 values, exact CLI results and build logs.
- [`render-report.json`](render-report.json): binary checksums, capture checksums and changed-pixel evidence for all four characters and four visibly different action/blink states.
- Each character directory contains `verify.txt`, `inspect.txt`, `build.txt`, editable `scene.rml`, `rive.yaml` and `renders/`.
- All four projects verified with **0 errors and 0 warnings**. Every inspection reported **`problems: []`**.
- Native rendered action frames differ visibly from idle. This establishes that the exported assets contain working animation; it does not establish performance or integration in Flutter.

## Conversion and runtime limits

The official CLI strips `SVGAsset` on runtime export; it does not directly import SVG source into playable shapes. `build_rive_companions.py` therefore converts these rigs' paths, ellipses, circles, nested transforms, paint and face masks to actual RML objects. It is deliberately scoped to these source SVGs rather than a general SVG importer. Radial gradients are approximated in Rive's gradient geometry. Browser filter-based blur/drop shadows are omitted; silhouette, face masks, colors and independently addressable parts are preserved.

The files contain **no scripts**. Official docs warn that scripted `.riv` files destined for web runtimes require signed publishing, which needs an account. `.rev` export for the Editor and account push also need login. Clean published exports can depend on workspace binding and plan. None of those operations was attempted. These unsigned files were verified and rendered through the official native CLI; browser Rive-runtime and Flutter integration remain untested. Use a supported runtime/version and test that integration before describing it as production-ready.

The supplied Rive state catalogue is smaller than the browser prototype's complete helpful-action set. Feeding, cuddles and any additional routine-specific states should be authored and verified before claiming Rive/browser feature parity. Preserve reduced-motion handling and visible pause controls in the host. Do not put the pet back inside the Home cycle circle.

## Primary sources

- [Rive character animation: rigging, timelines and state machines](https://rive.app/use-cases/character-animation)
- [Official CLI getting started](https://github.com/rive-app/rive-docs/blob/main/cli/getting-started.mdx)
- [Official CLI command reference](https://github.com/rive-app/rive-docs/blob/main/cli/reference/commands.mdx)
- Bundled CLI 1.8.0 authoring docs read during creation: `rigging`, `drawing`, `transforms`, `assets`, `easing`, `data` and `state-machines` via `rive docs <topic>`; exact field names were checked through `rive schema`.
- [Motion spring API](https://motion.dev/docs/spring) for the browser's physically parameterized spring route.
