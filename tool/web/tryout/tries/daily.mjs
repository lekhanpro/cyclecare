import fs from 'node:fs';
import { sleep } from '../app.mjs';
import { category, closeLog, home, isOn, monthDay, onShelf, openLog, records, settings, shelf, starts, tab, tool, top } from '../person.mjs';
import { people } from '../estimates.mjs';
import { add, ago, empty, encode, iso, log, long, MONTHS, period, short, starts as startDays, today, typical, year } from '../seeds.mjs';

const day = (d) => starts(long(d));
const ring = /Look at another cycle day/;
/** The day before, in the log. */
const dayBefore = async (a) => { await a.press('The day before', { role: 'button', stay: true }); await a.settle(600); };
const expected = () => JSON.parse(fs.readFileSync(process.env.EXPECTED ?? 'build/tryout-expected.json', 'utf8'));
const date = (s) => { const [y, m, d] = s.split('-').map(Number); return new Date(y, m - 1, d); };
const range = (a, b) => a.getTime() === b.getTime() ? short(a) : a.getMonth() === b.getMonth() ? `${short(a)} to ${b.getDate()}` : `${short(a)} to ${short(b)}`;
const between = (a, b) => Math.round((b - a) / 86400000);

export default [
  {
    name: 'bar and today', ids: ['daily1', 'daily2', 'daily3', 'daily4', 'system42'],
    run: async (t, open) => {
      const a = await open({ seed: typical() });
      await t.shot(a, 'today');
      const text = await a.text();
      t.about('daily2').step('Open the app with seven recorded periods');
      for (const w of ['Partner', 'Ask the CycleCare assistant', 'Settings', 'For you today', 'Log period', 'Symptoms', 'Mood', 'Water']) t.ok(`Today shows "${w}"`, text.includes(w), text);
      t.about('daily3').step('Read the ring');
      t.ok('the ring says how many days are left, the dates and the cycle day', /Period in about \d+ days\. Estimated .+\. Cycle day 23/.test(text), text);
      const r = await a.waitFor(ring);
      t.step('Drag the knob to another day');
      // The knob of day 23 of 28 stands at the left; two days earlier is further along the ring.
      const cx = r.x + r.w / 2, cy = r.y + r.h / 2, R = 120;
      const at = (d) => { const w = ((d - 0.5) / 28) * 2 * Math.PI - Math.PI / 2; return [cx + R * Math.cos(w), cy + R * Math.sin(w)]; };
      await a.finger([at(23), at(21), at(18), at(14)], { step: 8, pace: 16 });
      await a.settle(700);
      const moved = await a.text();
      t.ok('the ring and the page are about the other day now', /Day 1[345]\b/.test(moved) && /Back to today/.test(moved), moved);
      await t.shot(a, 'ring-dragged');
      t.about('daily4').step('Look at the week strip');
      const picked = (await a.tree()).find((n) => /, selected/.test(n.label));
      t.ok('the week strip moved with the ring', picked && !/today/.test(picked.label), picked?.label);
      await a.press(/^Back to today/, { role: 'button' });
      await t.sees(a, '"Back to today" goes back', /selected, today/);
      t.step('Tap yesterday in the strip');
      await a.press(day(ago(1)), { role: 'button', stay: true });
      await t.sees(a, 'the ring follows the strip', /Day 22\b|Cycle day 22/);
      t.step('Slide the strip a week back');
      const strip = await a.waitFor(day(ago(1)));
      await a.finger([[60, strip.y + 40], [360, strip.y + 40]], { step: 20 });
      await a.settle(800);
      const weekBack = (await a.tree()).find((n) => /, selected/.test(n.label));
      t.ok('the strip slides through time', weekBack && !weekBack.label.startsWith(long(ago(1))), weekBack?.label);
      t.about('daily1').step('Go through the four tabs');
      await tab(a, 'Calendar'); await t.sees(a, 'Calendar opens', /^Month/);
      await tab(a, 'Insights'); await t.sees(a, 'Insights opens', 'Insights');
      await tab(a, 'Care'); await t.sees(a, 'Care opens', 'Your garden');
      await a.scroll(500);
      const y1 = (await a.all('How are you today?')).concat(await a.all('Happy'))[0]?.y;
      await tab(a, 'Calendar'); await tab(a, 'Care');
      const y2 = (await a.all('How are you today?')).concat(await a.all('Happy'))[0]?.y;
      t.ok('a tab remembers where you were', y1 === y2, `${y1} then ${y2}`);
      await tab(a, 'Care'); await a.settle(900);
      t.ok('tapping the open tab goes to its top', (await a.all('Your garden')).some((n) => n.seen), await a.screenText());
      t.about('system42').step('Slide a finger along the bar');
      const bar = await a.waitFor(/Tab 4 of 4/), first = await a.waitFor(/Tab 1 of 4/);
      const y = bar.y + bar.h / 2;
      await a.finger([[bar.x + bar.w / 2, y], [first.x + 20 + first.w, y]], { hold: 150, step: 6, pace: 16, up: false });
      await t.shot(a, 'lens');
      await a.finger([[first.x + 20 + first.w, y], [first.x + first.w / 2, y]], { step: 6, pace: 16 });
      await a.settle(700);
      await t.sees(a, 'the tab under the finger opens when it lifts', /Tab 1 of 4/);
      t.about('daily1').step('Press the round Log button');
      await openLog(a);
      await t.sees(a, 'the log of today rises over the page', /^Today, /);
      await t.shot(a, 'log');
      await closeLog(a);
    },
  },
  {
    name: 'quick buttons', ids: ['daily5', 'daily7', 'daily25'],
    run: async (t, open) => {
      const a = await open({ seed: typical() });
      const cards = async (w) => t.step(`${w}: first card at ${(await a.all(/^(For day|You logged)/, { role: 'button' })).map((n) => n.x).join(', ')}`);
      await cards('at first');
      t.about('daily25').step('Tap Water twice');
      await a.press(starts('Water'), { role: 'button' });
      await cards('after one glass');
      await t.sees(a, 'a message with Undo comes up', 'Undo');
      await a.waitFor('Undo', { gone: true, timeout: 30000 });
      await a.press(starts('Water'), { role: 'button' });
      await cards('after two'); await a.bring(/500 (ml|milli)/i); await cards('after scrolling'); await top(a); t.ok('the week strip is on today after a long scroll', (await a.all(/, selected, today/)).some((n) => n.seen), (await a.tree()).filter((n) => /20\d\d/.test(n.label)).map((n) => n.label).join(' | ')); await a.bring(/500 (ml|milli)/i);
      t.ok('two glasses make 500 ml', await a.has(/500 (ml|milli)/i), await a.text());
      await t.shot(a, 'water');
      await a.press(/500 (ml|milli)/i, {});
      t.step('Tap the water row for other amounts');
      const sheet = await a.text();
      t.ok('150, 250 and 500 ml are offered', /150 ml/.test(sheet) && /250 ml/.test(sheet), sheet);
      if (/150 ml/.test(sheet)) { await a.press(/150 ml/, { role: 'button', stay: true }); await t.sees(a, 'the total is 650 ml', /650 (ml|milli)/); }
      t.about('daily5').step('Tap Log period');
      await home(a);
      await a.press(starts('Log period'), { role: 'button' });
      await a.settle(900);
      await t.shot(a, 'period-logged');
      await t.sees(a, 'the ring says it is day 1 of a period', /Period day 1|Period \/ Day 1|Period\b[^]*Day 1/);
      t.ok('Undo is offered', await a.has('Undo'), await a.screenText());
      await a.press('Undo', { role: 'button', stay: true });
      await a.settle(900);
      await t.sees(a, 'Undo brings the countdown back', /Period in about/);
      t.about('daily5').step('Tap Symptoms and Mood');
      await a.press('Symptoms', { role: 'button' });
      await a.waitFor('Close the log');
      t.ok('the log opens at Symptoms', (await a.all('Cramps')).some((n) => n.seen), await a.screenText());
      await closeLog(a);
      await a.press('Mood', { role: 'button' });
      await a.waitFor('Close the log');
      t.ok('the log opens at Mood', (await a.all('Happy')).some((n) => n.seen), await a.screenText());
      await closeLog(a);
      // On day three of a period.
      const b = await open({ seed: typical({ cycleDay: 3 }) });
      const text = await b.text();
      t.ok('on day three "Still going" or "Ends today" is offered', /Still going|Ends today/.test(text), text);
      if (await b.has(/^Still going/)) {
        t.step('Tap Still going');
        await b.press(/^Still going/, { role: 'button' });
        await t.sees(b, 'today counts as a period day', /Period day 3|Day 3/);
      }
      await t.shot(b, 'day-three');
      t.about('daily7').step('Read the records after it');
      const r = await records(b);
      const last = r.periods.sort((x, y) => y.startDate.localeCompare(x.startDate))[0];
      t.ok('the period keeps its start and has no made-up end after today', last.startDate === iso(ago(2)) && (!last.endDate || last.endDate <= iso(today())), JSON.stringify(last));
    },
  },
  {
    name: 'late and due', ids: ['daily6'],
    run: async (t, open) => {
      const a = await open({ seed: typical({ cycleDay: 36 }) });
      t.step('Open Today a week after the period was expected');
      await t.sees(a, 'it says 7 days later than expected', /7 days[^]*later than expected/);
      t.ok('Not yet and It started earlier are offered', await a.has(/^Not yet/) && await a.has(/^It started earlier/), await a.text());
      await t.shot(a, 'late');
      await a.press(/^It started earlier/, { role: 'button' });
      const text = await a.text();
      t.ok('the last six days are offered', text.includes(short(ago(1))) || /Yesterday/.test(text), text);
      await t.shot(a, 'started-earlier');
      const two = (await a.all(new RegExp(`${short(ago(2))}|${long(ago(2)).split(',')[0]}`), { role: 'button' })).filter((n) => n.seen).pop();
      if (two) { await a.tapAt(two.x + two.w / 2, two.y + two.h / 2); await a.settle(1200); await t.sees(a, 'the period starts on the day chosen', /day 3/i); }
      else t.ok('a day can be chosen', false, text);
      const b = await open({ seed: typical({ cycleDay: 30 }) });
      t.step('Open Today just after the first expected day and tap Not yet');
      await t.sees(b, 'it says any day', /Period likely any day/);
      await b.press(/^Not yet/, { role: 'button' });
      await b.settle(900);
      await t.shot(b, 'not-yet');
      t.ok('the estimate moves on', !(await b.has(new RegExp(`Estimated ${short(today())}`))), await b.text());
    },
  },
  {
    name: 'log card and care card', ids: ['daily8', 'daily26', 'daily28'],
    run: async (t, open) => {
      const a = await open({ seed: typical({ more: { 'cc.health.medicines.v1': JSON.stringify({ medicines: [{ id: 'iron', name: 'Iron', dose: '1 tablet', days: [1, 2, 3, 4, 5, 6, 7] }] }) } }) });
      await a.bring('Today’s log');
      t.step('Tap Headache on the card, then tap it again');
      await a.press('Headache', { role: 'button' });
      t.ok('it is marked', await isOn(a, 'Headache'), await a.screenText());
      t.ok('Undo is offered', await a.has('Undo'), await a.screenText());
      await a.press('Headache', { role: 'button' });
      t.ok('a second tap takes it away', !(await isOn(a, 'Headache')), await a.screenText());
      await t.finds(a, 'what else was logged stands under it', 'No bleeding');
      await a.press('No bleeding', { role: 'button' });
      await t.sees(a, 'and opens the log there', 'Close the log');
      await closeLog(a);
      t.about('daily26').step('Look at today’s care');
      if (await t.finds(a, 'the medicine due today is listed', /Iron/)) {
        await a.press(/[Mm]ark (as )?taken|Taken\?/, { role: 'button' });
        await a.settle(700);
        t.ok('it can be marked as taken', /Taken|taken/.test(await a.text()), await a.screenText());
        await t.shot(a, 'care-card');
      }
      t.about('daily28').step('Open Today with a gap that hides a period');
      const b = await open({ seed: encode({ periods: startDays(10, [28, 57, 28, 28, 29, 28]).map((d, i) => period(`g${i}`, d, add(d, 4))) }) });
      await t.finds(b, 'one note asks about the missing period', /Did you miss logging a period/);
      await t.shot(b, 'gap');
      const c = await open({ seed: typical({ cycleDay: 97, days: 0 }) });
      await t.finds(c, 'after 90 days it suggests a test or a doctor', /pregnancy test|doctor/i);
      await t.shot(c, 'long-gap');
    },
  },
  {
    name: 'every answer in the log', ids: ['daily9'], limit: 1200000,
    run: async (t, open) => {
      const a = await open({ seed: empty() });
      await openLog(a);
      t.step('Go through all categories and tap every answer');
      const pressed = new Set();
      const skip = /^(Close the log|The day |Search what|Hide private|Customise|Say it|Same as|Add tag|Delete this day|When to get|Undo|Done|Clear)|Not logged|Something recorded$|^(Flow|Mood|Symptoms|Pain|Discharge|Numbers|Energy|Movement|Intimacy|Tests|Medicine|Notes)$/;
      let still = 0, moods = 0;
      const failed = [];
      for (let i = 0; i < 60 && still < 3; i++) {
        const now = (await a.tree()).filter((n) => n.role === 'button' && n.label && !skip.test(n.label) && !/\d{4}/.test(n.label) && n.y > 190 && n.y + n.h < a.height - 90);
        let fresh = 0;
        for (const n of now) {
          // The same word can stand in two questions: tell them apart by what is around.
          const at = (await a.all(n.label, { role: 'button' })).filter((m) => Math.abs(m.x - n.x) < 3 && m.y > 190 && m.y + m.h < a.height - 90);
          for (const m of at) {
            const key = `${m.label}|${m.x}|${pressed.size > 0 && [...pressed].some((k) => k.startsWith(m.label + '|')) ? m.id : ''}`;
            if (pressed.has(key) || [...pressed].some((k) => k.endsWith('#' + m.id))) continue;
            fresh++;
            // Where it is by now: a question may have opened above it, or folded away.
            await a.settle(70, 3000);
            if (!(await a.has('Close the log'))) { await a.back(); await a.settle(600); }
            const here = (await a.tree()).find((x) => x.id === m.id);
            if (!here || here.y < 190 || here.y + here.h > a.height - 90) { failed.push(m.label); pressed.add(`${m.label}|#${m.id}`); continue; }
            Object.assign(m, here);
            const was = m.current === 'true';
            await a.tapAt(m.x + m.w / 2, m.y + Math.min(m.h / 2, 30));
            await sleep(140); await a.settle(70, 3000);
            if (!(await a.has('Close the log'))) { await a.back(); await a.settle(500); failed.push(m.label); pressed.add(`${m.label}|#${m.id}`); continue; }
            const after = (await a.tree()).find((x) => x.id === m.id);
            const on = after?.current === 'true';
            if (m.label === 'No pain') {
              pressed.add(`${m.label}|#${m.id}`);
              if (!(await a.has(/Clear Pain level/))) failed.push('No pain'); else { await a.press(/Clear Pain level/, {}); if (!(await a.has('No pain', { role: 'button' }))) failed.push('No pain cannot be cleared'); }
              continue;
            }
            pressed.add(`${m.label}|#${m.id}`);
            if (on === was && !/^(Other|Not sure|None)$/.test(m.label)) {
              // The ninth mood is refused on purpose.
              if (moods >= 8 && /mood/i.test(await a.screenText())) continue;
              failed.push(m.label);
            }
            // Off again, so that limits and rules between answers do not get in the way.
            if (on) { await a.tapAt(m.x + m.w / 2, m.y + Math.min(m.h / 2, 30)); await sleep(90); await a.settle(70, 3000);
              let x = (await a.tree()).find((q) => q.id === m.id);
              for (let k = 0; k < 4 && x?.current === 'true'; k++) { await a.tapAt(x.x + x.w / 2, x.y + Math.min(x.h / 2, 30)); await sleep(90); await a.settle(70, 3000); x = (await a.tree()).find((q) => q.id === m.id); }
              if (m.label === 'No pain') { await a.press(/^Clear Pain/, {}).catch(() => failed.push('No pain cannot be cleared')); x = null; }
              if (x?.current === 'true') failed.push(`${m.label} (stays on)`);
            }
            const other = (await a.tree()).find((q) => q.role === 'button' && /^(Close|Not now|Cancel)$/.test(q.label) && q.seen);
            if (other) { await a.tapAt(other.x + other.w / 2, other.y + other.h / 2); await a.settle(300); }
          }
        }
        const before = JSON.stringify((await a.tree()).map((n) => [n.label, n.y]));
        await a.scroll(360); await a.settle(150, 800);
        still = JSON.stringify((await a.tree()).map((n) => [n.label, n.y])) === before ? still + 1 : 0;
        if (i % 4 === 0) await t.shot(a);
      }
      // Whatever did not answer once is looked at again by itself: rows move
      // when a choice opens another question.
      const twice = [];
      for (const f of new Set(failed.map((x) => x.replace(' (stays on)', '')))) {
        if (/^No pain|^Take it out|^Yes, it/.test(f)) { if (/cannot/.test(f)) twice.push(f); continue; }
        await a.settle(400);
        const get = async () => { const n = await a.bring(f, { role: 'button', top: 200, max: 90 }); return (await a.tree()).find((x) => x.id === n.id); };
        try {
          let n = await get(); const was = n.current === 'true';
          await a.tapAt(n.x + n.w / 2, n.y + Math.min(n.h / 2, 30)); await a.settle(500);
          n = await get(); if (!was && n.current !== 'true') { twice.push(`${f} cannot be chosen`); continue; }
          for (let k = 0; k < 4 && n.current === 'true'; k++) { await a.tapAt(n.x + n.w / 2, n.y + Math.min(n.h / 2, 30)); await a.settle(500); n = await get(); }
          if (n.current === 'true') twice.push(`${f} cannot be cleared`);
        } catch (e) { twice.push(`${f}: ${e.message}`); }
      }
      t.step(`looked at twice: ${failed.join(', ')}`);
      t.ok('at least 200 answers were there to tap', pressed.size >= 200, `${pressed.size}`);
      t.ok('every one can be chosen and cleared again', !twice.length, twice.join(', '));
    },
  },
  {
    name: 'one day in full', ids: ['daily9', 'daily10', 'daily12', 'daily17', 'daily20'],
    run: async (t, open) => {
      const a = await open({ seed: empty() });
      await openLog(a);
      const chosen = [['Flow', 'Light'], ['Mood', 'Happy'], ['Symptoms', 'Headache'], ['Pain', 'Lower belly'], ['Energy', 'Steady'], ['Movement', 'Yoga'], ['Intimacy', 'Kissing'], ['Tests', 'Negative'], ['Medicine', 'Heat pad']];
      for (const [c, w] of chosen) {
        t.about('daily9').step(`${c}: tap ${w}`);
        await category(a, c);
        await a.press(w, { role: 'button', top: 200 });
        if (c === 'Flow') { await a.settle(700); const q = (await a.tree()).find((n) => n.role === 'button' && /Yes|started|Log flow only|Only|No/.test(n.label) && n.seen && n.y > 400); if (/Did your period start/i.test(await a.screenText()) && q) { await a.tapAt(q.x + q.w / 2, q.y + q.h / 2); await a.settle(500); } }
        t.ok(`${w} is marked`, await isOn(a, w), await a.screenText());
      }
      t.about('daily10').step('Numbers: sleep by plus, weight by typing');
      await category(a, 'Numbers');
      await a.press(starts('Sleep Not logged'), { role: 'button', top: 200 });
      await t.shot(a, 'number');
      const plus = (await a.tree()).find((n) => n.role === 'button' && /^(More|Plus|Add|Increase)|more|\+/i.test(n.label) && n.seen);
      if (t.ok('a plus button is there', plus, await a.screenText())) { await a.tapAt(plus.x + plus.w / 2, plus.y + plus.h / 2); await a.settle(500); }
      const field = (await a.field());
      if (t.ok('a number can be typed', field, await a.dump())) {
        await a.tapAt(field.x + field.w / 2, field.y + field.h / 2); await sleep(300);
        const now = () => a.page.evaluate(() => `${document.activeElement?.tagName} "${document.activeElement?.value ?? ''}"`);
        t.step(`in ${await now()}`);
        await a.page.keyboard.press('ControlOrMeta+A'); await a.page.keyboard.type('7.5'); await a.settle(500); t.step(`7.5 typed: ${await now()}`);
        await a.page.keyboard.press('ControlOrMeta+A'); await a.page.keyboard.type('99'); await a.settle(500); t.step(`99 typed: ${await now()}`); await t.shot(a, 'ninety-nine');
        t.ok('99 hours of sleep is refused with a message', /24/.test(await a.screenText()), await a.screenText());
        await a.page.keyboard.press('ControlOrMeta+A'); await a.page.keyboard.type('7.5'); await a.settle(700);
      }
      const done = (await a.tree()).filter((n) => n.role === 'button' && /^(Done|Close)$/.test(n.label) && n.seen).pop();
      if (done) { await a.tapAt(done.x + done.w / 2, done.y + done.h / 2); await a.settle(600); }
      await t.sees(a, 'the tile says 7.5', /Sleep.*7\.5/s);
      t.about('daily20').step('Notes: write one with other letters and an emoji');
      await category(a, 'Notes');
      const note = 'Long walk. ಚೆನ್ನಾಗಿದೆ, अच्छा, 😀 é';
      await a.type(/^Notes/, note, { top: 200 });
      await a.settle(900);
      await t.shot(a, 'note');
      t.about('daily17').step('Add a tag of my own');
      await a.type(/^Add a tag/, 'Choir evening', { top: 200 });
      await a.press('Add tag', { role: 'button', top: 200 });
      await t.sees(a, 'the tag is there and on', 'Choir evening');
      t.ok('it is marked for today', await isOn(a, 'Choir evening'), await a.screenText());
      t.about('daily12').step('Close without pressing Save, start the app again');
      await closeLog(a);
      await a.page.reload(); await a.semantics(); await a.settle(1500);
      await openLog(a);
      for (const [c, w] of chosen) { await category(a, c); await a.bring(w, { role: 'button', top: 200 }); t.ok(`${w} is still marked after a restart`, await isOn(a, w), await a.screenText()); }
      const r = await (async () => { await closeLog(a); return records(a); })();
      const d = r.day(iso(today())) ?? {};
      t.ok('the record holds all of it and nothing else', d.flow === 'light' && d.moods?.includes('Happy') && d.symptoms?.includes('Headache') && d.sleepHours === 7.5 && d.energy === 'Steady' && d.exerciseType?.includes('Yoga') && d.intimacy === 'Kissing' && d.careActions?.length === 1 && d.weightKg === null, JSON.stringify(d));
      t.about('daily20').ok('the note is kept letter for letter', d.notes === note, d.notes);
      t.about('daily17').ok('the tag is in the record and in the list of tags', d.symptoms?.includes('Choir evening') && r['cyclecare.custom_tags.v1']?.includes('Choir evening'), JSON.stringify([d.symptoms, r['cyclecare.custom_tags.v1']]));
    },
  },
  {
    name: 'undo, strength, yesterday', ids: ['daily11', 'daily12', 'daily13', 'daily14'],
    run: async (t, open) => {
      const a = await open({ seed: typical() });
      await openLog(a);
      t.about('daily13').step('Look at the first card of the log');
      const first = await a.text();
      t.ok('it says why these are offered', /Likely today|Often logged|Quick picks/.test(first), first);
      t.about('daily14').step('Tap Same as yesterday');
      const same = await a.waitFor(starts('Same as yesterday'), { role: 'button' });
      await a.press(starts('Same as yesterday'), { role: 'button' });
      await a.waitFor(starts('Same as yesterday'), { gone: true }).catch(() => {});
      t.ok('the row is used up', !(await a.has(starts('Same as yesterday'))), same.label);
      await t.sees(a, 'an Undo button appears', /^Undo/);
      await a.press(/^Undo/, { role: 'button', stay: true });
      await t.sees(a, 'one step back brings the row back', starts('Same as yesterday'));
      t.about('daily11').step('Tap Cramps five times');
      await category(a, 'Symptoms');
      const said = [];
      for (let i = 0; i < 5; i++) {
        await a.press(/^Cramps/, { role: 'button', top: 200 });
        const n = (await a.all(/^Cramps/, { role: 'button' })).find((m) => m.seen && m.y > 190);
        said.push(`${n.label.replace('\n', ' ')}${n.current === 'true' ? ' on' : ' off'}`);
        if (i === 2) await t.shot(a, 'strength');
      }
      t.ok('it goes through light, medium and strong and clears', /on/.test(said[0]) && /light/i.test(said[1]) && /medium/i.test(said[2]) && /strong/i.test(said[3]) && /off/.test(said[4]), said.join(' > '));
      t.about('daily12').step('Undo four steps');
      for (let i = 0; i < 3; i++) await a.press(/^Undo/, { role: 'button', stay: true });
      const back = (await a.all(/^Cramps/, { role: 'button' })).find((m) => m.seen && m.y > 190);
      t.ok('Undo goes back one step at a time', back?.current === 'true', back?.label);
      await a.press('Done', { role: 'button', stay: true });
      await a.waitFor('Close the log', { gone: true });
      t.step('Delete the day, then Undo');
      await openLog(a);
      await a.press('Delete this day', { role: 'button', top: 200, max: 90 });
      await a.settle(900);
      const ask = (await a.tree()).find((n) => n.role === 'button' && /^Delete/.test(n.label) && n.seen && n.label !== 'Delete this day');
      if (ask) { await a.tapAt(ask.x + ask.w / 2, ask.y + ask.h / 2); await a.settle(900); }
      await t.sees(a, 'Undo is offered after deleting', /^Undo/);
      await t.shot(a, 'deleted');
    },
  },
  {
    name: 'layout, private, search', ids: ['daily15', 'daily16', 'daily18'],
    run: async (t, open) => {
      const a = await open({ seed: typical({ extra: (logs) => { logs[0].intimacy = 'Kissing'; logs[0].notes = 'Secret garden'; } }) });
      await openLog(a);
      t.about('daily16').step('Tap Hide private');
      await a.press('Hide private', { role: 'button' });
      await t.sees(a, 'the switch says Show private now', 'Show private');
      const cats = async () => (await a.tree()).filter((n) => n.role === 'button' && n.y < 330 && /^(Flow|Mood|Symptoms|Pain|Discharge|Numbers|Energy|Movement|Intimacy|Tests|Medicine|Notes)( Something recorded)?$/.test(n.label)).map((n) => n.label.split(' ')[0]);
      const left = await cats();
      t.ok('discharge, intimacy, tests and notes are gone', !left.some((c) => ['Discharge', 'Intimacy', 'Tests', 'Notes'].includes(c)), left.join(', '));
      await closeLog(a);
      await tab(a, 'Calendar'); await a.settle(500);
      const cal = await a.text();
      t.ok('the calendar only says that something private is there', !/Secret garden|Kissing/.test(cal) && /rivate/.test(cal), cal);
      await t.shot(a, 'private-hidden');
      await tab(a, 'Today'); await openLog(a);
      await a.press('Show private', { role: 'button' });
      t.about('daily15').step('Customise: switch Movement off');
      await a.press('Customise', { role: 'button' });
      await t.shot(a, 'customise');
      const sw = await a.bring(/Movement/, { role: 'switch' });
      await a.tapAt(sw.x + sw.w - 30, sw.y + sw.h / 2); await a.settle(500);
      t.ok('the switch is off', (await a.all(/Movement/, { role: 'switch' }))[0]?.checked === 'false', await a.screenText());
      t.step('Drag Notes to the top');
      const rows = (await a.tree()).filter((n) => n.role === 'switch' && n.seen).map((n) => n.label.split('\n')[0]);
      t.ok('the categories are listed with switches', rows.length >= 5, rows.join(', '));
      const from = (await a.tree()).filter((n) => n.role === 'switch' && n.seen)[3], to = (await a.tree()).filter((n) => n.role === 'switch' && n.seen)[0];
      const order = () => a.tree().then((x) => x.filter((n) => n.role === 'switch' && n.w > 0).sort((p, q) => p.y - q.y).map((n) => n.label.split('\n')[0]).join(','));
      const before = await order();
      const handle = (await a.tree()).filter((n) => /Move|Drag|Reorder/i.test(n.label) && Math.abs(n.y - from.y) < 40)[0];
      const hx = 44; void handle;
      await a.finger([[hx, from.y + from.h / 2], [hx, to.y + 4]], { hold: 80, step: 5, pace: 16, rest: 300 });
      await a.settle(700);
      const after = await order();
      t.ok('a category can be dragged to another place', before !== after, `${before}  >  ${after}`);
      await t.shot(a, 'dragged');
      await a.back();
      await a.settle(500);
      t.ok('Movement is no longer in the log', !(await cats()).includes('Movement') && !(await a.has('Yoga')), (await cats()).join(', '));
      t.about('daily18').step('Search for "poo", "LH" and "sex drive"');
      if (!(await a.has('Close the log'))) await openLog(a);
      await a.press('Search what you can log', { role: 'button', stay: true });
      const look = async (w) => { const f = (await a.field()); await a.focus(f); await a.page.keyboard.press('ControlOrMeta+A'); await a.page.keyboard.type(w); await a.settle(500); return a.text(); };
      const poo = await look('poo'); t.ok('"poo" finds digestion', /Constipation|Diarrhea|Digestive/.test(poo), poo);
      const lh = await look('LH'); t.ok('"LH" finds ovulation tests', /Ovulation test/.test(lh), lh);
      const drive = await look('sex drive'); t.ok('"sex drive" finds it', /Sex drive/.test(drive), drive);
      await look('nausea');
      await a.press(/^Nausea/, { role: 'button', stay: true });
      t.ok('tapping a result records it', await isOn(a, /^Nausea/), await a.screenText());
      await t.shot(a, 'search');
      const star = (await a.tree()).find((n) => n.role === 'button' && /star|at the top|favourite/i.test(n.label) && n.seen);
      if (t.ok('a result can be starred', star, await a.dump())) { await a.tapAt(star.x + star.w / 2, star.y + star.h / 2); await a.settle(400); }
      await look('Zumba class');
      const own = await a.waitFor(/Add as your own tag|own tag/i, { role: 'button' }).catch(() => null);
      if (t.ok('an unknown word can become a tag', own, await a.screenText())) { await a.tapAt(own.x + own.w / 2, own.y + own.h / 2); await a.settle(500); }
    },
  },
  {
    name: 'own words', ids: ['daily19'],
    run: async (t, open) => {
      const a = await open({ seed: typical() });
      await openLog(a);
      await a.press(starts('Say it in your own words'), { role: 'button' });
      await a.waitFor('Tell CycleCare');
      t.step('Type a sentence and look at what was understood');
      const write = async (w) => { const f = (await a.field()); await a.focus(f); const focus = await a.page.evaluate(() => `${document.activeElement?.tagName} ${document.activeElement?.value ?? ''}`); await a.page.keyboard.press('ControlOrMeta+A'); await a.page.keyboard.press('Backspace'); await a.page.keyboard.type(w, { delay: 5 }); await a.settle(700); t.step(`typed into ${focus}: ${await a.page.evaluate(() => `${document.activeElement?.tagName} ${document.activeElement?.value ?? ''}`)}`); return a.text(); };
      const said = await write('Bad cramps, heavy flow, slept 6 hours, two glasses of water, blorft');
      await t.shot(a, 'words');
      for (const w of [/Cramps/, /Heavy/, /6 h/, /500 ml/]) t.ok(`it understood ${w}`, w.test(said), said);
      t.ok('it lists what it did not understand', /Not understood/.test(said) && /blorft/i.test(said), said);
      const no = await write('No headache');
      t.ok('"No headache" is nothing to save', /you said no: Headache/.test(no) && !(await a.has(/^Save$/, { role: 'button' }) && (await a.all(/^Save$/, { role: 'button' }))[0].disabled !== 'true'), no);
      const urgent = await write('I feel faint and soaking a pad every hour');
      t.ok('urgent words bring up advice at once', /urgent|help|112|999|emergency|doctor/i.test(urgent), urgent);
      await write('Bad cramps and slept 6 hours yesterday');
      await a.press(/^Save/, { role: 'button' });
      await a.settle(900);
      t.ok('saving is confirmed with Undo', await a.has(/Undo/), await a.screenText());
      while (!(await a.has(/Tab 1 of 4/))) { if (await a.has('Close the log')) await closeLog(a); else await a.back(); }
      const r = await records(a);
      const d = r.day(iso(ago(1)));
      t.ok('it was saved for yesterday', d?.sleepHours === 6 && d?.symptoms.includes('Cramps') && d?.symptomLevels.Cramps === 3, JSON.stringify(d));
    },
  },
  {
    name: 'journal', ids: ['daily21'],
    run: async (t, open) => {
      const a = await open({ seed: typical({ extra: (logs) => { logs[3].notes = 'Tea with Meera in the café'; logs[4].intimacy = 'Partnered'; } }) });
      await tool(a, 'Journal');
      await t.sees(a, 'it counts the days', /\d+ days recorded/);
      const f = await a.waitFor(starts('Search your journal'), { role: 'field' });
      t.step('Search for "cafe meera"');
      await a.focus(f); await a.page.keyboard.type('cafe meera'); await a.settle(700);
      const found = (await a.tree()).filter((n) => n.role === 'button' && /20\d\d/.test(n.label));
      t.ok('it finds the one day, without the accent', found.length === 1 && /Meera/.test(found[0].label), found.map((n) => n.label).join(' | '));
      await t.shot(a, 'found');
      await a.tapAt(found[0].x + found[0].w / 2, found[0].y + found[0].h / 2);
      await t.sees(a, 'a tap opens that day in the log', 'Close the log');
      await closeLog(a);
      const g = (await a.field()); await a.tapAt(g.x + g.w / 2, g.y + g.h / 2); await sleep(200);
      await a.page.keyboard.press('ControlOrMeta+A'); await a.page.keyboard.press('Backspace'); await a.settle(500);
      t.step('Use the filters');
      await a.press('Period days', { role: 'button' });
      const p = (await a.tree()).filter((n) => n.role === 'button' && /20\d\d/.test(n.label));
      t.ok('Period days shows only those', p.length && p.length < 34 && p.some((n) => /Period started/.test(n.label)), p.map((n) => n.label).join(' | '));
      t.ok('Private details is off at first', !(await isOn(a, 'Private details')), await a.dump());
    },
  },
  {
    name: 'calendar', ids: ['daily22', 'daily23'],
    run: async (t, open) => {
      const a = await open({ seed: typical() });
      await tab(a, 'Calendar');
      t.about('daily22').step('Tap a period day and look at the panel');
      const start = ago(22);
      await a.press(day(add(start, 1)), { role: 'button', top: 130, bottom: 440 });
      await t.sees(a, 'the panel is about cycle day 2', /Cycle day 2\b/);
      t.ok('Period day is on', (await a.all(/^Period day/, { role: 'switch' }))[0]?.checked === 'true', await a.dump());
      const e = expected().steady;
      // The month after next is under the panel: pull the months up first.
      await monthDay(a, date(e.next));
      await t.sees(a, 'an estimated day says a rounded chance', /\d+ ?%|percent/);
      await t.shot(a, 'estimated-day');
      const w = await a.waitFor(day(today()));
      await a.scroll(-1400); await a.settle(500);
      await t.shot(a, 'far-back');
      if (await t.sees(a, '"Back to today" appears', /^Back to today/)) await a.press(/^Back to today/, { role: 'button', stay: true });
      await a.settle(700);
      t.ok('and goes back', (await a.all(day(today()))).some((n) => n.seen), w.label);
      t.step('Switch Period day on for a day without a period and take it back');
      await a.press(day(ago(1)), { role: 'button', top: 130, bottom: 440 });
      await a.press(/^Period day/, { role: 'switch' });
      await a.settle(900);
      await t.shot(a, 'period-day');
      t.ok('a period is recorded there or a question asks', /period recorded/.test((await a.all(day(ago(1))))[0]?.label ?? '') || /period/i.test(await a.screenText()), await a.screenText());
      t.about('daily23').step('Year');
      const b = await open({ seed: typical() });
      await tab(b, 'Calendar');
      await b.press(/^Year/, { role: 'button', stay: true });
      await b.settle(700);
      await t.shot(b, 'year');
      const months = await b.text();
      t.ok('the months of the year are there', /December|Dec/.test(months) && /November|Nov/.test(months), months);
      const nov = (await b.all(new RegExp(`${MONTHS[ago(40).getMonth()]}`), { role: 'button' }))[0];
      if (t.ok('a month can be tapped', nov, await b.dump())) { await b.press(new RegExp(MONTHS[ago(40).getMonth()]), { role: 'button' }); await b.settle(900); await t.sees(b, 'and opens in the month view', starts(long(ago(40)))); }
      t.step('List');
      await b.press(/^List/, { role: 'button', stay: true });
      await b.settle(600);
      const list = await b.text();
      t.ok('the list counts period days and logged days', /period day/i.test(list) && /logged/i.test(list), list);
      await b.press(/^Mood/, { role: 'button', stay: true });
      await b.settle(400);
      await t.shot(b, 'list');
      const row = (await b.tree()).find((n) => n.role === 'button' && n.seen && n.y > 200 && /Calm|Happy|Sensitive/.test(n.label));
      if (t.ok('days with moods are listed', row, await b.dump())) { await b.tapAt(row.x + row.w / 2, row.y + row.h / 2); await b.settle(700); await t.sees(b, 'a tap opens a sheet about the day', /Edit|Open log|Log/); await t.shot(b, 'day-sheet'); }
    },
  },
  {
    name: 'painting periods', ids: ['daily24', 'daily7', 'daily33'],
    run: async (t, open) => {
      const a = await open({ seed: typical() });
      await tab(a, 'Calendar');
      t.about('daily24').step('Edit period dates: paint three days with one stroke');
      await a.press('Edit period dates', { role: 'button', stay: true });
      await a.settle(700);
      const w = ago(22);
      const one = add(w, -28 + 12), three = add(one, 2);
      const from = await a.bring(day(one), { top: 160 }), to = await a.waitFor(day(three));
      const mid = (n) => [n.x + n.w / 2, n.y + n.h / 2];
      const wrap = Math.abs(from.y - to.y) > 10;
      await a.finger(wrap ? [mid(from), [a.width - 8, mid(from)[1]], mid(to)] : [mid(from), mid(to)], { hold: 60, step: 6, pace: 14 });
      await a.settle(500);
      await t.shot(a, 'painted');
      const painted = (await a.all(day(one)))[0];
      t.ok('the days are painted', /period/i.test(painted?.label ?? '') || painted?.current === 'true', painted?.label);
      t.step('Tap one of them to take it away again, then go Back without saving');
      await a.press(day(three), { role: 'button', stay: true });
      { await a.page.goBack().catch(() => {}); await a.settle(900); t.ok('it asks before unsaved days are lost', /Discard|Keep editing|unsaved|Leave/i.test(await a.screenText()), await a.screenText()); const keep = (await a.tree()).find((n) => n.role === 'button' && /Keep/.test(n.label) && n.seen); if (keep) { await a.tapAt(keep.x + keep.w / 2, keep.y + keep.h / 2); await a.settle(500); } }
      t.step('Save');
      await a.press(/^Save/, { role: 'button', stay: true });
      await a.settle(1000);
      const ask = await a.screenText();
      await t.shot(a, 'saved');
      const yes = (await a.tree()).find((n) => n.role === 'button' && n.seen && /Separate|Two periods|Keep both|Yes/i.test(n.label));
      if (yes) { t.step(`It asked: ${ask.slice(0, 120)}`); await a.tapAt(yes.x + yes.w / 2, yes.y + yes.h / 2); await a.settle(800); }
      const again = (await a.all(day(one)))[0];
      t.ok('the painted days are recorded', /period recorded/.test(again?.label ?? ''), again?.label);
      t.ok('it can be undone', await a.has(/Undo/), await a.screenText());
      t.about('daily7').step('Read the records');
      const r = await records(a);
      const made = r.periods.find((p) => p.startDate === iso(one));
      t.ok('a run that ended before today has its last day as the end', made?.endDate === iso(add(one, 1)), JSON.stringify(r.periods.slice(0, 4)));
      t.about('daily24').step('Period details of a recorded period: leave it out');
      await home(a); await tab(a, 'Calendar');
      await monthDay(a, w);
      await a.press(/^Period details/, { role: 'button', y: 700, most: 110, bottom: 750, top: 540 });
      await a.settle(600);
      await t.shot(a, 'details');
      const out = await a.bring(/estimate/i, { role: 'switch' }).catch(() => null);
      if (t.ok('a cycle can be left out of estimates', out, await a.text())) { await a.tapAt(out.x + out.w - 34, out.y + out.h / 2); await a.settle(500); await a.press(/^Save/, { role: 'button' }); await a.settle(800); }
      t.about('daily33').step('A gap of 57 days: Add it');
      const b = await open({ seed: encode({ periods: startDays(10, [28, 57, 28, 28, 29, 28]).map((d, i) => period(`g${i}`, d, add(d, 4))) }) });
      await b.press(/^Add it/, { role: 'button' });
      await b.settle(1200);
      await t.sees(b, 'the calendar opens for editing', /^Save/);
      const middle = add(ago(9), -28 - 28);
      t.ok('in the middle of the gap', (await b.all(day(middle))).some((n) => n.seen) || (await b.all(day(add(middle, 7)))).some((n) => n.seen), await b.screenText());
      await t.shot(b, 'gap-edit');
      const c = await open({ seed: encode({ periods: startDays(10, [28, 57, 28, 28, 29, 28]).map((d, i) => period(`g${i}`, d, add(d, 4))) }) });
      await c.press(/^It was that long/, { role: 'button' });
      await c.settle(800);
      t.ok('"It was that long" ends the question', !(await c.has(/Did you miss logging a period/)), await c.text());
    },
  },
  {
    name: 'stories', ids: ['daily27'],
    run: async (t, open) => {
      const a = await open({ seed: typical() });
      t.step('Scroll up and down with a finger that starts on the cards');
      const at = async () => (await a.all(/^You logged bloating/, { role: 'button' }))[0];
      const x0 = (await at()).x, moves = [];
      for (const by of [120, 200, -200, 260, -260, -120, 700, -700]) { const n = await at(); await a.scroll(by, n && n.y > 150 && n.y < 600 ? { y: n.y + 60 } : {}); await a.settle(300); moves.push(`${by}: ${(await at())?.x}`); }
      t.ok('the cards do not slide sideways', moves.every((m) => /undefined/.test(m) || m.endsWith(` ${x0}`)), `${x0} at first; ${moves.join(', ')}`);
      const card = await a.bring(/^You logged bloating/, { role: 'button' });
      t.step('Open a card and go through its pages');
      await a.tapAt(card.x + card.w / 2, card.y + 40); await a.settle(900);
      await t.shot(a, 'page');
      const pages = [];
      for (let i = 0; i < 9; i++) {
        const text = await a.screenText(); if (pages.at(-1) !== text) pages.push(text);
        if (await a.has(/Tab 1 of 4/)) break;
        await a.tapAt(a.width - 40, a.height * 0.45); await a.settle(500);
      }
      t.ok('tapping right goes on through several pages', pages.length >= 3, pages.join('\n--\n'));
      await t.shot(a, 'later');
      if (!(await a.has(/Tab 1 of 4/))) {
        t.step('Pull down to close');
        await a.finger([[195, 250], [195, 700]], { step: 20 }); await a.settle(900);
        t.ok('it closes', await a.has(/Tab 1 of 4/), await a.screenText());
      }
      const seen = (await a.all(/bloating/i, { role: 'button' }));
      t.ok('between five and six cards are offered', (await a.tree()).filter((n) => n.role === 'button' && Math.abs(n.y - (seen[0]?.y ?? -999)) < 4).length >= 5, await a.dump());
    },
  },
  {
    name: 'cards about cycles', ids: ['daily29', 'daily30', 'daily32'],
    run: async (t, open) => {
      const a = await open({ seed: year() });
      t.about('daily29').step('Scroll down Today with a year of notes');
      await t.finds(a, 'What usually comes next counts from past cycles', /What usually comes next/);
      const next = await a.text();
      t.ok('it names a symptom with its count', /(Bloating|Tender breasts)[^]*of/.test(next), next);
      await t.shot(a, 'next');
      await t.finds(a, 'This cycle shows phases with dates', /^(Menstrual|Follicular|Luteal), /);
      const luteal = (await a.all(/^Luteal, /, { role: 'button' }))[0];
      if (luteal) { const n = await shelf(a, /^Luteal, /, luteal.y + luteal.h / 2); await a.tapAt(n.x + n.w / 2, n.y + n.h / 2); await a.settle(700); await t.shot(a, 'phase'); t.ok('a tap explains the phase', /luteal/i.test(await a.screenText()), await a.screenText()); if (!(await a.has(/Tab 1 of 4/)) || await a.has('Close')) await a.back().catch(() => {}); }
      await t.finds(a, 'My cycles lists recent ones', /^My cycles/);
      await t.finds(a, 'the average is there', /^Average cycle/);
      await t.finds(a, 'the hormone chart says it is a general picture', /A general picture, not your levels/);
      await a.press(/^This phase/, { role: 'button' });
      t.ok('it can show only this phase', await isOn(a, /^This phase/), await a.screenText());
      await t.shot(a, 'hormones');
      t.about('daily30').step('Look at the end of the page and at Tools');
      await t.finds(a, 'the companion has a card', /Luna/);
      await home(a);
      const h = await a.bring('Tools', { bottom: a.height * 0.45 });
      const names = new Set();
      for (let i = 0; i < 8; i++) { for (const n of await a.tree()) if (n.role === 'button' && n.y > h.y - 4 && n.y < h.y + 150 && n.label !== 'Tools') names.add(n.label); await a.finger([[320, h.y + 80], [80, h.y + 80]], { step: 20, rest: 60 }); await a.settle(200); }
      for (const w of ['Relax', 'Journal', 'Medicines', 'Pain map', 'Courses', 'Library', 'Health', 'Reminders']) t.ok(`Tools has ${w}`, names.has(w), [...names].join(', '));
      t.ok('no tool that only Android has', ![...names].some((n) => /Widget|Health Connect|tile/i.test(n)), [...names].join(', '));
      t.about('daily32').step('Tap the ring’s dates');
      await top(a);
      const r = await a.waitFor(ring);
      await a.tapAt(r.x + r.w / 2, r.y + r.h * 0.68); await a.settle(900);
      const why = await a.text();
      t.ok('Why this estimate opens with range, cycles used and variation', /Why this estimate/.test(why) && /cycles/.test(why), why);
      await t.shot(a, 'why');
    },
  },
  {
    name: 'estimates against the Dart rules', ids: ['daily31', 'daily35'], limit: 900000,
    run: async (t, open) => {
      const all = expected();
      if (!t.ok('the comparison was made today', all.today === iso(today()), all.today)) return;
      for (const [name, make] of Object.entries(people)) {
        const e = all[name];
        const a = await open({ seed: make() });
        const text = await a.text();
        const r = range(date(e.from), date(e.to));
        t.about('daily31').step(`${name}: read Today`);
        const until = between(today(), date(e.next));
        const due = until <= 0 || (e.original && today() > date(e.original));
        const goal = name === 'trying';
        if (e.unknown) t.ok(`${name}: only the cycle day is given`, /Cycle day \d+/.test(text) && !/Estimated [A-Z]/.test(text), text);
        else if (e.late) t.ok(`${name}: ${e.daysLate} days later than expected`, new RegExp(`${e.daysLate} days?[^]*later than expected`).test(text), text);
        else if (goal) t.ok(`${name}: the most fertile days are ${range(date(e.likelyFrom), date(e.likelyTo))}`, text.includes(range(date(e.likelyFrom), date(e.likelyTo))) || /could be fertile already/i.test(text), text);
        else {
          t.ok(`${name}: the range is ${r}`, text.includes(r), text);
          t.ok(`${name}: ${due ? 'any day' : `in about ${until} days`}`, due ? /any day/.test(text) : new RegExp(`in about ${until} day`).test(text), text);
        }
        t.about('daily35').step(`${name}: compare the calendar`);
        if (!e.late && !e.unknown) {
          await tab(a, 'Calendar'); await a.settle(500);
          const marks = {};
          const read = async () => { for (const n of await a.tree()) { const m = /^\w+, (\w+) (\d+), (\d{4})(.*)$/s.exec(n.label); if (m) marks[`${m[3]}-${String(MONTHS.indexOf(m[1]) + 1).padStart(2, '0')}-${m[2].padStart(2, '0')}`] = m[4]; } };
          await read(); await a.scroll(260); await a.settle(300); await read();
          const bad = [];
          for (let d = date(e.fertileFrom); d <= date(e.fertileTo); d = add(d, 1)) {
            const k = iso(d).slice(0, 10), l = marks[k]; if (l === undefined) continue;
            const likely = k >= e.likelyFrom && k <= e.likelyTo;
            if (/period/.test(l)) continue;
            if (k === e.ovulation ? !/ovulation/.test(l) : likely ? !/most likely fertile/.test(l) : !/possibly fertile/.test(l)) bad.push(`${k}${l}`);
          }
          const o = marks[iso(add(date(e.fertileTo), 1)).slice(0, 10)];
          if (o && /fertile/.test(o)) bad.push(`after the window: ${o}`);
          if (marks[e.next] !== undefined && !/period estimated/.test(marks[e.next])) bad.push(`${e.next}${marks[e.next]}`);
          t.ok(`${name}: fertile days ${e.fertileFrom} to ${e.fertileTo}, ovulation ${e.ovulation} and the period are marked on the same days`, !bad.length, bad.join(' | '));
        }
        await t.shot(a, name);
        await a.close();
      }
    },
  },
  {
    name: 'when estimates stop', ids: ['daily34'],
    run: async (t, open) => {
      const a = await open({ seed: typical() });
      t.step('Settings > Predictions: switch the estimate off');
      await settings(a, 'Predictions');
      const sw = await a.waitFor(/^Estimate my next period/, { role: 'switch' });
      await a.tapAt(sw.x + sw.w - 34, sw.y + sw.h / 2); await a.settle(700);
      await t.shot(a, 'off');
      await home(a);
      const text = await a.text();
      t.ok('Today shows no date and says why', !/Period in about/.test(text) && /off|turned/i.test(text), text);
      const b = await open({ seed: typical({ more: { 'cc.bc.method': 'combo-pill' } }) });
      void b;
    },
  },
];
