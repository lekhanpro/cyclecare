// A page, a person with a finger, and releases to hand out. For the checks in
// this folder; they run in Chromium here and in WebKit on GitHub.
import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';

const require = createRequire(process.env.PLAYWRIGHT_FROM ?? path.join(process.cwd(), 'package.json'));

export const sleep = (ms) => new Promise((ok) => setTimeout(ok, ms));
export const IPHONE =
  'Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/27.2 Mobile/15E148 Safari/604.1';

export async function launch(name) {
  return require('playwright-core')[name].launch({
    executablePath: name === 'chromium' ? process.env.CHROMIUM : undefined,
    args: name === 'chromium' ? ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist', '--autoplay-policy=user-gesture-required'] : [],
  });
}

const two = (n) => String(n).padStart(2, '0');
const day = (ago) => {
  const d = new Date();
  const at = new Date(d.getFullYear(), d.getMonth(), d.getDate() - ago);
  return `${at.getFullYear()}-${two(at.getMonth() + 1)}-${two(at.getDate())}T00:00:00.000`;
};
/// Nobody's records: four cycles, set up and ready.
export const seed = () => ({
  'cyclecare.preferences.v1': { averageCycleLength: 28, averagePeriodLength: 5, profileName: 'Ava', profileBirthYear: 1998, onboardingCompleted: true },
  'cyclecare.periods.v1': [106, 78, 50, 22].map((ago, i) => ({ id: `p${i}`, startDate: day(ago), endDate: day(ago - 4), flow: 'medium', symptoms: [], notes: '' })),
});

export async function open(browser, url, { width = 390, height = 844, dark = false, installed = true, records = false, iphone = true, extra, more = {}, first = true } = {}) {
  const context = await browser.newContext({
    viewport: { width, height }, deviceScaleFactor: 2, isMobile: true, hasTouch: true, locale: 'en-GB', acceptDownloads: true,
    colorScheme: dark ? 'dark' : 'light', userAgent: iphone ? IPHONE : undefined, timezoneId: 'Asia/Kolkata',
  });
  await context.addInitScript(({ installed, iphone, records }) => {
    if (iphone) {
      Object.defineProperty(navigator, 'vendor', { get: () => 'Apple Computer, Inc.' });
      Object.defineProperty(navigator, 'maxTouchPoints', { get: () => 5 });
    }
    Object.defineProperty(navigator, 'standalone', { get: () => installed });
    if (records && !sessionStorage.getItem('seeded')) {
      sessionStorage.setItem('seeded', '1');
      for (const [k, v] of Object.entries(records)) localStorage.setItem('flutter.' + k, JSON.stringify(JSON.stringify(v)));
    }
  }, { installed, iphone, records: records ? { ...seed(), ...more } : null });
  if (extra) await context.addInitScript(extra);
  const page = await context.newPage();
  const seen = { console: [], outside: [] };
  page.on('console', (m) => { if (['error', 'warning'].includes(m.type())) seen.console.push(m.text().slice(0, 300)); });
  page.on('pageerror', (e) => seen.console.push('pageerror ' + String(e).slice(0, 400)));
  context.on('request', (r) => { if (!/^(http:\/\/localhost|blob:|data:)/.test(r.url())) seen.outside.push(r.url()); });
  const app = new App(page, context, seen, { width, height, url });
  if (first) await app.start();
  return app;
}

export class App {
  constructor(page, context, seen, size) { Object.assign(this, { page, context, seen }, size); }

  async start() {
    const at = Date.now();
    await this.page.goto(this.url);
    await this.drawn();
    this.startTook = Date.now() - at;
  }
  async again() { await this.page.reload(); await this.drawn(); }

  async drawn() {
    await this.page.waitForFunction(() => !document.getElementById('start') && document.querySelector('flt-semantics-placeholder, flt-semantics'), null, { timeout: 90000 });
    // Flutter tells screen readers what is there only once one asks. The tree
    // is for reading; fingers go past it to the app.
    await this.page.evaluate(() => {
      const e = document.querySelector('flt-semantics-placeholder');
      if (!e) return;
      const r = e.getBoundingClientRect();
      e.dispatchEvent(new MouseEvent('click', { bubbles: true, clientX: r.left + r.width / 2, clientY: r.top + r.height / 2 }));
      const sheet = new CSSStyleSheet();
      sheet.replaceSync('flt-semantics-host, flt-semantics-host * { pointer-events: none !important; }');
      document.adoptedStyleSheets = [...document.adoptedStyleSheets, sheet];
    });
    await sleep(1200);
  }

