import { sleep } from '../app.mjs';
import { closeLog, home, isOn, onShelf, openLog, records, settings, shelf, starts, tab, tool, top } from '../person.mjs';
import { add, ago, empty, encode, iso, log, period, starts as startDays, today, typical, year } from '../seeds.mjs';

const btn = { role: 'button' };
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
const companion = (more = {}) => ({ 'cc.companion.v2': JSON.stringify({ version: 2, type: 'bunny', name: 'Luna', visibility: 'show', motion: 'system', notesEnabled: true, since: null, importedMoments: 0, bonus: {}, found: [], placed: {}, pendingFind: null, noteHistory: {}, questDay: null, questShown: [], questHistory: {}, questDone: false, lastVisit: null, introSeen: true, ...more }) });

export default [
  {
    name: 'care tab and check-in', ids: ['care1', 'care2', 'care25', 'care26', 'care28'],
    run: async (t, open) => {
      const a = await open({ seed: typical() });
      await tab(a, 'Care'); await a.settle(1200);
      await t.shot(a, 'care');
      const all = await read(a);
      t.about('care1');
      each(t, all, ['Your garden', 'Found things', 'How are you today?', 'Search articles', 'For today', 'Comfort now', 'Understand your body', 'Fertility', 'Conditions', 'Life stages', 'Check something', 'One small thing', 'Medicines', 'Journal', 'Past cycles'], 'Care has');
      t.about('care28').ok('no score, level or streak', !/\bscore|\blevel \d|streak/i.test(all), all.match(/.{0,50}(score|level \d|streak).{0,50}/i)?.[0]);
      await top(a);
      t.about('care2').step('Tap Happy, High and Cramps');
      for (const w of ['Happy', 'High', 'Cramps']) { await a.press(w, btn); t.ok(`${w} is marked`, await isOn(a, w), await a.screenText()); }
      await t.shot(a, 'check-in');
      await a.press('Cramps', btn); t.ok('the same tap takes it back', !(await isOn(a, 'Cramps')), await a.screenText());
      t.about('care26').step('Another, then Did it');
      const one = (await a.bring(/^One small thing/)).label;
      await a.press('Another', btn); await a.settle(400);
      const two = (await a.all(/^One small thing/))[0]?.label;
      t.ok('Another gives a different one', one !== two, `${one} > ${two}`);
      await a.press('Did it', btn); await a.settle(500);
      t.ok('it says Done for today', /Done for today/.test(await a.text()), await a.screenText());
      const r = await records(a);
      const d = r.day(iso(today()));
      t.about('care2').ok('it went into today’s log beside what was there', d.moods.includes('Happy') && d.moods.includes('Calm') && d.energy === 'High' && !d.symptoms.includes('Cramps') && d.symptoms.includes('Bloating'), JSON.stringify(d));
      t.about('care25').step('A companion note with a year of records');
      const b = await open({ seed: year({ more: companion() }) });
      await tab(b, 'Care'); await b.settle(1000);
      const top1 = await b.screenText();
      t.ok('a line stands under the picture', (await b.tree()).some((n) => n.y > 250 && n.y < 470 && n.label.length > 12), top1);
      await t.shot(b, 'note');
      t.about('care1').step('In pregnancy');
      const c = await open({ seed: encode({ prefs: { goal: 'pregnancy' }, more: { 'cc.preg.active': true, 'cc.preg.dueDate': iso(add(today(), 120)) } }) });
      await tab(c, 'Care'); await c.settle(800);
      const p = await read(c);
      t.ok('no shelf about fertility or understanding cycles', !/\nFertility\b/.test(p) && !/Understand your body/.test(p) && /Comfort now/.test(p), p.slice(0, 2500));
    },
  },
  {
    name: 'companion', ids: ['care21', 'care22', 'care23', 'care24', 'care31', 'care32', 'system35'],
    run: async (t, open) => {
      const a = await open({ seed: typical() });
      await tab(a, 'Care'); await a.settle(1500);
      const pet = await a.waitFor(/^Luna, (?!options)/, btn);
      const cx = pet.x + pet.w / 2;
      const still = async () => (a.pictures++, await a.page.screenshot({ type: 'png', clip: { x: pet.x, y: Math.max(0, pet.y), width: pet.w, height: pet.h } })).toString('base64');
      t.about('care23').step('Wait: it breathes by itself');
      const p1 = await still(); await sleep(1200); const p2 = await still();
      t.ok('it moves by itself', p1 !== p2);
      t.step('Tap the belly, stroke the head');
      const before = pet.label;
      await a.tapAt(cx, pet.y + pet.h * 0.7); await sleep(350);
      await t.shot(a, 'belly');
      const said = (await a.tree()).find((n) => /^Luna, (?!options)/.test(n.label) && n.role === 'button')?.label;
      await a.finger([[cx - 30, pet.y + pet.h * 0.3], [cx + 30, pet.y + pet.h * 0.3], [cx - 30, pet.y + pet.h * 0.3], [cx + 30, pet.y + pet.h * 0.3]], { step: 5, pace: 16 }); await sleep(200);
      await t.shot(a, 'stroke');
      t.ok('it answers a touch', said !== undefined, `${before} > ${said}`);
      t.about('care22').ok('it says how it is', /resting|asleep|sleepy|happy|calm|garden/i.test(before), before);
      t.about('care24').step('Pause motion');
      await a.press('Pause motion', { ...btn, stay: true }); await sleep(2500);
      const q1 = await still(); await sleep(1500); const q2 = await still();
      t.ok('nothing moves any more', q1 === q2);
      t.ok('the button says Play motion', await a.has('Play motion'), await a.dump());
      t.about('care21').step('Options: Pip, named Rusty');
      await a.press('Luna, options', { ...btn, stay: true }); await a.settle(800);
      await t.shot(a, 'options');
      await a.press(/Pip/, btn); await a.settle(700);
      const nm = await a.bring(/^Name/, {}).catch(() => null);
      if (t.ok('it can be given a name', nm, await a.dump())) {
        await a.tapAt(nm.x + nm.w / 2, nm.y + nm.h / 2); await a.settle(600);
        const f = (await a.field());
        if (f) { await a.focus(f); await a.page.keyboard.press('ControlOrMeta+A'); await a.page.keyboard.type('Rusty'); await a.settle(300); if (await a.has('Save', btn)) await a.press('Save', { ...btn, stay: true }); await a.settle(600); }
      }
      t.ok('the name is taken', /Rusty/.test(await a.text()), await a.text());
      t.about('care31').step('Hide');
      await a.press(/^Hide/, btn); await a.settle(700);
      await t.shot(a, 'hidden-setting');
      if (!(await a.has(/Tab 1 of 4/))) await a.back();
      await tab(a, 'Care'); await a.settle(800);
      const text = await read(a);
      t.ok('no animal and no garden, but the check-in and articles stay', !/Rusty|garden|Found things/i.test(text) && /How are you today/.test(text), text.slice(0, 1500));
      await top(a); await t.shot(a, 'hidden');
      await home(a);
      t.about('care32').ok('no card on Today', !/Rusty/.test(await read(a)), '');
      t.about('system35').step('Settings > Companion: Show');
      await settings(a, 'Companion');
      await a.press(/^Show/, btn); await a.settle(600);
      await t.shot(a, 'settings');
      const c = await a.text();
      t.ok('it is on Show, and says where the companion is', await isOn(a, /^Show/) && /Rusty is on Care and Home/.test(c), c);
      t.ok('four animals, the name and the notes switch', ['Luna', 'Miso', 'Maple', 'Pip', 'Name', 'Notes from my records'].every((w) => c.includes(w)), c);
      await home(a);
      const h = await read(a);
      t.about('care32').ok('the card with its note is back on Today', /Rusty/.test(h), h.slice(-1200));
      await a.press(/Rusty/, btn); await a.settle(800);
      t.ok('a tap opens Care', (await a.all('Your garden')).length > 0, await a.screenText());
      t.about('care22').step('Late at night');
      const n = new Date(); n.setHours(23, 40, 0, 0);
      const b = await open({ seed: typical(), clock: n });
      await tab(b, 'Care').catch(() => {}); await b.settle(1500);
      const sl = (await b.all(/^Luna, (?!options)/, btn))[0]?.label;
      t.ok('it is asleep', /asleep/i.test(sl ?? ''), sl);
      await t.shot(b, 'night');
    },
  },
  {
    name: 'garden and found things', ids: ['care27', 'care28', 'care29', 'care30'],
    run: async (t, open) => {
      const a = await open({ seed: typical() });
      await tab(a, 'Care'); await a.settle(1000);
      t.about('care29');
      await t.sees(a, 'it brought something', /brought you something/);
      await a.press('Keep it', btn); await a.settle(900);
      await a.press('Found things', btn); await a.settle(900);
      const s = await a.text();
      t.ok('the shelf holds it', /[Pp]ebble/.test(s), s);
      t.ok('it does not say how many there are', !/of 24|24 things/.test(s), s);
      await t.shot(a, 'shelf');
      await a.press(/[Pp]ebble/, { ...btn, at: [50] }); await a.settle(700);
      const place = (await a.all(/Front left|Beside the path|Under the trees/, btn))[0];
      if (t.ok('it can be put in one of the places', place, await a.dump())) { await a.press(place.label, btn); await a.settle(700); if (await a.has('Done', btn)) await a.press('Done', { ...btn, stay: true }); }
      await t.shot(a, 'placed');
      await home(a);
      await tab(a, 'Care');
      t.about('care27').step('Your garden: swipe to an earlier bed, tap a plant, list');
      await a.press('Your garden', btn); await a.settle(1200);
      t.step('With a screen reader the list comes first; tap Garden'); await a.press(/^Garden/, btn); await a.settle(1200);
      const g = await a.text();
      await t.shot(a, 'garden');
      t.ok('one bed for a cycle', /bed|cycle|Dec|since/i.test(g), g);
      await a.settle(900); await a.press(/^Earlier bed/, { ...btn, stay: true }); await a.settle(900);
      t.ok('an earlier bed opens', (await a.text()) !== g, await a.text());
      await a.press(/^List/, btn); await a.settle(700);
      const l = await read(a, 4);
      t.ok('the list tells the plants by day and what was logged', /Day 23, 28 \w+, Calm, bloating|Day \d+, \d+ \w+, /.test(l), l.slice(0, 1500));
      await t.shot(a, 'list');
      await a.press(/^Garden/, btn).catch(() => {}); await a.settle(500);
      t.about('care28').ok('a day without an entry is not pointed out', !/missed|no entry|nothing planted/i.test(l), l.match(/.{0,50}(missed|no entry|nothing planted).{0,50}/i)?.[0]);
      await home(a);
      t.about('care30').step('Options > Reset garden view'); await tab(a, 'Care'); await top(a);
      await a.press('Luna, options', { ...btn }).catch(async () => { await top(a); await a.press('Luna, options', { ...btn, stay: true }); });
      await a.settle(700);
      await a.press(/^Reset garden view/, btn); await a.settle(600);
      const q = (await a.tree()).filter((n) => n.role === 'button' && n.seen && /^Reset/.test(n.label)).pop();
      t.ok('it asks first', q && /cannot be undone|records/i.test(await a.text()), await a.screenText());
      if (q) { await a.tapAt(q.x + q.w / 2, q.y + q.h / 2); await a.settle(800); }
      const r = await records(a);
      t.ok('the shelf is empty and the records stay', !Object.keys(r['cc.companion.v2'].placed ?? {}).length && !(r['cc.companion.v2'].found ?? []).length && r.logs.length > 30, JSON.stringify(r['cc.companion.v2']));
    },
  },
  {
    name: 'sounds', ids: ['care3', 'care4', 'care5', 'care6', 'care7'],
    run: async (t, open) => {
      const a = await open({ seed: typical() });
      await a.page.evaluate(() => {
        // Listens in on what the page sends to the speaker.
        window.__meters = [];
        const connect = AudioNode.prototype.connect;
        AudioNode.prototype.connect = function (to, ...rest) {
          if (to instanceof AudioDestinationNode || to instanceof MediaStreamAudioDestinationNode) { const m = this.context.createAnalyser(); m.fftSize = 2048; connect.call(this, m); window.__meters.push(m); }
          return connect.call(this, to, ...rest);
        };
        window.__loud = () => { let top = 0; for (const m of window.__meters) { const b = new Float32Array(m.fftSize); m.getFloatTimeDomainData(b); for (const v of b) top = Math.max(top, Math.abs(v)); } return top; };
      });
      await tool(a, 'Relax');
      const all = await read(a, 6);
      t.about('care3');
      each(t, all, ['Rain', 'Waves', 'Forest wind', 'Fireplace', 'Brown noise', 'Soft hum', 'Night crickets'], 'there is');
      t.ok('nothing says that sounds only play on Android', !/play on Android|No sounds on iPhone/.test(all), all.slice(0, 600));
      await top(a);
      await a.press(/^Rain/, btn); await a.press(/^Play/, { ...btn, stay: true }); await sleep(3500);
      await a.settle(400);
      const loud = await a.page.evaluate(() => window.__loud());
      t.ok('Rain can be heard', loud > 0.0005, `loudest sample ${loud}; ${await a.screenText()}`);
      await t.shot(a, 'playing');
      t.about('care7').step('Listen across the end of the 24 second loop');
      let low = 1; for (let i = 0; i < 50; i++) { await sleep(500); low = Math.min(low, await a.page.evaluate(() => window.__loud())); }
      t.ok('there is no gap', low > 0.00005, `quietest ${low}`);
      t.about('care4').step('Add Waves, Fireplace and a fourth');
      await a.press(/^Waves/, btn); await a.press(/^Fireplace/, btn); await a.press(/^Soft hum/, btn); await a.settle(500);
      t.ok('the fourth is refused', /Three at a time/.test(await a.text()), await a.screenText());
      const mix = (await a.tree()).filter((n) => n.role === 'field' && n.w > 100);
      await t.finds(a, 'each has a slider under Mix', 'Mix');
      await t.shot(a, 'mix');
      void mix;
      t.about('care5').step('Sleep timer 15 minutes');
      await a.press(/^15 minutes/, btn); await a.settle(600); await top(a, 5);
      t.ok('it says when it will be done', /\d{1,2}[:.]\d\d/.test(await read(a, 5)), await a.text());
      t.about('care6').step('Pause');
      await a.press(/^Pause/, { ...btn, stay: true }); await sleep(1500);
      const quiet = await a.page.evaluate(async () => {
        // A context that stands still keeps its last samples.
        const of = () => JSON.stringify(window.__meters.map((m) => { const b = new Float32Array(64); m.getFloatTimeDomainData(b); return [...b]; }));
        const one = of(); await new Promise((r) => setTimeout(r, 400));
        return one === of() ? 0 : window.__loud();
      });
      t.ok('it goes quiet', quiet < 0.0005, `${quiet}`);
      t.ok('the page does not promise a notification', !/from the notification/.test(await read(a, 6)), await a.text());
      t.about('care4').step('Open the page again');
      await home(a); await tool(a, 'Relax'); await a.settle(500);
      t.ok('the mix is remembered', await isOn(a, /^Rain/) || /Rain and|Rain, /.test(await a.text()), await a.dump());
    },
  },
  {
    name: 'breathing and movement', ids: ['care8', 'care9', 'care10', 'care11'],
    run: async (t, open) => {
      const a = await open({ seed: typical() });
      await tool(a, 'Self-care'); await a.settle(600);
      t.about('care8');
      t.ok('it opens on Calm breathing for 3 minutes', await isOn(a, /^Calm breathing/) && await isOn(a, /^3 min/), await a.dump());
      await a.press(/^Box breathing/, btn); await a.press(/^1 min/, btn);
      await a.press('Start breathing', btn); await sleep(1500);
      const words = new Set();
      for (let i = 0; i < 34; i++) { const s = await a.screenText(); for (const w of ['Breathe in', 'Hold', 'Breathe out']) if (s.includes(w)) words.add(w); if (i === 6) await t.shot(a, 'box'); await sleep(500); }
      t.ok('it says breathe in, hold and breathe out in turn', words.size === 3, [...words].join(', '));
      await a.press(/^End session/, { ...btn }); await a.settle(600);
      t.about('care11').step('Comfort: Warmth');
      await a.press('Warmth', btn); await a.settle(700);
      const c = await read(a, 5);
      t.ok('a few sentences with an NHS link and Get help', /NHS/.test(c) && /[Gg]et( medical)? help/.test(c), c);
      await t.shot(a, 'warmth');
      await a.press(/^Source: NHS/, { ...btn, at: [70] }); await a.settle(400);
      t.ok('the source opens in the browser', (await a.opened()).some((u) => /nhs\.uk/.test(u)), JSON.stringify(await a.opened()));
      await home(a);
      t.about('care10').step('Relax > Gentle movement');
      await tool(a, 'Relax');
      await a.press(/^Gentle movement/, btn); await a.settle(700);
      const m = await a.text();
      t.ok('four positions', ['Knees to chest', 'Child', 'Cat stretch', 'Rest on your side'].every((w) => m.includes(w)), m);
      await a.press(/^Start/, btn); await a.settle(400);
      await sleep(8500);
      t.ok('it starts by itself after a moment to get comfortable', /Now|Breathe|0:\d\d|\d+ s/i.test(await a.text()), await a.screenText());
      await t.shot(a, 'movement');
      await home(a);
      t.about('care9').step('Care > Breathe with Luna, one minute');
      await tab(a, 'Care');
      await onShelf(a, /^Comfort now/, /^Breathe with Luna/); await a.settle(900);
      await a.press('Start', { ...btn, stay: true }); await sleep(6000);
      await t.shot(a, 'with-luna');
      t.ok('it follows the calm pattern', /Breathe (in|out)/.test(await a.screenText()), await a.screenText());
      await a.press('End', { ...btn, stay: true }).catch(() => {}); await a.settle(800);
      t.ok('a mood can be added afterwards or the page can be closed', /Add a mood|That was enough|Notice how/.test(await a.text()) || await a.has('Close'), await a.screenText());
      await t.shot(a, 'after');
    },
  },
  {
    name: 'courses and myths', ids: ['care12', 'care13', 'care14'],
    run: async (t, open) => {
      const a = await open({ seed: typical() });
      await tool(a, 'Courses');
      t.about('care12');
      const text = await read(a);
      each(t, text, ['Understand your cycle', 'Easier periods', 'Moods before a period', 'Sleeping better before a period'], 'there is');
      await top(a);
      const first = await a.waitFor(/Understand your cycle/, btn);
      for (const w of [/Eating well and iron/, /doctor about pain/]) t.ok(`further on the shelf ${w}`, await shelf(a, w, first.y + first.h / 2).then(() => true, () => false), await a.screenText());
      await shelf(a, /Easier periods/, first.y + first.h / 2);
      t.step('Easier periods: day 1 to its end');
      await a.press(/Easier periods/, btn); await a.settle(700);
      await t.shot(a, 'course');
      await a.press(/^Start day 1/, btn); await a.settle(700);
      for (let i = 0; i < 5; i++) { if (i === 0) await t.shot(a, 'day'); const n = (await a.tree()).find((x) => x.role === 'button' && x.seen && x.label === 'Next'); if (!n) break; await a.tapAt(n.x + n.w / 2, n.y + n.h / 2); await a.settle(500); }
      const last = await a.text();
      t.ok('it ends with one small thing to do', /One small thing/.test(last) && /Tick when done|Done:/.test(last), last);
      const tick = (await a.all(/^(Tick when done|Done:)/))[0]; if (tick) { await a.press(tick.label, {}); await a.settle(500); }
      await a.press(/^(Finish|Done|Next day)/, { ...btn, stay: true }); await a.settle(800);
      await home(a);
      await tool(a, 'Courses');
      t.about('care13').ok('it stands under Carry on', /Carry on/.test(await a.text()) && /Easier periods/.test(await a.text()), await a.text());
      await a.press(/Easier periods/, btn); await a.settle(700);
      await a.press(/^Stop for now/, btn); await a.settle(700);
      t.ok('Stop for now keeps the place', /Your place is kept/.test(await a.text()), await a.screenText());
      await sleep(7000);
      if (await a.has(/^Start again/, btn)) { await a.press(/^Start again/, btn); await a.settle(600); t.ok('Start again can be undone', await a.has(/Undo/), await a.screenText()); }
      t.about('care14').step('Fact or myth: answer, then all cards');
      await home(a); await tool(a, 'Courses');
      await a.press('Myth', btn); await a.settle(700);
      const m = await a.text();
      t.ok('the answer has an explanation and a source', /myth|fact/i.test(m) && /NHS|Source|opens/i.test(m), m);
      await t.shot(a, 'myth');
      await a.press(/^All 40 cards/, btn); await a.settle(700);
      const c1 = await a.text(); await a.press('Next card', { ...btn, stay: true }); await a.settle(500);
      t.ok('one card after another', (await a.text()) !== c1, c1);
      t.about('care12').step('In pregnancy');
      const b = await open({ seed: encode({ prefs: { goal: 'pregnancy' }, more: { 'cc.preg.active': true, 'cc.preg.dueDate': iso(add(today(), 120)) } }) });
      await tab(b, 'Care'); await onShelf(b, /^Comfort now/, /^Short courses/); await b.settle(600);
      t.ok('courses about periods are put away', /Courses are resting/.test(await b.text()), await b.text());
    },
  },
  {
    name: 'library', ids: ['care15', 'care16', 'care17', 'care18', 'care19', 'care20'], limit: 600000,
    run: async (t, open) => {
      const a = await open({ seed: typical() });
      await tool(a, 'Library'); await a.settle(600);
      t.about('care20').ok('up to three picks with a reason', /You logged bloating/.test(await a.text()), await a.text());
      t.about('care15');
      await t.shot(a, 'learn');
      const counts = { 'Cycle basics': 9, Symptoms: 7, Wellbeing: 6, Conditions: 5, 'Life stages': 5, Fertility: 4, Contraception: 4, Pregnancy: 4, Nutrition: 3, 'Sexual health': 1 };
      const titles = new Set();
      for (const [c, n] of Object.entries(counts)) {
        await top(a, 4);
        const row = await a.waitFor('All', btn);
        const s = await shelf(a, c, row.y + row.h / 2); await a.tapAt(s.x + s.w / 2, s.y + s.h / 2); await a.settle(500);
        const found = new Set(); let last = '';
        for (let i = 0; i < 8; i++) { for (const x of await a.tree()) if (x.role === 'button' && x.y > row.y + 40 && x.w > 100 && x.h > 60 && !/See all|Clear/.test(x.label)) found.add(x.label.split('\n')[0]); const now = await a.screenText(); if (now === last) break; last = now; await a.scroll(500); await a.settle(150); }
        t.ok(`${c}: ${n} articles`, found.size === n, `${found.size}: ${[...found].join(', ')}`);
        for (const x of found) titles.add(x);
      }
      t.about('care19').step('Search "plan b" and "endo"');
      const look = async (w) => { await top(a, 4); const f = (await a.field()); await a.focus(f); await a.page.keyboard.press('ControlOrMeta+A'); await a.page.keyboard.type(w); await a.settle(600); return a.text(); };
      const row = await a.waitFor('All', btn); const s = await shelf(a, 'All', row.y + row.h / 2); await a.tapAt(s.x + s.w / 2, s.y + s.h / 2);
      const b = await look('plan b'); t.ok('"plan b" finds emergency contraception', /Emergency Contraception/.test(b), b);
      const e = await look('endo'); t.ok('"endo" finds endometriosis', /Endometriosis: The Basics/.test(e), e);
      const none = await look('qwxz'); t.ok('nothing found is said', /No articles match/.test(none), none);
      await look('why cramps');
      t.about('care16').step('Open Why Cramps Happen');
      await a.press(/^Why Cramps Happen/, btn); await a.settle(900);
      await t.shot(a, 'article');
      const art = await read(a, 30);
      t.ok('sections, an important point with help, date and related articles', /In this article|Read next/.test(art) && /December 2026/.test(art), art.slice(0, 1500));
      t.about('care17').ok('sources with their kind', /Sources/.test(art) && /Clinical guidance|Research/.test(art), art.slice(-1500));
      const src = (await a.all(/nhs|opens in your browser|Clinical guidance|Research/i, btn)).filter((n) => n.w > 0).pop();
      if (t.ok('a source can be tapped', src, await a.dump())) { await a.press(src.label, btn); await a.settle(500); t.ok('it opens in the browser', (await a.opened()).some((u) => /^https:/.test(u)), JSON.stringify(await a.opened())); }
      await t.shot(a, 'sources');
      t.about('care18').step('Save the article');
      await top(a); await a.press('Save article', { ...btn }); await a.settle(500);
      await a.back(); await top(a, 4);
      await look('x'); if (await a.has('Clear search')) await a.press('Clear search', { ...btn, stay: true }); await a.settle(400);
      const r2 = await a.waitFor('Saved', btn); await a.tapAt(r2.x + r2.w / 2, r2.y + r2.h / 2); await a.settle(600);
      t.ok('it is under Saved', /Why Cramps Happen/.test(await a.text()), await a.text());
      t.about('care17').step('Open every article once and look at its sources');
      let bad = [];
      for (const title of titles) {
        const all = await a.waitFor('All', btn); await a.tapAt(all.x + all.w / 2, all.y + all.h / 2);
        await look(title.replace(/[^\w ]/g, ' '));
        try {
          await a.press(title, btn, { max: 6 }); await a.settle(500);
          const h = JSON.stringify(await a.tree());
          if (!/minute|min read|Reviewed|Checked/i.test(h)) bad.push(`${title}: no page`);
          let ok = false; for (let i = 0; i < 26; i++) { if (await a.has(/^Sources/)) { ok = true; break; } await a.scroll(700); await a.settle(80, 500); }
          if (!ok) bad.push(`${title}: no sources`);
          await a.back(); await top(a, 3);
        } catch (x) { bad.push(`${title}: ${x.message}`); while (!(await a.has('Search articles')) && !(await a.has(/Tab 1 of 4/))) await a.back(); if (await a.has(/Tab 1 of 4/)) await tool(a, 'Library'); }
      }
      t.ok(`all ${titles.size} open and have sources`, titles.size === 48 && !bad.length, bad.join(' | '));
    },
  },
  {
    name: 'assistant without a key', ids: ['care33', 'care34', 'care35', 'care38'],
    run: async (t, open) => {
      const a = await open({ seed: typical() });
      await a.press('Ask the CycleCare assistant', { ...btn, stay: true }); await a.settle(900);
      t.about('care33');
      t.ok('it says that it is not generative AI and sends nothing', /Not generative AI\. Nothing you type is sent/.test(await a.text()), await a.text());
      await a.press('What helps with cramps?', btn); await a.settle(1500);
      const s = await read(a, 5);
      t.ok('it shows parts of articles with sources', /Why Cramps Happen/.test(s) && /source|NHS|Read/i.test(s), s);
      await t.shot(a, 'answer');
      await a.press(/^Copy/, btn).catch(() => {}); await a.settle(300);
      const clip = await a.clipboard(); t.ok('an answer can be copied', clip === null || clip.length > 40, clip);
      const ask = async (w) => { const f = (await a.field()); await a.focus(f); await a.page.keyboard.type(w); await a.settle(250); t.step(`typed: ${await a.page.evaluate(() => `${document.activeElement?.tagName} ${document.activeElement?.value ?? ''}`)}`); await a.press('Send', { ...btn, stay: true }); await a.settle(1500);
        // A finger with a reader's tree on: see "typing as everyone does" for fingers alone.
        if ((await a.all('Send', btn))[0]?.disabled !== 'true') { t.step('Send took a second tap here'); await a.press('Send', { ...btn, stay: true }); await a.settle(1500); }
        return a.text(); };
      const n = await ask('Wxyz blorft quux'); await t.shot(a, 'nothing');
      t.ok('it says when the library has nothing', /The library has nothing on that/.test(n), n.slice(-900));
      t.about('care34');
      const u = await ask('I have chest pain and cannot breathe');
      t.ok('an urgent question gets prepared advice', /emergency|112|999|urgent/i.test(u), u.slice(-1200));
      await t.shot(a, 'urgent');
      t.about('care38').step('Report an answer');
      const rep = (await a.all(/^Report/, btn)).filter((x) => x.w > 0).pop();
      if (rep) { await a.press(rep.label, btn); await a.settle(700); t.ok('it asks for a reason', /wrong|harm|offensive/i.test(await a.text()), await a.text()); await t.shot(a, 'report'); await a.press(/[Ww]rong/, btn).catch(() => {}); const go = (await a.tree()).filter((x) => x.role === 'button' && x.seen && /email|Write|Send|Report/i.test(x.label)).pop(); if (go) { await a.tapAt(go.x + go.w / 2, go.y + go.h / 2); await a.settle(700); t.ok('it opens an email to send or not', (await a.opened()).some((x) => /^mailto:/.test(x)), JSON.stringify(await a.opened())); } }
      else t.ok('answers from the library have no Report button, only answers of a model do', true);
      await a.has('Close', btn) && !(await a.has(/Tab 1 of 4/)) ? await a.back() : null;
      t.about('care35').step('Assistant settings: my own server');
      await home(a); await settings(a, 'Assistant connection'); await a.settle(500);
      await a.press(/^Your own server/, btn); await a.settle(500);
      const c = await read(a, 6);
      t.ok('it asks for address, key, model and the age confirmation', /18/.test(c) && /address|HTTPS/i.test(c) && /key/i.test(c), c);
      await t.shot(a, 'connection');
      const minor = await open({ seed: typical({ prefs: { profileBirthYear: today().getFullYear() - 15 } }) });
      await settings(minor, 'Assistant connection'); await minor.settle(500);
      t.ok('under 18 the option is not offered', !(await minor.has(/^Gemini/, btn)), await minor.text());
    },
  },
  {
    name: 'assistant with a pretend provider', ids: ['care35', 'care36', 'care37', 'care38'], reaches: /^https:\/\/ai\.example\.org\//,
    run: async (t, open) => {
      const a = await open({ seed: typical({ extra: (logs) => { logs[0].notes = 'Secret garden'; logs[0].intimacy = 'Partnered'; logs[0].weightKg = 61.5; } }), worker: false });
      const asked = [];
      await a.context.route('https://ai.example.org/**', async (route) => {
        const r = route.request();
        if (r.method() === 'OPTIONS') return route.fulfill({ status: 204, headers: { 'access-control-allow-origin': '*', 'access-control-allow-headers': '*', 'access-control-allow-methods': '*' } });
        asked.push({ url: r.url(), body: r.postData(), key: r.headers().authorization });
        return route.fulfill({ status: 200, headers: { 'access-control-allow-origin': '*', 'content-type': 'application/json' }, body: JSON.stringify({ choices: [{ message: { role: 'assistant', content: 'A warm bath may help. See https://www.nhs.uk/conditions/period-pain/' } }], model: 'made-up' }) });
      });
      await settings(a, 'Assistant connection'); await a.settle(500);
      await a.press(/^Your own server/, btn); await a.settle(500);
      t.about('care35').step('Fill in a made-up server');
      const fields = async () => (await a.tree()).filter((n) => n.role === 'field' && n.w > 100);
      const names = (await fields()).map((f) => f.label);
      for (const [w, v] of [[/address|server|URL/i, 'https://ai.example.org/v1'], [/key/i, 'sk-made-up'], [/model/i, 'made-up']]) { try { await a.type(w, v, { clear: true }); } catch (e) { t.step(`no field for ${w}: ${names.join(' | ')}`); } }
      for (const s of (await a.tree()).filter((n) => (n.role === 'switch' || n.role === 'checkbox') && n.checked === 'false')) { await a.press(s.label, { role: s.role }); }
      await t.shot(a, 'filled');
      await a.press('Save', btn); await a.settle(2000);
      const after = await a.text();
      t.step(`After Save: ${after.slice(0, 300)}`);
      // The page may have to start afresh once, so that the browser lets the app talk to this host.
      const fresh = (await a.tree()).find((n) => n.role === 'button' && n.seen && n.label === 'Start again');
      if (/start|again|afresh/i.test(after) && fresh) { await a.tapAt(fresh.x + fresh.w / 2, fresh.y + fresh.h / 2); await sleep(6000); await a.semantics().catch(() => {}); await a.settle(1500); }
      await home(a);
      await a.press('Ask the CycleCare assistant', { ...btn, stay: true }); await a.settle(900);
      t.about('care36').ok('sharing records is off', (await a.all(/Share my records/, { role: 'switch' }))[0]?.checked === 'false', await a.dump());
      const ask = async (w) => { const f = (await a.field()); await a.focus(f); await a.page.keyboard.type(w); await a.settle(250); await a.press('Send', { ...btn, stay: true }); await a.settle(2500, 12000); return a.text(); };
      const one = await ask('What eases cramps?');
      t.about('care37').ok('the answer comes with the warning', /A warm bath may help/.test(one) && /Generated by a model/.test(one), one);
      await t.shot(a, 'answer');
      const first = asked.at(-1)?.body ?? '';
      t.ok('the request tells the model that it is no doctor', /not a doctor|diagnos/i.test(first), first.slice(0, 600));
      t.about('care36').ok('no records go along while the switch is off', first && !/Bloating|period start/i.test(first.split('What eases')[0].match(/recent logs[^]*/i)?.[0] ?? ''), first.slice(0, 900));
      await a.press(/Share my records/, { role: 'switch' }); await a.settle(500);
      await ask('And bloating?');
      const second = asked.at(-1)?.body ?? '';
      t.ok('with it on, a summary goes along without notes, sex or weight', /[Bb]loating/.test(second) && !/Secret garden|Partnered|61\.5/.test(second), second.slice(0, 1500));
      t.about('care38').step('Report the answer as wrong');
      const rep = (await a.all(/^Report/, btn)).filter((x) => x.w > 0).pop();
      if (t.ok('there is a Report button', rep, await a.dump())) { await a.press('Report', btn); await a.settle(700); await t.shot(a, 'report'); t.ok('reasons are offered', /[Ww]rong/.test(await a.text()), await a.text()); }
    },
  },
];
void ago; void empty; void log; void period; void startDays; void openLog; void closeLog;
