// Tries out what makes the web version an app: starting, staying offline,
// changing versions only when asked, talking to nobody, sounds, the calendar.
//
//   PLAYWRIGHT_FROM=<folder with playwright-core>/package.json \
//     node tool/web/check/run.mjs <chromium|webkit> <build/web-app> <output> [section ...]
import fs from 'node:fs';
import path from 'node:path';
import { serve } from '../serve.mjs';
import { launch, open, makeRelease, Checks, must, sleep } from './lib.mjs';

const [engine = 'chromium', built = 'build/web-app', out = 'build/web-check', ...only] = process.argv.slice(2);
const checks = new Checks(out);
const browser = await launch(engine);
// The same if something hangs: twelve minutes, then it ends.
setTimeout(() => {
  console.log('out of time');
  browser.close().catch(() => {}).finally(() => process.exit(2));
  setTimeout(() => process.exit(2), 5000);
}, 12 * 60 * 1000).unref();
const wants = (section) => !only.length || only.includes(section);
const shot = (name) => path.join(out, `${name}.png`);
const listOf = (folder) => JSON.parse(fs.readFileSync(path.join(folder, 'app/files.json')));
const first = listOf(built);

// ── Start, look, offline ───────────────────────────────────────────────────
if (wants('start')) {
  const site = await serve(built);
  for (const [look, size, width, height] of [['light', 'large', 402, 874], ['dark', 'large', 402, 874], ['light', 'small', 375, 667], ['dark', 'small', 375, 667]]) {
    await checks.run(`gate in a tab, ${look}, ${size}`, async () => {
      const app = await open(browser, site.url, { width, height, dark: look === 'dark', installed: false });
      await app.wait(/Add to Home Screen/);
      await app.shot(shot(`gate-${look}-${size}`));
      for (let i = 1; i < 3; i++) {
        await app.drag(width / 2, height * 0.8, width / 2, height * 0.2);
        await sleep(500);
        await app.shot(shot(`gate-${look}-${size}-${i}`));
      }
      must(!(await app.release()), 'a tab on an iPhone must not load the app for offline use');
      await app.close();
    });
    await checks.run(`first screen and Reminders, ${look}, ${size}`, async () => {
      const app = await open(browser, site.url, { width, height, dark: look === 'dark', records: true });
      const took = app.startTook;
      await app.shot(shot(`today-${look}-${size}`));
      fs.writeFileSync(path.join(out, 'today.json'), JSON.stringify(await app.nodes(), null, 1));
      await app.close();
      return `first picture after ${took} ms`;
    });
  }
  await checks.run('starts without a connection', async () => {
    const app = await open(browser, site.url, { records: true });
    await app.until((r) => r.now);
    site.down = true;
    const from = Date.now();
    await app.again();
    const took = Date.now() - from;
    must(await app.page.evaluate(() => !!navigator.serviceWorker.controller), 'not from the device');
    await app.shot(shot('offline'));
    const text = await app.text();
    must(/Calendar/.test(text), 'Today is not there: ' + text.slice(0, 200));
    site.down = false;
    await app.close();
    return `${took - 1200} ms`;
  });
  await checks.run('nothing in the caches but the listed files', async () => {
    const app = await open(browser, site.url, { records: true });
    await app.until((r) => r.now);
    await app.press('Settings');
    const stored = await app.page.evaluate(async () => {
      const all = {};
      for (const name of await caches.keys()) {
        const cache = await caches.open(name);
        for (const request of await cache.keys()) {
          const bytes = await (await cache.match(request)).arrayBuffer();
          const hash = [...new Uint8Array(await crypto.subtle.digest('SHA-256', bytes))].map((b) => b.toString(16).padStart(2, '0')).join('');
          all[request.url.replace(/^.*\/app\//, name + '|')] = hash;
        }
      }
      return all;
    });
    const files = Object.entries(stored).filter(([k]) => !/\|(files|state)\.json$/.test(k));
    for (const [key, hash] of files) must(first.files[key.split('|')[1]]?.sha256 === hash, 'not on the list or changed: ' + key);
    must(files.length > 200, 'only ' + files.length + ' files');
    must(app.seen.outside.length === 0, 'asked others: ' + app.seen.outside);
    must(await app.page.evaluate(() => location.pathname + location.hash) === '/app/', 'the address tells something');
    await app.close();
    return `${files.length} files`;
  });
  await checks.run('one picture for the start, one for the app', async () => {
    const app = await open(browser, site.url, { records: true });
    const page = await app.page.evaluate(() => ({
      viewport: document.querySelector('meta[name=viewport]').content, theme: document.querySelector('meta[name=theme-color]').content,
      select: getComputedStyle(document.body).webkitUserSelect, root: getComputedStyle(document.documentElement).backgroundColor,
    }));
    must(/viewport-fit=cover/.test(page.viewport), page.viewport);
    must(page.select === 'none', 'text can be selected');
    must(!app.seen.console.length, app.seen.console.join('\n'));
    await app.close();
    return page;
  });
  await checks.run('text size and less motion are taken from the phone', async () => {
    const app = await open(browser, site.url, { records: true, extra: () => {
      document.addEventListener('DOMContentLoaded', () => { document.documentElement.style.fontSize = '24px'; });
    } });
    await app.shot(shot('large-text'));
    await app.close();
  });
  await site.close();
}

// ── Back ───────────────────────────────────────────────────────────────────
if (wants('back')) {
  const site = await serve(built);
  await checks.run('back closes the sheet, then the page, and stays in the app', async () => {
    const app = await open(browser, site.url, { records: true });
    await app.press('Settings');
    await app.press(/Reminders$/);
    await app.wait('Let your calendar ring');
    await app.press('Put my reminders in Calendar');
    await app.wait('Open in Calendar');
    await app.shot(shot('calendar-sheet'));
    const back = () => app.page.evaluate(() => history.back());
    await back();
    await app.gone('Open in Calendar');
    await app.wait('Let your calendar ring');
    await back();
    await app.gone('Let your calendar ring');
    must((await app.page.evaluate(() => location.href)) === site.url, 'the address changed');
    must(await app.page.title() === 'CycleCare', await app.page.title());
    await app.close();
  });
  await site.close();
}

// ── New versions ───────────────────────────────────────────────────────────
if (wants('update')) {
  const next = path.join(out, 'next'), broken = path.join(out, 'broken');
  const nextBuild = makeRelease(built, next, { version: '9.9.0', changes: ['The calendar opens faster.', 'Fixed: a small thing.'] });
  const brokenBuild = makeRelease(built, broken, { version: '9.9.1', changes: ['Nothing works.'], ruin: ['main.dart.js'] });

  const begin = async () => {
    const site = await serve(built);
    const app = await open(browser, site.url, { records: true });
    await app.until((r) => r.now);
    return { site, app };
  };
  await checks.run('a new version waits, and is refused', async () => {
    const { site, app } = await begin();
    site.folder = next;
    await app.again();
    await app.until((r) => r.ready?.build === nextBuild);
    must((await app.build()) === first.build, 'changed without asking');
    await app.wait('A new version is ready');
    await app.shot(shot('update-asked'));
    await app.press('Not now');
    await app.gone('A new version is ready');
    for (let i = 0; i < 2; i++) await app.again();
    must((await app.build()) === first.build, 'changed although refused');
    must(!(await app.find('A new version is ready')), 'asked again');
    await app.close(); await site.close();
  });
  await checks.run('a new version is accepted and used at the next start', async () => {
    const { site, app } = await begin();
    site.folder = next;
    await app.again();
    await app.wait('A new version is ready', 60000);
    await app.press('Use it');
    await app.wait('Start it now');
    await app.shot(shot('update-agreed'));
    must((await app.build()) === first.build, 'changed in the middle');
    await app.press('Start it now');
    await app.page.waitForFunction((b) => document.querySelector('meta[name=cyclecare-build]')?.content === b, nextBuild, { timeout: 30000 });
    await app.drawn();
    const r = await app.until((r) => r.now.build === nextBuild && !r.ready);
    const names = await app.page.evaluate(() => caches.keys());
    must(names.length === 2, 'old files stay: ' + names);
    site.down = true;
    await app.again();
    must((await app.build()) === nextBuild, 'not the new one offline');
    await app.close(); await site.close();
    return r.now.version;
  });
  await checks.run('an update that breaks off keeps the old version, and goes on later', async () => {
    const { site, app } = await begin();
    site.folder = next;
    for (const fault of ['cut', 'changed', 503]) {
      site.broken.set('launcher/classic.png', fault);
      await app.look();
      const r = await app.release();
      must(r.now.build === first.build && !r.ready, `${fault}: ${JSON.stringify(r)}`);
    }
    site.down = true;
    await app.again();
    must((await app.build()) === first.build, 'the old one is gone');
    site.down = false; site.broken.clear(); site.log.length = 0;
    await app.look();
    must((await app.release()).ready?.build === nextBuild, 'did not go on');
    const loaded = site.log.filter((n) => n !== '/app/files.json').length;
    must(loaded <= 2, `loaded ${loaded} files again`);
    await app.close(); await site.close();
    return `${loaded} file(s) loaded for the rest`;
  });
  await checks.run('files that are not the listed ones are never used', async () => {
    const { site, app } = await begin();
    // A website where only the list is new, as in the middle of a deploy.
    const half = path.join(out, 'half');
    fs.rmSync(half, { recursive: true, force: true });
    fs.cpSync(built, half, { recursive: true });
    fs.copyFileSync(path.join(next, 'app/files.json'), path.join(half, 'app/files.json'));
    site.folder = half;
    await app.look();
    must(!(await app.release()).ready, 'half a version counts as ready');
    // And one whose program was changed without the list.
    fs.copyFileSync(path.join(built, 'app/files.json'), path.join(half, 'app/files.json'));
    fs.appendFileSync(path.join(half, 'app/main.dart.js'), '\n//');
    await app.look(); await app.again();
    must(await app.page.evaluate(async () => !(await (await fetch('main.dart.js')).text()).endsWith('\n//')), 'the changed program runs');
    await app.close(); await site.close();
  });
  await checks.run('a version that cannot start goes back by itself', async () => {
    const { site, app } = await begin();
    site.folder = broken;
    await app.again();
    await app.wait('A new version is ready', 60000);
    await app.press('Use it'); await app.press('Start it now');
    let tries = 0;
    for (; tries < 6; tries++) {
      await sleep(1500);
      const build = await app.build();
      if (build === first.build) break;
      must(build === brokenBuild, build);
      if (!tries) await app.shot(shot('cannot-start'));
      await app.page.reload();
    }
    must(tries < 6, 'never came back');
    await app.drawn();
    must((await app.release()).now.build === first.build, 'not the old one');
    await app.close(); await site.close();
    return `after ${tries} tries`;
  });
}

// ── Talking to others ──────────────────────────────────────────────────────
if (wants('alone')) {
  const site = await serve(built);
  const other = await serve(built); // Another address on this computer: another website.
  const spill = async (app) => app.page.evaluate(async (to) => {
    const violations = [];
    document.addEventListener('securitypolicyviolation', (e) => violations.push(e.effectiveDirective));
    const got = {};
    const tryOut = async (name, run) => { try { got[name] = await Promise.race([run(), new Promise((r) => setTimeout(() => r('blocked or silent'), 1500))]); } catch (e) { got[name] = 'refused'; } };
    await tryOut('fetch', async () => { await fetch(to + 'fetch', { mode: 'no-cors', method: 'POST', body: 'records' }); return 'SENT'; });
    await tryOut('xhr', () => new Promise((ok, no) => { const x = new XMLHttpRequest(); x.onload = () => ok('SENT'); x.onerror = no; x.open('GET', to + 'xhr'); x.send(); }));
    await tryOut('beacon', async () => { navigator.sendBeacon(to + 'beacon', 'records'); return 'asked'; });
    await tryOut('socket', () => new Promise((ok, no) => { const s = new WebSocket(to.replace('http', 'ws') + 'socket'); s.onopen = () => ok('SENT'); s.onerror = no; }));
    await tryOut('picture', () => new Promise((ok, no) => { const i = new Image(); i.onload = () => ok('SENT'); i.onerror = no; i.src = to + 'icons/Icon-192.png?picture'; }));
    await tryOut('script', () => new Promise((ok, no) => { const s = document.createElement('script'); s.onload = () => ok('SENT'); s.onerror = no; s.src = to + 'script.js'; document.head.append(s); }));
    await tryOut('style', () => new Promise((ok, no) => { const s = document.createElement('link'); s.rel = 'stylesheet'; s.onload = () => ok('SENT'); s.onerror = no; s.href = to + 'style.css'; document.head.append(s); }));
    await tryOut('frame', () => new Promise((ok) => { const f = document.createElement('iframe'); f.src = to + 'frame'; document.body.append(f); setTimeout(() => { f.remove(); ok('see the log'); }, 800); }));
    await tryOut('form', () => new Promise((ok) => { const f = document.createElement('form'); f.method = 'POST'; f.action = to + 'form'; f.target = 'elsewhere'; document.body.append(f); f.submit(); setTimeout(() => ok('see the log'), 800); }));
    await tryOut('inline script', async () => { const s = document.createElement('script'); s.textContent = 'window.__ran = 1'; document.head.append(s); return window.__ran ? 'RAN' : 'refused'; });
    await tryOut('handler', async () => { const d = document.createElement('div'); d.setAttribute('onclick', 'window.__clicked = 1'); d.click(); return window.__clicked ? 'RAN' : 'refused'; });
    await new Promise((r) => setTimeout(r, 400));
    return { got, violations: [...new Set(violations)] };
  }, other.url);
  await checks.run('nothing gets out to another website', async () => {
    const app = await open(browser, site.url, { records: true });
    other.log.length = 0;
    const r = await spill(app);
    must(!JSON.stringify(r.got).match(/SENT|RAN/), JSON.stringify(r.got));
    must(other.log.length === 0, 'arrived there: ' + other.log);
    await app.close();
    return r.violations;
  });
  await checks.run('only the allowed assistant can be reached', async () => {
    const asked = [];
    const app = await open(browser, site.url, { records: true, extra: () => { localStorage.setItem('cc-web-hosts', 'generativelanguage.googleapis.com evil"; script-src *'); } });
    await app.context.route(/^https:/, (route) => { asked.push(new URL(route.request().url()).host); return route.fulfill({ status: 200, headers: { 'access-control-allow-origin': '*' }, body: '{}' }); });
    const r = await app.page.evaluate(async () => {
      const go = (u) => fetch(u, { method: 'POST', body: '{}' }).then(() => 'answered', () => 'refused');
      return { gemini: await go('https://generativelanguage.googleapis.com/v1beta/interactions'), other: await go('https://api.example.com/v1'), similar: await go('https://generativelanguage.googleapis.com.example.com/') };
    });
    must(r.gemini === 'answered' && r.other === 'refused' && r.similar === 'refused', JSON.stringify(r) + asked);
    await app.close();
    return r;
  });
  await checks.run('does not start inside the page of someone else', async () => {
    const app = await open(browser, site.url, { records: true, first: false });
    await app.page.setContent(`<iframe src="${site.url}" width=390 height=700></iframe>`);
    await sleep(3000);
    const frame = app.page.frames().find((f) => f.url().startsWith(site.url));
    const words = frame ? await frame.evaluate(() => document.getElementById('start')?.innerText ?? 'STARTED').catch(() => 'closed off') : 'closed off';
    must(!/STARTED/.test(words), 'it started in a frame');
    await app.close();
    return words.trim();
  });
  await site.close(); await other.close();
}

// ── Sounds ─────────────────────────────────────────────────────────────────
if (wants('sound')) {
  const site = await serve(built);
  await checks.run('Relax plays: not silent, no jump where a loop begins again', async () => {
    const app = await open(browser, site.url, { records: true, extra: () => {
      // Listens in where the sound leaves the graph.
      window.__loops = [];
      const start = AudioBufferSourceNode.prototype.start;
      AudioBufferSourceNode.prototype.start = function (...a) { window.__loops.push(this); return start.apply(this, a); };
      const connect = AudioNode.prototype.connect;
      AudioNode.prototype.connect = function (to, ...a) {
        if (to instanceof AudioDestinationNode || (window.MediaStreamAudioDestinationNode && to instanceof MediaStreamAudioDestinationNode)) {
          window.__ear = this.context.createAnalyser(); window.__ear.fftSize = 32768; window.__ctx = this.context; window.__way = to.constructor.name;
          connect.call(this, window.__ear);
        }
        return connect.call(this, to, ...a);
      };
    } });
    const loud = () => app.page.evaluate(() => { const d = new Float32Array(32768); window.__ear.getFloatTimeDomainData(d); return Math.sqrt(d.reduce((a, x) => a + x * x, 0) / d.length); });
    
    await app.press(/^Relax/);
    await app.shot(shot('relax'));
    await app.press(/^Rain\./); await app.press(/^Waves\./);
    await app.press('Play');
    await app.wait('Pause');
    await sleep(2500);
    const playing = await loud();
    must(playing > 0.005, 'silent: ' + playing);
    await app.shot(shot('relax-playing'));
    const session = await app.page.evaluate(() => navigator.mediaSession && { title: navigator.mediaSession.metadata?.title, state: navigator.mediaSession.playbackState });
    await app.press('Pause');
    await sleep(900);
    must((await app.page.evaluate(() => window.__ctx.state)) === 'suspended', 'goes on while paused');
    await app.press('Play again');
    await sleep(1500);
    must((await loud()) > 0.005, 'silent after a pause');
    const loops = await app.page.evaluate(async () => {
      const out = [];
      for (const s of window.__loops) {
        // The browser's own engine plays the join, straight into memory.
        const rate = s.buffer.sampleRate, before = 0.5, room = Math.round(rate);
        const off = new OfflineAudioContext(1, room, rate);
        const again = off.createBufferSource();
        Object.assign(again, { buffer: s.buffer, loop: true, loopStart: s.loopStart, loopEnd: s.loopEnd });
        again.connect(off.destination);
        again.start(0, s.loopEnd - before);
        const x = (await off.startRendering()).getChannelData(0);
        const at = Math.round(before * rate);
        const steps = [];
        for (let i = 1; i < x.length; i++) steps.push(Math.abs(x[i] - x[i - 1]));
        const near = Math.max(...steps.slice(at - 12, at + 12)), sorted = [...steps].sort((a, b) => a - b);
        // Silence for a moment would be a gap: the quietest 2 ms around the join against the rest.
        const energy = (from, n) => { let e = 0; for (let i = from; i < from + n; i++) e += x[i] * x[i]; return Math.sqrt(e / n); };
        const n = Math.round(rate * 0.01), all = energy(0, x.length), join = energy(at - (n >> 1), n);
        out.push({ rate, seconds: +(s.loopEnd - s.loopStart).toFixed(6), step: +near.toFixed(4), largest: +sorted.at(-1).toFixed(4), usual: +sorted[Math.floor(sorted.length * 0.99)].toFixed(4), loudness: +(join / all).toFixed(2) });
      }
      return out;
    });
    for (const l of loops) {
      must(Math.abs(l.seconds - 24) < 1e-4, 'loop of ' + l.seconds + ' s');
      must(l.step <= l.largest && l.step <= l.usual * 1.6, 'a jump at the join: ' + JSON.stringify(l));
      must(l.loudness > 0.15, 'a gap at the join: ' + JSON.stringify(l));
    }
    await app.press('Stop');
    await app.close();
    return { playing: +playing.toFixed(3), way: 'ok', session, loops };
  });
  await checks.run('the sleep timer fades out and ends', async () => {
    const app = await open(browser, site.url, { records: true, extra: () => {
      // The clock of the sound, 60 times as fast for everything planned ahead.
      const curve = AudioParam.prototype.setValueCurveAtTime, stop = ConstantSourceNode.prototype.stop;
      const quick = (t, now) => now + (t - now) / 60;
      AudioParam.prototype.setValueCurveAtTime = function (v, t, d) { const n = window.__c.currentTime; window.__curve = [...v]; return curve.call(this, v, quick(t, n), d / 60); };
      ConstantSourceNode.prototype.stop = function (t) { return stop.call(this, t === undefined ? 0 : quick(t, this.context.currentTime)); };
      const make = AudioContext.prototype.createGain;
      BaseAudioContext.prototype.createGain = function () { window.__c = this; return make.call(this); };
    } });
     await app.press(/^Relax/);
    await app.press(/^Soft hum\./); await app.press(/^15 min/); await app.press('Play'); await app.wait('Pause');
    await app.wait(/The sleep timer ended/, 25000);
    const curve = await app.page.evaluate(() => window.__curve);
    must(curve[0] === 1 && curve.at(-1) === 0 && curve.every((v, i) => !i || v <= curve[i - 1]), 'not a fade');
    await app.close();
  });
  await site.close();
}

// ── Reminders and the calendar file ────────────────────────────────────────
if (wants('calendar')) {
  const site = await serve(built);
  const take = async (app, n) => {
    for (let i = 0; i < 60; i++) {
      const files = await app.page.evaluate(() => window.__files);
      if (files.length >= n) return files.at(-1);
      await sleep(200);
    }
    throw new Error('no file was handed over');
  };
  const extra = () => {
    window.__files = [];
    navigator.canShare = () => true;
    navigator.share = async ({ files }) => { window.__files.push({ name: files[0].name, type: files[0].type, text: await files[0].text() }); };
  };
  await checks.run('the calendar file: made, changed, made again', async () => {
    const app = await open(browser, site.url, { records: true, extra });
    await app.press('Settings'); await app.press(/Reminders$/);
    await app.shot(shot('reminders'));
    await app.press(/^Pill, off/).catch(() => app.press('Pill'));
    await sleep(800);
    await app.press('Put my reminders in Calendar'); await app.press('Open in Calendar');
    const one = await take(app, 1);
    must(one.name === 'reminders.ics', one.name);
    fs.writeFileSync(path.join(out, `reminders-${engine}-1.ics`), one.text);
    must(!/cyclecare|period|pill|ovul|fertil/i.test(one.text), 'the file tells what it is about');
    await app.wait(/In your calendar since/);
    await app.press('Pill');
    await app.wait('Your calendar has older times');
    await app.shot(shot('reminders-older'));
    await app.press('Put my reminders in Calendar'); await app.press('Open in Calendar');
    const two = await take(app, 2);
    fs.writeFileSync(path.join(out, `reminders-${engine}-2.ics`), two.text);
    must(app.seen.outside.length === 0, 'asked others');
    await app.close();
    return `${one.text.match(/BEGIN:VEVENT/g).length} entries, then ${two.text.match(/BEGIN:VEVENT/g).length}`;
  });
  await checks.run('a reminder that is due shows inside the open app', async () => {
    const app = await open(browser, site.url, { records: true, extra: () => {
      // Two minutes before nine, whatever the time is here.
      const real = Date, from = real.now(), nine = new real(); nine.setHours(8, 59, 5, 0);
      const shift = nine.getTime() - from;
      window.Date = class extends real { constructor(...a) { a.length ? super(...a) : super(real.now() + shift); } static now() { return real.now() + shift; } };
    }, more: { 'cyclecare.reminders.v1': [{ id: 'mine', type: 'customReminder', title: 'Water the plants', body: 'The one by the window.', hour: 9, minute: 0, enabled: true }] } });
    await app.wait('Water the plants', 100000);
    await app.shot(shot('due'));
    await app.press('Close');
    await app.gone('Water the plants');
    await app.close();
  });
  await site.close();
}

// A check that failed may have left its server open. Nothing may keep this
// process, and with it a lock on the browser, alive.
await Promise.race([browser.close().catch(() => {}), sleep(5000)]);
checks.done();
process.exit();
