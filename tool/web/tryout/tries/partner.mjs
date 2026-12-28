import { sleep } from '../app.mjs';
import { begin, home, isOn, onShelf, settings, starts, tab, tool, top } from '../person.mjs';
import { add, ago, long, MONTHS, today, typical } from '../seeds.mjs';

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
const last = async (a, want) => { const n = (await a.all(want, btn)).filter((x) => x.seen).pop(); if (!n) throw new Error(`not in view: ${want}`); await a.tapAt(n.x + n.w / 2, n.y + n.h / 2); await a.settle(600); };
const pressIf = async (a, want, o = {}) => { if (!o.far && !(await a.has(want, btn))) return false; try { await a.press(want, { ...btn, ...o }); } catch { return false; } await a.settle(500); return true; };

/** Ava makes a snapshot code with [more] switched on. Returns the message. */
async function snapshot(t, a, more = []) {
  await home(a);
  await a.press('Partner', { ...btn, stay: true }); await a.settle(700);
  await a.press(/Share mine/, btn); await a.settle(900);
  for (const w of more) { const n = await a.bring(w, { role: 'switch' }); if (n.checked === 'false') { await a.press(w, { role: 'switch' }); await a.settle(300); } }
  await t.shot(a, 'what-to-share');
  await a.press(/^Make a snapshot code/, btn); await a.settle(1000);
  const sheet = await a.text();
  await t.shot(a, 'code');
  await a.press('Copy', { ...btn, stay: true }); await a.settle(500);
  return { sheet, message: await a.page.evaluate(() => window.__copied) };
}
async function comeIn(b, message) {
  await begin(b);
  await b.press(/I have a partner code/, { ...btn, stay: true }); await b.settle(900);
  const f = (await b.field());
  await b.tapAt(f.x + f.w / 2, f.y + f.h / 2); await sleep(300);
  await b.page.keyboard.insertText(message); await b.settle(500);
  await b.press('Open', btn); await b.settle(1800);
}
async function together(a) { await tool(a, 'Together'); await a.settle(900); }
const out = async (a) => { for (let i = 0; i < 6 && !(await a.has('Choose an evening')); i++) { const ok = await a.back().then(() => true, () => false); if (!ok && !(await pressIf(a, 'Finish', { stay: true }))) break; await pressIf(a, /^(Leave|Stop|Finish)$/, { stay: true }).catch(() => {}); } };

