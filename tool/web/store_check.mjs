// Proves the web store in a real browser, with the real classes and no app.
//   node tool/web/store_check.mjs <chromium|webkit> <build/web-probe> [out.json]
// PLAYWRIGHT: folder that has playwright or playwright-core. CHROME: a browser
// to use for chromium. Exits with 1 when something is not as it should be.
import { createRequire } from 'node:module';
import http from 'node:http';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawnSync } from 'node:child_process';

const [engine = 'chromium', dir = 'build/web-probe', out] = process.argv.slice(2);
const require = createRequire(path.resolve(process.env.PLAYWRIGHT || '.') + '/');
let pw;
try { pw = require('playwright'); } catch { pw = require('playwright-core'); }

const types = { '.html': 'text/html', '.js': 'text/javascript', '.json': 'application/json', '.wasm': 'application/wasm' };
const server = http.createServer((req, res) => {
  const name = decodeURIComponent(req.url.split('?')[0]).replace(/^\/app\//, '/').replace(/\/$/, '/index.html');
  if (name === '/blank.html') { res.setHeader('content-type', 'text/html'); return res.end('<!doctype html><title>blank</title>'); }
  const file = path.join(dir, name);
  if (!file.startsWith(path.normalize(dir)) || !fs.existsSync(file)) { res.statusCode = 404; return res.end(); }
  res.setHeader('content-type', types[path.extname(file)] || 'application/octet-stream');
  fs.createReadStream(file).pipe(res);
});
await new Promise((done) => server.listen(0, '127.0.0.1', done));
const base = `http://localhost:${server.address().port}/app/`;

const results = [];
let failed = 0;
const check = (name, ok, detail = '') => {
  results.push({ name, ok: !!ok, detail });
  if (!ok) failed++;
  console.log(`${ok ? 'ok  ' : 'FAIL'} ${name}${detail === '' ? '' : `: ${typeof detail === 'string' ? detail : JSON.stringify(detail)}`}`);
};

const options = engine === 'chromium' ? { executablePath: process.env.CHROME || undefined } : {};
const profiles = [];
async function open(profile, extra = {}) {
  return pw[engine].launchPersistentContext(profile, { headless: true, ...options, ...extra });
}
const newProfile = () => { const p = fs.mkdtempSync(path.join(os.tmpdir(), 'cc-store-')); profiles.push(p); return p; };

async function page(context, init) {
  const p = await context.newPage();
  p.console = [];
  p.on('console', (m) => p.console.push(m.text()));
  p.on('pageerror', (e) => p.console.push(`page error: ${e.message}`));
  if (init) await p.addInitScript(init);
  await p.goto(base);
  await p.waitForFunction(() => window.cc, null, { timeout: 60000 });
  return p;
}
const ask = async (p, what, args = {}) => {
  const answer = JSON.parse(await p.evaluate(([w, a]) => window.cc(w, a), [what, JSON.stringify(args)]));
  if (answer.error) throw new Error(`${what}: ${answer.error}`);
  return answer.ok;
};
const refused = (p, what, args) => ask(p, what, args).then(() => null, (e) => e.message);

// Everything the site keeps, as a script on the page could read it.
const traces = (p) => p.evaluate(async () => {
  const bytes = (v) => v instanceof Uint8Array ? String.fromCharCode(...v.slice(0, 200000)) : v instanceof ArrayBuffer ? String.fromCharCode(...new Uint8Array(v).slice(0, 200000)) : null;
  const seen = [];
  for (const [n, s] of [['localStorage', localStorage], ['sessionStorage', sessionStorage]]) {
    for (let i = 0; i < s.length; i++) seen.push([`${n}:${s.key(i)}`, s.getItem(s.key(i))]);
  }
  seen.push(['cookie', document.cookie], ['title', document.title], ['url', location.href]);
  for (const name of await caches.keys()) {
    const cache = await caches.open(name);
    for (const r of await cache.keys()) seen.push([`cache:${r.url}`, await (await cache.match(r)).text()]);
  }
  let keys = 0, readable = 0;
  for (const { name } of await indexedDB.databases()) {
    const db = await new Promise((ok, no) => { const r = indexedDB.open(name); r.onsuccess = () => ok(r.result); r.onerror = no; });
    for (const s of db.objectStoreNames) {
      const store = () => db.transaction(s).objectStore(s);
      const all = (r) => new Promise((ok) => { r.onsuccess = () => ok(r.result); });
      const names = await all(store().getAllKeys()), values = await all(store().getAll());
      for (const [i, value] of values.entries()) {
        if (value instanceof CryptoKey) { keys++; if (value.extractable) readable++; }
        seen.push([`idb:${name}:${String(names[i])}`, bytes(value) ?? String(value)]);
      }
    }
    db.close();
  }
  return { seen, keys, readable };
});
const find = (seen, words) => seen.filter(([k, v]) => words.some((w) => k.includes(w) || String(v).includes(w))).map(([k]) => k);

// Raw changes to the table, as damage would make them.
const damage = (p, pattern, how) => p.evaluate(async ([pattern, how]) => {
  const db = await new Promise((ok) => { const r = indexedDB.open('cyclecare'); r.onsuccess = () => ok(r.result); });
  const tx = db.transaction('rows', 'readwrite'), rows = tx.objectStore('rows');
  const keys = await new Promise((ok) => { const r = rows.getAllKeys(); r.onsuccess = () => ok(r.result); });
  const hit = keys.filter((k) => new RegExp(pattern).test(k));
  for (const k of hit) {
    if (how === 'delete') { rows.delete(k); continue; }
    if (how === 'junk') { rows.put('junk', k); continue; }
    const r = rows.get(k);
    r.onsuccess = () => { const v = r.result; if (v instanceof Uint8Array) { v[v.length >> 1] ^= 1; rows.put(v, k); } else rows.delete(k); };
  }
  await new Promise((ok) => { tx.oncomplete = ok; });
  db.close();
  return hit;
}, [pattern, how]);

const secretWords = ['cramps at night', 'Zorblax', 'sk-secret-key', 'argon2id', 'pain_entries', 'daily_logs', 'cyclecare.pin'];
const seedOld = () => {
  localStorage.setItem('flutter.cyclecare.daily_logs.v1', JSON.stringify('[{"notes":"cramps at night"}]'));
  localStorage.setItem('flutter.cyclecare.pain_entries.v1', JSON.stringify(['Zorblax', 'two']));
  localStorage.setItem('flutter.cc.week_start', '1');
  localStorage.setItem('flutter.cc.show_fertile', 'false');
};

async function section(name, work) {
  if (process.env.ONLY && !name.includes(process.env.ONLY)) return;
  console.log(`\n${name}`);
  try { await Promise.race([work(), new Promise((_, no) => setTimeout(() => no(new Error('took too long')), 900000))]); } catch (e) { check(name, false, String(e.stack || e).slice(0, 600)); }
}

await section('First start and the move from the unencrypted build', async () => {
  const profile = newProfile();
  let c = await open(profile);
  let p = await page(c);
  console.log(JSON.stringify(await ask(p, 'place')));
  await p.evaluate(seedOld);
  // What flutter_secure_storage 10 leaves: its key and the value beside it.
  await p.evaluate(async () => {
    const key = await crypto.subtle.generateKey({ name: 'AES-GCM', length: 256 }, true, ['encrypt', 'decrypt']);
    const b64 = (b) => btoa(String.fromCharCode(...new Uint8Array(b)));
    localStorage.setItem('FlutterSecureStorage', b64(await crypto.subtle.exportKey('raw', key)));
    const iv = crypto.getRandomValues(new Uint8Array(12));
    const sealed = await crypto.subtle.encrypt({ name: 'AES-GCM', iv }, key, new TextEncoder().encode('sk-secret-key'));
    localStorage.setItem('FlutterSecureStorage.cc.assistant.connection.v1', `${b64(iv)}.${b64(sealed)}`);
  });
  const before = await traces(p);
  check('the search finds the old readable records', find(before.seen, ['cramps at night']).length === 1);
  await p.reload();
  await p.waitForFunction(() => window.cc);
  check('it opens', await ask(p, 'start') === 'ready');
  const all = await ask(p, 'all');
  check('every value and type came along', all['cyclecare.daily_logs.v1'].includes('cramps at night') && all['cyclecare.pain_entries.v1'].length === 2 && all['cc.week_start'] === 1 && all['cc.show_fertile'] === false, Object.keys(all).length);
  check('the old secret came along', await ask(p, 'readSecret', { key: 'cc.assistant.connection.v1' }) === 'sk-secret-key');
  await ask(p, 'secret', { key: 'cyclecare.pin', value: '$argon2id$hash' });
  const after = await traces(p);
  check('nothing readable in any storage, names included', find(after.seen, secretWords).length === 0, find(after.seen, secretWords));
  check('localStorage holds only the kept mark', after.seen.filter(([k]) => k.startsWith('localStorage')).map(([k]) => k).join() === 'localStorage:cyclecare-kept', after.seen.filter(([k]) => k.startsWith('localStorage')).map(([k]) => k));
  check('the browser keys cannot be read out', after.keys === 2 && after.readable === 0, { keys: after.keys, readable: after.readable });
  check('nothing in the console', p.console.filter((l) => secretWords.some((w) => l.includes(w))).length === 0);
  await c.close();
  c = await open(profile);
  p = await page(c);
  check('it is all there after closing the browser', await ask(p, 'start') === 'ready' && (await ask(p, 'get', { key: 'cyclecare.daily_logs.v1' })).includes('cramps') && await ask(p, 'readSecret', { key: 'cc.assistant.connection.v1' }) === 'sk-secret-key');
  // The files on the disk, too: a copy of the browser's folder.
  await c.close();
  const hits = [];
  const walk = (d) => { for (const f of fs.readdirSync(d, { withFileTypes: true })) { const q = path.join(d, f.name); if (f.isDirectory()) walk(q); else if (f.isFile()) { const b = fs.readFileSync(q); for (const w of ['cramps at night', 'Zorblax', 'sk-secret-key']) if (b.includes(w) || b.includes(Buffer.from(w, 'utf16le'))) hits.push(`${path.relative(profile, q)}: ${w}`); } } };
  walk(profile);
  results.push({ name: 'browser files after the move', ok: true, detail: hits });
  console.log(`note browser files that still hold the old readable text: ${JSON.stringify(hits)}`);
});

await section('Killed 50 times in the middle of writing', async () => {
  const profile = newProfile();
  let c = await open(profile);
  let p = await page(c);
  await ask(p, 'start');
  const text = (n) => JSON.stringify({ n, fill: 'x'.repeat(200000) + n });
  for (const k of ['a', 'b']) await ask(p, 'set', { key: k, value: text(0) });
  let lost = 0, torn = 0, healed = 0, blocked = 0;
  const saved = { a: 0, b: 0 }, tried = { a: 0, b: 0 };
  for (let round = 1; round <= 50; round++) {
    const began = Date.now();
    await p.exposeFunction(`done${round}`, (k, n) => { saved[k] = Math.max(saved[k], n); }).catch(() => {});
    const from = round * 1000;
    for (const k of ['a', 'b']) tried[k] = from + 999;
    p.evaluate(async ([round, from]) => {
      for (let i = 1; i < 999; i++) {
        for (const k of ['a', 'b']) {
          const n = from + i;
          const r = JSON.parse(await window.cc('set', JSON.stringify({ key: k, value: JSON.stringify({ n, fill: 'x'.repeat(200000) + n }) })));
          if (r.ok === true) window[`done${round}`](k, n);
        }
      }
    }, [round, from]).catch(() => {});
    await new Promise((r) => setTimeout(r, 20 + Math.random() * 400));
    // The page's own process dies on the spot (Chromium), or the whole
    // browser does, as when the phone runs out of battery.
    if (engine === 'chromium' && round % 5) {
      const cdp = await c.newCDPSession(p);
      const gone = new Promise((r) => p.once('crash', r));
      cdp.send('Page.crash').catch(() => {});
      await gone;
      p = await page(c);
    } else {
      const closed = new Promise((r) => c.once('close', r));
      spawnSync('pkill', ['-9', '-f', profile]);
      await Promise.race([closed, new Promise((r) => setTimeout(r, 5000))]);
      for (const f of ['SingletonLock', 'SingletonCookie', 'SingletonSocket']) fs.rmSync(path.join(profile, f), { force: true });
      c = await open(profile);
      p = await page(c);
    }
    let state;
    for (let i = 0; i < 40 && (state = await ask(p, 'start')) === 'elsewhere'; i++) await new Promise((r) => setTimeout(r, 100));
    if (state !== 'ready') { blocked++; console.log(`round ${round}: ${state}`); break; }
    healed += await ask(p, 'healed');
    for (const k of ['a', 'b']) {
      try {
        const v = JSON.parse(await ask(p, 'get', { key: k }));
        if (v.fill !== 'x'.repeat(200000) + v.n) torn++;
        if (v.n < saved[k]) { lost++; console.log(`round ${round}: ${k} is ${v.n}, saved ${saved[k]}`); }
      } catch { torn++; }
    }
    if (round % 10 === 0 || process.env.SHOW) console.log(`round ${round}: ${Date.now() - began} ms, saved ${JSON.stringify(saved)}`);
  }
  check('50 kills: always opens, nothing torn, nothing saved was lost', !lost && !torn && !blocked, { lost, torn, blocked, healed, lastSaved: saved });
  await c.close();
});

await section('Damaged entries', async () => {
  const c = await open(newProfile());
  let p = await page(c);
  const again = async () => { await p.reload(); await p.waitForFunction(() => window.cc); return ask(p, 'start'); };
  await ask(p, 'start');
  for (const v of ['one', 'two']) for (const k of ['a', 'b', 'c']) await ask(p, 'set', { key: k, value: v });
  await ask(p, 'secret', { key: 'cyclecare.pin', value: 'hash' });
  for (const [what, pattern] of [['device key 1', '^vault/device\\.1\\.key$'], ['wrapped root key 1', '^vault/device\\.1$'], ['device key 2', '^vault/device\\.2\\.key$'], ['every first copy of a secret', '^vault/secret/.*\\.1$'], ['every second copy of a secret', '^vault/secret/.*\\.2$'], ['the marker', 'store\\.meta$']]) {
    for (const how of ['flip', 'junk', 'delete']) {
      if (what.startsWith('every') && how === 'junk') continue;
      const hit = await damage(p, pattern, how);
      const state = await again();
      const ok = state === 'ready' && await ask(p, 'get', { key: 'a' }) === 'two' && await ask(p, 'readSecret', { key: 'cyclecare.pin' }) === 'hash';
      check(`${what}, ${how}`, ok && hit.length > 0, `${hit.length} rows, ${state}`);
      // Fresh second copies, so the next damage meets two again.
      await ask(p, 'secret', { key: 'cyclecare.pin', value: 'hash' });
      if (what.startsWith('every')) { const key = await ask(p, 'readSecret', { key: 'cc.store.key.v1' }); await ask(p, 'secret', { key: 'cc.store.key.v1', value: key }); }
    }
  }
  const files = await p.evaluate(async () => { const db = await new Promise((ok) => { const r = indexedDB.open('cyclecare'); r.onsuccess = () => ok(r.result); }); const r = db.transaction('rows').objectStore('rows').getAllKeys(); return new Promise((ok) => { r.onsuccess = () => { db.close(); ok(r.result.filter((k) => k.endsWith('.ccs'))); }; }); });
  await damage(p, files[0].replace(/[.]/g, '\\.') + '$', 'flip');
  let state = await again();
  const values = Object.values(await ask(p, 'all')).sort().join();
  check('one damaged record comes back from its earlier copy', state === 'ready' && await ask(p, 'healed') === 1 && values === 'one,two,two', values);
  await damage(p, files[1].replace(/\.ccs$/, ''), 'flip');
  state = await again();
  check('both copies damaged: it says so and changes nothing', state.startsWith('blocked damaged 1/2'), state);
  check('the rest opens', await ask(p, 'openWithoutDamaged') === true && Object.keys(await ask(p, 'all')).length === 2);
  await damage(p, '^vault/', 'delete');
  state = await again();
  check('all keys gone: recovery, not an empty app', state === 'blocked keyMissing 0/0', state);
  check('starting empty works and keeps the rest aside', await ask(p, 'startFresh') === true);
  await p.evaluate(() => new Promise((ok) => { const r = indexedDB.deleteDatabase('cyclecare'); r.onsuccess = r.onblocked = ok; }));
  state = await again();
  check('the whole database gone: it says so', state.startsWith('blocked gone'), state);
  await c.close();
});

// SMALL_DISK is a folder on a disk of a few hundred megabytes, so the browser
// really runs out. Without it the refusal is made up.
await section('A full disk', async () => {
  const small = process.env.SMALL_DISK;
  const profile = small ? fs.mkdtempSync(path.join(small, 'p-')) : newProfile();
  const c = await open(profile);
  const p = await page(c);
  await ask(p, 'start');
  await ask(p, 'set', { key: 'a', value: 'before' });
  if (!small) await p.evaluate(() => { const put = IDBObjectStore.prototype.put; IDBObjectStore.prototype.put = function (v, k) { if (v instanceof Uint8Array && v.length > 100000) throw new DOMException('full', 'QuotaExceededError'); return put.call(this, v, k); }; });
  await p.evaluate(() => { let s = ''; while (s.length < 6000000) s += Math.random().toString(36).slice(2); window.noise = s; });
  const fill = (key, n) => p.evaluate(async ([key, n]) => JSON.parse(await window.cc('set', JSON.stringify({ key, value: n + window.noise }))).ok, [key, n]);
  let n = 0;
  while (n < 400 && await fill(`f${n}`, n) === true) n++;
  check(`${small ? 'on a really full disk' : 'with a made-up refusal'} the save says no`, n < 400, `${n} large values fitted`);
  check('a change of a small value either says no or is kept', typeof await ask(p, 'set', { key: 'a', value: 'after' }) === 'boolean');
  const now = await ask(p, 'get', { key: 'a' });
  await p.reload(); await p.waitForFunction(() => window.cc);
  const state = await ask(p, 'start');
  check('the records open although nothing fits any more', state === 'ready', state);
  const all = await p.evaluate(async () => Object.entries(JSON.parse(await window.cc('all', '{}')).ok).map(([k, v]) => [k, k === 'a' ? v : v.length]));
  check('everything that was saved is there', all.length === n + 1 && all.find(([k]) => k === 'a')[1] === now, { values: all.length, a: now });
  await c.close();
  if (small) fs.rmSync(profile, { recursive: true, force: true });
});

await section('Two tabs', async () => {
  const c = await open(newProfile());
  const one = await page(c);
  await ask(one, 'start');
  await ask(one, 'set', { key: 'a', value: 'from one' });
  const two = await page(c);
  check('the second tab waits', await ask(two, 'start') === 'elsewhere');
  const last = ask(one, 'set', { key: 'a', value: 'last from one' });
  check('it can take over', await ask(two, 'start', { takeOver: true }) === 'ready');
  await last;
  check('what the first was saving is there', await ask(two, 'get', { key: 'a' }) === 'last from one');
  await ask(two, 'set', { key: 'a', value: 'from two' });
  check('the first can no longer write', await ask(one, 'set', { key: 'a', value: 'ghost' }) === false);
  check('and knows it', await one.evaluate(() => window.ccLost === true));
  await two.reload(); await two.waitForFunction(() => window.cc); await ask(two, 'start');
  check('nothing was mixed up', await ask(two, 'get', { key: 'a' }) === 'from two');
  // Without Web Locks only the row in the table protects.
  const bare = await c.newPage();
  await bare.addInitScript(() => Object.defineProperty(navigator, 'locks', { value: undefined }));
  await bare.goto(base); await bare.waitForFunction(() => window.cc);
  await ask(bare, 'start');
  check('without Web Locks the older tab is still refused', await ask(two, 'set', { key: 'a', value: 'ghost' }) === false && await ask(bare, 'get', { key: 'a' }) === 'from two');
  await c.close();
});

await section('Passphrase', async () => {
  const profile = newProfile();
  let c = await open(profile);
  let p = await page(c);
  await ask(p, 'start');
  await ask(p, 'set', { key: 'a', value: 'cramps at night' });
  await ask(p, 'secret', { key: 'cyclecare.pin', value: 'hash' });
  const names = async () => (await traces(p)).seen.map(([k]) => k).filter((k) => k.startsWith('idb:'));
  const before = await names();
  const t = Date.now();
  await ask(p, 'protect', { value: 'purple tram sings' });
  console.log(`locking took ${Date.now() - t} ms`);
  const after = await names();
  check('no browser key is left, and every row is new', !after.some((k) => k.includes('vault/device')) && !after.some((k) => /records|secret/.test(k) && !k.endsWith('store.meta') && before.includes(k)));
  check('it goes on working', await ask(p, 'get', { key: 'a' }) === 'cramps at night' && await ask(p, 'set', { key: 'b', value: 'later' }) === true);
  await c.close(); c = await open(profile); p = await page(c);
  await c.setOffline?.(true);
  check('after a restart it is locked', await ask(p, 'start') === 'locked');
  check('a wrong passphrase opens nothing', await ask(p, 'phrase', { value: 'purple tram singt' }) === 'wrong');
  check('secrets are closed as well', /Locked|locked/.test(await refused(p, 'readSecret', { key: 'cyclecare.pin' }) || ''));
  const s = Date.now();
  check('the right one opens it, offline', await ask(p, 'phrase', { value: 'purple tram sings' }) === 'ready' && await ask(p, 'get', { key: 'b' }) === 'later');
  console.log(`opening took ${Date.now() - s} ms`);
  await damage(p, '^vault/phrase\\.1$', 'flip');
  await p.evaluate(() => {});
  await c.setOffline?.(false);
  await p.reload(); await p.waitForFunction(() => window.cc); await ask(p, 'start');
  check('one damaged copy of the lock does not lock anyone out', await ask(p, 'phrase', { value: 'purple tram sings' }) === 'ready');
  await ask(p, 'unprotect');
  await p.reload(); await p.waitForFunction(() => window.cc);
  check('turned off, it opens by itself', await ask(p, 'start') === 'ready' && await ask(p, 'get', { key: 'a' }) === 'cramps at night');
  await c.close();
});

if (engine === 'chromium') {
  await section('Passkey (virtual authenticator)', async () => {
    const c = await open(newProfile());
    const p = await page(c);
    const cdp = await c.newCDPSession(p);
    await cdp.send('WebAuthn.enable');
    const add = (hasPrf) => cdp.send('WebAuthn.addVirtualAuthenticator', { options: { protocol: 'ctap2', ctap2Version: 'ctap2_1', transport: 'internal', hasResidentKey: true, hasUserVerification: true, isUserVerified: true, automaticPresenceSimulation: true, hasPrf } });
    const { authenticatorId } = await add(true);
    await ask(p, 'start');
    await ask(p, 'set', { key: 'a', value: 'cramps at night' });
    check('it is offered', await ask(p, 'passkeyAvailable') === true);
    await ask(p, 'protect', { value: 'purple tram sings', passkey: true });
    const reload = async () => { await p.reload(); await p.waitForFunction(() => window.cc); return ask(p, 'start'); };
    check('locked after a restart', await reload() === 'locked');
    check('the passkey opens the records', await ask(p, 'passkey') === 'ready' && await ask(p, 'get', { key: 'a' }) === 'cramps at night');
    await cdp.send('WebAuthn.setUserVerified', { authenticatorId, isUserVerified: false });
    await reload();
    check('someone else cannot', /cancelled/.test(await refused(p, 'passkey') || ''), await refused(p, 'passkey'));
    await cdp.send('WebAuthn.removeVirtualAuthenticator', { authenticatorId });
    check('the passkey is lost: the passphrase still opens it', await ask(p, 'phrase', { value: 'purple tram sings' }) === 'ready' && await ask(p, 'get', { key: 'a' }) === 'cramps at night');
    await ask(p, 'unprotect');
    await add(false);
    const answer = await refused(p, 'protect', { value: 'purple tram sings', passkey: true });
    check('a passkey without PRF is refused with a reason', /noSecret/.test(answer || ''), answer);
    check('and nothing changed', await reload() === 'ready');
    await c.close();
  });
}

await section('Erase everything', async () => {
  const c = await open(newProfile());
  const p = await page(c);
  await ask(p, 'start');
  await ask(p, 'set', { key: 'a', value: 'cramps at night' });
  await ask(p, 'secret', { key: 'cyclecare.pin', value: 'hash' });
  await ask(p, 'secret', { key: 'cc.partner.erase_later.v1', value: 'later' });
  await p.evaluate(async () => {
    localStorage.setItem('left', 'over'); sessionStorage.setItem('left', 'over');
    await (await caches.open('data')).put('/x', new Response('cramps at night'));
    await (await caches.open('cyclecare-app-1')).put('/main.js', new Response('program'));
    await new Promise((ok) => { const r = indexedDB.open('other', 1); r.onsuccess = () => { r.result.close(); ok(); }; });
  });
  check('nothing refuses', (await ask(p, 'erase')).length === 0);
  const state = await p.evaluate(async () => ({ local: localStorage.length, session: sessionStorage.length, caches: await caches.keys(), dbs: (await indexedDB.databases()).map((d) => d.name) }));
  check('storage is empty, the program files stay', state.local === 0 && state.session === 0 && state.caches.join() === 'cyclecare-app-1' && state.dbs.join() === 'cyclecare', state);
  const rows = (await traces(p)).seen.filter(([k]) => k.startsWith('idb:'));
  check('only what is needed to finish with the partner server is left, encrypted', !rows.some(([k]) => k.includes('records/')) && rows.filter(([k]) => k.includes('secret/')).length === 2 && await ask(p, 'readSecret', { key: 'cc.partner.erase_later.v1' }) === 'later' && await ask(p, 'readSecret', { key: 'cyclecare.pin' }) === null, rows.length);
  check('the app starts new', await ask(p, 'start') === 'new' && Object.keys(await ask(p, 'all')).length === 0);
  // Cut short: only the first step was done.
  await ask(p, 'set', { key: 'a', value: 'x' });
  await p.evaluate(async () => { localStorage.setItem('left', 'over'); const db = await new Promise((ok) => { const r = indexedDB.open('cyclecare'); r.onsuccess = () => ok(r.result); }); const tx = db.transaction('rows', 'readwrite'); tx.objectStore('rows').clear(); tx.objectStore('rows').put(new Uint8Array(1), 'erasing'); await new Promise((ok) => { tx.oncomplete = ok; }); db.close(); });
  await p.reload(); await p.waitForFunction(() => window.cc);
  check('an erase cut short is finished at the next start', await ask(p, 'start') === 'new' && await p.evaluate(() => localStorage.getItem('left')) === null);
  await c.close();
});

await section('Gate and promise', async () => {
  const agent = 'Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.5 Mobile/15E148 Safari/604.1';
  const c = await open(newProfile(), { userAgent: agent });
  const p = await page(c);
  check('an iPhone tab stops at the gate', await ask(p, 'start', { pastGate: false }) === 'gate homeScreen');
  check('and stored nothing', (await traces(p)).seen.filter(([k]) => /^(idb:|localStorage)/.test(k)).length === 0);
  const home = await page(c, () => Object.defineProperty(navigator, 'standalone', { value: true }));
  check('the home screen app starts', await ask(home, 'start', { pastGate: false }) === 'new');
  console.log(`note lasting storage before and after asking: ${JSON.stringify(await ask(home, 'askPromise'))}`);
  await c.close();
});

await section('Speed of the slow hashes', async () => {
  const c = await open(newProfile());
  const p = await page(c);
  await ask(p, 'hashPin');
  const times = await ask(p, 'hashPin');
  check('PIN and passphrase', times.verified, times);
  await c.close();
});

if (out) fs.mkdirSync(path.dirname(out), { recursive: true });
if (out) fs.writeFileSync(out, JSON.stringify({ engine, failed, results }, null, 1));
for (const profile of profiles) fs.rmSync(profile, { recursive: true, force: true });
console.log(`\n${engine}: ${results.length - failed} of ${results.length} as they should be`);
server.close();
process.exit(failed ? 1 : 0);
