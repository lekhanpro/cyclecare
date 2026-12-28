// The web app on an iPhone simulator, from Safari's Share button to the home
// screen, with real touches.
//
//   node tool/ios/finger/tries.mjs <simulator id> <build/web-app> <output> <light|dark> [section ...]
import { execFileSync, spawn } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { serve } from '../../web/serve.mjs';
import { makeRelease, Checks, must, seed } from '../../web/check/lib.mjs';
import { listen, Phone, PROBE, simctl, sleep } from './phone.mjs';

const [id, built, out, look = 'light', ...only] = process.argv.slice(2);
const wants = (s) => !only.length || only.includes(s);
const checks = new Checks(out);
const PORT = 8787, URL = `http://localhost:${PORT}/app/`;
const mine = path.join(out, 'site'), next = path.join(out, 'next');
const changes = ['The calendar opens faster.', 'Fixed: a small thing.'];
const now = makeRelease(built, mine, { version: '3.3.1', changes: ['The first version.'], inject: PROBE });
const later = makeRelease(built, next, { version: '9.9.0', changes, inject: PROBE });
fs.cpSync('assets/sounds', path.join(mine, 'ogg'), { recursive: true });

const site = await serve(mine, PORT);
const ear = listen(site);
const phone = new Phone(id);
await phone.wake({ dark: look === 'dark' });
const shot = (name) => phone.picture(path.join(out, `${name}.png`));
const spring = 'com.apple.springboard', safari = 'com.apple.mobilesafari', webapp = 'com.apple.webapp';
const until = async (what, ms = 60000, words = 'it') => {
  for (const end = Date.now() + ms; Date.now() < end; await sleep(100)) { const v = await what(); if (v) return v; }
  throw new Error(`waited for ${words}`);
};
const drawn = async (since, ms = 90000) => until(() => ear.drawn.find((d) => d.at >= since), ms, 'the first picture');
/// Presses something in the page, found by the words it has for screen readers.
const nodes = () => ear.run(() => {
  const e = document.querySelector('flt-semantics-placeholder');
  if (e) { const r = e.getBoundingClientRect(); e.dispatchEvent(new MouseEvent('click', { bubbles: true, clientX: r.left + r.width / 2, clientY: r.top + r.height / 2 })); }
  if (!window.__past) { window.__past = new CSSStyleSheet(); window.__past.replaceSync('flt-semantics-host, flt-semantics-host * { pointer-events: none !important; }'); document.adoptedStyleSheets = [...document.adoptedStyleSheets, window.__past]; }
  return [...document.querySelectorAll('flt-semantics, flt-semantics input, flt-semantics textarea')].map((e) => {
    const own = [...e.childNodes].filter((n) => n.nodeType === 3 || (n.nodeType === 1 && !/^(FLT-SEMANTICS|INPUT|TEXTAREA)/.test(n.tagName) && !n.querySelector('flt-semantics'))).map((n) => n.textContent).join(' ').trim();
    const r = e.getBoundingClientRect();
    return { label: e.getAttribute('aria-label') || own, field: e.matches('input,textarea'), x: r.x, y: r.y, w: r.width, h: r.height };
  }).filter((n) => n.label || n.field);
});
let top = 0; // Where the page begins on the screen.
const plain = (s) => s.replace(/[\s\u00a0\u200b\u2060]+/g, ' ').trim();
const find = async (want) => (await nodes()).filter((n) => (want instanceof RegExp ? want.test(plain(n.label)) : plain(n.label) === want || plain(n.label.split('\n')[0]) === want) && n.w > 0).sort((a, b) => a.w * a.h - b.w * b.h)[0];
const see = (want, ms = 15000) => until(() => find(want), ms, String(want));
const size = () => ear.run(() => ({ w: innerWidth, h: innerHeight }));
const press = async (want) => {
  const { w, h } = await size();
  for (let i = 0; i < 26 && !(await find(want)); i++) {
    const [from, to] = i < 11 ? [0.7, 0.3] : [0.3, 0.7];
    if (i) await phone.swipe(w / 2, top + h * from, w / 2, top + h * to, { hold: 0.1 });
    await sleep(i ? 600 : 1500);
  }
  let n = await see(want);
  for (let i = 0; i < 12 && (n.y + n.h / 2 < 80 || n.y + n.h / 2 > h - 190); i++) {
    const by = Math.max(-300, Math.min(300, n.y + n.h / 2 - h / 2)), was = n.y;
    await phone.swipe(w / 2, top + h / 2 + by / 2, w / 2, top + h / 2 - by / 2, { hold: 0.2 });
    await sleep(500);
    n = await see(want);
    if (Math.abs(n.y - was) < 2) break;
  }
  for (let i = 0; i < 6 && n.x + n.w / 2 > w - 30; i++) {
    const y = top + n.y + n.h / 2;
    await phone.swipe(w * 0.8, y, w * 0.25, y, { hold: 0.1 });
    await sleep(600);
    n = await see(want);
  }
  await sleep(500);
  n = (await find(want)) ?? n;
  await phone.tap(n.x + n.w / 2, top + n.y + n.h / 2);
  await sleep(700);
  return n;
};
const facts = () => ear.run(() => {
  const d = document.createElement('div');
  d.style.cssText = 'position:fixed;visibility:hidden;padding:env(safe-area-inset-top) env(safe-area-inset-right) env(safe-area-inset-bottom) env(safe-area-inset-left)';
  document.body.append(d);
  const p = getComputedStyle(d).padding; d.remove();
  return { insets: p, inner: [innerWidth, innerHeight], screen: [screen.width, screen.height, devicePixelRatio], client: document.documentElement.clientHeight, visual: visualViewport.height, offset: visualViewport.offsetTop, font: document.documentElement.style.fontSize, dark: matchMedia('(prefers-color-scheme: dark)').matches, standalone: navigator.standalone, mode: matchMedia('(display-mode: standalone)').matches, theme: document.querySelector('meta[name=theme-color]')?.content, agent: navigator.userAgent, isolated: self.crossOriginIsolated };
});

