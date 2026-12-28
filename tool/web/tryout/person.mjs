// The ways a person gets around in the app, by pressing what they see.
import { sleep } from './app.mjs';
import { long } from './seeds.mjs';

export const esc = (s) => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
export const starts = (s) => new RegExp('^' + esc(s));

/** Past the page a first, empty start shows on the web. */
export async function begin(a) {
  for (let i = 0; i < 40; i++) {
    const t = await a.screenText();
    if (/Welcome to CycleCare|Main navigation|Today Tab/.test(t)) return;
    if (await a.has('Start', { role: 'button' })) { await a.press('Start', { role: 'button', stay: true }); }
    await sleep(250);
  }
}

export async function tab(a, name) {
  await a.press(new RegExp(`^${name}\\b[^]*Tab \\d of 4`), { role: 'button', stay: true });
  await a.settle(400);
}

/** Leaves pushed pages until the four tabs are in reach. */
export async function home(a) {
  for (let i = 0; i < 8; i++) {
    const t = (await a.tree()).filter((n) => n.seen);
    if (t.some((n) => /Tab 1 of 4/.test(n.label)) && !t.some((n) => n.label === 'Back')) { await tab(a, 'Today'); await top(a); return; }
    if (await a.has('Open my dashboard')) { await a.press('Open my dashboard', { role: 'button' }); await a.settle(700); continue; }
    await a.back();
  }
  throw new Error('could not get back to Today');
}

/** The top of the page in view. */
export async function top(a, max = 14) {
  // Not from the very top: Today has a strip of days there that slides sideways.
  let before = '';
  for (let i = 0; i < max; i++) {
    const now = JSON.stringify((await a.tree()).filter((n) => n.seen).map((n) => [n.label, n.y]));
    if (now === before) return;
    before = now;
    await a.finger([[a.width / 2 + 20, 190], [a.width / 2 + 20, a.height - 130]], { step: 60, rest: 60, pace: 6 });
    await a.settle(250, 1500);
  }
}

/** Finds something in a row that moves sideways, starting from what is at [y]. */
/** Taps a day in the calendar of months, above the panel that covers the lower half. */
export async function monthDay(a, date) {
  for (let i = 0; i < 14; i++) {
    const n = (await a.all(starts(long(date)), { role: 'button' }))[0];
    if (n && n.y > 125 && n.y + n.h < 455) { await a.tapAt(n.x + n.w / 2, n.y + n.h / 2); await a.settle(600); return n; }
    if (n) await a.scroll(Math.max(-250, Math.min(250, n.y - 280)), { y: 300 });
    else if (await a.has(/^Back to today/, { role: 'button' })) await a.press(/^Back to today/, { role: 'button', stay: true });
    else await a.scroll(-220, { y: 300 });
    await a.settle(500);
  }
  throw new Error(`the calendar does not show ${long(date)}`);
}

/** Finds a day in a calendar that shows one month at a time. */
export async function pickDay(a, date) {
  for (let i = 0; i < 14; i++) {
    const n = (await a.all(starts(long(date)), { role: 'button' }))[0];
    if (n) { await a.press(n.label, { role: 'button', top: 160 }); await a.settle(400); return; }
    await a.press(/^(Previous|Earlier) month/, { role: 'button', stay: true });
    await a.settle(400);
  }
  throw new Error(`no such day: ${long(date)}`);
}

export async function shelf(a, want, y, { role = 'button', max = 12 } = {}) {
  for (const dir of [1, -1]) {
    let before = '';
    for (let i = 0; i < max; i++) {
      const n = (await a.all(want, { role })).find((m) => m.w > 0 && Math.abs(m.y + m.h / 2 - y) < 90);
      if (n && n.x >= 4 && n.x + n.w <= a.width - 4) return n;
      const by = n ? Math.max(-240, Math.min(240, n.x + n.w / 2 - a.width / 2)) : dir * 240;
      const slop = Math.sign(by) * 18;
      await a.finger([[a.width / 2 + by / 2, y], [a.width / 2 - by / 2 - slop, y]], { rest: 90, step: 30 });
      await a.settle(150, 1200);
      const now = JSON.stringify((await a.tree()).filter((m) => Math.abs(m.y + m.h / 2 - y) < 90).map((m) => [m.label, m.x]));
      if (now === before) { if (n) return n; break; }
      before = now;
    }
  }
  throw new Error(`not on this shelf: ${want} (at ${Math.round(y)}: ${(await a.tree()).filter((m) => m.role === role && Math.abs(m.y + m.h / 2 - y) < 90).map((m) => `${m.label.slice(0, 20)}@${m.x}`).join(', ')})`);
}

