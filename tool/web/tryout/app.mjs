// Opens the built web app in a real browser and lets a script press and read
// it the way a person would: through what Flutter tells screen readers.
import { createRequire } from 'node:module';
import fs from 'node:fs';
import http from 'node:http';
import path from 'node:path';

/** From PLAYWRIGHT_FROM, so that the project itself needs no node packages. */
const playwright = () => createRequire(process.env.PLAYWRIGHT_FROM ?? path.join(process.cwd(), 'package.json'))('playwright-core');

const TYPES = {
  '.html': 'text/html', '.js': 'text/javascript', '.mjs': 'text/javascript',
  '.wasm': 'application/wasm', '.json': 'application/json', '.png': 'image/png',
  '.webp': 'image/webp', '.css': 'text/css', '.svg': 'image/svg+xml',
  '.ttf': 'font/ttf', '.otf': 'font/otf', '.frag': 'text/plain',
  '.webmanifest': 'application/manifest+json', '.mp3': 'audio/mpeg',
  '.m4a': 'audio/mp4', '.ogg': 'audio/ogg', '.wav': 'audio/wav',
};

/** Serves [root] under /app/, as GitHub Pages will. */
export async function serve(root, port = 0) {
  const server = http.createServer((req, res) => {
    let p = decodeURIComponent(new URL(req.url, 'http://x').pathname);
    if (p === '/') { res.writeHead(302, { location: '/app/' }); return res.end(); }
    if (!p.startsWith('/app/')) { res.writeHead(404); return res.end(); }
    p = p.slice(5) || 'index.html';
    const file = path.join(root, p);
    if (!file.startsWith(root) || !fs.existsSync(file) || !fs.statSync(file).isFile()) {
      res.writeHead(404); return res.end('not found');
    }
    res.writeHead(200, {
      'content-type': TYPES[path.extname(file)] ?? 'application/octet-stream',
      'cache-control': 'no-cache',
    });
    fs.createReadStream(file).pipe(res);
  });
  await new Promise((ok) => server.listen(port, '127.0.0.1', ok));
  return { url: `http://localhost:${server.address().port}/app/`, close: () => server.close() };
}