// ── In Safari ──────────────────────────────────────────────────────────────
let gate = { screen: [390, 844], agent: '' };
await checks.run('Safari shows the gate', async () => {
  const from = Date.now();
  await phone.do({ do: 'open', url: URL }, 240000);
  const d = await drawn(from, 180000);
  await sleep(2500);
  await shot('safari-gate');
  must(site.log.filter((n) => n === '/app/sw.js').length === 0, 'the tab loads the app for offline use');
  gate = await facts();
  return { ...gate, firstPicture: d.drawn };
});
await checks.run('what Safari can decode', async () => ear.run(async () => {
  const out = {};
  for (const [name, url] of [['ogg', '/ogg/rain.ogg'], ['mp3', '/app/sounds/rain.mp3']]) {
    try {
      const bytes = await (await fetch(url)).arrayBuffer();
      const b = await new OfflineAudioContext(1, 48000, 48000).decodeAudioData(bytes);
      const x = b.getChannelData(0); let e = 0; for (let i = 0; i < x.length; i++) e += x[i] * x[i];
      out[name] = { seconds: +b.duration.toFixed(4), loud: +Math.sqrt(e / x.length).toFixed(4) };
    } catch (e) { out[name] = String(e); }
  }
  out.canPlay = ['audio/ogg; codecs=vorbis', 'audio/mpeg'].map((t) => new Audio().canPlayType(t));
  out.session = navigator.audioSession ? navigator.audioSession.type : 'none';
  return out;
}));
await checks.run('Safari: Share, Add to Home Screen', async () => {
  fs.writeFileSync(path.join(out, 'safari-tree.txt'), await phone.tree(safari));
  let menu = [];
  // A tip of Safari's own may lie over the button and take the first touch.
  for (let tries = 0; tries < 3 && !(await phone.find('Share', { app: safari, exact: true })).length; tries++) {
  for (const words of (/Version\/2[0-6]/.test(gate.agent) ? ['MoreMenuButton', 'More', 'Share'] : ['PageFormatMenuButton', 'Page Menu', 'Share'])) {
    menu = await phone.find(words, { app: safari, exact: true });
    if (menu.length) { await phone.tap(menu[0].x + menu[0].w / 2, menu[0].y + menu[0].h / 2); break; }
  }
  await sleep(1800);
  }
  await shot('safari-menu');
  fs.writeFileSync(path.join(out, 'safari-menu-tree.txt'), await phone.tree(safari));
  if (menu[0]?.label !== 'Share') { await phone.press('Share', { app: safari, exact: true }); await sleep(6000); }
  await shot('safari-share');
  // The page itself has these words too; the list of iOS is a cell or button.
  const screenEnd = gate.screen[1] - 20;
  const list = async () => (await phone.find('Add to Home Screen', { app: safari, exact: true }));
  let row = await list();
  for (let i = 0; i < 5 && !(row.length && row[0].y + row[0].h < screenEnd); i++) {
    const screen = gate.screen;
    await phone.swipe(screen[0] / 2, screen[1] * 0.8, screen[0] / 2, screen[1] * 0.4);
    await sleep(800);
    row = await list();
  }
  await shot('safari-share-list');
  fs.writeFileSync(path.join(out, 'safari-share-tree.txt'), await phone.tree(safari));
  await phone.press('Add to Home Screen', { app: safari, exact: true });
  await sleep(8000);
  await shot('safari-add');
  fs.writeFileSync(path.join(out, 'safari-add-tree.txt'), await phone.tree(safari));
  for (let i = 0; i < 4; i++) {
    const add = await phone.find('Add', { app: safari, exact: true });
    if (!add.length) break;
    await phone.tap(add[0].x + add[0].w / 2, add[0].y + add[0].h / 2);
    await sleep(4000);
  }
  await shot('home-screen');
});

