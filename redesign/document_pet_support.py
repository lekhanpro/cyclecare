from pathlib import Path
root=Path(__file__).parent
p=root.parent/'DESIGN.md'
s=p.read_text(encoding='utf-8')
paragraph='''
The companion motion reference is now [`redesign/PET_ANIMATION.md`](redesign/PET_ANIMATION.md): articulated SVG pets with independent joints, face movement, held props and useful care actions. Use the delivered rigs and the same state contract for future additions. Whole-PNG bobbing is superseded. Preserve the separate companion section, visible motion controls, reduced-motion defaults and honest links to logging/reminders. The supplementary Rive files are actual verified animation assets, with a smaller state catalogue than the browser.
'''
if 'The companion motion reference is now' not in s:s=s.replace('Every future feature',paragraph+'\nEvery future feature',1)
p.write_text(s,encoding='utf-8')
p=root/'IMPLEMENTATION_PLAN.md'
s=p.read_text(encoding='utf-8')
s+='''

### Current companion motion: articulated helpful SVGs

Read [PET_ANIMATION.md](PET_ANIMATION.md) before implementing any companion feature. It supersedes the earlier whole-image breathing/bounce approximation. Four new shaded vector rigs retain the original character palettes and have individually addressable heads, ears, eyes, mouths, arms, hands, feet, scarves and tails. The original PNG artwork remains a separate static asset set.

The live prototype uses locally bundled Motion 14.9.0 springValue with real stiffness, damping, mass and velocity continuity. It supports useful breathing, hydration, check-in, comfort, stretch and rest scenes, alongside articulated treat and cuddle interactions. Props are gripped by the paws; active arms change layer order when needed. Keep contextual next-step buttons available after an animation finishes, and never pretend that a pet gesture itself saves a log or schedules a reminder. Connect the same approved UI to the real domain behavior first.

Four native Rive exports and editable RML are included under `rive-companions/`. Their currently verified states are idle, breathing, water and check-in. They use authored elastic timelines, not a mass-spring solver. The browser has more actions; finish and verify the remaining Rive states before claiming parity. Flutter runtime integration, device performance and automatic reminder/event triggering remain implementation work. Respect reduced motion, user control and data/privacy invariants throughout.

Current evidence: `motion/pet-support-checks.json`, `motion/pets-helpful-articulated.webm`, `screenshots/pet-support/`, plus the Rive build and native-render reports. The design-review board is `?board=pet-motion&motion=on`.
'''
p.write_text(s,encoding='utf-8')
p=root/'REDESIGN.md'
s=p.read_text(encoding='utf-8').replace('Updated October 31, 2026.','Updated November 1, 2026.')
note='''
The companion now has articulated SVG artwork and useful action scenes, with Motion spring physics, facial movement, held objects and direct links into care flows. This replaces the earlier whole-image bob. See [PET_ANIMATION.md](PET_ANIMATION.md), [the four-character motion board](http://127.0.0.1:4178/?board=pet-motion&motion=on), [the actual recording](motion/pets-helpful-articulated.webm) and [four verified native Rive exports](rive-companions/README.md).
'''
if 'The companion now has articulated SVG artwork' not in s:s=s.replace('## What was refined','## What was refined\n'+note)
p.write_text(s,encoding='utf-8')
p=root/'README.md'
s=p.read_text(encoding='utf-8')
s+='''

Current companion motion: [helpful articulated pets](http://127.0.0.1:4178/?screen=pet&motion=on&revision=pet-support-6) · [all four in the motion study](http://127.0.0.1:4178/?board=pet-motion&motion=on). See [animation workflow and state contract](PET_ANIMATION.md), [browser recording](motion/pets-helpful-articulated.webm), [checks](motion/pet-support-checks.json) and [native Rive assets](rive-companions/README.md). These supersede the earlier whole-image motion approximation.
'''
p.write_text(s,encoding='utf-8')
p=root/'NOT_IMPLEMENTED.md'
s=p.read_text(encoding='utf-8')
note='''
The articulated companion browser actions are also pending the Flutter port. Breathing guidance, held-prop feedback and helpful navigation are demonstrated in the prototype. Automatic reminders, saved hydration, real XP and production event triggers must be wired to their actual local domain behavior. The supplied native Rive assets have four verified states, fewer than the browser's complete action set; complete the remaining states and runtime integration before claiming parity. See [PET_ANIMATION.md](PET_ANIMATION.md).
'''
if 'The articulated companion browser actions' not in s:s=s.replace('## Required foundations',note+'\n## Required foundations')
p.write_text(s,encoding='utf-8')
print('Companion workflow, real physics scope, Rive limits and future implementation documented.')
