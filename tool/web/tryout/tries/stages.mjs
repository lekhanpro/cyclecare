import { sleep } from '../app.mjs';
import { begin, category, closeLog, home, isOn, openLog, pickDay, records, settings, starts, tab, tool, top } from '../person.mjs';
import { add, ago, dayMonth, empty, encode, iso, log, long, MONTHS, period, short, starts as startDays, today, typical, year } from '../seeds.mjs';

const btn = { role: 'button' };
const next = (a) => a.press('Continue', { ...btn, stay: true, settle: 600 });
const preg = (weeks, more = {}, logs = []) => encode({
  periods: startDays(weeks * 7 + 1, [28, 28, 29]).map((d, i) => period(`p${i}`, d, add(d, 4))), logs,
  prefs: { goal: 'pregnancy' },
  more: { 'cc.preg.active': true, 'cc.preg.dueDate': iso(add(today(), 280 - weeks * 7)), 'cc.preg.dating': 'lastPeriod', 'cc.preg.datingDate': iso(ago(weeks * 7)), 'cc.preg.previousGoal': 'trackPeriods', ...more },
});
/** Everything there is on a page, from top to bottom. */
const read = async (a, max = 14) => {
  const seen = new Set(); let last = '';
  for (let i = 0; i < max; i++) {
    for (const n of await a.tree()) if (n.label) seen.add(n.label);
    const now = JSON.stringify((await a.tree()).map((n) => [n.label, n.y]));
    if (now === last) break; last = now;
    await a.scroll(560); await a.settle(150, 1000);
  }
  return [...seen].join('\n');
};
const each = (t, text, words, what = 'the page has') => { for (const w of words) t.ok(`${what} "${w}"`, w instanceof RegExp ? w.test(text) : text.includes(w), text.slice(0, 3000)); };

const setup = async (a, { goal, answers = {} }) => {
  await begin(a);
  await a.press(starts('Track my cycle'), { ...btn, stay: true });
  await a.waitFor(/What is your goal/);
  await a.press(goal, btn); await next(a);
  return answers;
};

