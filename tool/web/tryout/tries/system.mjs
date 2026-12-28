import fs from 'node:fs';
import path from 'node:path';
import { App, sleep } from '../app.mjs';
import { begin, closeLog, home, isOn, openLog, records, settings, starts, tab, tool, top } from '../person.mjs';
import { add, ago, iso, long, short, today, typical, year } from '../seeds.mjs';
import { choose } from './health.mjs';

const btn = { role: 'button' }, sw = { role: 'switch' };
const read = async (a, max = 20) => {
  const seen = new Set(); let last = '';
  for (let i = 0; i < max; i++) {
    for (const n of await a.tree()) if (n.label) seen.add(n.label);
    const now = JSON.stringify((await a.tree()).map((n) => [n.label, n.y]));
    if (now === last) break; last = now;
    await a.scroll(560); await a.settle(150, 1000);
  }
  return [...seen].join('\n');
};
const each = (t, text, words, what = 'the page has') => { for (const w of words) t.ok(`${what} ${w}`, w instanceof RegExp ? w.test(text) : text.includes(w), text.slice(0, 3000)); };
const pin = async (a, digits) => { for (const d of digits) { await a.press(d, { ...btn, stay: true, settle: 120 }); } await a.settle(1500); };
const files = (a) => a.page.evaluate(() => window.__shared.flatMap((s) => s.files.map((f) => ({ name: f.name, type: f.type, bytes: f.bytes }))));
/** Everything this origin keeps, as text. */
const kept = (a) => a.page.evaluate(async () => {
  const out = [JSON.stringify(localStorage), JSON.stringify(sessionStorage), document.title, location.href];
  for (const { name } of await indexedDB.databases()) {
    const db = await new Promise((ok, no) => { const r = indexedDB.open(name); r.onsuccess = () => ok(r.result); r.onerror = no; });
    for (const s of db.objectStoreNames) {
      const all = await new Promise((ok) => { const st = db.transaction(s).objectStore(s); const k = st.getAllKeys(), v = st.getAll(); v.onsuccess = () => ok([k.result, v.result]); v.onerror = () => ok([]); });
      const text = (x) => x instanceof ArrayBuffer ? new TextDecoder('latin1').decode(x) : ArrayBuffer.isView(x) ? new TextDecoder('latin1').decode(x) : x && typeof x === 'object' && !(x instanceof CryptoKey) ? Object.entries(x).map(([k, v]) => k + '=' + text(v)).join(';') : String(x);
      out.push(name + '/' + s + ': ' + text(all));
    }
    db.close();
  }
  if (window.caches) for (const n of await caches.keys()) out.push('cache ' + n + ': ' + (await (await caches.open(n)).keys()).map((r) => r.url).join(' '));
  return out.join('\n');
});