// ── On the home screen ─────────────────────────────────────────────────────
const openIcon = async () => {
  const icon = (await phone.find('CycleCare', { app: spring, wait: 10, exact: true }))[0];
  must(icon, 'no icon on the home screen');
  const from = Date.now();
  await phone.tap(icon.x + icon.w / 2, icon.y + icon.h / 2 - 8);
  return from;
};
const film = (name) => {
  const p = spawn('xcrun', ['simctl', 'io', id, 'recordVideo', '--codec', 'h264', '--force', path.join(out, `${name}.mov`)]);
  return async () => { p.kill('SIGINT'); await new Promise((ok) => p.on('exit', ok)); };
};
let seenStart;
await checks.run('starts from the home screen', async () => {
  const stop = film('first-start'); await sleep(1500);
  const from = await openIcon();
  const d = await drawn(from);
  await sleep(1500); await stop();
  await sleep(1000);
  await shot('app-first');
  seenStart = await facts();
  top = seenStart.screen[1] - seenStart.inner[1] > 2 ? parseFloat(seenStart.insets) || seenStart.screen[1] - seenStart.inner[1] : 0;
  must(d.standalone, 'not as an app');
  return { ...seenStart, fromScript: d.drawn, fromTap: d.at - from, top };
});
await checks.run('the whole app is kept', async () => {
  const from = Date.now();
  const report = () => ear.run(async () => { const r = await navigator.serviceWorker.getRegistration(); if (!r?.active) return null; const c = new MessageChannel(); const a = new Promise((ok) => (c.port1.onmessage = (e) => ok(e.data.answer))); r.active.postMessage({ order: 'report' }, [c.port2]); return a; });
  const r = await until(async () => { const r = await report(); return r?.now && r; }, 90000, 'all files');
  must(r.now.build === now, 'another build');
  return { seconds: (Date.now() - from) / 1000, keeps: await ear.run(async () => ({ persisted: await navigator.storage.persisted?.(), ...(await navigator.storage.estimate()) })) };
});
await checks.run('first page and the first setup', async () => {
  await press('Start');
  await shot('app-welcome');
  await press(/^Track my cycle/);
  await sleep(1500);
  await shot('app-setup');
});
const again = async () => {
  await phone.do({ do: 'terminate', app: webapp });
  await phone.do({ do: 'home' });
  await sleep(1500);
  const from = await openIcon();
  const d = await drawn(from);
  await sleep(2500);
  return { ...d, took: d.at - from };
};
await checks.run('Today, with records', async () => {
  await ear.run((records) => { for (const [k, v] of Object.entries(records)) localStorage.setItem('flutter.' + k, JSON.stringify(JSON.stringify(v))); }, seed());
  const d = await again();
  await see(/^Today Tab/);
  await shot('app-today');
  return { fromTap: d.took, left: await ear.run(() => Object.keys(localStorage)), plain: await ear.run(() => location.href) };
});
await checks.run('swiping back from the edge', async () => {
  await press('Settings');
  await press(/Reminders$/);
  await see('Let your calendar ring');
  await shot('app-reminders');
  const { w, h } = await size();
  await phone.swipe(1, top + h / 2, w * 0.8, top + h / 2, { speed: 700 });
  await sleep(1200);
  await shot('app-after-swipe');
  must(!(await find('Let your calendar ring')), 'still on the page');
  must(await find(/Reminders$/), 'went back too far');
});
await checks.run('the keyboard does not cover the field', async () => {
  await press(/Reminders$/);
  await press('Add your own');
  await sleep(800);
  const fields = (await nodes()).filter((n) => n.field && n.w > 0);
  must(fields.length, 'no field');
  await phone.tap(fields[0].x + fields[0].w / 2, top + fields[0].y + fields[0].h / 2);
  await sleep(2500);
  await shot('app-keyboard');
  const f = await facts();
  const now = (await nodes()).filter((n) => n.field && n.w > 0)[0];
  await phone.do({ do: 'type', app: webapp, text: 'Water the plants' }).catch((e) => console.log('      typing:', String(e).slice(0, 200)));
  await sleep(800);
  await shot('app-typed');
  must(f.visual < f.client - 100, `no keyboard came up: ${JSON.stringify(f)}`);
  must(now.y + now.h <= f.visual, `the field is under the keyboard: ${JSON.stringify({ now, f })}`);
  must(f.offset < 1, 'the page moved: ' + f.offset);
  return { field: [now.y, now.y + now.h], visible: f.visual };
});
await checks.run('Relax goes on behind another app', async () => {
  await again();
  await press(/^Relax/);
  await press(/^Rain\./); await press('Play');
  await see('Pause');
  await sleep(2000);
  await shot('app-relax');
  const ear2 = () => ear.run(() => ({ clock: __sound.context.currentTime, state: __sound.context.state, element: __sound.element && { paused: __sound.element.paused, at: __sound.element.currentTime }, session: navigator.audioSession?.type, shown: navigator.mediaSession?.playbackState }));
  const before = await ear2();
  await phone.do({ do: 'home' });
  const left = Date.now();
  await sleep(25000);
  await phone.do({ do: 'activate', app: webapp });
  const away = (Date.now() - left) / 1000;
  await sleep(500);
  const after = await ear2();
  must(before.state === 'running' && before.clock > 0.5, 'not playing: ' + JSON.stringify(before));
  must(after.clock - before.clock > away * 0.8, `stood still: ${JSON.stringify({ before, after, away })}`);
  await press('Stop');
  return { before, after, away };
});
const calendar = () => {
  const db = path.join(process.env.HOME, 'Library/Developer/CoreSimulator/Devices', id, 'data/Library/Calendar/Calendar.sqlitedb');
  if (!fs.existsSync(db)) return 'no calendar yet';
  return execFileSync('sqlite3', ['-json', db, 'select summary, datetime(start_date + 978307200, "unixepoch") as start, status, sequence_num, unique_identifier from CalendarItem'], { encoding: 'utf8' }).slice(0, 3000);
};
for (const round of [1, 2]) await checks.run(`reminders into the calendar, time ${round}`, async () => {
  await again();
  await press('Settings'); await press(/Reminders$/);
  await press(round === 1 ? /^Pill/ : 'Pill');
  await sleep(1200);
  await press('Put my reminders in Calendar'); await press('Open in Calendar');
  await sleep(4000);
  await shot(`calendar-${round}-share`);
  fs.writeFileSync(path.join(out, `calendar-${round}-share.txt`), await phone.tree(webapp));
  const entry = (await phone.find('Calendar', { app: webapp })).filter((e) => /^(Add to )?Calendar$/i.test(e.label));
  must(entry.length, 'the share sheet offers no calendar');
  await phone.tap(entry[0].x + entry[0].w / 2, entry[0].y + entry[0].h / 2);
  await sleep(4000);
  await shot(`calendar-${round}-open`);
  fs.writeFileSync(path.join(out, `calendar-${round}-open.txt`), await phone.tree(webapp));
  for (const words of ['Add All', 'Add', 'Update', 'Done']) {
    const b = await phone.find(words, { app: webapp, exact: true });
    if (b.length) { await phone.tap(b[0].x + b[0].w / 2, b[0].y + b[0].h / 2); break; }
  }
  await sleep(3500);
  await shot(`calendar-${round}-done`);
  return calendar();
});
const report = () => ear.run(async () => { const r = await navigator.serviceWorker.getRegistration(); if (!r?.active) return null; const c = new MessageChannel(); const a = new Promise((ok) => (c.port1.onmessage = (e) => ok(e.data.answer))); r.active.postMessage({ order: 'report' }, [c.port2]); return a; });
await checks.run('an update that breaks off, is refused, and is accepted', async () => {
  site.folder = next;
  site.broken.set('launcher/classic.png', 'cut');
  await again(); await sleep(6000);
  let r = await report();
  must(r.now.build === now && !r.ready, 'half an update counts: ' + JSON.stringify(r));
  site.broken.clear();
  await again();
  await see('A new version is ready', 60000);
  await shot('app-update');
  await press('Not now');
  await again();
  must((await report()).now.build === now && !(await find('A new version is ready')), 'refused, but');
  await ear.run(async (build) => { const r = await navigator.serviceWorker.getRegistration(); const c = new MessageChannel(); r.active.postMessage({ order: 'agree', build }, [c.port2]); return new Promise((ok) => (c.port1.onmessage = () => ok(1))); }, later);
  const d = await again();
  r = await report();
  must(r.now.build === later, 'not the new one: ' + JSON.stringify(r));
  must(await see(/^Today Tab/), 'the records are gone');
  return { fromTap: d.took };
});
await checks.run('large text of the phone', async () => {
  simctl('ui', id, 'content_size', 'accessibility-large');
  await again();
  await shot('app-large-text');
  const f = await facts();
  simctl('ui', id, 'content_size', 'large');
  must(parseFloat(f.font) > 18, 'the size did not arrive: ' + f.font);
  return f.font;
});
await checks.run('starts without a connection', async () => {
  await phone.do({ do: 'terminate', app: webapp });
  await phone.do({ do: 'home' }); await sleep(1500);
  site.down = true;
  // The ear stays open: it is not part of the app.
  const stop = film('offline-start'); await sleep(1200);
  const from = await openIcon();
  const d = await drawn(from, 60000);
  await sleep(1500); await stop();
  await shot('app-offline');
  site.down = false;
  must(d.controlled, 'not from the device');
  return { fromTap: d.at - from, fromScript: d.drawn };
});

