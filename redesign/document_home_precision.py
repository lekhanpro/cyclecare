from pathlib import Path
root=Path(__file__).parent
p=root.parent/'DESIGN.md'
s=p.read_text(encoding='utf-8').replace('`redesign/home-orbit.js`','`redesign/home-precision.js`')
s=s.replace('Provide visible pet play/pause controls, honor reduced motion by default, and allow an explicit motion preference.', 'Keep the pet outside the cycle circle in its separate companion section. Provide visible pet play/pause controls, honor reduced motion by default, and allow an explicit motion preference. Support direct graph scrubbing, hormone focus, phase zoom and chart expansion.')
p.write_text(s,encoding='utf-8')
p=root/'IMPLEMENTATION_PLAN.md'
s=p.read_text(encoding='utf-8').replace('Home in `home-orbit.js` and `home-orbit.css`','Home in `home-precision.js` and `home-precision.css` (with base styles in `home-orbit.css`)')
s=s.replace('independently toggleable Estrogen, Progesterone, LH and FSH curves','individually focusable Estrogen, Progesterone, LH and FSH curves, with an All hormones reset')
s=s.replace('`motion/home-orbit-checks.json` and `motion/home-cycle-and-hormones.webm`','`motion/home-precision-checks.json` and `motion/home-precision-interactions.webm`')
s+='''

### Current Home: precise cycle dial and directly interactive chart

Keep the companion outside the cycle dial. The dial shows the next-period countdown for today and the selected cycle day when exploring. Preserve forecast dates while users inspect other days. Use a restrained paper surface, fine day ticks and phase arcs; the companion retains its own entry and motion controls.

The active prototype is `home-precision.js`, loaded in place of the earlier `home-orbit.js`. The hormone chart uses shape-preserving cubic interpolation through asymmetric illustrative control points. This creates readable curves without claiming physiological measurements or predicting individual hormone levels. Each curve is normalized independently; the relative Low/Mid/High axis cannot be used to compare concentrations between hormones. Control points are design examples, not a dataset or lab reference range. The [UCSF source](https://crh.ucsf.edu/about-fertility/normal-menstrual-cycle) supports the educational narrative, not the synthetic numeric values.

Required interaction states: mouse hover, touch/pen dragging and keyboard day selection; a date tooltip, crosshair and curve markers; four changing qualitative readouts; single-hormone focus with a shaded area and muted context curves; All hormones reset; Full cycle / This phase time-domain zoom; Expand / Compact plotting room; Today reset; linked cycle ring and native range alternatives. Keep direct scrubbing immediate instead of letting the crosshair lag behind the pointer. Retain keyboard focus when rebuilding the hormone readout controls.

The browser checks cover direct mobile touch events, pointer and keyboard input, curve focus/reset, phase-domain dates, expanded chart height and compact-width overflow. These remain design/prototype features pending the same Flutter implementation and source/content review requirements above. No hormone values have been added to local health records.
'''
p.write_text(s,encoding='utf-8')
p=root/'REDESIGN.md'
s=p.read_text(encoding='utf-8').replace('motion/home-cycle-and-hormones.webm','motion/home-precision-interactions.webm').replace('motion/home-orbit-checks.json','motion/home-precision-checks.json')
s=s.replace('Home has a compact countdown with companion artwork,','Home has a precise countdown dial with a separate companion section,')
s=s.replace('The latest Home replaces the rectangular countdown hero with an interactive cycle circle, synchronized day exploration and an educational four-curve hormone graph.', 'The latest Home has a precise cycle dial with the companion removed from the circle. Its educational four-curve hormone chart supports direct hover/touch scrubbing, date/crosshair feedback, changing readouts, hormone focus, phase zoom and chart expansion, all linked to cycle-day exploration.')
p.write_text(s,encoding='utf-8')
p=root/'README.md'
s=p.read_text(encoding='utf-8').replace('motion/home-cycle-and-hormones.webm','motion/home-precision-interactions.webm').replace('motion/home-orbit-checks.json','motion/home-precision-checks.json')
s=s.replace('Drag the circle or either day slider; toggle the four hormone curves; use Play/Pause for pet movement.', 'The pet is outside the circle. Drag/hover over the chart, tap a hormone to focus, zoom into a phase or expand the plot. The dial and day sliders stay synchronized. Use the separate companion section for pet motion.')
p.write_text(s,encoding='utf-8')
p=root/'NOT_IMPLEMENTED.md'
s=p.read_text(encoding='utf-8').replace('The new interactive Home cycle circle, linked hormone-pattern graph and explicit pet Play/Pause controls', 'The interactive Home cycle dial, direct graph scrubbing, hormone focus/readouts, phase zoom, chart expansion and separate companion Play/Pause controls')
p.write_text(s,encoding='utf-8')
print('Current Home interaction and implementation handoff documented.')
