// The whole app in a real browser: coming from the unencrypted web build, the
// gate, looking around, the passphrase, a second tab and erasing.
//   node tool/web/app_check.mjs <chromium|webkit> <old build> <new build> <pictures>
// The old build is lib/main_shots.dart from before the encrypted store: it
// writes months of made-up records the way that build did.
import { createRequire } from 'node:module';
import http from 'node:http';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

const [engine, oldBuild, newBuild, shots = 'build/web-shots'] = process.argv.slice(2);
const require = createRequire(path.resolve(process.env.PLAYWRIGHT || '.') + '/');
let pw;
try { pw = require('playwright'); } catch { pw = require('playwright-core'); }
fs.mkdirSync(shots, { recursive: true });

let root = newBuild;
const types = { '.html': 'text/html', '.js': 'text/javascript', '.json': 'application/json', '.wasm': 'application/wasm', '.png': 'image/png', '.webp': 'image/webp' };
const server = http.createServer((req, res) => {
  const name = decodeURIComponent(req.url.split('?')[0]).replace(/^\/app\//, '/').replace(/\/$/, '/index.html');
  const file = path.join(root, name);
  if (!fs.existsSync(file)) { res.statusCode = 404; return res.end(); }
  res.setHeader('content-type', types[path.extname(file)] || 'application/octet-stream');
  res.setHeader('cache-control', 'no-store');
  fs.createReadStream(file).pipe(res);
});
await new Promise((done) => server.listen(0, '127.0.0.1', done));
const base = `http://localhost:${server.address().port}/app/`;

let failed = 0, count = 0;
const check = (name, ok, detail = '') => {
  count++;
  if (!ok) failed++;
  console.log(`${ok ? 'ok  ' : 'FAIL'} ${name}${detail === '' ? '' : `: ${JSON.stringify(detail).slice(0, 700)}`}`);
};
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const profiles = [];
const newProfile = () => { const p = fs.mkdtempSync(path.join(os.tmpdir(), 'cc-app-')); profiles.push(p); return p; };
const iphone = 'Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.5 Mobile/15E148 Safari/604.1';
const launch = (profile, extra = {}) => pw[engine].launchPersistentContext(profile, {
  headless: true, viewport: { width: 390, height: 844 }, deviceScaleFactor: 2,
  ...(engine === 'chromium' ? { executablePath: process.env.CHROME || undefined, args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] } : {}),
  ...extra,
});

