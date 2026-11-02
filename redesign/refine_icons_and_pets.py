from pathlib import Path
import json, re

root=Path(__file__).parent
assets=root/'assets'
icons=json.loads((assets/'icon-data.json').read_text())
changes={
 'home':'<path d="m3.5 10 6.7-5.7a2.8 2.8 0 0 1 3.6 0l6.7 5.7M5.5 8.5V18a2.5 2.5 0 0 0 2.5 2.5h8a2.5 2.5 0 0 0 2.5-2.5V8.5"/><path d="M9.5 20.5v-5a2.5 2.5 0 0 1 5 0v5"/>',
 'calendar':'<rect x="3.5" y="5" width="17" height="16" rx="4"/><path d="M8 3v4M16 3v4M3.5 10h17M7.5 14h.01M12 14h.01M7.5 17.5h.01"/><circle cx="16.5" cy="16" r="2"/>',
 'insights':'<path d="M4 20h16M6.5 16v-4M12 16V9M17.5 16V6M5 7l5-3 4 1 5-2"/>',
 'reminders':'<path d="M5 16.5c1.5-1.5 1.5-3 1.5-5.5a5.5 5.5 0 0 1 11 0c0 2.5 0 4 1.5 5.5a.9.9 0 0 1-.6 1.5H5.6a.9.9 0 0 1-.6-1.5ZM10 21h4M12 3v2.5"/>',
 'period':'<path d="M12 3.5c-1.6 2.7-6.3 7.3-6.3 11.2a6.3 6.3 0 0 0 12.6 0C18.3 10.8 13.6 6.2 12 3.5Z"/><path d="M9 15a3 3 0 0 0 3 3"/>',
 'fertile':'<path d="M12 21v-8M12 15C4 15 3 9 3.5 5.5 9 5.5 12 9 12 13M12 12c0-5.5 3-8.5 8.5-8.5C21 9 18 13 12 13M7 9l5 6M17.5 8 12 13.5"/>',
 'petBunny':'<path d="M7.8 10C4.5 5 5.4 1.4 7.6 2.3c1.5.6 2.2 4 2.6 6.6M13.8 8.9c.4-2.6 1.1-6 2.6-6.6 2.2-.9 3.1 2.7-.2 7.7"/><path d="M8 9.5C5.1 10.7 4 12.5 4 15c0 4 3.3 6 8 6s8-2 8-6c0-2.5-1.1-4.3-4-5.5"/><path d="M8.5 14h.01M15.5 14h.01M10.5 17q1.5 1.8 3 0"/>',
 'cuddle':'<path d="M12 20S4 15 4 9.5A4.5 4.5 0 0 1 12 7a4.5 4.5 0 0 1 8 2.5C20 15 12 20 12 20ZM2 3v3M.5 4.5h3M21 18v3M19.5 19.5h3"/>'
}
review=assets/'icon-refinement.json'
previous=json.loads(review.read_text()) if review.exists() else {}
for name,shape in changes.items():
    previous.setdefault(name,{'before':icons[name]})
    previous[name]['after']=shape
    icons[name]=shape
    (assets/'icons'/f'{name}.svg').write_text(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round">{shape}</svg>')
(assets/'icon-data.json').write_text(json.dumps(icons,indent=2))
review.write_text(json.dumps(previous,indent=2))
(assets/'icons'/'sprite.svg').write_text('<svg xmlns="http://www.w3.org/2000/svg">'+''.join(f'<symbol id="{name}" viewBox="0 0 24 24">{shape}</symbol>' for name,shape in icons.items())+'</svg>')
manifest=json.loads((assets/'icons'/'manifest.json').read_text())
for item in manifest:
    if item['name'] in changes:
        item.update(shape=item['name']+'-refined',semantic_alias=False,revision=2)
(assets/'icons'/'manifest.json').write_text(json.dumps(manifest,indent=2))

source=root/'design.js'
s=source.read_text(encoding='utf-8')
s=s.replace('<img class="${cl}" src="assets/pets/', '<img class="${cl} pet-art" data-pet-art data-companion="${n}" src="assets/pets/')
s=s.replace("'pages-refinement.js']", "'pages-refinement.js','pet-motion.js']")
s=s.replace("ph.querySelector('.pet-main')?.classList.add('pet-bounce');setTimeout(()=>ph.querySelector('.pet-main')?.classList.remove('pet-bounce'),550);const action=b.dataset.care;", "const action=b.dataset.care;window.CycleCarePets?.react(ph.querySelector('.pet-main'),action);")
source.write_text(s,encoding='utf-8')
index=root/'index.html'
s=index.read_text()
if 'pet-motion.css' not in s:s=s.replace('</head>','<link rel="stylesheet" href="pet-motion.css"></head>')
index.write_text(s)
home=root/'home-refinement.js'
s=home.read_text(encoding='utf-8')
s=s.replace("${petImg(state.pet,'home-hero-pet')}<span>A little company.</span>", "<button class=\"pet-hello\" data-pet-hello aria-label=\"Say hello to ${PETS[state.pet][1]}\">${petImg(state.pet,'home-hero-pet')}</button><span>A little company.</span>")
home.write_text(s,encoding='utf-8')
plan=root/'IMPLEMENTATION_PLAN.md'
s=plan.read_text(encoding='utf-8').replace('October17','October 17').replace('October22','October 22').replace('all47','all 47')
note='''

### Refined icons and live pet motion

The eight revised Home, Calendar, Insights, Reminders, Period, Fertile window, Bunny and Cuddle icons are synchronized across the SVG exports, sprite and preview data. Keep the 24-unit grid, 1.7 rounded stroke and semantic names in future extensions. See `assets/icon-refinement.json` for before/after geometry.

The browser prototype now animates all four original companion artworks with species-specific breathing, sway or a curious tilt. Home's companion responds to a greeting; the care controls trigger distinct, interruptible treat, water and cuddle reactions. `pet-motion.css` and `pet-motion.js` animate transform only. Reduced motion removes idle and reaction movement, including when the preference changes during a reaction. These are animated static illustrations; separate facial/blink, limb and growth artwork is still required for full character animation in Flutter. Port this behavior through the app's shared motion system and verify it on-device.
'''
if '### Refined icons and live pet motion' not in s:s+=note
plan.write_text(s,encoding='utf-8')
print('Refined 8 SVGs and added shared motion for all 4 pets.')
