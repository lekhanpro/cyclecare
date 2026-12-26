// The home page. Every word, picture and default answer is in the HTML; this
// switches the phones' screens and runs the app's own reader and forecast
// (demo.min.js), which is fetched only when somebody gets near them.
(() => {
  const $ = (s, o = document) => o.querySelector(s), $$ = (s, o = document) => [...o.querySelectorAll(s)];
  const still = matchMedia('(prefers-reduced-motion: reduce)');

  // ── Phones that change screen ────────────────────────────────────────────
  $$('[data-switch]').forEach((set) => {
    const device = $(`[data-device=${set.dataset.switch}]`), inputs = $$('input', set);
    let at = inputs.findIndex((i) => i.checked);
    const show = (turn) => {
      const next = inputs.findIndex((i) => i.checked), value = inputs[next].value;
      $$('[data-screen]', device).forEach((s) => s.classList.toggle('on', s.dataset.screen === value));
      $$('[data-stage]').forEach((d) => set.dataset.switch === 'stage' && d.classList.toggle('on', d.dataset.stage === value));
      // The phone leans the way you went, and settles.
      if (turn && !still.matches && next !== at) {
        const way = next > at ? 1 : -1;
        device.animate([{ transform: 'none' }, { transform: `rotateY(${way * -13}deg) scale(.985)`, offset: .28 }, { transform: 'none' }],
          { duration: 620, easing: 'cubic-bezier(.3,0,.2,1)' });
      }
      at = next;
    };
    set.addEventListener('change', () => show(true));
    show(false);
  });

  // ── The opening phones follow the pointer a little ───────────────────────
  const trio = $('[data-trio]');
  if (trio && matchMedia('(hover:hover) and (pointer:fine)').matches) {
    let x = 0, y = 0, tx = 0, ty = 0, raf = 0;
    const step = () => {
      x += (tx - x) * .07; y += (ty - y) * .07;
      trio.style.setProperty('--mx', x.toFixed(3)); trio.style.setProperty('--my', y.toFixed(3));
      raf = Math.abs(tx - x) + Math.abs(ty - y) > .004 ? requestAnimationFrame(step) : 0;
    };
    $('.hero').addEventListener('pointermove', (e) => {
      if (still.matches) return;
      tx = e.clientX / innerWidth * 2 - 1; ty = e.clientY / innerHeight * 2 - 1;
      raf ||= requestAnimationFrame(step);
    });
  }

  // ── The locked phone turns to face you, once ─────────────────────────────
  const film = $('[data-film]');
  if (film && !still.matches && !navigator.connection?.saveData) {
    // Fetched a little before it is wanted. The still picture steps aside
    // for the first frame while nobody is looking.
    const watch = (options, then) => {
      const o = new IntersectionObserver((es) => { if (es.some((e) => e.isIntersecting)) { o.disconnect(); then(); } }, options);
      o.observe(film);
    };
    watch({ rootMargin: '900px' }, () => {
      film.addEventListener('loadeddata', () => { if (film.getBoundingClientRect().top > innerHeight) film.removeAttribute('poster'); }, { once: true });
      film.preload = 'auto';
    });
    watch({ threshold: .5 }, () => film.play().catch(() => {}));
  }

  // ── The range, from the app's forecast ───────────────────────────────────
  const HISTORY = [[28, 28, 29, 28, 28, 28], [27, 30, 28, 31, 26, 29], [24, 35, 29, 41, 26, 33]];
  let cycles = [...HISTORY[1]], before = null;
  const out = $('[data-range]'), why = $('[data-why]'), slider = $('#lastlen'), days = $$('[data-grid] i');
  const list = (a) => `${a.slice(0, -1).join(', ')} and ${a.at(-1)}`;
  const date = (n) => (n <= 30 ? `${n} June` : `${n - 30} July`);
  function forecast(changed) {
    if (!window.cyclecare) return;
    const f = JSON.parse(window.cyclecare.forecast(cycles, 24)), none = f.unknown !== undefined;
    out.textContent = none ? 'No range right now' : `${date(f.from)} to ${date(f.to)}`;
    days.forEach((d, i) => d.classList.toggle('est', !none && i + 1 >= f.from && i + 1 <= f.to));
    why.replaceChildren();
    if (none) { why.append(f.unknown); return; }
    const b = document.createElement('b'), wide = f.to - f.from + 1;
    b.textContent = f.word;
    const how = changed && before && wide !== before
      ? `The last cycle was ${cycles.at(-1)} days, so the range ${wide > before ? 'grew' : 'shrank'} from ${before} days to ${wide}. `
      : `Likely start, from six cycles of ${list(cycles)} days. `;
    why.append(how, b, ' confidence.');
    before = wide;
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
  let last = words?.value;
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
  }
  let wait = 0;
  words?.addEventListener('input', () => { clearTimeout(wait); wait = setTimeout(() => demo().then(read), 220); });
  $$('[data-try]').forEach((b) => b.addEventListener('click', () => { words.value = b.dataset.try; demo().then(read); }));
  $('[data-say]')?.addEventListener('submit', (e) => e.preventDefault());

  let ready = null;
  const demo = () => (ready ??= new Promise((ok, no) => {
    const s = document.createElement('script');
    s.src = document.body.dataset.demo; s.onload = ok; s.onerror = no;
    document.head.append(s);
  }).catch((e) => { ready = null; throw e; }));
  const near = new IntersectionObserver((es) => {
    if (es.some((e) => e.isIntersecting)) { near.disconnect(); demo().then(() => { read(); forecast(false); }).catch(() => {}); }
  }, { rootMargin: '700px' });
  near.observe($('#say-it')); near.observe($('#range'));
})();