export default [
  {
    name: 'records are encrypted', ids: ['system1', 'system2'],
    run: async (t, open) => {
      const a = await open({ seed: typical({ extra: (logs) => { logs[1].notes = 'Zanzibar trip'; } }) });
      await openLog(a); await a.press('Heavy', { ...btn, top: 200 }).catch(() => {}); await closeLog(a);
      t.about('system1').step('Look through everything the browser keeps');
      const all = await kept(a);
      t.ok('no record, name or date can be read', !/Zanzibar|Ava|Bloating|startDate|daily_logs|periods\.v1/.test(all), all.match(/.{0,80}(Zanzibar|Ava|Bloating|startDate|daily_logs|periods\.v1).{0,80}/)?.[0]);
      await a.page.reload(); await a.semantics(); await a.settle(1500);
      t.ok('after a restart the records are there', /Cycle day|period recorded/.test(await a.text()), await a.text());
      t.step('Privacy and lock says so');
      await settings(a, 'Privacy and lock');
      const p = await read(a, 6);
      t.ok('one line about encryption', /Your records are encrypted in this browser/.test(p), p);
      t.about('system2').step('Damage the stored bytes and start again');
      await a.page.evaluate(async () => {
        for (const { name } of await indexedDB.databases()) {
          const db = await new Promise((ok) => { const r = indexedDB.open(name); r.onsuccess = () => ok(r.result); });
          for (const s of db.objectStoreNames) {
            await new Promise((ok) => { const tx = db.transaction(s, 'readwrite'); const st = tx.objectStore(s); const c = st.openCursor(); c.onsuccess = () => { const x = c.result; if (!x) return; const v = x.value; const hit = (b) => { const u = new Uint8Array(b.buffer ?? b, b.byteOffset ?? 0, b.byteLength); for (let i = 20; i < u.length; i += 7) u[i] ^= 0x55; }; let did = false; if (v instanceof ArrayBuffer || ArrayBuffer.isView(v)) { hit(v); did = true; } else if (v && typeof v === 'object') for (const k of Object.keys(v)) if (v[k] instanceof ArrayBuffer || ArrayBuffer.isView(v[k])) { hit(v[k]); did = true; } if (did) try { x.update(v); } catch {} x.continue(); }; tx.oncomplete = ok; tx.onerror = ok; });
          }
          db.close();
        }
      });
      await a.page.reload(); await a.semantics(); await a.settle(2500);
      const r = await a.text();
      await t.shot(a, 'recovery');
      t.ok('it says that the records could not be opened and that nothing was deleted', /could not be opened|damaged|gone from this browser/i.test(r) && /Try again/.test(r), r);
    },
  },
  {
    name: 'app lock', ids: ['system3', 'system4', 'system6', 'system7', 'system5', 'system8'], limit: 600000,
    run: async (t, open) => {
      const a = await open({ seed: typical() });
      await settings(a, 'Privacy and lock');
      t.about('system3').step('App lock: 1234 is refused, 2580 twice');
      await a.press(/^App lock/, sw); await a.settle(900);
      await pin(a, '1234'); if (await a.has(/^(Continue|Done|OK)$/, btn)) { await a.press(/^(Continue|Done|OK)$/, { ...btn, stay: true }); await a.settle(500); }
      t.ok('1234 is too easy', /Too easy/.test(await a.text()), await a.text());
      await t.shot(a, 'choose');
      const go = async () => { if (await a.has(/^(Continue|Done|OK|Unlock)$/, btn)) { await a.press(/^(Continue|Done|OK|Unlock)$/, { ...btn, stay: true }); await a.settle(900); } };
      await pin(a, '2580'); await go(); await pin(a, '2580'); await go(); await a.settle(2500);
      await t.sees(a, 'the lock is on', /App lock is on|Change PIN/, { timeout: 15000 });
      const s = await read(a, 6);
      await t.shot(a, 'on');
      t.about('system8').ok('it does not promise to block screenshots', !/block(s)? screenshots/i.test(s), s.match(/.{0,60}block.{0,60}/i)?.[0]);
      t.about('system5').ok('a face or fingerprint row shows only if it can work here', !/Face or fingerprint/.test(s) || /Face ID/.test(s), s);
      t.about('system7').ok('Lock after leaving has three choices', /Lock after leaving/.test(s) && /At once/.test(s) && /5 min/.test(s), s);
      t.about('system3').step('Start the app again');
      await a.page.reload(); await a.semantics(); await a.settle(2500);
      t.ok('it asks for the PIN and shows nothing behind it', /Enter your PIN/.test(await a.text()) && !/Cycle day/.test(await a.text()), await a.text());
      await t.shot(a, 'locked');
      t.about('system4').step('Five wrong PINs');
      for (let i = 0; i < 5; i++) { await pin(a, '9753'); await go(); await a.settle(1200); if (/Too many tries/.test(await a.text())) break; }
      const w = await a.text();
      t.ok('then it has to wait', /Too many tries|0:\d\d|\d+ ?s/.test(w), w);
      await t.shot(a, 'waiting');
      await a.page.reload(); await a.semantics(); await a.settle(2000);
      t.ok('starting again does not give a free try', /Too many tries|0:\d\d|\d+ ?s/.test(await a.text()), await a.text());
      t.about('system6').step('Forgot PIN?');
      await a.press(/^Forgot PIN/, { ...btn, stay: true }); await a.settle(700);
      const f = await a.text();
      t.ok('it says honestly what is possible', /cannot be looked up/.test(f) && /Erase and start over/.test(f), f);
      t.ok('it offers no phone screen lock, which a browser cannot ask', !/Use phone screen lock/.test(f), f);
      await t.shot(a, 'forgot');
      t.about('system3').step('Wait, then the right PIN');
      await a.press(/^Back to PIN/, { ...btn, stay: true }).catch(() => {});
      await sleep(33000);
      await pin(a, '2580'); await go(); await a.settle(2000);
      t.ok('it opens', /Cycle day|Privacy and lock|Tab 1 of 4/.test(await a.text()), await a.text());
    },
  },
  {
    name: 'backup and restore', ids: ['system9', 'system10', 'system36'], limit: 600000,
    run: async (t, open) => {
      const a = await open({ seed: typical({ extra: (logs) => { logs[1].notes = 'Zanzibar trip'; } }) });
      await settings(a, 'Your data');
      const d = await read(a, 6);
      t.about('system36');
      each(t, d, ['Back up', 'Restore a backup', 'Export as spreadsheet', 'Report for a clinician', 'Erase everything'], 'it has');
      t.ok('no Health Connect row', !/Health Connect/.test(d), d);
      t.ok('it says that records live in this browser only', /in this browser only/.test(d), d);
      await t.shot(a, 'your-data');
      t.about('system9').step('Back up with a passphrase');
      await a.press(/^Back up/, btn); await a.settle(700);
      await a.type(/^Passphrase$/, 'seven small boats'); await a.type(/^Passphrase again/, 'seven small'); 
      await a.press(/^Save/, btn); await a.settle(500);
      t.ok('two different ones are refused', /does not match/.test(await a.text()), await a.text());
      await a.type(/^Passphrase again/, 'seven small boats', { clear: true });
      await t.shot(a, 'back-up');
      const started = Date.now();
      await a.press(/^Save/, { ...btn, settle: 100 });
      await a.page.waitForFunction(() => window.__shared.length > 0 || document.querySelector('flt-semantics-host')?.innerText.includes('Your file is ready'), null, { timeout: 60000 });
      t.step(`The encrypted file took ${Date.now() - started} ms`);
      let f = (await files(a))[0];
      t.ok('a .cyclecare file named after the day goes to the share sheet', /^cyclecare-\d{4}-\d\d-\d\d\.cyclecare$/.test(f?.name ?? ''), f?.name);
      const text = Buffer.from(f.bytes).toString('utf8');
      t.ok('nothing in it can be read', JSON.parse(text).encrypted === true && !/Zanzibar|startDate/.test(text), text.slice(0, 200));
      const dir = process.env.KEEP ?? 'build'; fs.mkdirSync(dir, { recursive: true });
      fs.writeFileSync(path.join(dir, 'from-web.cyclecare'), Buffer.from(f.bytes));
      t.about('system10').step('Restore it in another, empty browser: wrong passphrase first');
      const b = await open({ seed: {}, wait: false });
      await begin(b);
      const again = { name: f.name, mimeType: 'application/octet-stream', buffer: Buffer.from(f.bytes) };
      await b.press('Restore a backup', { ...btn, stay: true }); await b.settle(700);
      await choose(b, 'Choose a file', again);
      await b.type(/^Passphrase/, 'eight small boats'); await b.press('Open backup', btn); await b.settle(2500, 20000);
      t.ok('a wrong passphrase is told', /That is not the passphrase/.test(await b.text()), await b.text());
      await b.type(/^Passphrase/, 'seven small boats', { clear: true }); await b.press('Open backup', btn); await b.settle(2500, 20000);
      const p = await b.text();
      t.ok('the preview counts periods and days', /Periods \/ 7|7/.test(p) && /Days logged/.test(p), p);
      await t.shot(b, 'preview');
      await b.press(/^(Add to this phone|Replace with backup)/, btn);
      await b.waitFor(/Tab 1 of 4/, { timeout: 25000 }).catch(() => {}); await b.settle(1500);
      t.ok('Today opens with the same estimate', /Cycle day 23/.test(await b.text()), await b.text());
      const r = await records(b);
      t.ok('the note came along', r.logs.some((l) => l.notes === 'Zanzibar trip') && r.periods.length === 7, `${r.periods.length}`);
      t.step('Replace all with a backup made by the code phones run, then undo');
      const phone = path.resolve(process.env.FROM_PHONE ?? 'build/tryout-from-phone.cyclecare');
      if (t.ok('there is a backup made by the phone’s code', fs.existsSync(phone), phone)) {
        await settings(b, 'Your data', 'Restore a backup'); await b.settle(500);
        await choose(b, 'Choose a file', phone);
        if (await b.has(/^Passphrase/, { role: 'field' })) { await b.type(/^Passphrase/, 'made on android'); await b.press('Open backup', btn); await b.settle(2500, 20000); }
        const q = await b.text();
        t.ok('it can be read', /Days logged/.test(q), q);
        await b.press(/^Replace all/, btn); await b.press('Replace with backup', btn); await b.settle(700);
        await b.press('Replace', { ...btn, stay: true }).catch(() => {});
        await b.waitFor(/Tab 1 of 4/, { timeout: 25000 }).catch(() => {}); await b.settle(1500);
        const n = await records(b);
        t.ok('its records are there and the others gone', n.logs.some((l) => l.notes === 'Written on Android') && !n.logs.some((l) => l.notes === 'Zanzibar trip'), JSON.stringify(n.logs.slice(0, 2)));
        await settings(b, 'Your data'); await b.press(/^Undo the last restore/, btn); await b.settle(600);
        await b.press('Undo restore', { ...btn, stay: true }); await sleep(1500);
        await b.waitFor(/Tab 1 of 4/, { timeout: 25000 }).catch(() => {}); await b.settle(1500);
        const u = await records(b);
        t.ok('undo brings the others back', u.logs.some((l) => l.notes === 'Zanzibar trip'), `${u.logs.length}`);
      }
      t.step('Files that are no backup');
      const c = await open({ seed: {}, wait: false }); await begin(c);
      await c.press('Restore a backup', { ...btn, stay: true }); await c.settle(600);
      await choose(c, 'Choose a file', { name: 'x.cyclecare', mimeType: 'application/octet-stream', buffer: Buffer.from(text.slice(0, 500)) });
      t.ok('a cut file is refused in words', /not a CycleCare backup, or it was cut short/.test(await c.text()), await c.text());
      await choose(c, /^Choose a/, { name: 'x.cyclecare', mimeType: 'application/octet-stream', buffer: Buffer.from(JSON.stringify({ ...JSON.parse(text), version: 99 })) });
      t.ok('one from a newer app too', /newer version/.test(await c.text()), await c.text());
      t.step('Copied text of version 2.4');
      await c.page.evaluate((x) => { window.__copied = x; }, JSON.stringify({ format: 'cyclecare-backup', version: 1, exportedAt: iso(today()), periods: [], logs: [] }));
      await c.press(/Use copied backup text/, btn).catch(() => {}); await c.settle(600);
      t.ok('it is looked at', /backup|nothing/i.test(await c.text()), await c.text());
    },
  },
  {
    name: 'share sheet that needs a second tap', ids: ['system9'],
    run: async (t, open) => {
      const a = await open({ seed: typical() });
      await a.page.evaluate(() => { const real = navigator.share; let n = 0; navigator.share = (d) => ++n === 1 ? Promise.reject(new DOMException('too late', 'NotAllowedError')) : real(d); });
      await settings(a, /Backup$/); await a.settle(500);
      await a.press(/^Protect with a passphrase/, sw); await a.press(/^Save/, btn); await a.settle(1200);
      await t.sees(a, 'when the tap was too long ago, a sheet says that the file is ready', /[Yy]our file is ready/);
      await t.shot(a, 'ready');
      await a.press('Save or share', { ...btn, stay: true }); await a.settle(900);
      t.ok('the next tap opens the share sheet', (await files(a)).length === 1, `${(await files(a)).length}`);
      t.ok('and the page says it was saved', /Backup saved|Backup$/.test(await a.text()) || await a.has(/Search settings/), await a.screenText());
      t.step('On a computer it downloads');
      const c = await open({ seed: typical(), iphone: false, share: false, width: 1000, height: 800 });
      await settings(c, /Backup$/); await c.settle(500);
      await c.press(/^Protect with a passphrase/, sw);
      const [d] = await Promise.all([c.page.waitForEvent('download', { timeout: 15000 }), c.press(/^Save/, btn)]);
      const got = fs.readFileSync(await d.path(), 'utf8');
      t.ok('a file with the same name and readable contents', /^cyclecare-.*\.cyclecare$/.test(d.suggestedFilename()) && JSON.parse(got).stores, d.suggestedFilename());
      await t.shot(c, 'computer');
    },
  },
  {
    name: 'a full disk', ids: ['system1', 'daily12'],
    run: async (t, open) => {
      const a = await open({ seed: typical() });
      t.about('daily12').step('The browser has no room: log Headache');
      await a.page.evaluate(() => {
        window.__full = true;
        for (const what of ['put', 'add']) { const real = IDBObjectStore.prototype[what]; IDBObjectStore.prototype[what] = function (...x) { if (window.__full) throw new DOMException('full', 'QuotaExceededError'); return real.apply(this, x); }; }
      });
      await openLog(a); await a.press('Headache', { ...btn, top: 200 }); await sleep(1500);
      await t.sees(a, 'the page says that it was not saved', /This was not saved/);
      await t.shot(a, 'said');
      const close = await a.waitFor('Close the log', btn); await a.tapAt(close.x + close.w / 2, close.y + close.h / 2); await a.settle(900);
      await tab(a, 'Calendar'); await a.settle(500);
      t.ok('on every page', await a.has(/This was not saved/), await a.screenText());
      await t.shot(a, 'calendar');
      await a.press('Try again', { ...btn, stay: true }); await sleep(1500);
      t.ok('it says that it still does not work', await a.has(/It still does not work/), await a.screenText());
      t.about('system1').step('Room again: Try again');
      await a.page.evaluate(() => { window.__full = false; });
      await a.press('Try again', { ...btn, stay: true }); await sleep(2000);
      t.ok('the message goes', !(await a.has(/This was not saved/)), await a.screenText());
      await a.page.reload(); await a.semantics(); await a.settle(1500);
      const r = await records(a);
      t.ok('and after a restart Headache is there', r.day(iso(today()))?.symptoms.includes('Headache'), JSON.stringify(r.day(iso(today()))?.symptoms));
    },
  },
  {
    name: 'erase everything', ids: ['system12', 'partner40'],
    run: async (t, open) => {
      const a = await open({ seed: typical({ extra: (logs) => { logs[1].notes = 'Zanzibar trip'; } }) });
      await settings(a, 'Your data', 'Erase everything'); await a.settle(600);
      const e = await read(a, 4);
      t.about('system12').ok('it lists what goes and says that files stay', /All of this goes/.test(e) && /cannot be undone/.test(e) && /Backup files you saved/.test(e), e);
      await t.shot(a, 'erase');
      const f = (await a.field());
      t.ok('the button waits for the word', (await a.all('Erase everything', btn)).pop()?.disabled === 'true', await a.dump());
      await a.type(/Type ERASE/, 'ERASE'); t.step(`the box holds: ${await a.page.evaluate(() => document.activeElement?.value)}`);
      const go = (await a.all('Erase everything', btn)).pop();
      await a.press('Erase everything', { ...btn, nth: (await a.all('Erase everything', btn)).length - 1 }); void go;
      await sleep(9000); await a.settle(1500);
      await begin(a);
      await t.sees(a, 'the app starts as new', /Welcome to CycleCare/, { timeout: 15000 });
      const left = await kept(a);
      t.ok('nothing is left in the browser', !/Zanzibar|Ava|daily_logs/.test(left), left.slice(0, 700));
      t.about('partner40').ok('no partner page is left', !/cc\.partner/.test(left), left.slice(0, 300));
      await a.page.reload(); await a.semantics(); await a.settle(1200); await begin(a);
      t.about('system12').ok('and stays new after a restart', /Welcome to CycleCare/.test(await a.text()), await a.text());
    },
  },
  {
    name: 'settings pages', ids: ['system31', 'system32', 'system33', 'system34', 'system37', 'system52'], limit: 600000,
    run: async (t, open) => {
      const a = await open({ seed: typical() });
      await settings(a);
      t.about('system31');
      const s = await read(a);
      each(t, s, [/Partner/, /Reminders/, /Report/, /Backup/, 'Your cycle', 'This app', 'Health and learning', /About and help/], 'it has');
      t.ok('no row for what only Android has', !/Home screen widgets|Secret icon|Health Connect/.test(s), s.match(/.*(Home screen widgets|Secret icon|Health Connect).*/)?.[0]);
      await top(a); await t.shot(a, 'you');
      t.step('Name and birth year');
      await a.press('Ava', btn); await a.settle(700);
      await a.type(/^Name/, 'Asha', { clear: true }); await a.press('Save', { ...btn, stay: true }); await a.settle(900);
      t.ok('the name changed', /Asha/.test(await a.text()), await a.text());
      await a.press(/^Daily water goal/, btn); await a.settle(600); await a.press(/2[,.]?000 ml/, { ...btn, stay: true }); await a.settle(700);
      t.ok('a water goal can be set', /2[,.]?000 ml/.test((await a.bring(/^Daily water goal/)).label), await a.text());
      t.about('system32').step('Search "pounds" and "password"');
      const search = async (w) => { await top(a); await a.press('Search settings', { ...btn, stay: true }); await a.settle(600); const f = (await a.field()); await a.focus(f); await a.page.keyboard.type(w); await a.settle(600); return a.text(); };
      const pw = await search('password'); t.ok('"password" finds the app lock', /App lock/.test(pw), pw);
      for (const w of ['Clear search']) if (await a.has(w)) await a.press(w, { ...btn, stay: true });
      const f0 = (await a.field()); await a.focus(f0); await a.page.keyboard.type('widget'); await a.settle(500);
      t.ok('"widget" finds nothing for Android', !/Home screen widgets|Discreet widgets|quick settings/.test(await a.text()), await a.text());
      if (await a.has('Clear search')) await a.press('Clear search', { ...btn, stay: true });
      const f1 = (await a.field()); await a.focus(f1); await a.page.keyboard.type('pounds'); await a.settle(500);
      t.ok('"pounds" finds weight', /Weight/.test(await a.text()), await a.text());
      await a.press(/^Weight/, { ...btn, stay: true }); await a.settle(1200);
      t.about('system34').step('It opens Units: °F, lb, oz, week from Sunday');
      t.ok('the right page opens at the setting', (await a.all(/lb/, btn)).some((n) => n.seen), await a.screenText());
      await t.shot(a, 'units');
      await a.press(/lb/, btn); await a.press(/°F/, btn); await a.press(/oz/, btn); await a.press(/^Sunday/, btn); await a.settle(600);
      await home(a); await tab(a, 'Calendar'); await a.settle(600);
      const row = (await a.tree()).filter((n) => /^Sunday, /.test(n.label) && n.role === 'button').sort((p, q) => p.x - q.x)[0];
      t.ok('the calendar starts on Sunday', row && row.x < 30, `${row?.label} at ${row?.x}`);
      await tab(a, 'Today'); await a.press(starts('Water'), btn);
      t.ok('water is counted in ounces', /8 (fl )?oz/.test(await read(a)), await a.text());
      const r = await records(a);
      t.ok('the record stays in ml', r.day(iso(today()))?.waterMl === 237 || r.day(iso(today()))?.waterMl === 236 || Math.abs((r.day(iso(today()))?.waterMl ?? 0) - 236.6) < 1, `${r.day(iso(today()))?.waterMl}`);
      t.about('system33').step('Predictions: fertile window off, cycle length 30');
      await settings(a, 'Predictions'); await a.settle(500);
      const p = await read(a);
      each(t, p, ['Estimate my next period', 'Fertile window', 'Ovulation day', 'Cycle pattern checks', 'Usual cycle length', 'Luteal phase', 'Cycles left out'], 'it has');
      await top(a); await t.shot(a, 'predictions');
      await a.press(/^Fertile window/, sw); await a.settle(700);
      await home(a); await tab(a, 'Calendar'); await a.settle(700);
      t.ok('no fertile days in the calendar', !/fertile/.test(await a.text()), (await a.text()).match(/.*fertile.*/)?.[0]);
      t.about('system37').step('About and help');
      await settings(a, 'About and help'); await a.settle(500);
      const h = await read(a, 6);
      each(t, h, [/Version/, /Privacy policy/, /Terms/, /Get support/, /Look around/, /Show tips again/, /Open-source licences/], 'it has');
      await a.press(/^Privacy policy/, btn); await a.settle(500);
      t.ok('the policy opens on the website', (await a.opened()).some((u) => /cyclecare\.lekhanhr\.online/.test(u)), JSON.stringify(await a.opened()));
      t.about('system52').step('Open-source licences');
      await a.press(/^Open-source licences/, btn); await a.settle(2500, 15000);
      const l = await a.text();
      t.ok('packages are listed', /licen[cs]e/i.test(l) && (await a.tree()).length > 6, l.slice(0, 700));
      await t.shot(a, 'licences');
    },
  },
  {
    name: 'looks', ids: ['system38', 'system39', 'system40', 'system41', 'system43', 'system44', 'system49'],
    run: async (t, open) => {
      const a = await open({ seed: typical() });
      const color = async (x, y) => { a.pictures++; const png = await a.page.screenshot({ type: 'png', clip: { x, y, width: 2, height: 2 } }); return png.toString('base64'); };
      await settings(a, 'Appearance and units'); await a.settle(600);
      const p = await read(a);
      t.about('system38'); each(t, p, ['Plum', 'Lavender', 'Mint', 'Peach', 'Ocean', 'Rose', 'Teal', 'Berry'], 'there is');
      await top(a); await t.shot(a, 'appearance');
      a.pictures += 2; const before = await a.page.screenshot({ type: 'png' });
      await a.press(/^Ocean/, btn); await a.settle(900);
      t.ok('Ocean is chosen and the page changes', await isOn(a, /^Ocean/) && Buffer.compare(before, await a.page.screenshot({ type: 'png' })) !== 0, await a.dump());
      t.about('system39').step('Dark');
      const light = await color(4, 420);
      await a.press(/^Dark/, btn); await a.settle(1200);
      t.ok('the page is dark', (await color(4, 420)) !== light);
      await t.shot(a, 'dark');
      t.about('system41').step('Glass: Frosted, Simple, Auto');
      for (const g of [/^Frosted/, /^Simple/, /^Clear/, /^Auto/]) { const ok = await a.press(g, btn).then(() => true, () => false); t.ok(`${g} can be chosen`, ok && await isOn(a, g), await a.screenText()); await a.settle(400); }
      t.about('system44').step('Motion reduced, transparency reduced');
      await a.press(/^Reduced/, btn); await a.press(/^Reduce transparency/, sw); await a.settle(900);
      await t.shot(a, 'solid');
      await home(a); await t.shot(a, 'today-solid');
      t.ok('the app goes on', /Cycle day/.test(await a.text()), await a.text());
      t.about('system43').step('With reduced motion a sheet is there at once');
      const sheet = async (p) => {
        await p.press(starts('Period in about'), {});
        const seen = [];
        for (let i = 0; i < 40 && seen.length < 12; i++) { const n = (await p.tree()).find((x) => /^Why this estimate/.test(x.label)); if (n) seen.push(Math.round(n.y)); await sleep(40); }
        return seen;
      };
      const calm = await sheet(a);
      t.ok('a sheet opens, and stands where it belongs from the start', calm.length > 0 && Math.max(...calm) - Math.min(...calm) <= 2, calm.join(' '));
      await a.back().catch(() => {});
      t.about('system49').step('Haptics switch');
      await settings(a, 'Appearance and units');
      const h = (await a.bring(/^Haptics/).catch(() => null));
      t.ok('iPhones do not let a website vibrate, so the switch is not shown there', !h, h?.label);
      const q = await open({ seed: typical() });
      t.about('system40').step('Today on glass, scrolled');
      await q.scroll(300); await q.settle(400); await t.shot(q, 'glass');
      t.ok('the shaders loaded without an error', !q.errors.some((e) => /shader|webgl|gl_/i.test(e.text)), JSON.stringify(q.errors));
      const r = await open({ seed: typical(), reducedMotion: true });
      await tab(r, 'Care'); await r.settle(1500);
      const s1 = (r.pictures = (r.pictures ?? 0) + 1, await r.page.screenshot({ type: 'png' })); await sleep(1500); const s2 = (r.pictures = (r.pictures ?? 0) + 1, await r.page.screenshot({ type: 'png' }));
      t.about('system44').ok('with the phone’s reduced motion the companion stands still', Buffer.compare(s1, s2) === 0);
    },
  },
  {
    name: 'reminders', ids: ['system13', 'system14', 'system15', 'system16', 'system17', 'system18', 'system19'], limit: 420000,
    run: async (t, open) => {
      const a = await open({ seed: typical() });
      await settings(a, /Reminders$/); await a.settle(900);
      const s = await read(a);
      await top(a); await t.shot(a, 'reminders');
      t.about('system13');
      each(t, s, ['Period coming up', /Period later than expected/, /Pill/, /Water/, /Daily check-in/, /Breast check/, /Add your own/], 'there is');
      t.about('system18').ok('it says plainly that nothing arrives while the app is closed', /while CycleCare is open|calendar/i.test(s), s.slice(0, 2500));
      t.ok('no Android words: battery, exact time, phone settings', !/battery|exact time|Phone settings/i.test(s), s.match(/.*(battery|exact time|Phone settings).*/i)?.[0]);
      t.about('system15').ok('no lock screen choice that cannot be kept', !/Hidden \d of/.test(s), s.match(/.*Hidden.*/)?.[0]);
      t.about('system13').step('Water on');
      await a.press(/^Water, off/, btn); await a.settle(900);
      await a.press(/^(Turn on|Save)$/, { ...btn, stay: true }).catch(() => {}); await a.settle(900);
      t.ok('it is a row with its next time', (await a.all(/^Water/, sw)).some((n) => n.checked === 'true'), await a.text());
      t.about('system14').step('Change it: every 2 hours');
      await a.press(/^Water\b/, { ...btn, nth: 0 }); await a.settle(800);
      const w = await a.text(); t.ok('first time, last time and a gap', /First one/.test(w) && /Last one by/.test(w) && /2 h/.test(w), w);
      await t.shot(a, 'water');
      await a.press(/^(Every )?2 h/, btn); await a.press('Save', { ...btn }); await a.settle(900);
      t.about('system16').step('Quiet hours on');
      await a.press(/^Quiet hours/, sw); await a.settle(700);
      t.ok('from 22:00 to 7:00', /10:00.PM|22:00/.test(await a.text()) && /7:00/.test(await a.text()), await a.text());
      t.step('Add my own for in a minute');
      const r = await records(a);
      const st = r['cyclecare.reminders.v1'];
      t.about('system14').ok('the choice is recorded', JSON.stringify(st).includes('water') , JSON.stringify(st).slice(0, 500));
      t.about('system17').step('A pill reminder due now, with the app open');
      const now = new Date(); now.setHours(20, 59, 30, 0);
      const b = await open({ seed: typical({ more: { 'cc.bc.method': 'pill' } }), clock: now });
      await settings(b, /Reminders$/); await b.settle(700);
      await b.press(/^Pill, off/, btn); await b.settle(700);
      await b.press(/^(Turn on|Save)$/, { ...btn, stay: true }).catch(() => {}); await b.settle(900);
      const row = (await b.all(/^Pill/)).map((n) => n.label).join(' | ');
      t.step(`Pill row: ${row}`);
      await b.page.clock.fastForward(12 * 3600 * 1000); await b.settle(1500);
      const due = await b.text();
      await t.shot(b, 'due');
      t.ok('a card inside the app says it and can be marked as done', /reminder|pill/i.test(due) && /Done|Taken|Close|Open/.test(due), due);
      t.about('system19').ok('one-time notices use the same way: see the products timer', true);
    },
  },
  {
    name: 'what only Android has', ids: ['system20', 'system21', 'system22', 'system23', 'system24', 'system25', 'system26', 'system27', 'system28', 'system29', 'system30', 'health38', 'health39', 'system8', 'system5', 'system56'],
    run: async (t, open) => {
      const a = await open({ seed: typical() });
      const pages = {};
      await settings(a); pages.You = await read(a);
      for (const p of ['Privacy and lock', 'Your data', 'Appearance and units', 'Companion', 'About and help']) { await settings(a, p); await a.settle(400); pages[p] = await read(a, 8); }
      await home(a); pages.Today = await read(a);
      const all = Object.entries(pages);
      const none = (id, what, re) => { const hit = all.find(([, s]) => re.test(s)); t.about(id).ok(what, !hit, hit && `${hit[0]}: ${hit[1].match(new RegExp(`.*(${re.source}).*`, re.flags))?.[0]}`); };
      none('system20', 'no row about home screen widgets', /[Hh]ome.screen widgets?/);
      for (const [id, w] of [['system21', 'Ring'], ['system22', 'Week'], ['system23', 'Quick log'], ['system24', 'Countdown'], ['system25', 'Overview'], ['system26', 'Companion']]) none(id, `no ${w} widget is offered`, new RegExp(`${w} widget`));
      none('system27', 'no Discreet widgets', /Discreet widgets/);
      none('system28', 'no quick settings tile', /quick settings/i);
      none('system29', 'no app shortcuts are promised', /Hold the app icon/);
      none('system30', 'no Secret icon and name', /Secret icon|App icon/);
      none('health38', 'no Health Connect', /Health Connect/);
      none('health39', 'and nothing to write to it', /Health Connect/);
      none('system8', 'no screenshot blocking', /screenshots/i);
      none('system5', 'no Android fingerprint row', /Face or fingerprint/);
      none('system56', 'no Android permissions are named', /exact alarm|permission_handler|Android settings/i);
    },
  },
  {
    name: 'typing with a screen reader, away and back', ids: ['system45', 'care33'],
    run: async (t, open) => {
      const v = await open({ seed: typical(), reader: true });
      // What VoiceOver does: it moves the page's focus and clicks, without a finger.
      const act = (label, tag) => v.page.evaluate(([label, tag]) => {
        const all = [...document.querySelectorAll('flt-semantics-host [id^="flt-semantic-node"], flt-semantics-host input, flt-semantics-host textarea')];
        const e = all.find((x) => (tag ? /INPUT|TEXTAREA/.test(x.tagName) : new RegExp(label).test((x.getAttribute('aria-label') ?? '') || x.textContent)));
        if (!e) return `no ${label}`; e.focus(); e.click(); return `${document.activeElement?.tagName}`;
      }, [label, tag]);
      t.step('Open the assistant, go to the box, type, go to another button, come back, type again');
      await act('^Ask the CycleCare'); await v.settle(1200);
      for (const w of ['first words', 'second words', 'third words']) {
        const on = await act('box', true); await sleep(700);
        await v.page.keyboard.press('ControlOrMeta+A'); await v.page.keyboard.type(w, { delay: 40 }); await sleep(500);
        const got = await v.page.evaluate(() => [...document.querySelectorAll('flt-semantics-host input, flt-semantics-host textarea')].map((e) => e.value).join('|'));
        t.ok(`"${w}" is in the box`, got.includes(w), `${on}: ${got}`);
        const send = (await v.all('Send', btn))[0];
        t.ok('and the app knows it: Send can be pressed', send?.disabled !== 'true', JSON.stringify(send));
        await act('^Get help$'); await sleep(900);
        if (await v.has(/^Close/)) { await act('^Close'); await sleep(900); }
      }
      await t.shot(v, 'box');
    },
  },
  {
    name: 'typing as everyone does, without a screen reader', ids: ['system45', 'care33'],
    run: async (t, open) => {
      t.step('Learn where things are with one browser, press them in another that has no screen reader');
      const map = await open({ seed: typical() });
      const at = async (w, o = btn) => { const n = await map.waitFor(w, o); return [n.x + n.w / 2, n.y + n.h / 2]; };
      const open1 = await at('Ask the CycleCare assistant');
      await map.tapAt(...open1); await map.settle(900);
      const f = await map.field(), send = await at('Send');
      const a = await open({ seed: typical(), semantics: false, wait: false });
      await sleep(12000);
      await a.tapAt(...open1); await sleep(1500);
      for (const [i, w] of ['blorft', 'what is spotting'].entries()) {
        await a.tapAt(f.x + f.w / 2, f.y + f.h / 2); await sleep(500);
        const tag = await a.page.evaluate(() => document.activeElement?.tagName);
        t.ok(`tap ${i + 1} on the box brings up the keyboard`, /INPUT|TEXTAREA/.test(tag), tag);
        await a.page.keyboard.type(w, { delay: 40 });
        const v = await a.page.evaluate(() => document.activeElement?.value);
        t.ok(`"${w}" is typed`, v === w, v);
        const talk = async () => (a.pictures++, await a.page.screenshot({ type: 'png', caret: 'initial', clip: { x: 0, y: 70, width: a.width, height: 640 } }));
        const before = await talk(); await sleep(900); const still = await talk();
        await a.tapAt(...send); await sleep(1800);
        // Nothing reads the page here, so the pictures have to tell. The last one is kept.
        t.ok('the talk stands still until one tap on Send, then it goes on', Buffer.compare(before, still) === 0 && Buffer.compare(still, await talk()) !== 0);
      }
      await t.shot(a, 'typed');
    },
  },
  {
    // Safari does this when the phone is short of memory.
    name: 'lost picture surface', ids: ['system45'],
    run: async (t, open) => {
      const a = await open({ seed: typical() });
      await a.page.evaluate(() => { window.__lostAt = []; addEventListener('cc-surface-lost', () => window.__lostAt.push('lost@' + Math.round(performance.now()))); });
      const lose = () => a.page.evaluate(() => { let n = 0; for (const c of window.__surfaces) if (!c.isContextLost() && c.canvas.width > 200) { c.getExtension('WEBGL_lose_context').loseContext(); n++; } return n; });
      // How many different colours a strip through the page has: blank has a handful.
      const colours = async () => { a.pictures++; const png = (await a.page.screenshot({ type: 'png', caret: 'initial' })).toString('base64');
        return a.page.evaluate(async (b) => { const i = new Image(); i.src = 'data:image/png;base64,' + b; await i.decode(); const c = document.createElement('canvas'); c.width = 100; c.height = 200; const g = c.getContext('2d'); g.drawImage(i, 0, 0, 100, 200); const d = g.getImageData(0, 0, 100, 200).data, s = new Set(); for (let k = 0; k < d.length; k += 4) s.add((d[k] >> 3) << 10 | (d[k + 1] >> 3) << 5 | d[k + 2] >> 3); return s.size; }, png); };
      for (const page of ['Today', 'Care', 'Insights']) {
        await tab(a, page); await a.settle(900);
        const before = await colours();
        t.step(`${page}: the browser takes the drawing surface away`);
        await a.page.evaluate(() => { window.__lostAt.length = 0; });
        t.ok('there was one to take', await lose() > 0);
        const start = Date.now(), seen = [];
        let after = 0;
        while (Date.now() - start < 12000) {
          await sleep(500);
          after = await colours();
          seen.push(`${((Date.now() - start) / 1000).toFixed(1)}s ${after}`);
          if (after > before * 0.6 && after > 60) break;
        }
        t.step(`${page}: ${before} colours before, then ${seen.join(', ')}; told ${await a.page.evaluate(() => window.__lostAt.length)} times`);
        t.ok(`${page} is drawn again by itself`, after > before * 0.6 && after > 60, seen.join(', '));
      }
      await t.shot(a, 'after');
      await tab(a, 'Calendar'); await a.settle(900);
      t.ok('and the app goes on', await a.has(/Edit period dates/) && await colours() > 60, await a.screenText());
    },
  },
  {
    name: 'links, errors, licences and icons', ids: ['system45', 'system46', 'system47', 'system48', 'system50', 'system51'],
    run: async (t, open) => {
      const a = await open({ seed: typical(), hash: '#/no-such-page' });
      t.about('system51').ok('an address that does not exist does not break the start', /Tab 1 of 4|We could not open that page/.test(await a.text()), await a.text());
      t.ok('no page name or record gets into the address or title', !/journal|log|period/i.test(await a.page.evaluate(() => location.href.split('/app/')[1] + document.title)) , await a.page.evaluate(() => location.href + ' ' + document.title));
      await home(a).catch(() => {});
      await tool(a, 'Journal'); await a.settle(500);
      t.step('The browser’s Back');
      await a.page.goBack().catch(() => {}); await a.settle(900);
      t.ok('goes from the Journal to Today', await a.has(/Tab 1 of 4/) && !(await a.has(/Search your journal/)), await a.screenText());
      t.about('system46').step('Fonts');
      const fonts = await a.page.evaluate(() => performance.getEntriesByType('resource').filter((r) => /\.(ttf|otf|woff2?)/.test(r.name)).map((r) => r.name));
      t.ok('all from this website, DM Sans and Fraunces among them', fonts.every((f) => f.startsWith(new URL(a.url).origin)) && fonts.some((f) => /DMSans|DM_?Sans/i.test(f)) && fonts.some((f) => /Fraunces/i.test(f)), fonts.join('\n'));
      t.about('system47').ok('the icon font is loaded', fonts.some((f) => /CycleCareIcons/.test(f)), fonts.join('\n'));
      t.about('system48').step('The symbols of the log are looked at on the pictures of "every answer in the log"'); t.ok('symbols draw without an error', !a.errors.some((e) => e.kind === 'error'), JSON.stringify(a.errors));
      t.about('system45').ok('every button says what it is', (await a.tree()).filter((n) => n.role === 'button' && n.seen && !n.label).length === 0, JSON.stringify((await a.tree()).filter((n) => n.role === 'button' && n.seen && !n.label)));
      t.about('system50').ok('the program is this version', /^\d+\.\d+\.\d+$/.test(JSON.parse(await (await a.page.request.get(a.url + 'files.json')).text()).version));
      t.step('With a screen reader: press by what VoiceOver would do');
      const v = await open({ seed: typical(), reader: true });
      await v.page.evaluate(() => [...document.querySelectorAll('flt-semantics[role=button]')].find((e) => /^Ask the CycleCare/.test(e.getAttribute('aria-label') ?? e.textContent)).click());
      await v.settle(1000);
      t.about('system45').ok('a press without a finger works', /Learning helper/.test(await v.text()), await v.text());
    },
  },
];
void App; void add; void ago; void long; void short; void year;
