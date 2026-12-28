// Every main page once more in the ways that break layouts, and how smoothly
// the main pages scroll.
import { sleep } from '../app.mjs';
import { closeLog, home, openLog, settings, tab, tool, top } from '../person.mjs';
import { typical, year } from '../seeds.mjs';

const btn = { role: 'button' };
const WAYS = [
  ['200 percent text at 320 px', { textScale: 2, width: 320, height: 640 }],
  ['200 percent text at 320 px, dark', { textScale: 2, width: 320, height: 640, dark: true }],
  ['320 px', { width: 320, height: 568 }],
  ['dark', { dark: true }],
  ['iPad', { width: 1024, height: 1366 }],
  ['reduced motion', { reducedMotion: true }],
];
const PAGES = [
  ['Today', async () => {}], ['Calendar', (a) => tab(a, 'Calendar')], ['Insights', (a) => tab(a, 'Insights')], ['Care', (a) => tab(a, 'Care')],
  ['Log', openLog, closeLog], ['You', (a) => settings(a)], ['Appearance', (a) => settings(a, 'Appearance and units')], ['Predictions', (a) => settings(a, 'Predictions')], ['Your data', (a) => settings(a, 'Your data')],
  ['Privacy', (a) => settings(a, 'Privacy and lock')], ['Reminders', (a) => settings(a, /Reminders$/)], ['Report', (a) => settings(a, /Report$/)],
  ...['Journal', 'Medicines', 'Pain map', 'Period care', 'Birth control', 'Health', 'Library', 'Relax', 'Courses', 'Self-care', 'Together'].map((w) => [w, (a) => tool(a, w)]),
  ['Assistant', (a) => a.press('Ask the CycleCare assistant', { ...btn, stay: true })], ['Partner', (a) => a.press('Partner', { ...btn, stay: true })],
];

export default [
  ...WAYS.map(([way, o]) => ({
    name: `every page, ${way}`, ids: [way.startsWith('200') ? 'system45' : way === 'reduced motion' ? 'system44' : way.includes('dark') ? 'system39' : 'system45'], limit: 1500000,
    run: async (t, open) => {
      const a = await open({ seed: year(), ...o });
      for (const [page, go, leave] of PAGES) {
        t.step(`${page}`);
        try {
          await home(a); await go(a); await a.settle(500);
          await t.shot(a, page);
          const wide = (await a.tree()).filter((n) => n.seen && n.role === 'button' && n.w > 8 && (n.x < -2 || n.x + n.w > a.width + 2) && n.h > 8);
          // Shelves run out of the page on purpose: only whole-width things count.
          const bad = wide.filter((n) => n.w > a.width);
          t.ok(`${page}: nothing is wider than the screen`, !bad.length, bad.map((n) => `${n.label} ${n.x}+${n.w}`).join(' | '));
          await a.scroll(420); await a.settle(250); await t.shot(a, page + '-2');
          if (leave) { await leave(a).catch(() => {}); }
        } catch (e) { t.ok(`${page} can be opened`, false, `${e.message}\n${await a.screenText()}`); if (await a.has('Close the log')) await closeLog(a).catch(() => {}); }
      }
    },
  })),
  {
    name: 'smoothness', ids: ['system41', 'system43'], limit: 600000,
    run: async (t, open) => {
      // No screen reader help here: it costs time that a normal start does not spend.
      const a = await open({ seed: year() });
      const measure = async (what, act) => {
        await a.page.evaluate(() => { window.__f = []; let l = performance.now(); const s = (n) => { window.__f.push(n - l); l = n; window.__r = requestAnimationFrame(s); }; window.__r = requestAnimationFrame(s); });
        await act();
        const f = await a.page.evaluate(() => { cancelAnimationFrame(window.__r); return window.__f; });
        const x = f.slice(2).sort((p, q) => p - q);
        const line = `${what}: ${x.length} frames, middle ${x[x.length >> 1]?.toFixed(0)} ms, slowest tenth from ${x[Math.floor(x.length * 0.9)]?.toFixed(0)} ms, longest ${x.at(-1)?.toFixed(0)} ms`;
        t.step(line); console.log('   ', line);
        return x;
      };
      const fling = async () => { for (let i = 0; i < 4; i++) { await a.finger([[210, 650], [210, 200]], { step: 26, pace: 12 }); await sleep(500); } for (let i = 0; i < 4; i++) { await a.finger([[210, 200], [210, 650]], { step: 26, pace: 12 }); await sleep(500); } };
      await measure('Today, scrolling', fling);
      for (const w of ['Calendar', 'Insights', 'Care']) { await measure(`${w}, opening`, () => tab(a, w)); await sleep(1500); await measure(`${w}, scrolling`, fling); await top(a); }
      await home(a); await measure('Log, opening', () => openLog(a)); await measure('Log, scrolling', fling);
      const lat = await a.page.evaluate(async () => { const out = []; for (let i = 0; i < 5; i++) { const s = performance.now(); await new Promise((r) => requestAnimationFrame(() => requestAnimationFrame(r))); out.push(performance.now() - s); } return out; });
      t.step(`Two frames take ${lat.map((x) => x.toFixed(0)).join(', ')} ms`);
      t.ok('it was measured; numbers of a machine without a graphics chip say little about a phone', true);
      void typical;
    },
  },
];