async function open(context, page) {
  const p = page ?? await context.newPage();
  if (!page) {
    p.log = [];
    p.on('console', (m) => p.log.push(m.text()));
    p.on('pageerror', (e) => p.log.push(`page error: ${e.name} ${e.message} ${e.stack || ''}`.slice(0, 400)));
    await p.addInitScript(() => addEventListener('error', (e) => console.log(`uncaught ${e.error?.dartException ?? e.error ?? e.message}`)));
    await p.goto(base);
  } else {
    await p.reload();
  }
  await p.waitForSelector('flt-semantics-placeholder', { state: 'attached', timeout: 90000 });
  await p.evaluate(() => {
    const e = document.querySelector('flt-semantics-placeholder'), r = e.getBoundingClientRect();
    e.dispatchEvent(new MouseEvent('click', { bubbles: true, clientX: r.left + r.width / 2, clientY: r.top + r.height / 2 }));
  });
  return p;
}
const words = (p) => p.evaluate(() => [...document.querySelectorAll('flt-semantics, flt-semantics input')].map((e) => e.getAttribute('aria-label') || [...e.childNodes].filter((n) => n.nodeType === 3 || /^(SPAN|H\d)$/.test(n.tagName)).map((n) => n.textContent).join(' ')).filter(Boolean).join('\n'));
async function sees(p, text, timeout = 25000) {
  const end = Date.now() + timeout;
  while (Date.now() < end) {
    if ((await words(p).catch(() => '')).includes(text)) return true;
    await sleep(150);
  }
  return false;
}
async function press(p, label) {
  await sees(p, label, 4000);
  await reach(p, label);
  if (!await sees(p, label)) throw new Error(`not on the page: ${label}\n${(await words(p)).slice(0, 600)}`);
  const spot = await p.evaluate((label) => {
    const said = (e) => ((e.getAttribute('aria-label') || '') + ' ' + [...e.childNodes].filter((n) => n.nodeType === 3 || /^(SPAN|H\d)$/.test(n.tagName)).map((n) => n.textContent).join(' ')).trim();
    const rows = [...document.querySelectorAll('flt-semantics')];
    const buttons = (test) => rows.filter((e) => test(said(e))).sort((a, b) => (b.getAttribute('role') === 'button') - (a.getAttribute('role') === 'button'));
    const e = buttons((t) => t.split('\n')[0] === label)[0] || buttons((t) => t.startsWith(label))[0];
    if (!e) return null;
    const r = e.getBoundingClientRect();
    return [r.x + r.width / 2, r.y + r.height / 2];
  }, label);
  if (!spot) throw new Error(`nothing to press: ${label}`);
  await sleep(250);
  await p.mouse.click(...spot);
  await sleep(500);
}
async function fill(p, index, text) {
  for (let i = 0; i < 4; i++) {
    const spot = await p.evaluate((i) => { const r = document.querySelectorAll('flt-semantics input')[i]?.getBoundingClientRect(); return r && [r.x + r.width / 3, r.y + r.height / 2]; }, index);
    if (!spot) throw new Error(`no field ${index}`);
    await p.mouse.click(...spot);
    await sleep(500);
    await p.keyboard.type(text, { delay: 15 });
    await sleep(300);
    if (await p.evaluate((i) => document.querySelectorAll('flt-semantics input')[i]?.value, index) === text) return;
    // The page was still on its way in and the letters went nowhere.
    await p.keyboard.press('ControlOrMeta+A');
    await p.keyboard.press('Backspace');
  }
  throw new Error(`field ${index} did not take the text`);
}
const picture = (p, name) => p.screenshot({ path: path.join(shots, `${engine}-${name}.png`) });
// Moves the page until something with this label is on it.
async function reach(p, label) {
  for (let i = 0; i < 24; i++) {
    // Clear of the bars at the top and the bottom.
    const there = await p.evaluate((label) => [...document.querySelectorAll('flt-semantics')].some((e) => {
      const t = (e.getAttribute('aria-label') || '') + [...e.childNodes].filter((n) => n.nodeType === 3 || /^(SPAN|H\d)$/.test(n.tagName)).map((n) => n.textContent).join(' ');
      const r = e.getBoundingClientRect();
      return t.trim().startsWith(label) && r.height > 0 && r.top > 90 && r.bottom < innerHeight - 30;
    }), label);
    if (there) return;
    await p.mouse.move(195, 500); await p.mouse.wheel(0, i < 12 ? 350 : -350); await sleep(400);
  }
}
// The address never changes, so pages are opened the way people do it.
const settings = async (p) => {
  for (let i = 0; i < 4 && !(await words(p)).includes('Settings'); i++) { await p.mouse.move(195, 400); await p.mouse.wheel(0, -3000); await sleep(400); }
  await press(p, 'Settings');
  await sees(p, 'Search settings');
};

const everything = (p) => p.evaluate(async () => {
  const text = (v) => v instanceof Uint8Array ? String.fromCharCode(...v.slice(0, 100000)) : String(v);
  const out = [document.title, document.cookie, location.href];
  for (const s of [localStorage, sessionStorage]) for (let i = 0; i < s.length; i++) out.push(`${s.key(i)}=${s.getItem(s.key(i))}`);
  // The program's own files are the same for everybody.
  for (const name of (await caches.keys()).filter((n) => !n.startsWith('cyclecare-app-'))) for (const r of await (await caches.open(name)).keys()) out.push(r.url);
  let rows = 0;
  for (const { name } of await indexedDB.databases()) {
    const db = await new Promise((ok) => { const r = indexedDB.open(name); r.onsuccess = () => ok(r.result); });
    for (const s of db.objectStoreNames) {
      const all = (what) => new Promise((ok) => { const r = db.transaction(s).objectStore(s)[what](); r.onsuccess = () => ok(r.result); });
      for (const k of await all('getAllKeys')) out.push(String(k));
      for (const v of await all('getAll')) { rows++; out.push(text(v)); }
    }
    db.close();
  }
  return { text: out.join('\n'), rows, local: Object.keys(localStorage) };
});
const personal = ['Ava', 'cramps', 'Cramps', 'daily_logs', 'periods.v1', 'startDate', 'mood', 'profileName', 'argon2'];
const readable = (all) => personal.filter((w) => all.text.includes(w));

async function part(name, work) {
  if (process.env.ONLY && !name.includes(process.env.ONLY)) return;
  console.log(`\n${name}`);
  let p;
  try { await work((page) => { p = page; }); } catch (e) {
    check(name, false, String(e.message || e));
    if (p) { await picture(p, `failed-${name.replace(/\W+/g, '-')}`).catch(() => {}); console.log((await words(p).catch(() => '')).slice(0, 900)); console.log(p.log?.slice(-6).join('\n')); }
  }
}