export async function launch(name = 'chromium') {
  const type = playwright()[name];
  const args = name === 'chromium'
    ? (process.env.GPU
        ? [`--use-angle=${process.env.GPU}`, '--enable-gpu', '--ignore-gpu-blocklist']
        : ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'])
    : [];
  return type.launch({
    executablePath: name === 'chromium' ? process.env.CHROMIUM : undefined,
    args,
  });
}

export const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

/** One person with one browser. */
export class App {
  constructor(page, context, log) {
    this.page = page;
    this.context = context;
    this.errors = log;
    this.pictures = 0;
  }

  static async open(browser, url, {
    seed = {}, width = 390, height = 844, dark = false, reducedMotion = false,
    textScale = 1, wait = true, hash = '', semantics = true, storageState, name = browser.browserType().name(),
    clock, share = true, iphone = true, reader = false, worker = true,
  } = {}) {
    const context = await browser.newContext({
      viewport: { width, height },
      deviceScaleFactor: +(process.env.DPR ?? 2),
      isMobile: true,
      hasTouch: true,
      colorScheme: dark ? 'dark' : 'light',
      reducedMotion: reducedMotion ? 'reduce' : 'no-preference',
      locale: 'en-GB',
      acceptDownloads: true,
      // A page kept by its service worker is what people have; a pretend server
      // on another address can only stand in without it.
      serviceWorkers: worker ? 'allow' : 'block',
      storageState,
      userAgent: iphone
        ? 'Mozilla/5.0 (iPhone; CPU iPhone OS 26_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.5 Mobile/15E148 Safari/604.1'
        : undefined,
    });
    if (name === 'chromium') await context.grantPermissions(['clipboard-read', 'clipboard-write']);
    const page = await context.newPage();
    const log = [];
    const note = (kind, text) => log.push({ kind, text: String(text).slice(0, 1500), at: Date.now() });
    page.on('console', (m) => { if (m.type() === 'error' || m.type() === 'warning') note(m.type(), m.text()); });
    page.on('pageerror', (e) => note('pageerror', e.stack ?? e));
    page.on('requestfailed', (r) => note('requestfailed', `${r.url()} ${r.failure()?.errorText}`));
    page.on('response', (r) => { if (r.status() >= 400) note('http', `${r.status()} ${r.url()}`); });
    const origin = new URL(url).origin;
    page.on('request', (r) => {
      const u = r.url();
      if (!u.startsWith(origin) && !u.startsWith('blob:') && !u.startsWith('data:')) note('outside', u);
    });
    await page.addInitScript(({ seed, textScale, share, iphone }) => {
      // Every drawing surface, so that a try can take them away.
      window.__surfaces = [];
      for (const K of [window.HTMLCanvasElement, window.OffscreenCanvas]) {
        if (!K) continue;
        const get = K.prototype.getContext;
        K.prototype.getContext = function (kind, ...more) {
          const c = get.call(this, kind, ...more);
          if (c && /^webgl/.test(kind) && !window.__surfaces.includes(c)) window.__surfaces.push(c);
          return c;
        };
      }
      if (iphone) {
        Object.defineProperty(navigator, 'platform', { get: () => 'iPhone' });
        Object.defineProperty(navigator, 'maxTouchPoints', { get: () => 5 });
        // On the home screen, where the app is meant to live.
        Object.defineProperty(navigator, 'standalone', { get: () => true });
      }
      try {
        // The mark outlives a restart, but not "Erase everything".
        if (!window.name.includes('tryout-seeded')) {
          for (const [k, v] of Object.entries(seed)) localStorage.setItem('flutter.' + k, JSON.stringify(v));
          window.name = 'tryout-seeded';
        }
      } catch { return; /* an empty page without storage */ }
      if (textScale !== 1) {
        const set = () => document.documentElement && (document.documentElement.style.fontSize = `${16 * textScale}px`);
        set(); document.addEventListener('DOMContentLoaded', set);
      }
      // Scrolling there would push the app's own scrolling around.
      window.addEventListener('scroll', (e) => { if (e.target?.closest?.('flt-semantics-host')) e.stopImmediatePropagation(); }, true);
      window.__opened = [];
      window.open = (u) => { window.__opened.push(String(u)); return { closed: false, focus() {}, close() {}, opener: null }; };
      window.__copied = null;
      if (navigator.clipboard) {
        const write = navigator.clipboard.writeText?.bind(navigator.clipboard);
        navigator.clipboard.writeText = async (x) => { window.__copied = x; try { await write?.(x); } catch {} };
        const read = navigator.clipboard.readText?.bind(navigator.clipboard);
        navigator.clipboard.readText = async () => window.__copied ?? (await read?.());
      }
      window.__shared = [];
      if (share) {
        navigator.canShare = () => true;
        navigator.share = async (d) => {
          const files = [];
          for (const f of d.files ?? []) files.push({ name: f.name, type: f.type, size: f.size, bytes: Array.from(new Uint8Array(await f.arrayBuffer())) });
          window.__shared.push({ title: d.title, text: d.text, url: d.url, files });
        };
      } else {
        try { delete Navigator.prototype.share; delete Navigator.prototype.canShare; } catch {}
      }
      // Safari has none.
      if (iphone) { try { delete Navigator.prototype.vibrate; } catch {} }
      const vib = []; window.__vibrations = vib;
      if ('vibrate' in navigator) navigator.vibrate = (x) => { vib.push(x); return true; };
    }, { seed, textScale, share, iphone });
    if (clock) await page.clock.install({ time: clock });
    const app = new App(page, context, log);
    app.reader = reader; app.url = url; app.browserName = name; app.width = width; app.height = height;
    await page.goto(url + hash);
    if (semantics) await app.semantics();
    if (wait) await app.settle(1500);
    return app;
  }

  /** Turns on what Flutter tells screen readers. */
  async semantics(timeout = 90000) {
    const end = Date.now() + timeout;
    for (;;) {
      const there = await this.page.evaluate(() => {
        if (document.querySelector('flt-semantics-host flt-semantics')) return true;
        const e = document.querySelector('flt-semantics-placeholder');
        // On phones Flutter wants the tap in the very middle, as VoiceOver does it.
        const r = e?.getBoundingClientRect();
        e?.dispatchEvent(new MouseEvent('click', { bubbles: true, clientX: r.left + r.width / 2, clientY: r.top + r.height / 2 }));
        return false;
      }).catch(() => false);
      if (there) break;
      if (Date.now() > end) throw new Error('the app did not start');
      await sleep(700);
    }
    // Only read there. Fingers must reach the app itself, as they do for
    // everyone without a screen reader.
    if (!this.reader) {
      await this.page.evaluate(() => {
        const sheet = new CSSStyleSheet();
        sheet.replaceSync('flt-semantics-host, flt-semantics-host * { pointer-events: none !important; overflow: visible !important; }');
        document.adoptedStyleSheets = [...document.adoptedStyleSheets, sheet];
        if (getComputedStyle(document.querySelector('flt-semantics-host')).pointerEvents !== 'none') throw new Error('the harness could not step aside');
      });
    }
  }

  /** Waits until what is on the page has stopped changing. */
  async settle(ms = 350, max = 6000, pictures = 4) {
    const start = Date.now();
    let last = '', since = Date.now(), drawn = 0;
    // Still means still over a few pictures as well: a machine without a
    // graphics card needs half a second for one.
    await this.page.evaluate(() => { if (window.__frames === undefined) { window.__frames = 0; const f = () => { window.__frames++; requestAnimationFrame(f); }; f(); } }).catch(() => {});
    const frames = () => this.page.evaluate(() => window.__frames ?? 0).catch(() => 0);
    while (Date.now() - start < max) {
      const now = await this.page.evaluate(() => {
        const h = document.querySelector('flt-semantics-host');
        if (!h) return '';
        // Places count as well: a list that still glides takes a tap as "stop".
        const s = h.innerHTML; let n = 7;
        for (let i = 0; i < s.length; i++) n = (n * 31 + s.charCodeAt(i)) | 0;
        return `${s.length}|${n}`;
      }).catch(() => '');
      if (now !== last) { last = now; since = Date.now(); drawn = await frames(); }
      if (Date.now() - since >= ms && await frames() - drawn >= pictures) return;
      await sleep(60);
    }
  }

  /** Everything on the page: what it is, what it says, where it is. */
  async tree() {
    return this.page.evaluate(() => {
      const out = [];
      const W = innerWidth, H = innerHeight;
      for (const e of document.querySelectorAll('flt-semantics-host [id^="flt-semantic-node"], flt-semantics-host input, flt-semantics-host textarea')) {
        const input = e.matches('input,textarea') ? e : null;
        const own = [...e.childNodes].filter((n) => n.nodeType === 3 || (n.nodeType === 1 && !/^(FLT-SEMANTICS|INPUT|TEXTAREA)/.test(n.tagName) && !n.id?.startsWith('flt-semantic-node') && !n.querySelector('[id^="flt-semantic-node"]'))).map((n) => n.textContent).join(' ').trim();
        // Numbers and their units are kept together by a space that does not break.
        const label = ((e.getAttribute('aria-label') ?? '') || own).replace(/[\u00a0\u202f]/g, ' ');
        const role = input ? 'field' : /^H\d$/.test(e.tagName) ? 'heading' : e.getAttribute('role') ?? (e.hasAttribute('flt-tappable') ? 'tap' : '');
        const extra = {};
        for (const a of ['aria-checked', 'aria-selected', 'aria-expanded', 'aria-disabled', 'aria-valuenow', 'aria-valuetext', 'aria-current', 'aria-pressed']) if (e.hasAttribute(a)) extra[a.slice(5)] = e.getAttribute(a);
        if (input) extra.value = e.value;
        const r = e.getBoundingClientRect();
        if (!label && !role && !input) continue;
        out.push({ role, label, ...extra, x: Math.round(r.x), y: Math.round(r.y), w: Math.round(r.width), h: Math.round(r.height), seen: r.width > 0 && r.height > 0 && r.bottom > 0 && r.top < H && r.right > 0 && r.left < W, id: e.id });
      }
      return out;
    });
  }

  async dump(all = false) {
    const t = await this.tree();
    return t.filter((n) => all || n.seen).map((n) => {
      const { role, label, x, y, w, h, seen, id, ...rest } = n;
      return `${role || '-'} "${label.replace(/\n/g, ' / ')}"${Object.keys(rest).length ? ' ' + JSON.stringify(rest) : ''} @${x},${y} ${w}x${h}`;
    }).join('\n');
  }

  async text() { return (await this.tree()).map((n) => n.label).filter(Boolean).join('\n'); }
  async screenText() { return (await this.tree()).filter((n) => n.seen).map((n) => n.label).filter(Boolean).join('\n'); }

  static match(want) {
    if (want instanceof RegExp) return (s) => want.test(s);
    if (typeof want === 'function') return want;
    return (s) => s === want || s.split('\n').includes(want);
  }

  async all(want, { role } = {}) {
    const m = App.match(want);
    return (await this.tree()).filter((n) => m(n.label) && (!role || n.role === role));
  }

  async has(want, o) { return (await this.all(want, o)).length > 0; }

  async waitFor(want, { timeout = 8000, role, gone = false } = {}) {
    const end = Date.now() + timeout;
    for (;;) {
      const found = await this.all(want, { role });
      if (gone ? !found.length : found.length) return found[0];
      if (Date.now() > end) throw new Error(`${gone ? 'still there' : 'not found'}: ${want}${role ? ` (${role})` : ''}`);
      await sleep(80);
    }
  }

  /** One finger, told to the page the way the browser tells it. */
  async finger(points, { hold = 0, step = 14, rest = 0, up = true, pace = 8, id = 41 } = {}) {
    await this.page.evaluate(async ({ points, hold, step, rest, up, pace, id }) => {
      const wait = (ms) => new Promise((r) => setTimeout(r, ms));
      const at = (x, y) => document.elementFromPoint(Math.max(0, Math.min(innerWidth - 1, x)), Math.max(0, Math.min(innerHeight - 1, y)));
      const target = at(...points[0]);
      const send = (type, x, y, on) => on.dispatchEvent(new PointerEvent(type, {
        pointerId: id, pointerType: 'touch', isPrimary: id === 41, bubbles: true, cancelable: true, composed: true,
        clientX: x, clientY: y, button: type === 'pointermove' ? -1 : 0, buttons: type === 'pointerup' ? 0 : 1, width: 20, height: 20, pressure: 0.5,
      }));
      let [px, py] = points[0];
      send('pointerdown', px, py, target);
      if (hold) await wait(hold);
      for (const [x, y] of points.slice(1)) {
        const n = Math.max(1, Math.round(Math.hypot(x - px, y - py) / step));
        for (let i = 1; i <= n; i++) { send('pointermove', px + ((x - px) * i) / n, py + ((y - py) * i) / n, target); await wait(pace); }
        [px, py] = [x, y];
      }
      if (rest) await wait(rest);
      if (up) send('pointerup', px, py, target);
    }, { points, hold, step, rest, up, pace, id });
  }

  /** Moves the page under a finger that rests before it lifts, so nothing flies on. */
  async scroll(dy, { x = this.width / 2 + 20, y } = {}) {
    let left = dy;
    // Between what stands at the top and the bar at the bottom.
    const most = Math.min(460, this.height - 260);
    while (Math.abs(left) > 1) {
      const by = Math.max(-most, Math.min(most, left));
      const slop = Math.sign(by) * 18;
      const from = y ?? (this.height - 20) / 2 + by / 2;
      await this.finger([[x, from], [x, from - by - slop]], { rest: 90, step: 30 });
      left -= by;
    }
    await sleep(60);
  }

  async swipe(dx, { x = this.width / 2, y = this.height / 2 } = {}) {
    await this.finger([[x - dx / 2, y], [x + dx / 2, y]], { step: 14, pace: 16 });
    await this.settle(400);
  }

  /** Scrolls until [want] can be pressed: whole and clear of the bars. */
  async bring(want, { role, nth = 0, max = 60, dir = 1, y, top = 100, bottom, x, most = 420 } = {}) {
    const low = bottom ?? this.height - 110;
    let turned = false, still = 0, before = '';
    for (let i = 0; i < max; i++) {
      const found = (await this.all(want, { role })).filter((n) => n.w > 0);
      const n = found[nth];
      if (n) {
        const mid = n.y + n.h / 2;
        if (mid > top && mid < low && (n.h > low - top || (n.y > top - 60 && n.y + n.h < this.height))) return n;
        const by = Math.max(-most, Math.min(most, mid - (top + low) / 2));
        const old = n.y;
        await this.scroll(by, { x, y });
        await this.settle(180, 2500);
        const again = (await this.all(want, { role })).filter((m) => m.w > 0)[nth];
        if (again && Math.abs(again.y - old) < 2) return again; // the page ends here
        continue;
      }
      const now = JSON.stringify((await this.tree()).map((m) => [m.label, m.x, m.y]));
      still = now === before ? still + 1 : 0; before = now;
      if (still >= 2) { if (turned) break; turned = true; dir = -dir; still = 0; }
      await this.scroll(dir * Math.min(most, this.height * 0.45), { x, y });
      await this.settle(150, 2500);
    }
    throw new Error(`not found after scrolling: ${want}${role ? ` (${role})` : ''}`);
  }

  async press(want, o = {}) {
    let n = o.stay ? await this.waitFor(want, o) : await this.bring(want, o);
    // People aim at what stands still.
    await this.settle(120, 5000);
    for (let i = 0; i < 25; i++) {
      await sleep(90);
      const now = (await this.tree()).find((m) => m.id === n.id);
      if (now && now.x === n.x && now.y === n.y && now.h === n.h) break;
      n = now ?? (o.stay ? await this.waitFor(want, o) : await this.bring(want, o));
    }
    await this.tapAt(o.at?.[0] != null ? n.x + o.at[0] : n.x + n.w / 2, o.at?.[1] != null ? n.y + o.at[1] : n.y + n.h / 2);
    await this.settle(o.settle ?? 300);
    return n;
  }

  async tapAt(x, y) { await this.page.touchscreen.tap(x, y); }

  /** The box to type in, not the group of words around it. */
  async field(inside) {
    const area = (n) => n.w * n.h;
    const all = (await this.tree()).filter((n) => n.role === 'field' && n.w > 30 && n.h > 10
      && (!inside || (n.x >= inside.x - 2 && n.y >= inside.y - 2 && n.x + n.w <= inside.x + inside.w + 2 && n.y + n.h <= inside.y + inside.h + 2)));
    return all.sort((a, b) => area(a) - area(b))[0];
  }

  /** Taps a box until the keyboard would be there. With a screen reader's
   * tree on, WebKit sometimes leaves the first tap on the button used before. */
  async focus(n) {
    for (let i = 0; i < 3; i++) {
      await this.tapAt(n.x + n.w / 2, n.y + n.h / 2);
      await sleep(400);
      if (await this.page.evaluate(() => /INPUT|TEXTAREA/.test(document.activeElement?.tagName))) return i + 1;
    }
    // A finger while a reader's tree is on is a mix nobody has: go the reader's
    // way then. Fingers alone have a try of their own ("typing as everyone does").
    const way = await this.page.evaluate(({ x, y, w, h }) => {
      const e = [...document.querySelectorAll('flt-semantics-host input, flt-semantics-host textarea')].find((f) => { const r = f.getBoundingClientRect(); return Math.abs(r.x - x) < 4 && Math.abs(r.y - y) < 4 && Math.abs(r.width - w) < 6; });
      e?.focus(); e?.click(); return !!e;
    }, n);
    await sleep(700);
    if (way && await this.page.evaluate(() => /INPUT|TEXTAREA/.test(document.activeElement?.tagName))) return 4;
    throw new Error('a tap does not bring up the keyboard');
  }

  async type(want, text, o = {}) {
    const found = await this.bring(want, { role: 'field', ...o });
    const n = (await this.field(found)) ?? found;
    await this.focus(n);
    if (o.clear) { await this.page.keyboard.press('ControlOrMeta+A'); await this.page.keyboard.press('Backspace'); }
    await this.page.keyboard.type(text, { delay: 8 });
    await this.settle(250);
  }

  /** Goes to an address inside the app, as a link would. */
  async go(route) {
    await this.page.evaluate((r) => { location.hash = '#' + r; }, route);
    await this.settle(600);
  }

  async back() {
    const t = (await this.tree()).filter((n) => n.seen && /^(Back|Close|Done|Close the log)$|^Close /.test(n.label.split('\n')[0]));
    if (!t.length) {
      // The arrow scrolled away with the page's picture: the browser's Back,
      // which is the swipe from the edge on an iPhone.
      const before = await this.screenText();
      await this.page.goBack().catch(() => {});
      await this.settle(700);
      if (await this.screenText() === before) throw new Error('no way back on this page');
      return;
    }
    await this.tapAt(t[t.length - 1].x + t[t.length - 1].w / 2, t[t.length - 1].y + t[t.length - 1].h / 2);
    await this.settle(500);
  }

  /** Addresses the app has asked the browser or the phone to open. */
  async opened() { return this.page.evaluate(() => window.__opened); }

  /** What was copied, or null where the browser does not let a script look. */
  async clipboard() { return this.page.evaluate(() => window.__copied ?? navigator.clipboard?.readText?.().catch(() => null) ?? null).catch(() => null); }

  async stored() {
    return this.page.evaluate(() => Object.fromEntries(Object.entries(localStorage).filter(([k]) => k.startsWith('flutter.')).map(([k, v]) => [k.slice(8), JSON.parse(v)])));
  }

  async picture(file) {
    this.pictures = (this.pictures ?? 0) + 1;
    fs.mkdirSync(path.dirname(file), { recursive: true });
    await this.page.screenshot({ path: file, type: 'jpeg', quality: 72, scale: 'css', caret: 'initial' });
    return file;
  }

  async close() { await this.context.close(); }
}
