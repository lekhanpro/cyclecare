// Takes the still pictures of each scene from the real ring:
//   python3 -m http.server 8811 -d docs   (after build.py)
//   node tool/site/posters.mjs            then python3 tool/site/encode_posters.py
import { createRequire } from 'node:module';
import { mkdirSync, writeFileSync } from 'node:fs';
const { chromium } = createRequire(import.meta.url)('playwright');
const OUT = new URL('../../build/posters/', import.meta.url);
mkdirSync(OUT, { recursive: true });
// size: how much of the picture's width the .slot takes; see .still in home.css.
const SCENES = {
  hero: { size: 1 / 1.5, cy: .5 }, range: { size: 1 / 1.5, cy: .5 },
  tell: { size: 1 / 1.2, cy: .5, said: 3, words: ['symptomsBody', 'medicineName', 'sleepHours'] },
  stage: { size: 1 / 1.5, cy: .5 }, year: { size: 1 / 1.5, cy: .5, year: 1 }, garden: { size: 1 / 2.2, cy: .5, year: 1 },
};
const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
await Promise.all(Object.entries(SCENES).map(async ([pose, o]) => {
  const p = await b.newPage({ viewport: { width: 1500, height: 1500 }, reducedMotion: 'reduce' });
  await p.goto('http://localhost:8811/');
  const url = await p.evaluate(async ([pose, o]) => {
    const s = document.createElement('script');
    s.src = '/assets/coil.js'; document.head.append(s);
    await new Promise((r) => { s.onload = r; });
    const c = document.createElement('canvas');
    c.style.cssText = 'position:fixed;left:0;top:0;width:1500px;height:1500px;opacity:1;z-index:99';
    document.body.append(c);
    const kit = window.coilKit.start(c, { still: true });
    if (o.words) { kit.say(o.words, false); await new Promise((r) => setTimeout(r, 1200)); }
    return kit.poster(pose, o);
  }, [pose, o]);
  writeFileSync(new URL(`${pose}.png`, OUT), Buffer.from(url.split(',')[1], 'base64'));
  console.log(pose);
}));
await b.close();
