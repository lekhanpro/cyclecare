// Tries out CycleCare in a browser.
//   node tool/web/tryout/run.mjs --browser=webkit --part=daily [--only=ring] [--out=folder]
// Each try presses its way through one or more features of list.json and says
// what it saw. A feature passes only when every one of its checks did.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { App, launch, serve, sleep } from './app.mjs';

const here = path.dirname(fileURLToPath(import.meta.url));
const arg = (n, d) => process.argv.find((a) => a.startsWith(`--${n}=`))?.slice(n.length + 3) ?? d;
const browserName = arg('browser', 'chromium');
const parts = arg('part', 'daily,health,stages,care,partner,system,looks').split(',');
const only = new RegExp(arg('only', '.'), 'i');
const root = path.resolve(arg('build', 'build/web'));
const out = path.resolve(arg('out', `build/tryout/${browserName}`));
const [shard, shards] = arg('shard', '1/1').split('/').map(Number);
const limit = +arg('limit', 300) * 1000;

class Try {
  constructor(name, ids) { this.name = name; this.id = ids[0]; this.log = []; this.pictures = 0; }
  /** The checks from here on are about this feature. */
  about(id) { this.id = id; return this; }
  step(text) { this.log.push({ id: this.id, step: text }); }
  ok(text, good, saw) {
    this.log.push({ id: this.id, check: text, ok: !!good, ...(good ? {} : { saw: saw === undefined ? undefined : String(saw).slice(0, 3000) }) });
    if (!good) console.log(`    ✗ ${this.id}: ${text}${saw === undefined ? '' : `\n        saw: ${String(saw).slice(0, 500).replace(/\n/g, ' / ')}`}`);
    return !!good;
  }
  /** Passes when [want] is on the page within a moment. */
  async sees(app, text, want, o = {}) {
    try { await app.waitFor(want, { timeout: 6000, ...o }); return this.ok(text, true); } catch {
      return this.ok(text, false, o.gone ? `still there: ${want}` : `on screen: ${await app.screenText()}`);
    }
  }
  /** Scrolls for it as well. */
  async finds(app, text, want, o = {}) {
    try { const n = await app.bring(want, o); this.ok(text, true); return n; } catch {
      this.ok(text, false, `on the page: ${await app.screenText()}`); return null;
    }
  }
  async shot(app, what = '') {
    const file = `${this.name}-${String(++this.pictures).padStart(2, '0')}${what ? '-' + what : ''}.jpg`.replace(/[^\w.-]+/g, '-');
    try { await app.picture(path.join(out, 'pictures', file)); this.log.push({ id: this.id, picture: file }); } catch (e) { this.log.push({ id: this.id, step: `no picture: ${e.message}` }); }
  }
}


const server = await serve(root);
let browser = await launch(browserName);
const results = [];
for (const part of parts) {
  const { default: tries } = await import(`./tries/${part}.mjs`);
  for (const [index, one] of tries.entries()) {
    if (index % shards !== shard - 1) continue;
    if (!only.test(`${part} ${one.name} ${one.ids.join(' ')}`)) continue;
    for (let attempt = 1; attempt <= +arg('attempts', 2); attempt++) {
      const t = new Try(one.name, one.ids);
      const apps = [];
      const open = async (o = {}) => { const a = await App.open(browser, server.url, o); apps.push(a); return a; };
      const start = Date.now();
      let crash = null;
      console.log(`[${browserName}] ${part}: ${one.name}${attempt > 1 ? ' (again)' : ''}`);
      let timer;
      try {
        await Promise.race([
          one.run(t, open),
          new Promise((_, no) => { timer = setTimeout(() => no(new Error(`took longer than ${limit / 1000} s`)), one.limit ?? limit); }),
        ]);
      } catch (e) {
        crash = String(e.stack ?? e).split('\n').slice(0, 6).join('\n');
        t.ok('the try could be walked to its end', false, crash);
      }
      clearTimeout(timer);
      if (crash || t.log.some((l) => l.ok === false)) {
        for (const a of apps) {
          await t.shot(a, 'at-the-end').catch(() => {});
          fs.mkdirSync(path.join(out, 'pages'), { recursive: true });
          fs.writeFileSync(path.join(out, 'pages', `${one.name.replace(/[^\w.-]+/g, '-')}.txt`), await a.dump(true).catch(() => 'no page'));
        }
      }
      t.id = one.ids[0];
      // Playwright puts a style of its own into the page for each picture, and
      // the page's strict policy refuses it: that many of these are ours.
      let ours = apps.reduce((n, a) => n + (a.pictures ?? 0), 0);
      const noise = apps.flatMap((a) => a.errors).filter((e) => e.kind !== 'warning' && e.kind !== 'outside' && !(/^Refused to apply a stylesheet/.test(e.text) && ours-- > 0));
      if (!one.noisy) t.ok('nothing went wrong in the console', !noise.length, noise.map((e) => `${e.kind}: ${e.text}`).join('\n').slice(0, 1200));
      const outside = [...new Set(apps.flatMap((a) => a.errors).filter((e) => e.kind === 'outside').map((e) => e.text))];
      const asked = outside.filter((u) => !(one.reaches ?? /^$/).test(u));
      t.ok('nothing was asked of another website', !asked.length, asked.join('\n'));
      for (const a of apps) await a.close().catch(() => {});
      const bad = t.log.filter((l) => l.ok === false).length;
      const result = { part, name: one.name, ids: one.ids, browser: browserName, attempt, seconds: Math.round((Date.now() - start) / 1000), good: !bad, outside, log: t.log };
      const old = results.findIndex((r) => r.name === one.name);
      if (old >= 0) results.splice(old, 1);
      results.push(result);
      fs.mkdirSync(out, { recursive: true });
      fs.writeFileSync(path.join(out, `results-${browserName}-${parts.join('-')}-${shard}.json`), JSON.stringify(results, null, 1));
      console.log(`  ${bad ? `✗ ${bad} wrong` : '✓'} (${t.log.filter((l) => l.check).length} checks, ${result.seconds} s)`);
      if (!browser.isConnected()) browser = await launch(browserName);
      if (!bad) break;
    }
  }
}
await browser.close().catch(() => {});
server.close();
const bad = results.filter((r) => !r.good);
console.log(`\n${results.length} tries, ${results.length - bad.length} good, ${bad.length} not${bad.length ? ': ' + bad.map((r) => r.name).join(', ') : ''}`);
void sleep; void here;
process.exit(bad.length && !process.argv.includes('--calm') ? 1 : 0);
