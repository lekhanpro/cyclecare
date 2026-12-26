// The home page. The words, pictures and answers are all in the HTML; this
// adds the clay ring (coil.min.js) and the app's own reader and forecast
// (demo.min.js), each fetched only when the page is quiet and they are wanted.
(() => {
  const root = document.documentElement, $ = (s, o = document) => o.querySelector(s), $$ = (s, o = document) => [...o.querySelectorAll(s)];
  const less = matchMedia('(prefers-reduced-motion: reduce)');
  const KEY = 'cc-still';
  let saved = null;
  try { saved = localStorage.getItem(KEY); } catch {}
  let calm = saved ? saved === '1' : less.matches, coil = null, asked = false;

  const load = (src) => new Promise((ok, no) => {
    const s = document.createElement('script');
    s.src = src; s.onload = ok; s.onerror = no;
    document.head.append(s);
  });

  // ── Still or moving ──────────────────────────────────────────────────────
  const button = $('[data-calm]');
  function mode() {
    root.classList.toggle('calm', calm);
    root.classList.toggle('live3d', !calm && !!coil);
    if (button) { button.hidden = false; button.textContent = calm ? 'Moving version' : 'Still version'; }
    if (!calm) want3d();
    coil?.measure();
  }
  button?.addEventListener('click', () => {
    calm = !calm;
    try { localStorage.setItem(KEY, calm ? '1' : '0'); } catch {}
    mode();
  });
  less.addEventListener('change', () => { if (saved === null) { calm = less.matches; mode(); } });

  const files = document.body.dataset;
  async function want3d() {
    if (asked) return;
    const c = navigator.connection;
    if (c?.saveData || (navigator.deviceMemory ?? 8) < 3 || !window.WebGL2RenderingContext) return;
    asked = true;
    try {
      await load(files.coil);
      const canvas = $('#coil');
      const api = window.coilKit.start(canvas, {
        onReady() {
          coil = api ?? coil;
          if (calm || !coil) return;
          root.classList.add('live3d');
          sync();
          setTimeout(() => scrollY < innerHeight / 2 && coil.nudge(), 500);
        },
        onFail() { coil = null; root.classList.remove('live3d'); },
      });
      coil = api;
    } catch { asked = false; }
  }

  // ── The range, from the app's forecast ───────────────────────────────────
  const HISTORY = [[28, 28, 29, 28, 28, 28], [27, 30, 28, 31, 26, 29], [24, 35, 29, 41, 26, 33]];
  let cycles = [...HISTORY[1]], before = null;
  const out = $('[data-range]'), why = $('[data-why]'), slider = $('#lastlen');
  const list = (a) => `${a.slice(0, -1).join(', ')} and ${a.at(-1)}`;
  function forecast(changed) {
    if (!window.cyclecare) return;
    const f = JSON.parse(window.cyclecare.forecast(cycles, 24));
    const text = f.unknown !== undefined ? 'No range right now' : `Day ${f.from} to day ${f.to}`;
    out.textContent = text;
    const wide = f.unknown !== undefined ? 0 : f.to - f.from + 1;
    why.replaceChildren();
    if (f.unknown !== undefined) why.append(f.unknown);
    else {
      const b = document.createElement('b');
      b.textContent = f.word;
      const how = changed && before && wide !== before
        ? `The last cycle was ${cycles.at(-1)} days, so the range ${wide > before ? 'grew' : 'shrank'} from ${before} days to ${wide}. `
        : `From six cycles of ${list(cycles)} days. `;
      why.append(how, b, ' confidence.');
      before = wide;
      coil?.set('range', { today: 24, from: f.from, to: Math.min(f.to, 44) });
      coil?.roll((f.likely - f.from + .5) / wide);
    }
  }
  $$('[name=vary]').forEach((r) => r.addEventListener('change', () => {
    cycles = [...HISTORY[r.value]]; before = null;
    slider.value = cycles.at(-1); $('[data-last]').textContent = `${slider.value} days`;
    demo().then(() => forecast(false));
  }));
  slider?.addEventListener('input', () => {
    cycles[5] = +slider.value; $('[data-last]').textContent = `${slider.value} days`;
    demo().then(() => forecast(true));
  });

  // ── The sentence, read by the app's reader ───────────────────────────────
  const words = $('#words'), found = $('[data-found]');
  const el = (tag, text, cls) => { const n = document.createElement(tag); if (text) n.textContent = text; if (cls) n.className = cls; return n; };
  const HOW = ['', 'light', 'medium', 'strong'];
  const SYMBOL = { medicineName: 'medicine', medicineDose: 'medicine', sleepHours: 'sleep', waterMl: 'water', exerciseMinutes: 'walking' };
  let last = '';
  function read() {
    if (!window.cyclecare || words.value === last) return;
    last = words.value;
    const r = JSON.parse(window.cyclecare.read(last)), box = document.createDocumentFragment();
    if (r.urgent) {
      const h = el('div', '', 'help');
      h.append(el('h3', r.urgent.title), ...r.urgent.body.map((t) => el('p', t)));
      box.append(h);
    }
    const ul = el('ul');
    for (const e of r.entries.slice(0, 8)) {
      const li = el('li'), text = el('span'), name = e.symbol ?? SYMBOL[e.id];
      if (name) { const i = new Image(52, 52); i.alt = ''; i.src = `/assets/symbols/${name}.svg`; li.append(i); }
      text.append(el('b', e.label), [e.field, HOW[e.level ?? 0]].filter(Boolean).join(', '));
      li.append(text); ul.append(li);
    }
    if (r.entries.length) box.append(ul);
    if (r.day) box.append(el('p', `For another day, because you said “${r.day}”.`));
    if (r.no.length) box.append(el('p', `Not recorded, because you said no: ${r.no.join(', ').toLowerCase()}.`));
    // Beside a warning, nothing about words it did not know.
    if (!r.urgent) for (const u of r.unknown) box.append(el('p', `“${u.words}”: not understood. It never guesses.`));
    if (r.problem) box.append(el('p', r.problem));
    if (!box.childNodes.length) box.append(el('p', last.trim() ? 'Nothing to record in that.' : 'Write how today was, and it appears here.'));
    found.replaceChildren(box);
    // Nothing playful beside a warning.
    coil?.say(r.urgent ? [] : r.entries.map((e) => e.id), !r.urgent && r.unknown.length > 0);
  }
  let wait = 0;
  words?.addEventListener('input', () => { clearTimeout(wait); wait = setTimeout(() => demo().then(read), 220); });
  $$('[data-try]').forEach((b) => b.addEventListener('click', () => { words.value = b.dataset.try; demo().then(read); }));
  $('[data-say]')?.addEventListener('submit', (e) => e.preventDefault());

  let ready = null;
  const demo = () => (ready ??= load(files.demo).then(() => { $('[data-air]').hidden = false; }).catch((e) => { ready = null; throw e; }));

  // ── Stages ───────────────────────────────────────────────────────────────
  function stage() {
    const v = $('[name=stage]:checked')?.value;
    $$('[data-stage]').forEach((d) => d.classList.toggle('on', d.dataset.stage === v));
    coil?.set('stage', v);
  }
  $$('[name=stage]').forEach((r) => r.addEventListener('change', stage));
  stage();

  function sync() { stage(); if (window.cyclecare) { forecast(false); last = ''; read(); } }

  // ── The year pot rises as its scene is scrolled ──────────────────────────
  const year = $('.year');
  let tick = 0;
  const onScroll = () => { tick = 0;
    const r = year.getBoundingClientRect(), vh = innerHeight;
    if (r.top > vh * 1.5 || r.bottom < -vh) return;
    coil?.set('year', Math.min(1, Math.max(0, (vh * .35 - r.top) / Math.max(1, r.height - vh) * 1.12)));
  };
  addEventListener('scroll', () => { tick ||= requestAnimationFrame(onScroll); }, { passive: true });

  // Before the reader is wanted, not before the page is.
  const near = new IntersectionObserver((es) => {
    if (es.some((e) => e.isIntersecting)) { near.disconnect(); demo().then(sync).catch(() => {}); }
  }, { rootMargin: '900px' });

  const idle = window.requestIdleCallback ?? ((f) => setTimeout(f, 300));
  const begin = () => idle(() => { mode(); near.observe($('.range')); near.observe($('.tell')); }, { timeout: 1800 });
  document.readyState === 'complete' ? begin() : addEventListener('load', begin);
  root.classList.toggle('calm', calm);
})();