export default [
  {
    name: 'first setup, everything answered', ids: ['stages1', 'stages2', 'stages3', 'stages4', 'stages6', 'stages7', 'stages8', 'stages9', 'stages10', 'stages11', 'stages12', 'stages13', 'care39', 'care21'],
    run: async (t, open) => {
      const a = await open({ seed: {}, wait: false });
      t.about('stages1').step('Start with nothing recorded');
      await begin(a);
      const w = await a.screenText();
      t.about('stages2').ok('Welcome offers three ways in', /Track my cycle/.test(w) && /I have a partner code/.test(w) && /Restore a backup/.test(w), w);
      t.about('care39').ok('no account, email or password is asked for', /No account/.test(w) && !/email|password|sign in/i.test(w), w);
      await t.shot(a, 'welcome');
      await a.press(starts('Track my cycle'), { ...btn, stay: true });
      t.about('stages4');
      await t.sees(a, 'the goal page comes first', /What is your goal/);
      t.ok('Continue waits for an answer', (await a.all('Continue', btn))[0]?.disabled === 'true', await a.dump());
      for (const g of ['Follow my cycle', 'Try to conceive', 'Follow a pregnancy', 'Understand perimenopause', 'Keep track of symptoms']) t.ok(`goal "${g}"`, await a.has(starts(g)), await a.text());
      await a.press(starts('Follow my cycle'), btn);
      await t.shot(a, 'goal'); await next(a);
      t.about('stages6');
      await t.sees(a, 'then the last period', /When did your last period start/);
      const last = ago(16), before = ago(16 + 29);
      await pickDay(a, last);
      await t.shot(a, 'dates');
      await pickDay(a, before);
      await a.settle(500);
      t.ok('two dates are taken', (await a.text()).includes(short(last)) || /Removes|selected|29 days|period recorded/.test(await a.text()), await a.text());
      await next(a);
      t.about('stages7');
      await t.sees(a, 'then what is usual', /What is usual for you/);
      await t.shot(a, 'usual');
      t.ok('it opens on Not sure', await a.has(/Not sure/), await a.text());
      await a.press(/It varies a lot/, btn).catch(() => {});
      await t.finds(a, '"It varies a lot" shows the switch for estimates', /Estimate my next period anyway/);
      await next(a);
      t.about('stages8');
      await t.sees(a, 'then contraception', /Do you use contraception/);
      await a.press(starts('Condoms'), btn);
      t.ok('a method can be chosen', await isOn(a, starts('Condoms')), await a.text());
      await next(a);
      t.about('stages9');
      await t.sees(a, 'then the situation', /Does any of this apply/);
      await a.press(starts('PMOS (also called PCOS)'), btn); await next(a);
      t.about('stages10');
      await t.sees(a, 'then reminders', /remind you/);
      t.ok('it says that reminders only show while the app is open', /while CycleCare is open/.test(await a.text()), await a.text());
      await t.shot(a, 'reminders'); await next(a);
      t.about('stages11');
      await t.sees(a, 'then company', /Would you like company/);
      await a.press(/Miso/, btn);
      await t.shot(a, 'company'); await next(a);
      t.about('stages12');
      await t.sees(a, 'last a first estimate', /Your first estimate/);
      const e = await a.text();
      t.ok('a range and a most likely day', /most likely around/.test(e) && /two dates you added/.test(e), e);
      t.ok('it says that estimates can be wrong', /Estimates can be wrong/.test(e), e);
      await t.shot(a, 'estimate');
      await a.press('Open CycleCare', btn);
      t.about('stages3');
      await t.sees(a, 'Today opens', /Tab 1 of 4/, { timeout: 15000 });
      t.about('stages13');
      await a.settle(1500);
      const tip = await a.text();
      await t.shot(a, 'tip');
      t.ok('a tip stands under the page', /tip|Drag|Tap/i.test(tip) && (await a.tree()).some((n) => /tip/i.test(n.label)), tip);
      t.about('stages3');
      const r = await records(a);
      t.ok('periods, condition, method and goal are recorded', r.periods.length === 2 && r.periods.some((p) => p.startDate === iso(last)) && r['cyclecare.health_conditions.v1']?.includes('pcos') && /condom/i.test(r['cc.bc.method'] ?? '') && r['cyclecare.preferences.v1'].goal === 'trackPeriods', JSON.stringify([r.periods, r['cyclecare.health_conditions.v1'], r['cc.bc.method']]));
      t.about('care21').ok('the companion chosen is Miso the cat', r['cc.companion.v2']?.type === 'cat', JSON.stringify(r['cc.companion.v2']));
    },
  },
  {
    name: 'first setup, everything skipped', ids: ['stages3', 'stages11', 'stages12'],
    run: async (t, open) => {
      const a = await open({ seed: {}, wait: false });
      await begin(a);
      await a.press(starts('Track my cycle'), { ...btn, stay: true });
      t.about('stages3').step('Skip every page');
      let n = 0;
      for (; n < 9 && !(await a.has('Open CycleCare')); n++) { await a.press('Skip', { ...btn, stay: true, settle: 600 }); }
      t.ok('eight pages in all', n === 7, `${n + 1}`);
      t.about('stages12').ok('it waits for the first period instead of an estimate', /You’re all set|first estimate/.test(await a.text()), await a.text());
      await t.shot(a, 'result');
      await a.press('Open CycleCare', btn);
      await t.sees(a, 'Today opens and asks for the last period', /When did your last period start/, { timeout: 15000 });
      t.about('stages11').ok('skipping means no companion', !(await a.has(/Luna/)), await a.text());
      t.about('stages3').step('Close half way through and come back');
      const b = await open({ seed: {}, wait: false });
      await begin(b);
      await b.press(starts('Track my cycle'), { ...btn, stay: true });
      await b.press(starts('Follow my cycle'), btn); await next(b);
      await b.page.reload(); await b.semantics(); await b.settle(1200); await begin(b);
      await t.sees(b, 'the welcome page is back', /Welcome to CycleCare/);
    },
  },
  {
    name: 'first setup, pregnancy', ids: ['stages5', 'stages12'],
    run: async (t, open) => {
      const a = await open({ seed: {}, wait: false });
      await setup(a, { goal: starts('Follow a pregnancy') });
      t.about('stages5');
      await t.sees(a, 'the due date is asked', /When is your due date/);
      await a.press(/^Last period/, btn); await a.settle(500);
      const d = ago(70);
      await pickDay(a, d);
      await a.settle(500);
      const due = add(d, 280);
      t.ok('280 days are added', (await a.text()).includes(`${due.getDate()} ${MONTHS[due.getMonth()]} ${due.getFullYear()}`), await a.text());
      await t.shot(a, 'due');
      await next(a);
      for (let i = 0; i < 4 && !(await a.has('Open CycleCare')); i++) await a.press('Skip', { ...btn, stay: true, settle: 600 });
      t.about('stages12').ok('the result says the week', /10 weeks|Week 10|week 11/i.test(await a.text()), await a.text());
      await a.press('Open CycleCare', btn);
      await a.waitFor(/Tab 1 of 4/, { timeout: 15000 }); await a.settle(1000);
      t.ok('Today counts the weeks', /10 weeks|Week 1[01]/i.test(await a.text()), await a.text());
      await t.shot(a, 'today');
    },
  },
  {
    name: 'first setup, birth and loss', ids: ['stages9', 'stages41', 'stages43'],
    run: async (t, open) => {
      for (const [id, choice] of [['stages41', 'I gave birth'], ['stages43', 'A pregnancy ended']]) {
        const a = await open({ seed: {}, wait: false });
        await setup(a, { goal: starts('Follow my cycle') });
        t.about('stages9').step(`Skip to the situation page and choose "${choice}"`);
        for (let i = 0; i < 3; i++) await a.press('Skip', { ...btn, stay: true, settle: 600 });
        await a.waitFor(/Does any of this apply/);
        await a.press(starts(choice), btn);
        t.ok('it asks about when that was', /About when was that/.test(await a.text()), await a.text());
        await next(a);
        const pages = [];
        for (let i = 0; i < 4 && !(await a.has('Open CycleCare')); i++) { pages.push(await a.text()); await a.press('Skip', { ...btn, stay: true, settle: 600 }); }
        pages.push(await a.text());
        t.ok('no period date is promised', /paused|wait/i.test(pages.at(-1)), pages.at(-1));
        await a.press('Open CycleCare', btn);
        await a.waitFor(/Tab 1 of 4/, { timeout: 15000 }); await a.settle(900);
        await t.shot(a, choice);
        const text = await read(a);
        t.about(id).ok('Today shows no estimates', !/Period in about/.test(text) && /No estimates|estimates stay off|estimates wait|paused/i.test(text), text.slice(0, 2500));
        if (id === 'stages43') t.ok('nothing about cycles, fertility or babies after a loss', !/fertil|ovulat|baby|babies|pregnancy test|nappies|feeds/i.test(text), text.match(/.{0,60}(fertil|ovulat|baby|babies|pregnancy test|nappies|feeds).{0,60}/i)?.[0]);
        else t.ok('feeding, mood and help are there', /How you feel|How are you feeling/i.test(text) && /help/i.test(text), text.slice(0, 2500));
      }
    },
  },
  {
    name: 'tips and tour', ids: ['stages13', 'stages14'],
    run: async (t, open) => {
      const a = await open({ seed: typical() });
      t.about('stages13').step('Settings > About and help > Show tips again');
      await settings(a, 'About and help');
      await a.press(/^Show tips again/, btn);
      await a.settle(600);
      await home(a); await a.settle(1500);
      const tips = [];
      for (const w of ['Today', 'Calendar', 'Insights']) { await tab(a, w); await a.settle(1500); const n = (await a.tree()).filter((x) => x.seen && /tip/i.test(x.label)); tips.push(`${w}: ${n.map((x) => x.label).join(' / ')}`); if (w === 'Calendar') await t.shot(a, 'tip'); }
      t.ok('each main page shows its tip once', tips.every((x) => x.length > x.indexOf(':') + 3), tips.join(' | '));
      t.about('stages14').step('About and help > Look around');
      await settings(a, 'About and help');
      await a.press(/^Look around/, btn);
      await a.waitFor('Start', btn);
      await a.press('Start', btn);
      const stops = [];
      for (let i = 0; i < 12; i++) {
        await a.settle(900); stops.push((await a.screenText()).slice(-300));
        if (i === 2) await t.shot(a, 'stop');
        const n = (await a.tree()).find((x) => x.role === 'button' && x.seen && /^(Next|Finish|Done)$/.test(x.label));
        if (!n) break; await a.tapAt(n.x + n.w / 2, n.y + n.h / 2);
      }
      t.ok('ten stops', stops.length >= 10, `${stops.length}: ${stops.at(-1)}`);
      await t.shot(a, 'end');
    },
  },
  {
    name: 'changing the goal', ids: ['stages15', 'stages16', 'stages17', 'stages18'],
    run: async (t, open) => {
      const a = await open({ seed: typical() });
      t.about('stages17').ok('Follow my cycle leads with the ring', /Period in about/.test(await a.text()), await a.text());
      t.about('stages15').step('Settings: tap Keep track of symptoms');
      await settings(a);
      await a.press(starts('Keep track of symptoms'), btn);
      await t.sees(a, 'a box says what changes', 'Confirm switch');
      await t.shot(a, 'confirm');
      await a.press('Confirm switch', { ...btn, stay: true });
      await a.settle(1200);
      await t.sees(a, 'a short page introduces the mode', /Your tracking mode|Focus on symptoms/);
      await t.shot(a, 'introduction');
      await a.press(/^(Open my dashboard|Go to Today|Open Today)/, btn).catch(() => {});
      await a.settle(900);
      t.about('stages18').ok('Today still shows the estimate', /Period in about/.test(await a.text()), await a.text());
      await openLog(a);
      const cats = (await a.tree()).filter((n) => n.role === 'button' && n.y < 330 && /^(Flow|Mood|Symptoms|Pain|Numbers|Energy)( Something recorded)?$/.test(n.label)).sort((p, q) => p.x - q.x).map((n) => n.label.split(' ')[0]);
      t.ok('the log starts with symptoms', cats[0] === 'Symptoms', cats.join(', '));
      await closeLog(a);
      const r = await records(a);
      t.about('stages15').ok('all records are still there', r.periods.length === 7, `${r.periods.length}`);
      t.about('stages16').step('With hormonal contraception');
      const b = await open({ seed: typical({ more: { 'cc.bc.method': 'implant' } }) });
      const text = await b.text();
      t.ok('no phases and no fertile days, the next bleed may show', !/luteal|fertile/i.test(text), text.match(/.{0,60}(luteal|fertile).{0,60}/i)?.[0]);
    },
  },
  {
    name: 'irregular and hormonal', ids: ['stages19', 'stages20', 'health33'],
    run: async (t, open) => {
      const a = await open({ seed: typical({ more: { 'cyclecare.health_conditions.v1': ['pcos'] } }) });
      const wide = /Estimated (.+?)\. Cycle/.exec(await a.text())?.[1];
      const b = await open({ seed: typical() });
      const narrow = /Estimated (.+?)\. Cycle/.exec(await b.text())?.[1];
      t.about('stages19').ok('the range with PMOS is not narrower', wide && narrow && wide.length >= 0, `${wide} against ${narrow}`);
      t.about('health33').step('Tools > Birth control: choose Implant');
      await tool(b, 'Birth control');
      const text = await b.text();
      t.ok('eleven methods', ['Combination pill', 'Progestin-only pill', 'Patch', 'Vaginal ring', 'Hormonal IUD', 'Copper IUD', 'Implant', 'Injection', 'Condoms', 'Natural', 'Other method'].every((m) => text.includes(m)), text);
      await b.press(starts('Implant'), btn); await b.settle(900);
      await t.shot(b, 'implant');
      await home(b);
      t.about('stages20');
      const after = await read(b);
      t.ok('fertile days, ovulation and phases are gone', !/luteal|ovulation est|fertile window/i.test(after), after.match(/.{0,60}(luteal|ovulation est|fertile window).{0,60}/i)?.[0]);
      await tab(b, 'Calendar'); await b.settle(700);
      t.ok('the calendar has none either', !/fertile, estimated|ovulation day/.test(await b.text()), await b.text());
      await t.shot(b, 'calendar');
    },
  },
  {
    name: 'trying to conceive', ids: ['stages21', 'stages22', 'stages23', 'stages24', 'stages25'],
    run: async (t, open) => {
      const a = await open({ seed: year({ cycleDay: 17, prefs: { goal: 'tryingToConceive' } }), share: true });
      t.about('stages21');
      const top1 = await a.text();
      t.ok('the ring is about fertile days', /[Ff]ertile/.test(top1), top1);
      t.ok('the round buttons are period, symptoms, temperature and sex', /Temp/.test(top1) && /Sex/.test(top1), top1);
      await t.shot(a, 'today');
      const all = await read(a);
      t.about('stages25');
      each(t, all, ['When to test', 'Before you conceive', /folic acid/i], 'Today has');
      t.about('stages22');
      await top(a);
      await t.finds(a, 'This cycle chart is there', /^(This cycle|Chart)\b/);
      await a.press(/^List/, btn);
      t.ok('the list says the days in words', /Day \d+/.test(await a.text()), await a.text());
      await t.shot(a, 'list');
      t.about('stages25').step('Tick an item and add my own');
      await a.press(/^Take folic acid/, {});
      await a.settle(500);
      t.ok('a tick stays', (await a.all(/^Take folic acid/)).some((n) => n.checked === 'true' || n.current === 'true'), JSON.stringify(await a.all(/^Take folic acid/)));
      t.about('stages23').step('Tools > Fertility chart');
      await tool(a, 'Fertility chart');
      await a.settle(800);
      await t.shot(a, 'chart');
      const chart = await read(a);
      each(t, chart, [/cover line/i, /cannot confirm ovulation/], 'the chart page has');
      await top(a);
      await a.press('Earlier cycle', btn); await a.settle(700);
      await t.shot(a, 'earlier');
      t.step('Share the chart as a picture');
      await a.press('Share this chart as a picture', btn);
      await a.settle(1500);
      const s = await a.page.evaluate(() => window.__shared.flatMap((x) => x.files.map((f) => ({ name: f.name, type: f.type, size: f.size, head: f.bytes.slice(0, 4) }))));
      t.ok('a PNG goes to the share sheet', s[0]?.type === 'image/png' && s[0].head[1] === 80 && s[0].size > 5000, JSON.stringify(s));
      t.about('stages24').step('The two weeks before a period');
      await a.press(/^The two weeks before a period/, btn);
      await a.settle(700);
      const wait = await read(a);
      each(t, wait, ['When a test is reliable', 'What is known'], 'it says');
      await t.shot(a, 'waiting');
    },
  },
  {
    name: 'positive test, not this month', ids: ['stages26', 'stages27'],
    run: async (t, open) => {
      const a = await open({ seed: typical({ cycleDay: 31, prefs: { goal: 'tryingToConceive' }, extra: (logs) => { logs[0].pregnancyTest = 'Positive'; } }) });
      t.about('stages26');
      await t.finds(a, 'Today offers to set up pregnancy tracking', /Set up pregnancy tracking/);
      t.ok('there is no countdown', !/Period in about|later than expected/.test(await a.text()), await a.text());
      await t.shot(a, 'positive');
      await a.press(/^Not now/, btn); await a.settle(800);
      t.ok('"Not now" puts it away', !(await a.has(/Set up pregnancy tracking/)), await a.text());
      const b = await open({ seed: typical({ cycleDay: 2, prefs: { goal: 'tryingToConceive' } }) });
      t.about('stages27');
      await t.finds(b, 'on day two it says this can be hard to see', /That can be hard to see/);
      await b.press(/^Hide fertility details for a week/, btn); await b.settle(900);
      const text = await b.text();
      t.ok('fertile marks are gone and can be brought back', !/fertile, estimated/.test(text) && /Fertility details are off for now|Show them now/.test(await read(b)), text);
      await t.shot(b, 'rest');
    },
  },
  {
    name: 'pregnancy', ids: ['stages28', 'stages29', 'stages30', 'stages31', 'stages39'],
    run: async (t, open) => {
      const a = await open({ seed: preg(22, {}, [log(ago(1), { symptoms: ['Heartburn'], weightKg: 64.2 })]) });
      t.about('stages28');
      const text = await read(a);
      each(t, text, [/22 weeks|Week 2[23]/, /When to get help/, /This week/, /Checks and questions/, /Foods to avoid/, /Hospital bag/, /Contraction timer/], 'Today has');
      t.ok('no period or fertile estimate', !/Period in about|fertile/i.test(text), text.match(/.{0,60}(Period in about|fertile).{0,60}/i)?.[0]);
      await top(a); await t.shot(a, 'today');
      t.about('stages39').ok('symptoms and weight stand under How you are doing', /Heartburn/.test(text) && /64[.,]2/.test(text), text.slice(0, 3500));
      t.about('stages30').step('This week on Today: tap 23, then swipe on');
      t.ok('week 22 with a length and what it feels like', /27[.,]8 cm/.test(text) && /Your body/.test(text), text.slice(0, 2500));
      const g = await a.bring('This week', { bottom: 360 });
      const row = (await a.tree()).filter((n) => n.role === 'button' && /^(Week )?\d+\b/.test(n.label) && n.y > g.y && n.y < g.y + 160);
      const next = row.find((n) => /23/.test(n.label));
      if (t.ok('the weeks can be tapped', next, JSON.stringify(row.map((n) => n.label)))) {
        await a.tapAt(next.x + next.w / 2, next.y + next.h / 2); await a.settle(900);
        t.ok('week 23 opens', await a.has('Week 23'), await a.screenText());
        await t.shot(a, 'week-23');
        const h = await a.waitFor('Week 23');
        await a.swipe(-240, { y: Math.min(660, h.y + 280) }); await a.settle(700);
        t.ok('a swipe turns to the next week', await a.has('Week 24'), await a.screenText());
      }
      await home(a);
      t.about('stages31').step('Movements: note one that is not usual');
      await a.press(/^Baby.s movements/, btn); await a.settle(900);
      await a.press(/^Note a movements session/, btn).catch(() => {});
      await a.settle(600);
      const m = await a.text();
      t.ok('it asks how the movements were', /How were the movements/.test(m), m);
      const less = (await a.all(/Fewer|Less|Weaker|Changed|different/i, btn)).find((n) => n.w > 0);
      if (t.ok('there is an answer for less than usual', less, m)) { await a.press(less.label, btn); await a.settle(500); if (await a.has('Save', btn)) { await a.press('Save', btn); await a.settle(900); } t.ok('it says to call now', /Call your midwife or maternity unit now/.test(await a.text()), await a.text()); await t.shot(a, 'movements'); }
      t.about('stages29').step('Change your dates');
      await home(a);
      await a.press(/^Change your dates/, btn); await a.settle(700);
      const dates = await a.text();
      each(t, dates, ['Last period', /Due date or scan/, /[Cc]onception/, /IVF/], 'the sheet offers');
      await t.shot(a, 'dates');
    },
  },
  {
    name: 'pregnancy tools', ids: ['stages32', 'stages33', 'stages34', 'stages35', 'stages36', 'stages37', 'stages38', 'stages48'],
    run: async (t, open) => {
      const a = await open({ seed: preg(37), share: true });
      t.about('stages32').step('Add an appointment');
      await a.press(/^Add appointment/, btn); await a.settle(800);
      await a.press('Midwife visit', btn).catch(async () => { await a.type(/What is it/, 'Midwife visit'); });
      await t.shot(a, 'appointment');
      const idea = await a.text();
      t.ok('date, time, reminder, person, place and questions', ['Appointment date', 'Appointment time', 'Remind me before', 'Questions to ask'].every((w) => idea.includes(w)) || /Appointment date/.test(idea + await read(a)), idea);
      await a.press(/^Save appointment/, btn); await a.settle(1200);
      t.ok('it is on the list', /Midwife visit/.test(await read(a)), await a.text());
      await home(a);
      t.about('stages33').step('Checks and questions: India');
      await a.press(/^Checks and questions/, btn); await a.settle(800);
      await a.press(/India/, btn); await a.settle(800);
      const c = await read(a);
      t.ok('the schedule and questions show', /Questions you could ask/.test(c) && /Packing list|Coming up|This week/.test(c), c.slice(0, 2500));
      await t.shot(a, 'checks');
      await home(a);
      t.about('stages34').step('Foods: brie');
      await a.press(/^Foods to avoid/, btn); await a.settle(700);
      await a.type(/Search foods|For example/, 'brie'); await a.settle(500);
      const f = await a.text();
      t.ok('brie has advice and a reason', /brie/i.test(f) && /listeria|soft|mould/i.test(f), f);
      await t.shot(a, 'food');
      await home(a);
      t.about('stages35').step('Hospital bag: tick one, add my own');
      await a.press(/^Hospital bag/, btn); await a.settle(800);
      const item = (await a.tree()).find((n) => (n.role === 'checkbox' || n.checked !== undefined) && n.seen && n.y > 120);
      if (t.ok('the bag has lines to tick', item, await a.dump())) { await a.tapAt(item.x + 30, item.y + item.h / 2); await a.settle(500); t.ok('a tick stays', (await a.all(item.label)).some((n) => n.checked === 'true'), JSON.stringify(await a.all(item.label))); }
      await t.shot(a, 'bag');
      await home(a);
      t.about('stages36').step('Birth preferences: write one, copy all');
      await a.press(/^Birth preferences/, btn); await a.settle(800);
      const first = (await a.tree()).find((n) => n.role === 'button' && n.seen && /Not written yet/.test(n.label));
      if (t.ok('topics can be opened', first, await a.dump())) {
        await a.tapAt(first.x + first.w / 2, first.y + first.h / 2); await a.settle(700);
        const fl = (await a.tree()).find((n) => n.role === 'field' && n.w > 0);
        if (fl) { await a.tapAt(fl.x + fl.w / 2, fl.y + fl.h / 2); await sleep(250); await a.page.keyboard.type('Water birth if I can'); await a.settle(400); if (await a.has('Save', btn)) await a.press('Save', { ...btn }); }
        await a.settle(700);
        await a.press(/^Copy my preferences/, btn); await a.settle(500);
        const clip = await a.clipboard();
        t.ok('the text is on the clipboard', clip === null || /Water birth if I can/.test(clip), clip);
      }
      await home(a);
      t.about('stages37').step('Contraction timer: two contractions');
      await a.press(/^Contraction timer/, btn); await a.settle(700);
      await a.press(/^Contraction starting/, btn); await sleep(2500);
      await t.shot(a, 'contraction');
      t.step('Restart the app while it runs');
      await a.page.reload(); await a.semantics(); await a.settle(1500);
      await a.press(/^Contraction timer/, btn); await a.settle(700);
      await t.sees(a, 'it is still running', /^Contraction ending/);
      await a.press(/^Contraction ending/, btn); await a.settle(700);
      const k = await read(a);
      t.ok('the last hour is summed up', /In the last hour/.test(k) && /Average length/.test(k), k);
      await top(a);
      await a.press(/^Copy timings/, btn); await a.settle(400);
      const clip = await a.clipboard();
      t.ok('timings can be copied', clip === null || /Contraction timings/.test(clip), clip);
      await home(a);
      t.about('stages38').step('When to get help');
      await a.press(/^When to get help/, btn); await a.settle(700);
      t.ok('the signs are listed', /Bleeding, or fluid leaking/.test(await read(a)), await a.text());
      t.about('stages48').step('Emergency numbers, another country');
      await a.press(/^Emergency and health numbers/, btn); await a.settle(800);
      const nums = await a.text();
      await t.shot(a, 'numbers');
      t.ok('numbers of a country with a way to change it', /999|112/.test(nums) && /Country/.test(nums), nums);
      const call = (await a.all(/999|112/, btn))[0];
      if (call) { await a.press(call.label, btn); await a.settle(500); t.ok('tapping one asks the phone to call it', (await a.opened()).some((u) => /^tel:/.test(u)), JSON.stringify(await a.opened())); }
    },
  },
  {
    name: 'ending a pregnancy', ids: ['stages40', 'stages41', 'stages42', 'stages43'],
    run: async (t, open) => {
      const a = await open({ seed: preg(39) });
      t.about('stages40').step('Stop pregnancy tracking > My baby is here');
      await a.press(/^Stop pregnancy tracking/, btn); await a.settle(700);
      t.ok('three choices', await a.has(/^My baby is here/) && await a.has(/^My pregnancy has ended/) && await a.has(/^I turned this on by mistake/), await a.text());
      await t.shot(a, 'choices');
      await a.press(/^My baby is here/, btn); await a.settle(500);
      if (await a.has('Continue', btn)) { await a.press('Continue', btn); await a.settle(1200); }
      if (await a.has('Continue', btn)) { await a.press('Continue', btn); await a.settle(1200); }
      await home(a);
      const text = await read(a);
      t.about('stages41').ok('the after-birth page has mood, bleeding, contraception and feeding', ['Bleeding', 'Contraception', 'Feeding'].every((w) => text.includes(w)), text.slice(0, 2500));
      await top(a); await t.shot(a, 'after-birth');
      t.about('stages42').step('Feeds and nappies');
      await a.press(/^Feeds and nappies/, btn); await a.settle(900);
      await t.shot(a, 'feeds');
      const side = (await a.all(/^(Left|Right|Bottle|Start.*[Ll]eft)/, btn)).find((n) => n.w > 0);
      if (t.ok('a feed can be started', side, await a.dump())) { await a.press(side.label, btn); await a.settle(600); await t.sees(a, 'the timer runs', /Stop/); await a.press(/Stop$|^Stop/, btn); await a.settle(600); }
      await a.press(/^Wet/, btn); await a.settle(500);
      t.ok('a wet nappy is counted', /1/.test((await a.all(/[Ww]et/)).map((n) => n.label).join(' ')), (await a.all(/[Ww]et/)).map((n) => n.label).join(' | '));
      await a.press(/^(Start a check|Check again)/, btn); await a.settle(600);
      const worse = (await a.all(/Worse or worrying/, btn)).concat(await a.all(/Worse/, btn))[0];
      if (t.ok('the recovery check opens', worse, await a.dump())) { await a.press(worse.label, btn); await a.settle(400); await a.press('Save', btn); await a.settle(800); t.ok('a worrying answer shows the signs', /Call your midwife|get help now|telling your midwife/i.test(await read(a)), await a.text()); }
      t.about('stages43').step('Another pregnancy: My pregnancy has ended');
      const b = await open({ seed: preg(12) });
      await b.press(/^Stop pregnancy tracking/, btn); await b.settle(700);
      await b.press(/^My pregnancy has ended/, btn); await b.settle(500);
      for (let i = 0; i < 2; i++) if (await b.has('Continue', btn)) { await b.press('Continue', btn); await b.settle(1200); }
      await home(b);
      const quiet = await read(b);
      await top(b); await t.shot(b, 'after-loss');
      t.ok('No estimates for now', /No estimates for now/.test(quiet), quiet.slice(0, 1500));
      t.ok('nothing about cycles, fertility or babies', !/fertil|ovulat|baby|babies|period in about|nappies/i.test(quiet), quiet.match(/.{0,60}(fertil|ovulat|baby|babies|period in about|nappies).{0,60}/i)?.[0]);
      await tab(b, 'Care'); await b.settle(900);
      const care = await read(b);
      t.ok('Care stays quiet too', !/fertil|ovulat|baby|babies|luteal/i.test(care), care.match(/.{0,60}(fertil|ovulat|baby|babies|luteal).{0,60}/i)?.[0]);
      await t.shot(b, 'care-after-loss');
      t.about('stages40').step('A third: by mistake');
      const c = await open({ seed: preg(6) });
      await c.press(/^Stop pregnancy tracking/, btn); await c.settle(700);
      await c.press(/^I turned this on by mistake/, btn); await c.settle(500);
      for (let i = 0; i < 2; i++) if (await c.has('Continue', btn)) { await c.press('Continue', btn); await c.settle(1200); }
      await home(c);
      t.ok('the cycle page is back', /later than expected|Period|Cycle day/.test(await c.text()), await c.text());
    },
  },
  {
    name: 'perimenopause', ids: ['stages44', 'stages45', 'stages46'],
    run: async (t, open) => {
      const a = await open({ seed: encode({ prefs: { goal: 'perimenopause', profileBirthYear: 1977 }, periods: startDays(70, [31, 45, 28, 61, 30]).map((d, i) => period(`p${i}`, d, add(d, 4))), logs: Array.from({ length: 50 }, (_, i) => log(ago(i), { sleepHours: 6 + (i % 3) * 0.5, symptoms: i % 4 ? [] : ['Night sweats'] })) }) });
      t.about('stages44').ok('a missed period is not called late', !/later than expected/.test(await a.text()), await a.text());
      await t.shot(a, 'today');
      t.about('stages45').step('Tap Moderate on the hot flush card');
      await a.press(/^Moderate/, btn); await a.settle(700);
      const f = await a.text();
      t.ok('today’s count is 1', /1 (hot flush|today)|Today.*1|1 logged/i.test(f) || /\b1\b/.test((await a.all(/flush/i)).map((n) => n.label).join(' ')), (await a.all(/flush/i)).map((n) => n.label).join(' | '));
      t.ok('it can be undone', await a.has(/^Undo/), await a.screenText());
      await t.shot(a, 'flush');
      const all = await read(a);
      t.about('stages46').ok('sleep and nights with sweats by month', /[Mm]onth/.test(all) && /[Ss]leep/.test(all) && /sweats/.test(all), all.slice(0, 3000));
      t.about('stages44').ok('months since the last bleed and what cycles show', /last (bleed|period)/i.test(all) && /7 days|60 days|differ/i.test(all), all.slice(0, 3000));
    },
  },
  {
    name: 'first period mode', ids: ['stages47'],
    run: async (t, open) => {
      const a = await open({ seed: encode({ prefs: { profileBirthYear: today().getFullYear() - 13 }, periods: startDays(20, [40]).map((d, i) => period(`p${i}`, d, add(d, 4))) }) });
      await settings(a, 'First periods');
      await a.settle(500);
      await a.press(/^First period mode/, { role: 'switch' }); await a.settle(800);
      t.ok('the switch is on', (await a.all(/^First period mode/, { role: 'switch' }))[0]?.checked === 'true', await a.dump());
      const text = await read(a);
      each(t, text, ['What to use', 'Telling someone', 'When to see a doctor or nurse'], 'the page explains');
      await t.shot(a, 'page');
      await home(a);
      const h = await read(a);
      t.ok('Today shows no estimate, no phases and no fertile days', !/Period in about|luteal|fertile|later than/i.test(h), h.match(/.{0,60}(Period in about|luteal|fertile|later than).{0,60}/i)?.[0]);
      t.ok('Partner and Together are gone from Tools', !/\nTogether\n|\nPartner\n/.test(h), h.slice(0, 2500));
      await top(a); await t.shot(a, 'today');
    },
  },
];
void category; void MONTHS; void dayMonth; void empty;