  async nodes() {
    return this.page.evaluate(() => [...document.querySelectorAll('flt-semantics, flt-semantics input, flt-semantics textarea')].map((e) => {
      const own = [...e.childNodes].filter((n) => n.nodeType === 3 || (n.nodeType === 1 && !/^(FLT-SEMANTICS|INPUT|TEXTAREA)/.test(n.tagName) && !n.querySelector('flt-semantics'))).map((n) => n.textContent).join(' ').trim();
      const r = e.getBoundingClientRect();
      return { label: e.getAttribute('aria-label') || own, role: e.matches('input,textarea') ? 'field' : e.getAttribute('role') ?? '', on: e.getAttribute('aria-checked') ?? e.getAttribute('aria-selected'), x: r.x, y: r.y, w: r.width, h: r.height };
    }).filter((n) => n.label || n.role === 'field'));
  }
  async text() { return (await this.nodes()).map((n) => n.label).join('\n'); }
  async find(want) {
    // Buttons keep words together with spaces that do not break.
    const plain = (s) => s.replace(/[\s\u00a0\u200b\u2060]+/g, ' ').trim();
    const fits = want instanceof RegExp ? (s) => want.test(plain(s)) || want.test(s) : (s) => plain(s) === want || plain(s.split('\n')[0]) === want;
    const all = (await this.nodes()).filter((n) => fits(n.label) && n.w > 0);
    // The innermost: a group may carry the words of what is in it.
    return all.sort((a, b) => a.w * a.h - b.w * b.h)[0];
  }
  async wait(want, ms = 12000) {
    for (const end = Date.now() + ms; Date.now() < end; await sleep(120)) {
      const node = await this.find(want);
      if (node) return node;
    }
    if (process.env.GITHUB_ACTIONS) console.log('      ' + JSON.stringify((await this.nodes()).filter((n) => String(want).includes(n.label.slice(0, 8)))));
    throw new Error(`not on the page: ${want}\n${(await this.text()).slice(-1200)}`);
  }
  async gone(want, ms = 8000) {
    for (const end = Date.now() + ms; Date.now() < end; await sleep(120)) if (!(await this.find(want))) return;
    throw new Error(`still on the page: ${want}`);
  }
  /// Brings it into view with a finger and presses it.
  async press(want) {
    // A long page is built as it is scrolled.
    for (let i = 0; i < 26 && !(await this.find(want)); i++) {
      const [from, to] = i < 11 ? [0.72, 0.3] : [0.3, 0.72]; // Down, then all the way up.
      if (i) await this.drag(this.width / 2 + 30, this.height * from, this.width / 2 + 30, this.height * to);
      await sleep(i ? 500 : 1500);
    }
    let node = await this.wait(want);
    for (let i = 0; i < 25 && (node.y + node.h / 2 < 90 || node.y + node.h / 2 > this.height - 190); i++) {
      const by = Math.max(-380, Math.min(380, node.y + node.h / 2 - this.height / 2));
      const before = node.y;
      await this.drag(this.width / 2, this.height / 2 + by / 2, this.width / 2, this.height / 2 - by / 2);
      await sleep(350);
      node = await this.wait(want);
      if (Math.abs(node.y - before) < 2) break;
    }
    // Cards that run sideways.
    for (let i = 0; i < 6 && node.x + node.w / 2 > this.width - 30; i++) {
      await this.drag(this.width * 0.8, node.y + node.h / 2, this.width * 0.25, node.y + node.h / 2);
      await sleep(500);
      node = await this.wait(want);
    }
    await sleep(400);
    node = (await this.find(want)) ?? node; // Where it came to rest.
    await this.page.touchscreen.tap(node.x + node.w / 2, node.y + node.h / 2);
    await sleep(500);
    return node;
  }
  async drag(x1, y1, x2, y2) {
    await this.page.evaluate(async ([x1, y1, x2, y2]) => {
      const on = document.elementFromPoint(x1, y1);
      const send = (type, x, y) => on.dispatchEvent(new PointerEvent(type, { pointerId: 9, pointerType: 'touch', isPrimary: true, bubbles: true, cancelable: true, composed: true, clientX: x, clientY: y, button: type === 'pointermove' ? -1 : 0, buttons: type === 'pointerup' ? 0 : 1 }));
      send('pointerdown', x1, y1);
      for (let i = 1; i <= 16; i++) { send('pointermove', x1 + ((x2 - x1) * i) / 16, y1 + ((y2 - y1) * i) / 16); await new Promise((r) => setTimeout(r, 12)); }
      await new Promise((r) => setTimeout(r, 90));
      send('pointerup', x2, y2);
    }, [x1, y1, x2, y2]);
  }
  /// What the service worker says is there.
  async release() {
    return this.page.evaluate(async () => {
      const r = await navigator.serviceWorker.getRegistration();
      if (!r?.active) return null;
      const c = new MessageChannel();
      const answer = new Promise((ok) => (c.port1.onmessage = (e) => ok(e.data.answer)));
      r.active.postMessage({ order: 'report' }, [c.port2]);
      return answer;
    });
  }
  async until(what, ms = 90000) {
    for (const end = Date.now() + ms; Date.now() < end; await sleep(250)) {
      const r = await this.release();
      if (r && what(r)) return r;
    }
    throw new Error('the service worker did not get there: ' + JSON.stringify(await this.release()));
  }
  async look() {
    await this.page.evaluate(async () => {
      const r = await navigator.serviceWorker.getRegistration();
      const c = new MessageChannel();
      const answer = new Promise((ok) => (c.port1.onmessage = ok));
      r.active.postMessage({ order: 'look' }, [c.port2]);
      return answer.then((e) => e.data);
    });
  }
  build() { return this.page.evaluate(() => document.querySelector('meta[name=cyclecare-build]').content); }
  shot(file) { return this.page.screenshot({ path: file }); }
  close() { return this.context.close(); }
}

