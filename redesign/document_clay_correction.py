from pathlib import Path
import json,hashlib
root=Path(__file__).parent
rule='''
## Current pet appearance — preserve the original clay artwork

The approved appearance is the original soft 3D clay PNG collection: the same faces, proportions, material grain, shading and scarf palettes. **The flatter vector redraw is rejected as the product appearance.** Do not substitute it during implementation.

The current browser loads `assets/pets/textured-rigs/rig-manifest.json`. Resting pose shows the untouched original PNG. Activity poses use that original face texture, source-matched generated torso cleanplates and clean limb mattes in a layered texture puppet. Motion's physical springs and the useful action/next-step controls remain. The hidden-surface and limb assets are generated reference edits, not claimed to be unseen original pixels. No source hero PNG was overwritten. The SVG is only a clipping/joint container; it does not repaint the pet as flat vector shapes.

Current original-bitmap Rive exports are in [`rive-companions/textured-exports/`](rive-companions/textured-exports/README.md). These embed the original PNG bytes into real weighted meshes. All four compile and render; their idle/breathe/listen/small-reach catalogue is a conservative handoff, not parity with all eight browser actions or a verified Flutter integration. The earlier vector `.riv` exports and `assets/pets/rigs/` are archived studies and are not the desired appearance.

To try it: open `?screen=pet&motion=on&activity=checkin&revision=original-clay-7`, choose Water break / Daily check-in / Breathe together, and use Resting pose to compare with the exact original. The separate review board is `?board=pet-motion&motion=on`. The recording is `motion/pets-helpful-articulated.webm`.
'''
p=root/'PET_ANIMATION.md'
s=p.read_text(encoding='utf-8')
if '## Current pet appearance' not in s:s=s.replace('## What to open',rule+'\n## What to open')
s=s.replace('## Artwork and articulation','## Earlier vector rig study (superseded appearance)')
s=s.replace('## What to open','## What to open')
p.write_text(s,encoding='utf-8')
p=root.parent/'DESIGN.md'
s=p.read_text(encoding='utf-8')
contract='''
**Pet appearance:** preserve the approved original soft 3D clay PNG look. The flat SVG redraw is superseded. Current texture-preserving browser rigs live in `redesign/assets/pets/textured-rigs/`; original-bitmap Rive assets live in `redesign/rive-companions/textured-exports/`. Keep the useful spring-driven actions while retaining the original character faces/material. Do not reintroduce the rejected vector appearance in new features.
'''
if '**Pet appearance:**' not in s:s=s.replace('Every future feature',contract+'\nEvery future feature',1)
p.write_text(s,encoding='utf-8')
for filename in ['IMPLEMENTATION_PLAN.md','REDESIGN.md','README.md']:
    p=root/filename;s=p.read_text(encoding='utf-8')
    if 'Current appearance correction:' not in s:s+='\n\n**Current appearance correction:** retain the original soft 3D clay PNG look. The active browser uses original face textures, matching clay body/limb layers and the same helpful spring actions. Resting pose shows the untouched original image. The flat vector study is superseded. See [the current pet appearance contract](PET_ANIMATION.md#current-pet-appearance--preserve-the-original-clay-artwork), [live check-in scene](http://127.0.0.1:4178/?screen=pet&motion=on&activity=checkin&revision=original-clay-7) and [original-texture Rive assets](rive-companions/textured-exports/README.md).\n'
    p.write_text(s,encoding='utf-8')
p=root/'rive-companions/textured-exports/README.md'
p.write_text('''# Original clay companions — actual Rive bitmap meshes

These four `.riv` exports embed the original soft 3D clay PNGs unchanged. This is the required appearance direction, replacing the earlier flat vector study. Each has 529 UV vertices, 968 triangles, five weighted bones and no scripts. The official Rive CLI 1.8.0 verifies and renders them locally without login or publishing.

Files: `luna-original.riv`, `miso-original.riv`, `maple-original.riv`, `pip-original.riv`.

The default state machine is `OriginalCompanionActions`. Numeric action states are 0 idle, 1 breathe, 2 listen, 3 small reach. These conservative authored motions preserve the original texture; mesh skinning/timeline animation is not a mass-spring physics solver. Browser spring physics and its complete helpful-action catalogue remain a separate implementation. Large limb rotations still need refined layers/topology; do not claim this is a complete production rig or verified Flutter integration.

See [manifest.json](manifest.json) for source/binary hashes, native rest comparisons and all four rendered states per pet. Maximum native rest-image channel differences are one or two RGB levels from mesh sampling. Build source/evidence: [textured-proof](../textured-proof/README.md), `../textured-proof/build_original_companions.py` and `../textured-proof/original-projects/`.
''')
p=root/'rive-companions/README.md';s=p.read_text(encoding='utf-8')
if 'Appearance superseded' not in s:s=s.replace('\n\n','\n\n**Appearance superseded:** the user rejected these flat vector redraws. Use [the original clay bitmap-mesh assets](textured-exports/README.md) as the visual direction. The files below remain an earlier technical study.\n\n',1)
p.write_text(s,encoding='utf-8')
limbs=root/'assets/pets/limbs'
(limbs/'provenance.json').write_text(json.dumps({'tool':'built-in image_gen edit','purpose':'source-matched 3D clay limb mattes with transparent edges; not vector redraws','assets':[{'file':p.name,'reference':'../'+p.name,'sha256':hashlib.sha256(p.read_bytes()).hexdigest()} for p in sorted(limbs.glob('*.png'))]},indent=2))
print('Original-clay appearance is now the explicit project contract.')