await part('Update from the unencrypted build', async (now) => {
  const profile = newProfile();
  root = oldBuild;
  let c = await launch(profile);
  let p = await open(c); now(p);
  await sees(p, 'Calendar');
  const before = await everything(p);
  check('the old build kept readable records', readable(before).length > 4, readable(before));
  await c.close();
  root = newBuild;
  c = await launch(profile);
  // As from the Dock or the home screen, or Safari is asked about its tab.
  await c.addInitScript(() => Object.defineProperty(navigator, 'standalone', { value: true }));
  p = await open(c); now(p);
  check('the new build opens on Today', await sees(p, 'Calendar'));
  await sleep(1500);
  await picture(p, 'after-update');
  const after = await everything(p);
  check('nothing readable is left', readable(after).length === 0, { found: readable(after), rows: after.rows, localStorage: after.local });
  check('nothing personal in the console', !personal.some((w) => p.log.join('\n').includes(w)), [...new Set(p.log)].filter((l) => !l.includes('WebGL')).slice(0, 5));
  await p.reload(); await open(c, p);
  check('and the records are there at the next start', await sees(p, 'Calendar'));

  await settings(p);
  await reach(p, 'Privacy and lock');
  await press(p, 'Privacy and lock');
  check('the lock page says what each lock does', await sees(p, 'The PIN stops someone who picks up your phone.'));
  await picture(p, 'lock-page');
  await reach(p, 'Passphrase');
  await press(p, 'Passphrase');
  await sees(p, 'Lock my records');
  await fill(p, 0, 'purple tram sings');
  await fill(p, 1, 'purple tram sings');
  await picture(p, 'passphrase');
  await press(p, 'Lock my records');
  check('the records are locked', await sees(p, 'On. Needed each time CycleCare starts.', 30000));
  await open(c, p);
  check('the next start asks for it', await sees(p, 'Your records are locked'));
  await picture(p, 'locked');
  await fill(p, 0, 'purple tram singt');
  await press(p, 'Open');
  check('a wrong one is refused', await sees(p, 'That is not your passphrase'));
  await p.keyboard.press('ControlOrMeta+A').catch(() => {});
  await open(c, p); await sees(p, 'Your records are locked');
  await fill(p, 0, 'purple tram sings');
  await press(p, 'Open');
  check('the right one opens Today', await sees(p, 'Calendar', 30000));

  const second = await open(c);
  check('a second tab says so', await sees(second, 'Open in another tab'));
  await picture(second, 'second-tab');
  await second.close();

  await settings(p);
  await reach(p, 'Your data');
  await press(p, 'Your data');
  check('the browser\'s answer is shown', await sees(p, 'your records'));
  await picture(p, 'your-data');
  await reach(p, 'Erase everything');
  await press(p, 'Erase everything');
  await sees(p, 'This cannot be undone.');
  await reach(p, 'Type ERASE to confirm');
  await fill(p, 0, 'ERASE');
  await reach(p, 'Erase everything');
  await press(p, 'Erase everything');
  check('after erasing it starts over', await sees(p, 'Before you start', 30000));
  const gone = await everything(p);
  check('nothing personal is left', readable(gone).length === 0 && gone.local.every((k) => ['cyclecare-kept', 'cc-web-look'].includes(k)), { rows: gone.rows, local: gone.local });
  await picture(p, 'before-you-start');
  await press(p, 'Start');
  check('the welcome page follows', await sees(p, 'Welcome to CycleCare'));
  console.log(`note errors nobody caught: ${JSON.stringify([...new Set(p.log.filter((l) => l.startsWith('uncaught')))])}`);
  await c.close();
});

await part('An iPhone tab', async (now) => {
  const c = await launch(newProfile(), { userAgent: iphone });
  const p = await open(c); now(p);
  check('it asks for the home screen', await sees(p, 'Put CycleCare on your home screen'));
  await picture(p, 'gate-iphone');
  await press(p, 'Just look around');
  check('example records open', await sees(p, 'Example records. Nothing you add is kept.') && await sees(p, 'Calendar'));
  await sleep(1500);
  await picture(p, 'look-around');
  const all = await everything(p);
  check('and nothing at all is stored', all.rows === 0 && all.local.length === 0, { rows: all.rows, local: all.local });
  await press(p, 'Leave');
  await p.waitForSelector('flt-semantics-placeholder', { state: 'attached', timeout: 60000 });
  await open(c, p);
  check('leaving leads back to the gate', await sees(p, 'Put CycleCare on your home screen'));
  await c.close();
});

for (const profile of profiles) fs.rmSync(profile, { recursive: true, force: true });
console.log(`\n${engine}: ${count - failed} of ${count} as they should be`);
server.close();
process.exit(failed ? 1 : 0);