const sha = (data) => crypto.createHash('sha256').update(data).digest('hex');

/// Another release made from the built one. [break] lists files that arrive as
/// listed but cannot run, for a release that was broken when it was made.
export function makeRelease(from, to, { version, changes, ruin = [], inject = '' }) {
  fs.rmSync(to, { recursive: true, force: true });
  fs.cpSync(from, to, { recursive: true });
  const app = path.join(to, 'app');
  const list = JSON.parse(fs.readFileSync(path.join(app, 'files.json')));
  const put = (name, data) => {
    fs.writeFileSync(path.join(app, name), data);
    Object.assign(list.files[name], { size: Buffer.byteLength(data), sha256: sha(data) });
  };
  for (const name of ruin) put(name, 'throw new Error("a release that cannot start");');
  const build = sha(version + JSON.stringify(changes) + ruin + inject).slice(0, 16);
  // One picture changes as well, so the release has more than a new page.
  const picture = 'assets/assets/launcher/classic.png';
  put(picture, Buffer.concat([fs.readFileSync(path.join(app, picture)), Buffer.from(version)]));
  put('index.html', fs.readFileSync(path.join(app, 'index.html'), 'utf8').replace(/(cyclecare-build" content=")[^"]*/, `$1${build}`)
    .replace('<script src="flutter_bootstrap.js">', `${inject}$&`));
  Object.assign(list, { build, version, changes });
  fs.writeFileSync(path.join(app, 'files.json'), JSON.stringify(list));
  return build;
}

export class Checks {
  constructor(out) { this.out = out; this.results = []; fs.mkdirSync(out, { recursive: true }); }
  async run(name, work) {
    const at = Date.now();
    try {
      const said = await work();
      this.results.push({ name, ok: true, said });
      console.log(`ok    ${name}  (${((Date.now() - at) / 1000).toFixed(1)} s)${said ? '  ' + (typeof said === 'string' ? said : JSON.stringify(said)) : ''}`);
    } catch (e) {
      this.results.push({ name, ok: false, said: String(e.message) });
      console.log(`FAIL  ${name}\n      ${String(e.stack).split('\n').slice(0, 12).join('\n      ')}`);
    }
  }
  done() {
    fs.writeFileSync(path.join(this.out, 'results.json'), JSON.stringify(this.results, null, 1));
    const failed = this.results.filter((r) => !r.ok).length;
    console.log(`\n${this.results.length - failed} of ${this.results.length} passed`);
    process.exitCode = failed ? 1 : 0;
  }
}
export const must = (ok, words) => { if (!ok) throw new Error(words); };
