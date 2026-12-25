// CycleCare website. No libraries, no network calls, no storage.
"use strict";
(() => {
const root = document.documentElement;
root.classList.add("js");
const $ = (s, el = document) => el.querySelector(s);
const $$ = (s, el = document) => [...el.querySelectorAll(s)];
const still = matchMedia("(prefers-reduced-motion: reduce)");
const clamp = (v, a, b) => Math.min(b, Math.max(a, v));

// One loop drives every spring and stops when they have all settled. A spring
// keeps its speed when its target changes, so interrupting one never jerks.
const running = new Set();
let last = 0;
function frame(now) {
  const dt = Math.min(0.032, (now - last) / 1000 || 0.016);
  last = now;
  for (const s of running) s.step(dt);
  if (running.size) requestAnimationFrame(frame);
}
function spring(x, draw, k = 260, c = 30, rest = 0.002) {
  const s = {
    x, v: 0, to: x,
    set(to) {
      s.to = to;
      if (still.matches) return s.jump(to);
      if (!running.size) { last = performance.now(); requestAnimationFrame(frame); }
      running.add(s);
    },
    jump(to) { s.x = s.to = to; s.v = 0; running.delete(s); draw(to); },
    step(dt) {
      for (let i = 0; i < 4; i++) {
        s.v += (k * (s.to - s.x) - c * s.v) * dt / 4;
        s.x += s.v * dt / 4;
      }
      if (Math.abs(s.to - s.x) < rest && Math.abs(s.v) < rest * 10) return s.jump(s.to);
      draw(s.x);
    },
  };
  return s;
}

// Menu: Escape, a click outside or a chosen link closes it.
const menu = $(".menu");
if (menu) {
  const close = () => { menu.open = false; };
  addEventListener("keydown", (e) => {
    if (e.key === "Escape" && menu.open) { close(); $("summary", menu).focus(); }
  });
  addEventListener("click", (e) => {
    if (menu.open && (!menu.contains(e.target) || e.target.closest("a"))) close();
  });
}

// ── The ring ──────────────────────────────────────────────────────────────
const dial = $("[data-dial]");
if (dial) {
  const N = 28, STEP = 360 / N, SPREAD = 2;
  const hero = dial.closest(".hero"), lens = $(".lens", dial), knob = $(".knob", dial);
  const input = $("#day"), hit = $(".hit", dial);
  const names = { menstrual: "Period", follicular: "Follicular phase", ovulation: "Ovulation, estimated", luteal: "Luteal phase" };
  const phaseOf = (d) => d <= 5 ? "menstrual" : d < 15 ? "follicular" : d === 15 ? "ovulation" : "luteal";
  const angle = spring(22.5 * STEP, (a) => { knob.style.transform = `rotate(${a}deg)`; }, 320, 32, 0.02);
  let day = 23, dragging = false;

  const show = (d) => {
    day = d;
    const phase = phaseOf(d);
    const lo = Math.max(0, N + 1 - SPREAD - d), hi = N + 1 + SPREAD - d;
    const inPeriod = d <= 5;
    $("[data-top]", dial).textContent = inPeriod ? "Period" : "Period likely in";
    $("[data-num]", dial).textContent = inPeriod ? `Day ${d}` : `${lo} to ${hi}`;
    $("[data-unit]", dial).textContent = inPeriod ? "recorded" : "days";
    $("[data-phase-name]", dial).textContent = names[phase];
    $("[data-day]", dial).textContent = `Day ${d} of ${N}`;
    $$("[data-i]", dial).forEach((el) => el.classList.toggle("on", el.dataset.i === phase));
    $$(".arc", dial).forEach((el) => el.classList.toggle("on", el.dataset.p === phase));
    hero.dataset.phase = phase;
    input.value = d;
    input.setAttribute("aria-valuetext", `Day ${d}, ${names[phase].toLowerCase()}. ` + (inPeriod ? "" : `Period likely in ${lo} to ${hi} days.`));
  };
  // The short way round, so 28 to 1 never spins the whole ring back.
  const near = (a) => a + 360 * Math.round((angle.x - a) / 360);
  const settle = () => angle.set(near((day - 0.5) * STEP));

  const follow = (e) => {
    const r = lens.getBoundingClientRect();
    const a = Math.atan2(e.clientY - r.top - r.height / 2, e.clientX - r.left - r.width / 2) * 180 / Math.PI + 90;
    const d = Math.floor(((a % 360) + 360) % 360 / STEP) + 1;
    angle.set(near(a));
    if (d !== day) show(clamp(d, 1, N));
  };
  hit.addEventListener("pointerdown", (e) => {
    if (e.button) return;
    dragging = true;
    hit.setPointerCapture(e.pointerId);
    lens.classList.add("dragging");
    follow(e);
  });
  hit.addEventListener("pointermove", (e) => { if (dragging) follow(e); });
  const end = () => { if (dragging) { dragging = false; lens.classList.remove("dragging"); settle(); } };
  hit.addEventListener("pointerup", end);
  hit.addEventListener("pointercancel", end);
  input.addEventListener("input", () => { show(+input.value); settle(); });
  input.value = 23;
  show(23);
}

// ── How much do your cycles vary? ─────────────────────────────────────────
const lab = $("[data-lab]");
if (lab) {
  const sets = [[28, 29, 28, 27, 28, 28], [27, 30, 28, 31, 26, 29], [24, 33, 27, 37, 29, 35]];
  // The app's rule, from docs/prediction-evaluation.md: recent cycles weigh
  // more, and the range is a nominal 80% interval held to 1 to 10 days.
  const estimate = (c) => {
    const n = c.length, w = c.map((_, i) => 0.5 ** ((n - 1 - i) / 6));
    const L = Math.round(c.reduce((s, x, i) => s + x * w[i], 0) / w.reduce((a, b) => a + b));
    const mean = c.reduce((a, b) => a + b) / n;
    const sd = Math.max(1, Math.sqrt(c.reduce((s, x) => s + (x - mean) ** 2, 0) / (n - 1)));
    const R = clamp(Math.ceil(1.2816 * sd * Math.sqrt(1 + 1 / n)), 1, 10);
    return { L, R, conf: R <= 2 ? "High" : R <= 4 ? "Moderate" : "Low" };
  };
  const date = (n) => new Intl.DateTimeFormat("en-GB", { day: "numeric", month: "long", timeZone: "UTC" }).format(Date.UTC(2026, 5, n));
  const strip = $("[data-days]"), pill = $(".seg-pill", lab), rows = $$(".row", lab);
  for (let d = 0; d < 42; d++) strip.append(document.createElement("i"));
  const cells = [...strip.children];
  const paint = () => cells.forEach((el, i) => {
    const off = Math.abs(i + 1 - mid.x), o = clamp(half.x + 1 - off, 0, 1);
    el.style.setProperty("--o", (o * (1 - 0.55 * off / (half.x + 1))).toFixed(3));
  });
  const mid = spring(29, paint, 170, 24), half = spring(3, paint, 170, 20);
  const dots = rows.map((r, i) => spring(sets[1][i], (x) => r.style.setProperty("--d", x.toFixed(3)), 150 + i * 14, 20));
  const slide = spring(1, (x) => { pill.style.transform = `translateX(${x * 100}%)`; }, 380, 34);
  const pick = (k, now) => {
    const { L, R, conf } = estimate(sets[k]);
    // The chart counts days after the last start; 1 June plus L days is June L + 1.
    const go = now ? "jump" : "set";
    mid[go](L); half[go](R); slide[go](k);
    dots.forEach((s, i) => s[go](sets[k][i]));
    rows.forEach((r, i) => { $("b", r).textContent = sets[k][i]; });
    cells.forEach((el, i) => el.classList.toggle("mid", i === L - 1));
    $("[data-dates]", lab).textContent = `${date(L + 1 - R)} to ${date(L + 1 + R)}`;
    $("[data-likely]", lab).textContent = date(L + 1);
    $("[data-conf]", lab).textContent = conf;
  };
  $$("input", lab).forEach((r) => r.addEventListener("change", () => pick(+r.value)));
  pick(+($("input:checked", lab) || { value: 1 }).value, true);
}

// ── Two phones ────────────────────────────────────────────────────────────
const pair = $("[data-pair]");
if (pair) {
  const feed = $(".feed", pair), partner = $(".partner", pair);
  const cards = $$(".card", feed).map((el) => {
    const c = { el, box: $(`[name=${el.dataset.c}]`, pair) };
    const draw = () => {
      el.style.opacity = clamp(c.o.x, 0, 1).toFixed(3);
      el.style.transform = `translateY(${c.y.x.toFixed(2)}px) scale(${(0.92 + 0.08 * c.o.x).toFixed(4)})`;
    };
    c.o = spring(+c.box.checked, () => c.y && draw(), 260, 26);
    c.y = spring(0, draw, 230, 25, 0.05);
    return c;
  });
  const lay = (now) => {
    let y = 0;
    for (const c of cards) {
      const on = c.box.checked;
      // A hidden card waits where it will next appear, so it never flies in.
      if (on && c.o.x < 0.02 && !c.o.to) c.y.jump(y);
      if (on) { c.y[now ? "jump" : "set"](y); y += c.el.offsetHeight + 10; }
      c.o[now ? "jump" : "set"](+on);
      c.el.inert = !on;
      c.el.setAttribute("aria-hidden", !on);
    }
    feed.classList.toggle("none", !cards.some((c) => c.box.checked));
  };
  feed.classList.add("live");
  const room = () => {
    feed.style.height = cards.reduce((h, c) => h + c.el.offsetHeight + 10, 0) + "px";
    lay(true);
  };
  room();
  new ResizeObserver(room).observe(partner);
  pair.addEventListener("change", () => lay());
}

// ── Stages: tabs with arrow keys ──────────────────────────────────────────
const tabs = $("[data-tabs]");
if (tabs) {
  const btns = $$("[aria-controls]", tabs);
  const choose = (b, focus) => {
    btns.forEach((x) => {
      const on = x === b;
      x.setAttribute("aria-selected", on);
      x.tabIndex = on ? 0 : -1;
      document.getElementById(x.getAttribute("aria-controls")).classList.toggle("on", on);
    });
    if (focus) b.focus();
  };
  btns.forEach((b, i) => {
    b.setAttribute("role", "tab");
    const panel = document.getElementById(b.getAttribute("aria-controls"));
    panel.setAttribute("role", "tabpanel");
    b.addEventListener("click", () => choose(b));
    b.addEventListener("keydown", (e) => {
      const n = btns.length;
      const to = { ArrowDown: i + 1, ArrowRight: i + 1, ArrowUp: i - 1, ArrowLeft: i - 1, Home: 0, End: n - 1 }[e.key];
      if (to === undefined) return;
      e.preventDefault();
      choose(btns[(to + n) % n], true);
    });
  });
  choose(btns[0]);
}

// ── Garden: stems lean away from the pointer and swing back ───────────────
const garden = $(".garden");
if (garden && !still.matches) {
  const plants = $$(".plant", garden).map((el, i) => ({
    x: +el.dataset.x, lean: +el.dataset.lean,
    s: spring(+el.dataset.lean, (a) => { el.style.transform = `rotate(${a.toFixed(2)}deg)`; }, 60 + (i % 5) * 9, 5.5, 0.05),
  }));
  let px = null;
  garden.addEventListener("pointermove", (e) => {
    const p = new DOMPoint(e.clientX, e.clientY).matrixTransform(garden.getScreenCTM().inverse());
    const push = px === null ? 0 : clamp((p.x - px) * 0.9, -16, 16);
    px = p.x;
    for (const q of plants) {
      const near = Math.max(0, 1 - Math.abs(q.x - p.x) / 110);
      if (near) { q.s.v += push * near * 7; q.s.set(q.lean); }
    }
  });
  garden.addEventListener("pointerleave", () => { px = null; });
}
})();
