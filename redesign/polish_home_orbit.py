from pathlib import Path
root=Path(__file__).parent
p=root/'home-orbit.js'
s=p.read_text(encoding='utf-8')
s=s.replace('style="transform:translate(${point(23)[0]}px,${point(23)[1]}px)"><circle r="11"/><circle r="4.3"/></g>', 'style="transform:rotate(${22.5/28*360}deg)" data-angle="${22.5/28*360}"><g transform="translate(160 32)"><circle r="11"/><circle r="4.3"/></g></g>')
s=s.replace("const [x,y]=point(day);home.querySelector('[data-orbit-cursor]').style.transform=`translate(${x}px,${y}px)`;", "const cursor=home.querySelector('[data-orbit-cursor]');const previous=+cursor.dataset.angle;const target=(day-.5)/28*360;const angle=previous+((target-previous+540)%360)-180;cursor.dataset.angle=angle;cursor.style.transform=`rotate(${angle}deg)`;")
s=s.replace("template.content.querySelector('.home-reference-stats').insertAdjacentHTML('afterend',chart());", "template.content.querySelector('.home-reference-stats').insertAdjacentHTML('afterend',chart());\n    const confidence=template.content.querySelector('.home-confidence-note');template.content.querySelector('.home-orbit-card').after(confidence);")
p.write_text(s,encoding='utf-8')
p=root/'home-orbit.css'
s=p.read_text()
s=s.replace('.orbit-cursor>circle:first-child','.orbit-cursor circle:first-child').replace('.orbit-cursor>circle:last-child','.orbit-cursor circle:last-child')
if 'transform-origin:160px 160px' not in s:s+='\n.orbit-cursor{transform-origin:160px 160px}\n'
p.write_text(s)
p=root/'design.js'
p.write_text(p.read_text().replace('home-orbit-3','home-orbit-4'))
p=root/'index.html'
p.write_text(p.read_text().replace('home-orbit-3','home-orbit-4').replace('.css?v=3','.css?v=4'))
p=root/'verify_home_orbit.py'
s=p.read_text()
s=s.replace("page.screenshot(path=str(out/f'home-{theme}.png'))", "page.screenshot(path=str(out/f'home-{theme}.png'))\n        page.locator('.hormone-card').screenshot(path=str(out/f'home-hormone-graph-{theme}.png'))\n        page.locator('.home-orbit-card').screenshot(path=str(out/f'home-cycle-circle-{theme}.png'))")
p.write_text(s)
print('Circle cursor follows its ring; companion spacing and latest exports polished.')
