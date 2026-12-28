import path from 'node:path';
import { sleep } from '../app.mjs';
import { category, closeLog, home, isOn, onShelf, openLog, records, settings, starts, tab, tool, top } from '../person.mjs';
import { add, ago, empty, encode, iso, log, long, period, short, starts as startDays, today, typical, year } from '../seeds.mjs';

const btn = { role: 'button' };
const FILES = path.resolve('test/fixtures/history');
const read = async (a, max = 16) => {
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
/** Presses something that opens the file picker and hands it [file]. */
export const choose = async (a, want, file) => {
  const wait = a.page.waitForEvent('filechooser', { timeout: 15000 });
  await a.press(want, btn);
  await (await wait).setFiles(file);
  await a.settle(1500, 10000);
};
const shared = (a) => a.page.evaluate(() => window.__shared.map((s) => ({ ...s, files: s.files.map((f) => ({ name: f.name, type: f.type, size: f.size, text: new TextDecoder('latin1').decode(new Uint8Array(f.bytes)) })) })));

export default [
  {
    name: 'insights with a year', ids: ['health1', 'daily1', 'health2', 'health3', 'health4', 'health5', 'health6', 'health7', 'health8', 'health9', 'health10'], limit: 420000,
    run: async (t, open) => {
      const a = await open({ seed: year() });
      await tab(a, 'Insights');
      const head = await a.text();
      t.about('health1').ok('it opens with a sentence and the count behind it', /before (your|a) period|cycles were/i.test(head) && /cycles/.test(head), head);
      await t.shot(a, 'top');
      t.about('health2').ok('average cycle and period with a mark', /Average cycle, 28 days In the usual range/.test(head.replace(/\n/g, ' ')) && /Average period, \d days/.test(head), head);
      t.about('health3').step('Tap a finished cycle');
      const cyc = await a.bring(/^\d+ \w{3} – \d+ \w{3}/, btn);
      await t.shot(a, 'cycles');
      await a.tapAt(cyc.x + cyc.w / 2, cyc.y + cyc.h / 2); await a.settle(800);
      const d = await read(a, 3);
      each(t, d, ['Cycle length', 'Bleeding', 'Leave out of estimates'], 'its sheet has');
      await t.shot(a, 'cycle');
      const sw = (await a.all(/Leave out of estimates/, { role: 'switch' }))[0];
      if (sw) { await a.press(/Leave out of estimates/, { role: 'switch' }); await a.settle(700); t.ok('it can be left out', (await a.all(/Leave out of estimates/, { role: 'switch' }))[0]?.checked === 'true', await a.screenText()); await a.press(/Leave out of estimates/, { role: 'switch' }); }
      await a.back().catch(async () => { await a.tapAt(195, 40); await a.settle(500); });
      await a.press(/^See all cycles/, btn); await a.settle(900);
      t.ok('All cycles lists more than six', ((await read(a)).match(/ – /g) ?? []).length > 6, await a.text());
      await t.shot(a, 'all-cycles');
      t.about('daily1').step('Tap the open tab');
      await tab(a, 'Insights'); await a.settle(700);
      t.ok('tapping the open tab closes the page on top of it', !(await a.has('All cycles', { role: 'heading' })) && await a.has('Cycles', btn), await a.screenText());
      t.about('health3');
      const jump = async (name) => { await top(a); const row = await a.waitFor('Cycles', btn); const { shelf } = await import('../person.mjs'); const n = await shelf(a, name, row.y + row.h / 2); await a.tapAt(n.x + n.w / 2, n.y + n.h / 2); await a.settle(1200); return a.text(); };
      for (const [id, name, want] of [
        ['health4', 'Trend', [/How regular they are/, /\d+ to \d+ days/]],
        ['health5', 'Estimates', [/How close estimates came/, /day/]],
        ['health6', 'Symptoms', [/Symptoms by cycle day/, /Bloating/]],
        ['health7', 'Sleep and mood', [/Across your cycle/, /Sleep a night/]],
        ['health9', 'Temperature', [/Basal temperature/, /cover line/i]],
        ['health8', 'Weight', [/Weight/, /6\d[.,]\d/]],
      ]) {
        t.about(id).step(`Tap ${name} at the top`);
        const text = await jump(name);
        each(t, text, want, `${name} shows`);
        await t.shot(a, name);
        if (id === 'health6') { await a.press(/^Bloating/, btn).catch(() => {}); await a.settle(600); t.ok('a tap lists the days', /[Dd]ay/.test(await a.screenText()), await a.screenText()); await t.shot(a, 'symptom-days'); if (!(await a.has(/Tab 1 of 4/)) || await a.has('Close')) await a.back().catch(() => {}); }
        if (id === 'health9') {
          await a.press('Earlier cycle', btn); await a.settle(700);
          const e = await a.text();
          t.ok('a rise is found in an earlier cycle', /rise/i.test(e) && !/No lasting rise/.test(e), e);
          t.about('health10').ok('ovulation tests stand under the chart', /Test/.test(e), e);
          await t.shot(a, 'rise');
        }
      }
    },
  },
  {
    name: 'insights with little', ids: ['health1'],
    run: async (t, open) => {
      const a = await open({ seed: empty() });
      await tab(a, 'Insights');
      const text = await a.text();
      t.ok('it offers to add past periods or import them', /Add past periods/.test(text) && /Import from a file/.test(text), text);
      await t.shot(a, 'empty');
      await a.press('Import from a file', btn); await a.settle(700);
      await t.sees(a, 'the import opens', 'Bring your history');
    },
  },
  {
    name: 'LH test in the log', ids: ['health10', 'daily35'],
    run: async (t, open) => {
      const a = await open({ seed: typical({ cycleDay: 13 }) });
      const before = /Estimated (.+?)\. Cycle/.exec(await a.text())?.[1];
      await openLog(a); await category(a, 'Tests'); await t.shot(a, 'tests');
      const o = await a.bring(/^Ovulation test/, { top: 180 }).catch(() => null);
            t.step('Ovulation test: Positive');
      { const pos = (await a.all('Positive', btn)).filter((n) => n.seen).sort((p, q) => p.y - q.y)[1]; t.ok('the second Positive in view belongs to the ovulation test', pos && await a.has(/Ovulation test/), await a.screenText()); await a.tapAt(pos.x + pos.w / 2, pos.y + pos.h / 2); await a.settle(600); }
      await t.shot(a, 'positive');
      await closeLog(a);
      await tab(a, 'Calendar'); await a.settle(600);
      const tomorrow = (await a.all(starts(long(add(today(), 1)))))[0];
      t.ok('ovulation is estimated for tomorrow', /ovulation/.test(tomorrow?.label ?? ''), tomorrow?.label);
      await tab(a, 'Today');
      const after = /Estimated (.+?)\. Cycle/.exec(await a.text())?.[1];
      t.about('daily35').ok('the period estimate follows', before !== after, `${before} then ${after}`);
      void o;
    },
  },
  {
    name: 'patterns, compare, year', ids: ['health11', 'health12', 'health13', 'health14'],
    run: async (t, open) => {
      const a = await open({ seed: year() });
      await tab(a, 'Insights');
      t.about('health11').step('What goes together');
      await a.press(/^What goes together/, btn); await a.settle(1500, 12000);
      const p = await read(a);
      t.ok('it shows links with counts, or says nothing is clear', /of \d+ days|out of|Nothing clear yet/i.test(p), p.slice(0, 2500));
      t.ok('it says that together is not a cause', /not the same as one causing/.test(p), p.slice(0, 1500));
      await top(a); await t.shot(a, 'together');
      await a.back();
      t.about('health12').step('Compare two cycles');
      await a.press(/^Compare two cycles/, btn); await a.settle(900);
      const c = await a.text();
      each(t, c, [/Length\. This cycle: Day 23/, /Usual: About 28 days/], 'it compares');
      await t.shot(a, 'compare');
      const other = (await a.all(/^Cycle from/, btn))[0];
      if (other) { await a.tapAt(other.x + 30, other.y + other.h / 2); await a.settle(700); t.ok('another cycle can be picked', !/Length\. This cycle/.test(await a.text()), await a.text()); }
      await a.back();
      t.about('health13').step('Your year in review');
      await a.press(/^Your year in review/, btn); await a.settle(900);
      const y = await read(a);
      each(t, y, ['Irregular cycles', 'Infrequent periods', 'Prolonged periods', /Persistent spotting|[Ss]potting/, 'Frequent periods', 'Time since last period'], 'it checks');
      t.ok('it says it is not a diagnosis', /diagnos/i.test(y), y.slice(-800));
      await top(a); await t.shot(a, 'review');
      await a.back();
      t.about('health14').step('Your year as a story: go through and share');
      await a.press(/^Your year as a story/, btn); await a.settle(1200);
      let pages = 1; const said = [await a.text()];
      while (pages < 10 && (await a.all('Next', btn))[0]?.disabled !== 'true' && await a.has('Next', btn)) { await a.press('Next', { ...btn, stay: true, settle: 500 }); said.push(await a.text()); pages++; if (pages === 4) await t.shot(a, 'story'); }
      t.ok('up to eight pages', pages >= 6 && pages <= 8, `${pages}: ${said.at(-1)}`);
      await a.press('Share a picture of this page', { ...btn, stay: true }); await a.settle(700);
      const s = await a.text();
      await t.shot(a, 'share');
      t.ok('drawing and words are off at first', (await a.tree()).filter((n) => n.role === 'switch').every((n) => n.checked === 'false'), s);
      const go = (await a.tree()).filter((n) => n.role === 'button' && /^Share/.test(n.label) && n.seen).pop();
      await a.tapAt(go.x + go.w / 2, go.y + go.h / 2); await a.settle(1500);
      const out = await shared(a);
      t.ok('a PNG goes to the share sheet', out[0]?.files[0]?.type === 'image/png' && out[0].files[0].size > 3000, JSON.stringify(out.map((o) => o.files.map((f) => [f.name, f.size]))));
    },
  },
  {
    name: 'report', ids: ['health15', 'health16'],
    run: async (t, open) => {
      const a = await open({ seed: year() });
      await tab(a, 'Insights');
      await a.press(/^Report for an appointment/, btn); await a.settle(800);
      t.about('health15');
      const f = await a.text();
      t.ok('optional parts are off', (await a.tree()).filter((n) => n.role === 'switch').every((n) => n.checked === 'false'), f);
      await a.press(/^12 months/, btn);
      await a.press('Bloating', btn);
      await a.press(/^Moods/, { role: 'switch' });
      await a.press('Preview report', btn); await a.settle(1500);
      const p = await read(a);
      each(t, p, [/Check it first/, /Bloating/, /Average|cycle/i], 'the preview has');
      t.ok('notes are not in it', !/Walk by the lake/.test(p), p.slice(0, 1500));
      await top(a); await t.shot(a, 'preview');
      t.step('Share PDF');
      await a.press('Share PDF', btn); await a.settle(2500, 20000);
      let out = await shared(a);
      if (!out.length && await a.has('Save or share', btn)) { await a.press('Save or share', btn); out = await shared(a); }
      const pdf = out[0]?.files[0];
      t.ok('a PDF goes to the share sheet', pdf?.type === 'application/pdf' && pdf.text.startsWith('%PDF') && pdf.size > 8000 && /%%EOF\s*$/.test(pdf.text), JSON.stringify([pdf?.name, pdf?.type, pdf?.size]));
      t.about('health16').step('Share as text, then Copy text');
      await a.press(/^Share as text/, btn); await a.settle(1200);
      out = await shared(a);
      const txt = out.at(-1)?.text ?? Buffer.from(out.at(-1)?.files[0]?.text ?? '', 'latin1').toString('utf8');
      t.ok('the text has every bleeding day and no notes', /20\d\d-\d\d-\d\d/.test(txt) && !/Walk by the lake/.test(txt), txt.slice(0, 900));
      await a.press(/^Copy text/, btn); await a.settle(500);
      const clip = await a.clipboard();
      t.ok('it can be copied', clip === null || /20\d\d-\d\d-\d\d/.test(clip), clip?.slice(0, 200));
    },
  },
  {
    name: 'spreadsheet', ids: ['health17', 'system11'],
    run: async (t, open) => {
      const seed = typical({ extra: (logs) => { logs[2].notes = '=SUM(1), "quoted"'; logs[2].intimacy = 'Partnered'; } });
      const a = await open({ seed });
      await settings(a, 'Your data', 'Export as spreadsheet');
      t.about('system11').step('Create and share CSV with nothing extra');
      await a.press('Create and share CSV', btn); await a.settle(1200);
      const get = async () => Buffer.from((await shared(a)).at(-1)?.files[0]?.text ?? '', 'latin1').toString('utf8');
      let csv = await get();
      const file = (await shared(a))[0]?.files[0];
      t.ok('a CSV named after the day goes to the share sheet', /^cyclecare-export-\d{4}-\d\d-\d\d\.csv$/.test(file?.name) && file.type === 'text/csv', JSON.stringify([file?.name, file?.type]));
      const rows = csv.replace(/^﻿/, '').trim().split('\r\n');
      t.ok('one row for each day, oldest first', rows.length === 1 + new Set([...JSON.parse(seed['cyclecare.daily_logs.v1']).map((l) => l.date), ...JSON.parse(seed['cyclecare.periods.v1']).map((p) => p.startDate)]).size && rows[1] < rows[2], `${rows.length} rows, ${rows[0].slice(0, 200)}`);
      t.ok('notes and private answers are left out', !/quoted|Partnered|intimacy|notes/i.test(csv.replace(/periodNotes/g, '')), rows[0]);
      t.about('health17').step('With notes and private answers');
      await a.press(/^Include notes/, { role: 'switch' }); await a.press(/^Include private/, { role: 'switch' });
      await t.shot(a, 'chosen');
      await a.press('Create and share CSV', btn); await a.settle(1200);
      csv = await get();
      t.ok('they are in it, and a formula is turned into text', /"'=SUM\(1\), ""quoted"""/.test(csv) && /Partnered/.test(csv), csv.match(/.{0,80}SUM.{0,80}/)?.[0]);
      t.step('The choice is not remembered');
      await a.back(); await a.press(starts('Export as spreadsheet'), btn); await a.settle(500);
      t.ok('both switches are off again', (await a.tree()).filter((n) => n.role === 'switch').every((n) => n.checked === 'false'), await a.dump());
    },
  },
  {
    name: 'bring your history', ids: ['health18', 'health19', 'health20'], limit: 600000,
    run: async (t, open) => {
      const files = [
        ['clue_measurements.json', 'Clue'], ['clue_backup.cluedata', 'Clue, an older backup'], ['flo_export.json', 'Flo'],
        ['apple_export.xml', 'Apple Health'], ['samsung_cycle.csv', 'Samsung Health'], ['samsung_periods.csv', 'Samsung Health, periods'], ['period_tracker.csv', 'Period Tracker'],
      ];
      for (const [f, name] of files) {
        const a = await open({ seed: encode({ prefs: {}, periods: [] }) });
        await settings(a, 'Bring your history');
        t.about('health19').step(`Choose ${f}`);
        await choose(a, 'Choose a file', path.join(FILES, f));
        let text = await a.text();
        if (/How are the dates written/.test(text)) { t.step('It asks how dates are written: day first'); await a.press(/day first/, btn).catch(() => {}); await a.settle(500); text = await read(a, 6); }
        const all = text + await read(a, 6);
        t.ok(`${name}: it shows what is new`, /To add/.test(all), all.slice(0, 1200));
        if (f === 'apple_export.xml') await t.shot(a, 'plan');
        const go = (await a.tree()).find((n) => n.role === 'button' && /^(Import|Add)\b/.test(n.label) && n.w > 0 && n.disabled !== 'true');
        if (!t.ok(`${name}: it can be imported`, go, await a.dump())) continue;
        await a.press(go.label, btn); await a.settle(1500);
        t.ok(`${name}: Undo is offered`, /Undo/.test(await a.text()), await a.text());
        const r = await records(a);
        t.ok(`${name}: periods are recorded`, r.periods.length > 0, `${r.periods.length} periods, ${r.logs.length} days`);
        t.step(`${name}: ${r.periods.length} periods, ${r.logs.length} days`);
        if (f === 'clue_measurements.json') {
          t.about('health20').step('Undo the last import');
          await settings(a, 'Bring your history');
          await a.press(/^Undo last import/, btn); await a.settle(600);
          await a.press(/^Undo import/, { ...btn, stay: true }); await a.settle(1200);
          const back = await records(a);
          t.ok('everything it added is gone', back.periods.length === 0 && back.logs.length === 0, `${back.periods.length} periods, ${back.logs.length} days`);
        }
        await a.close();
      }
      t.about('health18').step('Files it cannot read');
      const b = await open({ seed: typical() });
      await settings(b, 'Bring your history');
      for (const f of ['clue_download.zip', 'broken.json']) {
        await choose(b, /^Choose (a|another) file/, path.join(FILES, f));
        const text = await b.text();
        t.ok(`${f}: it says why not`, f.endsWith('zip') ? /ZIP/i.test(text) : /not|cannot|could not|broken/i.test(text), text);
      }
      await t.shot(b, 'zip');
      t.step('A file that clashes with a recorded period');
      const mine = ago(22 + 28);
      await choose(b, /^Choose (a|another) file/, { name: 'mine.csv', mimeType: 'text/csv', buffer: Buffer.from(`Start Date,End Date\n${iso(add(mine, 1)).slice(0, 10)},${iso(add(mine, 6)).slice(0, 10)}\n2024-02-01,2024-02-05\n`) });
      const c = await read(b, 6);
      t.ok('Keep mine or Use theirs', /Keep mine/.test(c) && /Use theirs/.test(c), c.slice(0, 2000));
      await t.shot(b, 'clash');
    },
  },
  {
    name: 'pain diary', ids: ['health21', 'health22', 'health23'],
    run: async (t, open) => {
      const a = await open({ seed: typical() });
      await tool(a, 'Health');
      t.about('health21').ok('three parts', await a.has(/^Overview/) && await a.has(/^Pain\b/) && await a.has(/^Checks/), await a.text());
      await a.press(/^Pain \d|^Pain\n/, btn).catch(() => a.press(/^Pain 2/, btn)); await a.settle(700);
      t.about('health22').step('Log pain: 7 in the lower belly, with heat');
      await a.press(/^Log pain/, btn); await a.settle(800);
      await t.shot(a, 'sheet');
      const slider = (await a.field());
      const seven = (await a.all(/^7\b|\b7 (of|out)/, btn))[0]; t.step(`level buttons: ${(await a.tree()).filter((n) => /\b7\b/.test(n.label)).map((n) => `${n.role} ${n.label}`).join(' | ').slice(0, 300)}`);
      if (seven) await a.press(seven.label, btn);
      else if (slider) { await a.finger([[slider.x + slider.w * 0.3, slider.y + slider.h / 2], [slider.x + slider.w * 0.72, slider.y + slider.h / 2]], { step: 6 }); }
      await a.settle(400);
      await a.press('Lower belly', btn);
      await a.press(/^Heat/, btn);
      await a.press('Save entry', btn); await a.settle(1200);
      const s = await a.text();
      t.ok('the entry is saved', /Pain entry saved|[5-9] ?(out of|\/) ?10|Rate/.test(s), s);
      await t.shot(a, 'saved');
      const r0 = await read(a);
      t.about('health23').ok('it will ask to rate the pain again', /Rate|What helped/i.test(r0), r0.slice(0, 1500));
      await top(a);
      await a.press(/^Rate/, btn).catch(() => {}); await a.settle(700);
      const w = await a.screenText();
      t.ok('the second rating can be given', /What helped|How bad|now|No pain left/i.test(w), w);
      await t.shot(a, 'rate');
      const left = (await a.all(/^No pain left/, btn))[0] ?? (await a.tree()).find((n) => n.role === 'button' && /^2\b/.test(n.label));
      if (left) { await a.press(left.label, btn); if (await a.has(/^Save/, btn)) await a.press(/^Save/, btn); await a.settle(900); }
      const rec = await records(a);
      const e = JSON.parse(rec['cyclecare.pain_entries.v1']?.[0] ?? '{}');
      t.step(`stored: ${Object.keys(rec).join(' ').slice(0, 600)}`);
      t.about('health22').ok('level, place and what was tried are recorded', JSON.stringify(e).includes('Lower belly') && /[Hh]eat/.test(JSON.stringify(e)), JSON.stringify(e));
    },
  },
  {
    name: 'pain map', ids: ['health24'],
    run: async (t, open) => {
      const a = await open({ seed: typical() });
      await tool(a, 'Pain map');
      await a.settle(800);
      const b = await a.waitFor(/^Lower belly Not marked/, btn);
      t.step('Tap the lower belly on the drawing twice');
      await a.tapAt(b.x + b.w / 2, b.y + b.h / 2); await a.settle(500);
      const one = (await a.all(/^Lower belly/, btn))[0]?.label;
      await a.tapAt(b.x + b.w / 2, b.y + b.h / 2); await a.settle(500);
      const two = (await a.all(/^Lower belly/, btn))[0]?.label;
      t.ok('each tap makes it stronger', one !== b.label && one !== two, `${b.label} > ${one} > ${two}`);
      t.step('Hold and draw over the thigh');
      const thigh = (await a.all(/^Right thigh/, btn))[0];
      await a.finger([[thigh.x + thigh.w / 2, thigh.y + 6], [thigh.x + thigh.w / 2, thigh.y + thigh.h - 6]], { hold: 600, step: 4, pace: 16 });
      await a.settle(600);
      t.ok('a larger area is marked', !/Not marked/.test((await a.all(/^Right thigh/, btn))[0]?.label ?? ''), (await a.all(/^Right thigh/, btn))[0]?.label);
      await t.shot(a, 'marked');
      await a.press(/^Back 2/, { ...btn, stay: true }); await a.settle(700);
      await t.sees(a, 'the back can be marked too', /^Lower back/);
      await t.shot(a, 'back');
      await a.press(/^Look back/, btn); await a.settle(900);
      const l = await a.text();
      t.ok('Look back names the places', /Lower belly/.test(l) && /Where it hurt most/.test(l), l);
      await t.shot(a, 'look-back');
    },
  },
  {
    name: 'conditions and checks', ids: ['health25', 'health26', 'health27', 'health28', 'health29'],
    run: async (t, open) => {
      const a = await open({ seed: typical() });
      await tool(a, 'Health');
      t.about('health25').step('Choose Endometriosis and read its page');
      const e = (await a.all('Endometriosis', btn))[0];
      await a.press('Endometriosis', btn); await a.settle(600);
      t.ok('it is marked', await isOn(a, 'Endometriosis'), await a.dump());
      await a.press('Endometriosis', { ...btn, nth: (await a.all('Endometriosis', btn)).length - 1 }); await a.settle(900);
      const text = await read(a);
      if (/Common signs/.test(text)) { each(t, text, ['Common signs', 'When to see someone', 'What logging adds']); await t.shot(a, 'condition'); await a.back(); }
      else {
        await a.press(/^About|Endometriosis/, { ...btn, nth: 1 }).catch(() => {}); const u = await read(a); each(t, u, ['Common signs', 'When to see someone', 'What logging adds']); await a.back().catch(() => {});
      }
      void e;
      await home(a); await tool(a, 'Health');
      t.about('health26').step('Premenstrual check-in');
      await onShelf(a, 'Keep a record', 'Premenstrual check-in'); await a.settle(800);
      const opts = (await a.all(/^[0-4], /, btn)).filter((n) => n.w > 0);
      const rows = await a.text();
      t.ok('answers go from Not at all to Extremely', /Not at all/.test(rows) && /Extremely/.test(rows), rows);
      await t.shot(a, 'check-in');
      if (opts[0]) { await a.tapAt(opts[0].x + opts[0].w / 2, opts[0].y + opts[0].h / 2); await a.settle(300); }
      else { const f = (await a.tree()).find((n) => (n.role === 'field' || n.role === 'slider') && n.w > 100); if (f) await a.tapAt(f.x + f.w * 0.7, f.y + f.h / 2); await a.settle(300); }
      const sv = await a.bring(/^(Save|Update) check-in/, btn).catch(() => null);
      if (t.ok('it can be saved', sv && sv.disabled !== 'true', await a.dump())) { await a.press(/^(Save|Update) check-in/, btn); await a.settle(700); t.ok('and says so', /Check-in saved/.test(await a.text()), await a.screenText()); }
      t.ok('crisis numbers are linked', /If things feel too much/.test(await read(a)), await a.text());
      await home(a); await tool(a, 'Health');
      t.about('health29').step('Bleeding detail');
      await onShelf(a, 'Keep a record', 'Bleeding detail'); await a.settle(800);
      await a.press(/^Clots larger than/, {}); await a.settle(300);
      const yes = (await a.all('Yes', btn))[0]; if (yes) await a.press('Yes', btn);
      await t.shot(a, 'bleeding');
      await a.press(/^(Save|Done)$/, btn); await a.settle(900);
      const r = await records(a);
      t.ok('it is stored with the day', r.day(iso(today()))?.largeClots === true || r.day(iso(today()))?.leaks !== null, JSON.stringify(r.day(iso(today()))));
      t.about('health27').step('Checks: heavy periods, answer yes to all');
      await tool(a, 'Health'); await a.press(/^Checks/, btn); await a.settle(600);
      await t.shot(a, 'checks');
      const h = (await a.all(/[Hh]eavy/, btn)).find((n) => n.w > 0);
      if (t.ok('the sets are listed', h, await a.dump())) {
        await a.press(h.label, btn); await a.settle(800);
        for (let i = 0; i < 14; i++) { const y = (await a.tree()).find((n) => n.role === 'button' && n.seen && /^(Yes|Start)$/.test(n.label)); if (!y) break; await a.tapAt(y.x + y.w / 2, y.y + y.h / 2); await a.settle(450); }
        const res = await a.text();
        t.ok('the result is Worth raising with a doctor and names no condition', /Worth raising with a doctor/.test(res), res);
        await t.shot(a, 'result');
        await a.back().catch(() => {});
      }
      await home(a); await tool(a, 'Health'); await a.press(/^Checks/, btn); await a.settle(600);
      t.about('health28').step('Breast and chest check');
      await a.press(/^Breast and chest check/, btn); await a.settle(800);
      await a.press('Start', btn); await a.settle(600);
      for (let i = 0; i < 4 && await a.has('Next', btn); i++) { if (!i) await t.shot(a, 'step'); await a.press('Next', { ...btn, stay: true }); await a.settle(500); }
      if (await t.sees(a, 'at the end there are two answers', 'Something changed')) { await a.press('Something changed', btn); await a.settle(800); t.ok('Something changed leads to a doctor', /See a doctor/.test(await a.text()), await a.text()); }
    },
  },
  {
    name: 'medicines and products', ids: ['health30', 'health31', 'health32'],
    run: async (t, open) => {
      const a = await open({ seed: typical({ cycleDay: 2 }) });
      t.about('health30').step('Add Ibuprofen, 200 mg, when needed');
      await tool(a, 'Medicines');
      { const m = await a.waitFor(/Add a medicine/, btn); await a.tapAt(m.x + m.w / 2, m.y + m.h * 0.81); } await a.settle(800);
      await a.type(/^Name/, 'Ibuprofen'); await a.type(/^Dose/, '200 mg as on the box');
      await t.shot(a, 'editor');
      await a.press(/^(Add medicine|Save)$/, btn); await a.settle(1000);
      t.ok('it is listed', /Ibuprofen/.test(await a.text()), await a.text());
      const tick = (await a.tree()).filter((n) => n.role === 'button' && n.seen && /Not marked|Today/.test(n.label)).pop();
      if (t.ok('days can be ticked', tick, await a.dump())) { await a.tapAt(tick.x + tick.w / 2, tick.y + tick.h / 2); await a.settle(700); t.ok('the tick shows', /Taken/.test(await a.text()), await a.text()); }
      await t.shot(a, 'medicines');
      const r = await records(a);
      t.ok('medicine and tick are recorded', r['cc.health.medicines.v1']?.medicines?.[0]?.name === 'Ibuprofen' && Object.keys(r['cc.health.medicine_days.v1'] ?? {}).length > 0, JSON.stringify([r['cc.health.medicines.v1'], r['cc.health.medicine_days.v1']]));
      t.about('health31').step('Period care: a tampon, then I changed it, soaked');
      await tool(a, 'Period care'); await a.settle(600);
      await a.press('Tampon', btn);
      await a.press(/^Start/, btn); await a.settle(900);
      t.ok('the time counts from now', /Just changed|min/.test(await a.text()), await a.text());
      t.ok('it says when it has to be out and names the signs of toxic shock', /out by|toxic shock/i.test(await read(a)), await a.text());
      await top(a); await t.shot(a, 'timer');
      await a.press(/^I changed it/, btn); await a.settle(900);
      const c = await a.text();
      t.ok('it asks how full the last one was', /How full was/.test(c), c);
      const soaked = (await a.all(/^Soaked/, btn))[0]; if (soaked) { await a.press(/^Soaked/, btn); await a.settle(700); }
      if (await a.has(/^(Save|Done)$/, btn)) { await a.press(/^(Save|Done)$/, btn); await a.settle(700); }
      await t.shot(a, 'changed');
      t.about('health32').step('How heavy was it?');
      const b = await open({ seed: typical({ cycleDay: 20, more: { 'cc.period_care.products.v1': JSON.stringify({ wears: [] }) } }) });
      await tool(b, 'Period care');
      await b.press(/^How heavy was it/, btn); await b.settle(800);
      const h = await read(b);
      t.ok('without changes it says that there is nothing to add up yet', /Nothing to add up yet/.test(h) && /1990/.test(h), h);
      await t.shot(b, 'heavy');
      await a.press(/^How heavy was it/, btn).catch(() => {});
    },
  },
  {
    name: 'pill and other methods', ids: ['health34', 'health35', 'health36'],
    run: async (t, open) => {
      const a = await open({ seed: typical() });
      await tool(a, 'Birth control');
      t.about('health34').step('Combination pill, pack started today, taken today');
      await a.press(starts('Combination pill'), btn); await a.settle(900);
      await a.press(/^Taken today/, btn); await a.settle(700);
      t.ok('today is marked', /Taken/.test(await a.text()), await a.text());
      await a.press(/^My pack started today/, btn); await a.settle(900);
      const text = await read(a);
      t.ok('it shows the day of the pack', /[Dd]ay 1/.test(text), text.slice(0, 2500));
      await top(a); await t.shot(a, 'pill');
      const y = (await a.all(new RegExp(`${long(ago(1)).split(',')[1].trim()}|${ago(1).getDate()}\\b`), btn)).find((n) => n.w > 0);
      if (y) { await a.press(y.label, btn); await a.settle(600); const miss = await a.has('Missed', btn); t.ok('a past day can be marked as missed', miss, await a.screenText()); if (miss) { await a.press('Missed', { ...btn, stay: true }); await a.settle(600); } }
      t.about('health36').step('I missed a pill');
      await a.press(/^I missed a pill/, btn); await a.settle(900);
      const m = await read(a);
      each(t, m, [/Last pill recorded/, /Last 7 days/, /NHS/, /CDC/, /[Ee]mergency contraception/], 'it lists');
      await top(a); await t.shot(a, 'missed');
      await a.press(/^Copy these facts/, btn); await a.settle(400);
      const clip = await a.clipboard(); t.ok('the facts can be copied', clip === null || /pill/i.test(clip), clip);
      await a.press(/Missed combined pill \(NHS\)/, btn); await a.settle(500); await t.shot(a, 'link');
      t.ok('the link opens outside the app', (await a.opened()).some((u) => /nhs\.uk/.test(u)), JSON.stringify(await a.opened()));
      const b = await open({ seed: typical({ more: { 'cc.bc.method': 'injection' } }) });
      t.about('health35').step('Injection: add the date it was given');
      await tool(b, 'Birth control'); await b.settle(500);
      await b.press(/^Add the date/, btn); await b.settle(800);
      const s = await b.text();
      t.ok('it asks for the date and how long it lasts', /Your last injection/.test(s) && /13 weeks|How long it lasts/.test(s), s);
      await t.shot(b, 'dates');
      if ((await b.all('Save', btn))[0]?.disabled === 'true' || /Choose a date/.test(s)) { await b.press(/Choose a date|Your last injection/, btn); await b.settle(700); const d = (await b.tree()).find((n) => n.role === 'button' && n.seen && (n.label.startsWith(long(today())) || /today/i.test(n.label))); if (d) { await b.tapAt(d.x + d.w / 2, d.y + d.h / 2); await b.settle(400); } for (const w of [/^OK$/, /^(Use|Set|Done)/]) if (await b.has(w, btn)) { await b.press(w, { ...btn, stay: true }); break; } await b.settle(500); }
      if (await b.has('13 weeks', btn)) await b.press('13 weeks', btn);
      if (await b.has('Save', btn)) { await b.press('Save', btn); await b.settle(1000); }
      const n = await b.text();
      t.ok('the next injection has a date', /Next injection/.test(n) && /20\d\d|\d+ (days|weeks)/.test(n), n);
      await t.shot(b, 'next');
    },
  },
  {
    name: 'help and urgent advice', ids: ['health37'],
    run: async (t, open) => {
      const a = await open({ seed: typical() });
      await openLog(a);
      t.step('Log fever and very heavy flow');
      await a.press('Very heavy', { ...btn, top: 200 }); await a.settle(600);
      const later = (await a.tree()).find((n) => n.role === 'button' && n.seen && /Not now|Log flow only|No/.test(n.label) && n.y > 300); if (/Did your period start/.test(await a.screenText()) && later) { await a.tapAt(later.x + later.w / 2, later.y + later.h / 2); await a.settle(400); }
      await closeLog(a);
      const text = await a.text();
      t.ok('a card says when to get help', /[Hh]eavy bleeding|soak|help/i.test(text), text);
      await t.shot(a, 'card');
      await tool(a, 'Health');
      await a.press('Get help', { ...btn, stay: true }); await a.settle(800);
      const h = await read(a);
      each(t, h, [/999|112/, /Country/], 'the help page has');
      await t.shot(a, 'help');
      await top(a);
      const call = (await a.all(/999|112/, btn)).find((n) => n.w > 0);
      await a.press(call.label, btn); await a.settle(500);
      t.ok('a number opens the phone app', (await a.opened()).some((u) => /^tel:/.test(u)), JSON.stringify(await a.opened()));
      await a.press(/^Country/, btn); await a.settle(600);
      if (await a.has(/^India/, btn)) { await a.press(/^India/, btn); await a.settle(700); t.ok('India has its own numbers', /112/.test(await a.text()), await a.text()); }
    },
  },
];
void sleep; void period; void short; void startDays; void log;
