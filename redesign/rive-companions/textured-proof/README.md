# Original soft-clay bitmap: real Rive mesh proof

**This is the corrected visual direction.** The earlier flat/vector `.riv` exports in sibling folders retain research value but are superseded as the desired appearance. Do not replace the approved soft-clay characters with those vector redraws.

This isolated proof embeds the **original, unmodified Luna PNG** into a Rive `ImageAsset` and deforms its texture through a real weighted mesh. The material, face, scarf shading and small clay details come directly from the source image. No replacement vector illustration, regenerated pet texture or altered source bitmap is used.

## Files

- [`reference.png`](reference.png): official native renderer showing the original image with no mesh.
- [`mesh-rest.png`](mesh-rest.png): the same source rendered through the weighted mesh at its rest pose.
- [`mesh-motion.png`](mesh-motion.png): frame 65, with independently weighted ear/chest/arm deformation.
- [`original-clay-luna.riv`](original-clay-luna.riv): actual self-contained Rive binary, about 1.24 MB, including the original PNG texture. Also written into `mesh/build/` by the CLI.
- [`mesh/scene.rml`](mesh/scene.rml): editable Rive source.
- [`proof-report.json`](proof-report.json): source hash, compile/capture logs and numerical comparison.
- [`build_textured_proof.py`](build_textured_proof.py): reproducible generator and native verification.

## What is actually in the rig

The mesh contains **441 UV-mapped vertices and 800 triangles**, a `Skin`, **four `RootBone` components and four `Tendon` bind transforms**, and a packed four-slot `Weight` on every vertex. Every vertex's weights sum to 255. The boundary vertices are ordered as a contour, with interior vertices following them. A default state machine drives a repeating timeline that moves the left ear, chest scale and right arm separately. The rest of the material remains anchored by the base bone.

At the native 480 × 480 comparison size, the mesh rest pose and the unmeshed original differ in **21 pixels, with a maximum difference of one RGB level**. That is a small native texture-sampling difference, not a repaint or material change. The moving frame changes **56,184 pixels** relative to rest, confirming that the mesh really deforms rather than merely carrying unused bone declarations. Both projects compile with 0 errors/warnings and their inspection reports contain `problems: []`.

The code asserts that the rest pose changes no channel by more than one level and that motion changes more than 1,000 pixels. Source PNG integrity is recorded by SHA-256 in the report. The source remains at `redesign/assets/pets/luna-bunny.png` and is referenced from the RML by a relative file path.

## Reproduce locally

The proof uses the already isolated official **Rive CLI 1.8.0** at `D:/DevData/cyclecare-tools/rive/rive.exe`. No global installation, PATH modification, login, publishing, account upload or paid operation is required or performed.

From the repository root:

```powershell
py -3 redesign/rive-companions/textured-proof/build_textured_proof.py
```

To inspect or capture the mesh project directly:

```powershell
$riveCli = 'D:/DevData/cyclecare-tools/rive/rive.exe'
& $riveCli 'D:/cyclecare/redesign/rive-companions/textured-proof/mesh' --verify
& $riveCli inspect 'D:/cyclecare/redesign/rive-companions/textured-proof/mesh' --summary
& $riveCli 'D:/cyclecare/redesign/rive-companions/textured-proof/mesh' --once
& $riveCli 'D:/cyclecare/redesign/rive-companions/textured-proof/mesh' --screenshot='D:/cyclecare/redesign/rive-companions/textured-proof/mesh-motion.png' --viewport=480x480 --fit=contain --advance=65
```

CLI archive SHA-256: `2443817a7ccdf1ba79ac1135306373b384da917c0d3f8c61686a35e2b7b5da81`, checked against the official 1.8.0 Windows release manifest during the earlier feasibility install.

## Scope and limits

This proves the **original bitmap + actual bones/mesh** production route. It is one Luna proof, not the finished four-pet activity catalogue or a Flutter integration. The weights are deliberately conservative, hand-authored demonstration weights; large arm rotations and overlapping joints need more careful artist-authored separation, mesh topology and clean pixels behind moving parts. A single flattened PNG cannot reveal original pixels that were hidden by an arm. Do not invent smooth hidden surfaces and call them unchanged source art.

The motion is authored with keyframes; **mesh skinning is not itself spring physics**. Host-driven spring targets or a procedural Rive script can supply dynamics later. The browser prototype's Motion mass/damping/stiffness system remains a separate implementation. This Rive proof has no scripts, and was verified/rendered by the native CLI. Browser Rive-runtime and Flutter playback are untested here. Scripted `.riv` deployment on the web has separate signed-publishing requirements; no such operation was attempted.

The native comparison images use the CLI's dark capture background; that is not a repaint of the pet. The original PNG's alpha and material are embedded in the actual runtime asset.

## Primary evidence and documentation

- Official CLI bundled `rive docs rigging`: `Image > Mesh > Skin/Tendon` uses the same bone-weight system as vector skinning.
- Official CLI bundled `rive docs assets`: `ImageAsset file="…"` embeds the original image bytes into the runtime file.
- Exact field names checked through `rive schema Image`, `Mesh`, `ContourMeshVertex`, `Skin`, `Tendon` and `RootBone`.
- [Rive character animation and runtimes](https://rive.app/use-cases/character-animation).
- [Official CLI getting started and publishing limits](https://github.com/rive-app/rive-docs/blob/main/cli/getting-started.mdx).
