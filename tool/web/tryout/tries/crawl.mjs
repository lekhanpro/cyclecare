// Not a try: opens every page once and writes down what it says, so that the
// tries can be written against what is really there.
import fs from 'node:fs';
import { typical } from '../seeds.mjs';
const ROUTES = '/log /settings /reminders /journal /medicines /pain-map /period-products /birth-control /health /education /self-care /health-report /export-csv /cycle-review /partner /partner/safety /relax /courses /quick-words /ai-chat /ai-connection /pregnancy /pregnancy-help /mode /mode-introduction /tour /partner-dashboard /breast-check /widgets /discreet /health-connect /breathe /contractions /patterns /compare-cycles /your-year /first-period /together /together/time /together/cards /together/guess /together/tonight /together/plans /together/hands /together/warmth /together/listen /together/kept'.split(' ');
export default [{
  name: 'crawl', ids: ['crawl'], limit: 3000000, noisy: true,
  run: async (t, open) => {
    const a = await open({ seed: typical() });
    fs.mkdirSync('tryout/said', { recursive: true });
    for (const r of ROUTES) {
      const n = r.slice(1).replace(/\W+/g, '_'), before = a.errors.length;
      try {
        await a.go(r);
        const seen = new Set(), out = []; let last = '';
        for (let i = 0; i < 18; i++) {
          for (const x of await a.tree()) {
            const k = `${x.role || '-'} "${x.label.replace(/\n/g, ' / ')}"${x.current === 'true' ? ' *' : ''}${x.checked ? ' checked=' + x.checked : ''}${x.disabled === 'true' ? ' disabled' : ''}${x.value !== undefined ? ' value=' + x.value : ''}`;
            if (!seen.has(k) && !/Tab \d of 4/.test(k)) { seen.add(k); out.push(k); }
          }
          await t.shot(a, n + '-' + i);
          await a.scroll(600); await a.settle(200);
          const now = JSON.stringify((await a.tree()).map((x) => [x.label, x.y]));
          if (now === last) break; last = now;
        }
        fs.writeFileSync(`tryout/said/${n}.txt`, out.join('\n') + '\nERR ' + JSON.stringify(a.errors.slice(before), null, 1));
        console.log(r, out.length, a.errors.slice(before).map((e) => e.kind + ' ' + e.text.slice(0, 200)));
      } catch (e) { console.log(r, '!!', e.message.split('\n')[0]); }
    }
  },
}];