export default [
  {
    name: 'sharing from one browser to another', ids: ['partner1', 'partner2', 'partner3', 'partner4', 'partner5', 'partner12', 'partner13', 'partner14', 'partner16', 'partner17', 'partner24', 'partner37', 'partner22'], limit: 600000,
    run: async (t, open) => {
      const a = await open({ seed: typical({ extra: (logs) => { logs[0].symptoms = ['Bloating', 'Vaginal dryness', 'My own tag']; logs[0].moods = ['Calm', 'Horny']; logs[0].notes = 'Secret garden'; logs[0].painLevel = 3; } }) });
      await a.press('Partner', { ...btn, stay: true }); await a.settle(700);
      const hub = await a.text();
      t.about('partner1');
      each(t, hub, ['Share mine', 'I have a code', 'Together', 'Sharing safely'], 'the page offers');
      t.ok('it says that the code does not update', /does not\s+update/.test(hub), hub);
      await a.press(/Share mine/, btn); await a.settle(900);
      const sw = async () => { const m = new Map(); let l = ''; await top(a, 6); for (let i = 0; i < 12; i++) { for (const n of await a.tree()) if (n.role === 'switch') m.set(n.label.split('\n')[0], n.checked); const now = JSON.stringify((await a.tree()).map((n) => [n.label, n.y])); if (now === l) break; l = now; await a.scroll(420); await a.settle(150); } return m; };
      const all = await sw();
      t.about('partner2').ok('14 things to share, three of them suggested', all.size >= 13 && [...all].filter(([, v]) => v === 'true').length === 3, [...all].map((x) => x.join('=')).join(', '));
      await top(a, 6);
      const page = await read(a);
      t.about('partner3').ok('the end of the page says what is never shared', /Never shared/.test(page) && /[Ii]ntimacy|[Ss]ex/.test(page) && /notes/i.test(page), page.slice(-1500));
      const { sheet, message } = await snapshot(t, a, [/^Recorded periods/, /^Mood/, /^Symptoms/, /^Pain/, /^Fertile-window/, /^Your name/]);
      t.about('partner4').ok('a small preview stands above the switches', /Preview of what they would see|what they would see now/.test(page + await a.text()), page.slice(0, 800));
      t.about('partner5').ok('the sheet says until when it opens and that it is not encrypted', /Opens until/.test(sheet) && /not encrypted/.test(sheet), sheet);
      t.ok('the message holds a code that starts with CC1', /CC1/.test(message ?? ''), message);
      t.step('Send opens the share sheet');
      await a.press('Send', { ...btn, stay: true }); await a.settle(700);
      const sent = await a.page.evaluate(() => window.__shared.map((s) => s.text));
      t.ok('with the same message', sent[0] === message, JSON.stringify(sent).slice(0, 300));
      t.about('partner5').step('Open it in another browser');
      const b = await open({ seed: {}, wait: false });
      await comeIn(b, message);
      await t.shot(b, 'partner-today');
      const now = await read(b);
      t.about('partner13').ok('it shows the next period and the cycle day', /Next period/.test(now) && /[Dd]ay 23|In \d+ to \d+ days|In about/.test(now), now.slice(0, 2500));
      t.ok('mood, symptom and pain of today', /Calm/.test(now) && /bloating/i.test(now) && /[Pp]ain/.test(now), now.slice(0, 2500));
      t.about('partner3').ok('never moods about sex, intimate symptoms, own tags or notes', !/Horny|dryness|My own tag|Secret garden/.test(now), now.match(/.{0,40}(Horny|dryness|My own tag|Secret garden).{0,40}/)?.[0]);
      t.about('partner14').step('Calendar');
      await b.press(/^Calendar/, { ...btn, stay: true }); await b.settle(1000);
      const cal = await b.text();
      await t.shot(b, 'partner-calendar');
      t.ok('recorded and estimated periods and fertile days', /Recorded|recorded/.test(cal) && /Estimated|estimate/i.test(cal), cal);
      const d = (await b.all(new RegExp(`${ago(21).getDate()}.*${MONTHS[ago(21).getMonth()]}|${MONTHS[ago(21).getMonth()]} ${ago(21).getDate()}`), btn))[0];
      if (d) { await b.press(d.label, btn); await b.settle(500); t.ok('a tap says what is known about the day', /[Pp]eriod/.test(await b.text()), await b.text()); }
      t.about('partner16').step('Us');
      await b.press(/^Us\b/, { ...btn, stay: true }); await b.settle(1200);
      const us = await read(b);
      t.ok('You and Ava, with Together on one phone', /You and Ava/.test(us) && /Time for two|Cards for two/.test(us), us.slice(0, 1800));
      t.ok('no space for two and no thoughts without a live link', !/Send a thought/.test(us), us.slice(0, 1800));
      await top(b); await t.shot(b, 'partner-us');
      t.about('partner24').step('The small things: write one down');
      const wrote = await pressIf(b, /Write something down/, { far: true });
      if (t.ok('there is a place for them', wrote, us.slice(0, 1500))) { await b.settle(500); const f = (await b.field()); if (f) { await b.focus(f); await b.page.keyboard.type('Tomato soup'); await b.settle(300); await b.press('Save', btn); await b.settle(900); } t.ok('it stands on the page', /Tomato soup/.test(await read(b)), await b.text()); }
      t.about('partner17').step('Connection');
      await b.press(/^Connection/, btn);
      await b.settle(600);
      const c = await read(b, 6);
      t.ok('it names what is shared, not what is missing, and offers no reminder for a snapshot', /snapshot/i.test(c) && !/Before the estimated period/.test(c), c.slice(0, 2000));
      await t.shot(b, 'connection');
      t.about('partner37').step('Track my own cycle too');
      t.ok('it is offered', await b.has(/Track my own cycle too/) || /Track my own cycle too/.test(c), c);
      t.about('partner5').step('Delete the snapshot');
      await b.press(/^Delete this snapshot/, btn); await b.settle(600);
      await last(b, /^Delete/); await b.settle(1200);
      t.ok('nothing of Ava is left', !/Ava/.test(await b.text()), await b.text());
      t.about('partner5').step('A code with a wrong letter, and one cut short');
      for (const [bad, what] of [[message.replace(/(CC1.{12})./, '$1' + '~'), 'wrong'], [message.slice(0, -20), 'cut']]) {
        const x = await open({ seed: {}, wait: false });
        await comeIn(x, bad);
        const said = await x.text();
        t.ok(`a ${what} code is refused in words`, /code/i.test(said) && !/You and Ava/.test(said) && /Come in|Enter your partner/.test(said), said);
        if (what === 'cut') await t.shot(x, 'refused');
        await x.close();
      }
      t.about('partner12').step('A period that is late');
      const l = await open({ seed: typical({ cycleDay: 37 }) });
      const late = await snapshot(t, l, []);
      const p = await open({ seed: {}, wait: false });
      await comeIn(p, late.message);
      const said = await read(p, 6);
      t.ok('it says No estimate right now and never late', /No estimate right now/.test(said) && !/late\b|later than/i.test(said), said.slice(0, 1500));
      await t.shot(p, 'late');
      t.about('partner22').ok('the ideas for help are there with or without the switch', /help/i.test(said), said.slice(0, 1500));
      t.about('partner37').step('A phone that tracks opens a code');
      const m = await open({ seed: typical() });
      await m.press('Partner', { ...btn, stay: true }); await m.settle(700);
      await m.press(/I have a code/, btn); await m.settle(700);
      const f = (await m.field());
      await m.focus(f); await m.page.keyboard.insertText(message); await m.settle(400);
      await m.press('Open', btn); await m.settle(1500);
      t.ok('the partner page opens beside their own cycle', /Next period|Ava/.test(await m.text()), await m.text());
      await m.page.reload(); await m.semantics(); await m.settle(1500);
      t.ok('after a restart their own Today opens', /Tab 1 of 4/.test(await m.text()), await m.text());
    },
  },
  {
    name: 'just looking around as a partner', ids: ['partner15', 'partner18', 'partner19', 'partner20', 'partner21', 'partner38'],
    run: async (t, open) => {
      const b = await open({ seed: {}, wait: false });
      await begin(b);
      await b.press(/I have a partner code/, { ...btn, stay: true }); await b.settle(900);
      await b.press('Just look around', btn); await b.settle(1800);
      t.about('partner20').ok('the partner’s pages open without a code', /Have a partner code/.test(await read(b)), await b.text());
      await top(b);
      t.about('partner18');
      await t.shot(b, 'room');
      const pic = async () => (b.pictures++, await b.page.screenshot({ type: 'png', clip: { x: 0, y: 60, width: b.width, height: 300 } })).toString('base64');
      t.about('partner19').step('Touch the room and wait 15 seconds');
      await b.tapAt(195, 250); await b.settle(600); if (!(await b.has(/^Calendar/))) await b.back();
      await sleep(15000);
      const q1 = await pic(); await sleep(1500); const q2 = await pic();
      t.ok('it has fallen asleep: nothing moves', q1 === q2);
      t.about('partner21').step('How can I help?');
      await b.press(/^(How can I help\?|More ways to help)/, btn); await b.settle(900);
      const h = await read(b);
      t.ok('offers with a sentence to say, steps and how to take a no', /Ask first/.test(h) && /If the answer is no|heat pad|hug/i.test(h), h.slice(0, 2000));
      await top(b); await t.shot(b, 'help');
      await b.back().catch(() => {});
      t.about('partner15').step('Learn: ten subjects, open Cramps');
      await b.press(/^Learn/, { ...btn, stay: true }); await b.settle(1000);
      const l = await read(b);
      each(t, l, ['Cramps', /PMS/, /first days/i, /Heavy periods/, /Trying to conceive/i, 'Pregnancy', /After a birth/, /Losing a pregnancy/, 'Menopause', /Looking after yourself/], 'there is');
      await top(b); await t.shot(b, 'learn');
      await b.press(/^Cramps/, btn); await b.settle(900);
      const c1 = await b.text(); await t.shot(b, 'topic');
      await pressIf(b, 'Next', { stay: true }); await b.swipe(-240, { y: 420 });
      t.ok('a book has several cards', (await b.text()) !== c1, c1);
      while (!(await b.has(/^Learn/, btn)) ) await b.back();
      t.about('partner20').step('Start the app again');
      await b.page.reload(); await b.semantics(); await b.settle(1500);
      t.ok('it opens there next time', !(await b.has(/Track my cycle/)) && await b.has(/^Learn/, btn), await b.text());
      t.about('partner18').step('The room at noon and at half past ten in the evening');
      const light = async (h, m) => {
        const at = new Date(); at.setHours(h, m, 0, 0);
        const c = await open({ seed: {}, wait: false, clock: at });
        await begin(c);
        await c.press(/I have a partner code/, { ...btn, stay: true }); await c.settle(900);
        await c.press('Just look around', btn); await c.settle(1800); await top(c); await sleep(2500);
        await t.shot(c, `room-${h}`);
        c.pictures++;
        const png = (await c.page.screenshot({ type: 'png', caret: 'initial' })).toString('base64');
        return c.page.evaluate(async (b64) => { const i = new Image(); i.src = 'data:image/png;base64,' + b64; await i.decode(); const k = document.createElement('canvas'); k.width = 78; k.height = 100; const g = k.getContext('2d'); g.drawImage(i, 0, 0, 78, 169); const d = g.getImageData(0, 0, 78, 100).data; let s = 0; const seen = new Set(); for (let p = 0; p < d.length; p += 4) { s += (d[p] * 2 + d[p + 1] * 5 + d[p + 2]) / 8; seen.add((d[p] >> 4) << 8 | (d[p + 1] >> 4) << 4 | d[p + 2] >> 4); } return { light: Math.round(s / (d.length / 4)), colours: seen.size }; }, png);
      };
      const noon = await light(12, 0), night = await light(22, 30);
      t.ok('the room is drawn by day and by night', noon.colours > 60 && night.colours > 40, JSON.stringify({ noon, night }));
      t.ok('it is clearly darker at night', night.light < noon.light * 0.75, JSON.stringify({ noon, night }));
      t.about('partner38').step('Sharing safely');
      const a = await open({ seed: typical() });
      await a.press('Partner', { ...btn, stay: true }); await a.settle(600);
      await a.press(/^Sharing safely/, btn); await a.settle(700);
      const s = await read(a);
      each(t, s, [/You can share less/, /They may have kept a copy/, /Domestic Abuse|helpline/i], 'it says');
      await top(a); await t.shot(a, 'safely');
      await a.press('Leave', btn); await a.settle(900);
      t.ok('Leave goes to Today', await a.has(/Tab 1 of 4/), await a.screenText());
      await a.page.goBack().catch(() => {}); await a.settle(700);
      t.ok('and Back does not return', !/You can share less/.test(await a.text()), await a.screenText());
    },
  },
  {
    name: 'closed doors and no server', ids: ['partner1', 'partner6', 'partner7', 'partner8', 'partner9', 'partner10', 'partner11', 'partner23', 'partner25', 'partner26', 'partner39'],
    run: async (t, open) => {
      const a = await open({ seed: typical({ prefs: { profileBirthYear: today().getFullYear() - 15 } }) });
      const text = await read(a);
      t.about('partner1').ok('under 18 there is no way into Partner or Together', !/\nTogether\n/.test(text), text.slice(0, 1500));
      const b = await open({ seed: typical() });
      await b.press('Partner', { ...btn, stay: true }); await b.settle(600);
      const hub = await read(b, 5);
      t.about('partner6').ok('nothing about live codes shows in a build without a server', !/Create code|New code|Works once/.test(hub), hub);
      for (const [id, what, no] of [['partner7', 'no safety number', /Safety number/], ['partner8', 'no live updates are promised', /pause or stop at any time/], ['partner9', 'no Pause or Stop', /\nPause\n|\nStop\n/], ['partner11', 'no "Still right?" card', /Still right/], ['partner23', 'no Send a thought', /Send a thought/], ['partner25', 'no space for two', /Turn on/], ['partner26', 'no wishes', /Tonight I would like/], ['partner39', 'no server is named', /server/i]]) t.about(id).ok(what, !no.test(hub), hub);
      t.about('partner10').step('Share a snapshot, then a pregnancy starts');
      await snapshot(t, b, []);
      await home(b);
      await settings(b);
      await b.press(starts('Follow a pregnancy'), btn); await b.settle(600);
      await pressIf(b, 'Confirm switch', { stay: true }); await b.settle(1200);
      await home(b);
      await b.press('Partner', { ...btn, stay: true }); await b.settle(700);
      const p = await b.text();
      t.ok('sharing waits: Continue sharing or Stop sharing', /Sharing is paused/.test(p) && /Continue sharing/.test(p) && /Stop sharing/.test(p), p);
      await t.shot(b, 'paused');
      await b.press(/^Stop sharing/, btn); await b.settle(900);
      t.ok('Stop sharing ends it', !/Sharing is paused/.test(await b.text()), await b.text());
    },
  },
  {
    name: 'Together: cards and evenings', ids: ['partner27', 'partner28', 'partner29', 'partner36', 'partner35'], limit: 600000,
    run: async (t, open) => {
      const a = await open({ seed: typical() });
      await together(a);
      const all = await read(a);
      t.about('partner27');
      each(t, all, ['Choose an evening', 'Easy start', 'Remember when', 'What if', 'Closer', 'Thank you', /^Guess me|Guess me/, /Tonight\?/, /One minute/, /Ten minutes each/, /Massage and warmth/, /Coming up/, /Kept/], 'it has');
      await top(a); await t.shot(a, 'you-two');
      t.about('partner28').step('Easy start: next, turn, keep, write my own');
      await a.press(/^Easy start/, btn); await a.settle(1200);
      const c1 = await a.text(); await t.shot(a, 'card');
      await a.press('Next', { ...btn, stay: true }); await a.settle(700);
      const c2 = await a.text(); t.ok('Next brings another card', c1 !== c2, c2);
      await a.swipe(-280, { y: 380 }); const c3 = await a.text(); t.ok('a card can be pushed aside', c3 !== c2, c3);
      await a.press(/^Turn/, { ...btn, stay: true }); await a.settle(600); await t.shot(a, 'turned');
      await a.press(/^Keep/, { ...btn, stay: true }); await a.settle(500);
      await a.press(/^Write/, { ...btn, stay: true }); await a.settle(700);
      const f = (await a.field());
      if (t.ok('a card of your own can be written', f, await a.dump())) { await a.focus(f); await a.page.keyboard.type('What did you dream as a child?'); await a.settle(300); await a.press('Add it', { ...btn }); await a.settle(900); }
      await out(a);
      t.step('Open the deck again');
      const before = c3;
      await a.press(/^Easy start/, btn); await a.settle(900);
      t.ok('it goes on where it was', (await a.text()) !== c1, before);
      await out(a);
      t.about('partner36').step('Kept');
      await a.press(/^Kept/, btn); await a.settle(700);
      t.ok('the card is there', /Cards you kept/.test(await a.text()), await a.text());
      await t.shot(a, 'kept'); await out(a);
      t.about('partner29').step('Time for two: 10 minutes, Easy, to the end');
      await a.press('Choose an evening', btn); await a.settle(900);
      await a.press(/^About 10 minutes/, btn); await a.press(/^Easy\./, btn);
      await a.press('Deal the cards', btn); await a.settle(1800);
      await t.shot(a, 'evening-1');
      let n = 0; const cards = [];
      for (; n < 8; n++) {
        cards.push(await a.screenText());
        if (/keep a line|A line about tonight|One line/i.test(cards.at(-1))) break;
        const nx = (await a.tree()).filter((x) => x.role === 'button' && x.seen && /^(Next|Skip)/.test(x.label))[0];
        if (!nx) break; await a.tapAt(nx.x + nx.w / 2, nx.y + nx.h / 2); await a.settle(1400);
        if (n === 1) await t.shot(a, 'evening-2');
      }
      t.ok('three cards, then the end', n === 3, `${n}: ${cards.at(-1)}`);
      await t.shot(a, 'evening-end');
      const line = (await a.tree()).filter((x) => x.role === 'button' && x.seen && /line/i.test(x.label))[0];
      if (line) { await a.tapAt(line.x + line.w / 2, line.y + line.h / 2); await a.settle(600); }
      const fl = (await a.field());
      if (t.ok('a line can be kept', fl, await a.dump())) { await a.focus(fl); await a.page.keyboard.type('We laughed about the boat'); await a.settle(300); await a.press(/^Keep it/, { ...btn, stay: true }); await a.settle(900); }
      await pressIf(a, 'Done', { stay: true }); await out(a);
      await a.press(/^Kept/, btn); await a.settle(700);
      t.about('partner36').ok('the line is under Kept', /We laughed about the boat/.test(await a.text()), await a.text());
      await a.press(/^Remove all of these/, btn).catch(() => {}); await a.settle(500); await last(a, /^Remove/).catch(() => {}); await a.settle(600);
      t.ok('all can be removed', !/We laughed about the boat/.test(await a.text()), await a.text());
      await out(a);
      t.about('partner35').step('Coming up: a picnic with a day');
      await a.press(/^Coming up/, btn); await a.settle(700);
      await a.press(/^Add a plan or a day/, btn); await a.settle(700);
      const pf = (await a.field());
      await a.focus(pf); await a.page.keyboard.type('Picnic by the river'); await a.settle(300);
      await a.press(/^Pick a day/, btn); await a.settle(700); await t.shot(a, 'pick-day');
      const day = (await a.tree()).filter((x) => x.role === 'button' && x.seen && (x.label.includes(long(add(today(), 2)).split(', ')[1]) || x.label.startsWith(long(add(today(), 2))))).pop() ?? (await a.tree()).filter((x) => x.role === 'button' && x.seen && new RegExp(`\\b${add(today(), 2).getDate()}\\b`).test(x.label)).pop();
      if (day) { await a.tapAt(day.x + day.w / 2, day.y + day.h / 2); await a.settle(500); }
      for (const w of ['OK', 'Done', 'Choose', 'Set']) if (await a.has(w, btn) && !(await a.has('Picnic by the river', { role: 'field' }) && w === 'Done')) { await a.press(w, { ...btn, stay: true }).catch(() => {}); break; }
      await a.press('Save', btn); await a.settle(900);
      t.ok('it stands under Coming up with its day', /Picnic by the river/.test(await a.text()) && /in \d+ days|tomorrow/i.test(await a.text()), await a.text());
      await t.shot(a, 'plans');
    },
  },
  {
    name: 'Together: games', ids: ['partner30', 'partner31', 'partner32', 'partner33', 'partner34'], limit: 600000,
    run: async (t, open) => {
      const a = await open({ seed: typical() });
      await together(a);
      t.about('partner30').step('Guess me: a whole game');
      await a.press(/^Guess me/, btn); await a.settle(800);
      await a.press('Start', { ...btn, stay: true }); await a.settle(900);
      await t.shot(a, 'guess');
      let rounds = 0, opened = 0;
      for (let i = 0; i < 60; i++) {
        const s = await a.screenText();
        if (/What you two picked/.test(s)) break;
        const next = (await a.tree()).filter((x) => x.role === 'button' && x.seen && x.disabled !== 'true' && /^(Hide my pick|I have the phone|Open both|Swap and go on|See all five|Next)/.test(x.label))[0];
        if (next) { if (/Open both/.test(next.label)) { opened++; } if (/Swap|See all/.test(next.label)) rounds++; await a.tapAt(next.x + next.w / 2, next.y + next.h / 2); await a.settle(800); if (opened === 1 && /The same|Tell me more|Picked/.test(await a.text())) await t.shot(a, 'both-open'); continue; }
        const pic = (await a.tree()).filter((x) => x.role === 'button' && x.seen && !/^(Close|Both|None of these)/.test(x.label) && x.y > 200)[0];
        if (!pic) break; await a.tapAt(pic.x + pic.w / 2, pic.y + pic.h / 2); await a.settle(500);
      }
      t.ok('five questions, then what you two picked, without a score', opened === 5 && /What you two picked/.test(await a.text()), `${opened} opened, ${rounds} rounds: ${await a.screenText()}`);
      await t.shot(a, 'guess-end'); await out(a);
      t.about('partner31').step('Tonight?: at home, tired, nothing; both say yes to the first, no to the rest');
      await a.press(/^Tonight\?/, btn); await a.settle(700);
      await a.press(/^At home/, btn); await a.press(/^Tired/, btn); await a.press(/^Nothing/, btn);
      await a.press('Show us some ideas', btn); await a.settle(1000);
      await t.shot(a, 'tonight');
      let answered = 0; const first = [];
      for (let i = 0; i < 40; i++) {
        const s = await a.screenText();
        if (/You both like|Nothing matched/.test(s)) break;
        const pass = (await a.tree()).filter((x) => x.role === 'button' && x.seen && /^I have the phone/.test(x.label))[0];
        if (pass) { await a.tapAt(pass.x + pass.w / 2, pass.y + pass.h / 2); await a.settle(700); answered = 0; continue; }
        const want = answered === 0 ? /^Yes/ : /^(No|Not)/;
        const b = (await a.tree()).filter((x) => x.role === 'button' && x.seen && want.test(x.label))[0] ?? (await a.tree()).filter((x) => x.role === 'button' && x.seen && /^(Yes|No)/.test(x.label)).pop();
        if (!b) break; if (answered === 0) first.push(s); await a.tapAt(b.x + b.w / 2, b.y + b.h / 2); answered++; await a.settle(700);
      }
      const e = await a.text();
      t.ok('only what both liked is shown', /You both like/.test(e), `${first.length}: ${e}`);
      await t.shot(a, 'both-like'); await out(a);
      t.about('partner32').step('One minute: two thumbs, then lift one');
      await a.press(/^One minute/, btn); await a.settle(1000);
      const y = a.height * 0.772, left = a.width * 0.243, right = a.width * 0.757;
      await Promise.all([a.finger([[left, y]], { hold: 6000, id: 41 }), (async () => { await sleep(120); await a.finger([[right, y]], { hold: 5600, id: 42 }); })(), (async () => { await sleep(4500); await t.shot(a, 'two-thumbs'); t.ok('with both thumbs down it breathes', /Breathe (in|out)/.test(await a.screenText()), await a.screenText()); })()]);
      await a.settle(500);
      await a.press('Hands-free', { ...btn, stay: true }); await sleep(3000);
      t.ok('Hands-free runs without holding', /Breathe (in|out)|Pause/.test(await a.screenText()), await a.screenText());
      await out(a);
      t.about('partner33').step('Ten minutes each: 5 minutes, just listen, swap');
      await a.press(/^Ten minutes each/, btn); await a.settle(700);
      await a.press(/^5 minutes/, btn); await pressIf(a, 'Start'); await a.settle(500);
      await pressIf(a, /^Just listen/); await a.settle(700); await pressIf(a, 'Start');
      await t.shot(a, 'listen');
      const l = await a.text();
      t.ok('it shows how far the turn is and can swap early', /Swap|How far this turn is/.test(l), l);
      if (await pressIf(a, /^Swap/)) { t.ok('then the other one talks', /Now the other one talks|What would you like/.test(await a.text()), await a.text()); }
      await out(a);
      t.about('partner34').step('Massage and warmth');
      await a.press(/^Massage and warmth/, btn); await a.settle(700);
      const m = await read(a);
      each(t, m, [/Would this feel good, or not today/, /Five minutes for shoulders/, /A hand, properly held/, /Something warm/, /Cat stretch/], 'it has');
      await t.shot(a, 'massage');
    },
  },
];
void isOn; void onShelf; void tab;