/** Presses something on a shelf under a heading. */
export async function onShelf(a, heading, want, o = {}) {
  const h = await a.bring(heading, { bottom: a.height * 0.45, top: Math.min(100, a.height * 0.15), ...o.heading });
  const row = (await a.tree()).filter((n) => n.role === 'button' && n.y > h.y - 4 && n.h > 40 && n.label !== h.label && !/^See all/.test(n.label)).sort((p, q) => p.y - q.y)[0];
  const n = await shelf(a, want, row.y + row.h / 2);
  await a.tapAt(Math.max(8, Math.min(a.width - 8, n.x + n.w / 2)), n.y + n.h / 2);
  await a.settle(600);
}

/** Today > Tools > [name]. */
export async function tool(a, name) {
  await home(a);
  await onShelf(a, 'Tools', name);
}

export async function settings(a, ...rows) {
  await home(a);
  await a.press('Settings', { role: 'button', stay: true });
  await a.waitFor('Search settings', { role: 'button' });
  for (const r of rows) await a.press(typeof r === 'string' ? starts(r) : r, { role: 'button' });
}

/** The log for today, or for the day in view. */
export async function openLog(a) {
  await a.press('Log', { role: 'button', stay: true });
  await a.waitFor('Close the log', { role: 'button' });
  await a.settle(500);
}

export async function closeLog(a) {
  // Taps are saved a moment later.
  await sleep(600);
  await a.press('Close the log', { role: 'button', stay: true });
  await a.waitFor('Close the log', { gone: true });
  await a.settle(400);
}

/** Jumps to a category through the row under the date. */
export async function category(a, name) {
  const row = (await a.tree()).find((n) => n.role === 'button' && /^(Flow|Mood|Symptoms|Pain|Discharge|Numbers|Energy|Movement|Intimacy|Tests|Medicine|Notes)( Something recorded)?$/.test(n.label) && n.h > 0 && n.y < 330);
  if (!row) throw new Error('no row of categories');
  const n = await shelf(a, new RegExp(`^${name}( Something recorded)?$`), row.y + row.h / 2);
  await a.tapAt(n.x + n.w / 2, n.y + n.h / 2);
  await a.settle(700);
}

export async function isOn(a, want, o = {}) {
  const all = (await a.all(want, { role: 'button', ...o })).filter((n) => n.w > 0);
  return all.length > 0 && all.some((n) => n.current === 'true' || n.checked === 'true' || n.selected === 'true' || n.pressed === 'true');
}

/** What the app has recorded, read from a backup without a passphrase. */
export async function records(a) {
  await settings(a, /Backup$/);
  await a.waitFor(/^Protect with a passphrase/);
  const sw = await a.waitFor(/^Protect with a passphrase/, { role: 'switch' });
  if (sw.checked === 'true') { await a.press(/^Protect with a passphrase/, { role: 'switch' }); }
  const before = await a.page.evaluate(() => window.__shared.length);
  await a.press(/^Save/, { role: 'button' });
  await a.page.waitForFunction((n) => window.__shared.length > n, before, { timeout: 15000 });
  const file = await a.page.evaluate(() => { const s = window.__shared[window.__shared.length - 1].files[0]; return { name: s.name, type: s.type, bytes: s.bytes }; });
  const json = JSON.parse(Buffer.from(file.bytes).toString('utf8'));
  const out = {};
  for (const [k, v] of Object.entries(json.stores)) { try { out[k] = v.type === 'String' ? JSON.parse(v.value) : v.value; } catch { out[k] = v.value; } }
  out.file = file;
  out.periods = out['cyclecare.periods.v1'] ?? [];
  out.logs = out['cyclecare.daily_logs.v1'] ?? [];
  out.day = (iso) => out.logs.find((l) => l.date.startsWith(iso.slice(0, 10)));
  return out;
}
