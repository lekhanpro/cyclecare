// The web app on an iPhone simulator, from Safari's Share button to the home
// screen, with real touches.
//
//   node tool/ios/finger/tries.mjs <simulator id> <build/web-app> <output> <light|dark> [section ...]
import { spawn } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { serve } from '../../web/serve.mjs';
import { makeRelease, Checks, must } from '../../web/check/lib.mjs';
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
  let n = await see(want);
  const { w, h } = await size();
  for (let i = 0; i < 12 && (n.y + n.h / 2 < 80 || n.y + n.h / 2 > h - 90); i++) {
    const by = Math.max(-300, Math.min(300, n.y + n.h / 2 - h / 2)), was = n.y;
    await phone.swipe(w / 2, top + h / 2 + by / 2, w / 2, top + h / 2 - by / 2, { hold: 0.2 });
    await sleep(500);
    n = await see(want);
    if (Math.abs(n.y - was) < 2) break;
  }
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
  simctl('openurl', id, URL);
  const d = await drawn(from);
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
  for (const words of (/Version\/2[0-6]/.test(gate.agent) ? ['MoreMenuButton', 'More', 'Share'] : ['PageFormatMenuButton', 'Page Menu', 'Share'])) {
    menu = await phone.find(words, { app: safari, exact: true });
    if (menu.length) { await phone.tap(menu[0].x + menu[0].w / 2, menu[0].y + menu[0].h / 2); break; }
  }
  await sleep(1500);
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
  await sleep(2500);
  await shot('safari-add');
  fs.writeFileSync(path.join(out, 'safari-add-tree.txt'), await phone.tree(safari));
  await phone.press('Add', { app: safari, exact: true });
  await sleep(2500);
  await shot('home-screen');
});

// ── JavaScript or WebAssembly ──────────────────────────────────────────────
const wasm = 'build/web-wasm';
if (fs.existsSync(wasm)) await checks.run('start time, JavaScript and WebAssembly', async () => {
  const other = path.join(out, 'wasm');
  makeRelease(wasm, other, { version: '3.3.1', changes: ['x'], inject: PROBE });
  const script = path.join(other, 'app/flutter_bootstrap.js');
  // Flutter keeps Safari on JavaScript unless it is told otherwise.
  fs.writeFileSync(script, fs.readFileSync(script, 'utf8').replace("nonce: 'cyclecare',", "nonce: 'cyclecare', wasmAllowList: { webkit: true },"));
  const took = {};
  for (const [name, folder] of [['js', mine], ['wasm', other]]) {
    site.folder = folder;
    took[name] = [];
    for (let i = 0; i < 6; i++) {
      const from = Date.now();
      simctl('openurl', id, `${URL}?${name}${i}`);
      try { took[name].push((await drawn(from, 40000)).drawn); } catch { took[name].push('no picture'); }
      await sleep(2500);
    }
    took[name + ' loaded'] = [...new Set(site.log.filter((n) => /main\.dart|canvaskit|skwasm/.test(n)))];
    site.log.length = 0;
    await shot('start-' + name);
  }
  site.folder = mine;
  simctl('openurl', id, URL); await sleep(5000);
  return took;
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
if (wants('setup')) await checks.run('first setup with the keyboard', async () => {
  await press('Start');
  await shot('welcome');
  await press(/^Track my cycle/);
  await sleep(1200);
  await shot('setup-1');
  return (await nodes()).map((n) => n.label.split('\n')[0]).slice(0, 40);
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

console.log('problems in the page:', JSON.stringify([...new Set(ear.problems)], null, 1));
await phone.quit();
await site.close();
checks.done();
process.exit();