// ── JavaScript or WebAssembly ──────────────────────────────────────────────
const wasm = 'build/web-wasm';
if (fs.existsSync(wasm)) await checks.run('start time, JavaScript and WebAssembly', async () => {
  const other = path.join(out, 'wasm');
  makeRelease(wasm, other, { version: '3.3.1', changes: ['x'], inject: PROBE });
  const script = path.join(other, 'app/flutter_bootstrap.js');
  // Flutter keeps Safari on JavaScript unless it is told otherwise.
  fs.writeFileSync(script, fs.readFileSync(script, 'utf8').replace("nonce: 'cyclecare',", "nonce: 'cyclecare', wasmAllowList: { webkit: true },"));
  // Each at its own address, or the browser's cache would mix them up.
  const took = {};
  for (const [name, folder, port] of [['js', mine, 8788], ['wasm', other, 8789]]) {
    const place = await serve(folder, port), heard = listen(place);
    took[name] = [];
    for (let i = 0; i < 7; i++) {
      const from = Date.now();
      await phone.do({ do: 'open', url: `http://localhost:${port}/app/?${i}` });
      const end = from + 60000;
      let d;
      while (!(d = heard.drawn.find((x) => x.at >= from)) && Date.now() < end) await sleep(100);
      took[name].push(d ? d.drawn : 'no picture');
      await sleep(3000);
    }
    took[name + ' loaded'] = [...new Set(place.log.filter((n) => /main.dart|canvaskit|skwasm/.test(n)))];
    await shot('start-' + name);
    await place.close();
  }
  return took;
});

console.log('problems in the page:', JSON.stringify([...new Set(ear.problems)], null, 1));
await phone.quit();
await site.close();
checks.done();
process.exit();
