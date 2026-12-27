const root = document.documentElement;
const $ = (s, el = document) => el.querySelector(s), $$ = (s, el = document) => [...el.querySelectorAll(s)];
const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v)), lerp = (a, b, t) => a + (b - a) * t;
const io = (t) => { t = clamp(t); return t * t * t * (t * (6 * t - 15) + 10); };
const part = (t, a, b) => clamp((t - a) / (b - a));
const back = (t, c = 1.2) => (t >= 1 ? 1 : t <= 0 ? 0 : 1 + (c + 1) * (t - 1) ** 3 + c * (t - 1) ** 2);
// cubic-bezier(.55, 0, .35, 1), solved once into a table
const walk = (() => {
  const X = (t) => 3 * (1 - t) ** 2 * t * .55 + 3 * (1 - t) * t * t * .35 + t ** 3, Y = (t) => 3 * (1 - t) * t * t + t ** 3, T = [];
  for (let i = 0; i <= 64; i++) { let a = 0, b = 1; for (let k = 0; k < 18; k++) { const m = (a + b) / 2; X(m) < i / 64 ? (a = m) : (b = m); } T.push(Y(a)); }
  return (t) => { t = clamp(t) * 64; const i = Math.min(63, Math.floor(t)); return lerp(T[i], T[i + 1], t - i); };
})();
const DATA = JSON.parse($("#data").textContent), M = DATA.manifest;
const full = root.dataset.tier === "full";
const dark = () => root.dataset.theme === "dark";
const lin = (c) => (c <= .04045 ? c / 12.92 : ((c + .055) / 1.055) ** 2.4);
const hex = (h) => [1, 3, 5].map((i) => parseInt(h.slice(i, i + 2), 16) / 255);
const hexl = (h) => hex(h).map(lin);
const fileOf = (key) => (DATA.files[key] ? DATA.art + DATA.files[key] : null);

// One clock. Read the scroll once, move the pictures towards it, then sleep. The scroll itself is never touched.
const scenes = [];
let awake = false, last = 0, stirred = performance.now();
const stats = { on: false, gap: [], ms: [], draws: 0 };
function wake() { if (!awake) { awake = true; last = performance.now(); requestAnimationFrame(tick); } }
function tick(now) {
  const dt = clamp(now - last, 1, 60), y = scrollY, t0 = performance.now(); let busy = false;
  if (stats.on) stats.gap.push(now - last);
  watch(now - last); last = now;
  for (const s of scenes) busy = s.frame(y, dt, now) || busy;
  if (stats.on) stats.ms.push(performance.now() - t0);
  if (busy) requestAnimationFrame(tick); else awake = false;
}
const follow = (v, to, dt, tau = 85) => { const n = to + (v - to) * Math.exp(-dt / tau); return Math.abs(n - to) < 4e-4 ? to : n; };
// The room breathes (steam, flame, water) only while somebody is there.
const present = (now) => now - stirred < 20000 && !document.hidden;
const stir = () => { stirred = performance.now(); wake(); };
for (const e of ["scroll", "pointermove", "keydown", "touchstart"]) addEventListener(e, stir, { passive: true });
document.addEventListener("visibilitychange", () => { if (!document.hidden) stir(); });

// Watchdog: if frames come slowly, first draw fewer pixels, then draw no 3D.
const slow = { list: [], scale: 1, off: false };
function watch(gap) {
  if (gap > 200) return;
  slow.list.push(gap);
  if (slow.list.length < 50) return;
  const m = slow.list.sort((a, b) => a - b)[25]; slow.list = [];
  if (m > 26 && !stats.hold) { if (slow.scale > .6) { slow.scale -= .25; resize(); } else slow.off = true; }
}
let VW = 1, VH = 1, tall = false;
const listeners = [];
function resize() {
  const st = $(".scene .stage"); VW = st.clientWidth; VH = st.clientHeight; tall = VW / VH <= .95;
  for (const f of listeners) f(); wake();
}
const topOf = (el) => el.getBoundingClientRect().top + scrollY;
// Moves an element's box onto four corners of the screen, in true perspective.
function onto(el, q) {
  const w = el.offsetWidth, h = el.offsetHeight, L = el.offsetLeft, T = el.offsetTop, [a, b, c, d] = q.map(([x, y]) => [x - L, y - T]);
  const x1 = b[0] - c[0], y1 = b[1] - c[1], x2 = d[0] - c[0], y2 = d[1] - c[1], sx = a[0] - b[0] + c[0] - d[0], sy = a[1] - b[1] + c[1] - d[1], D = x1 * y2 - x2 * y1;
  const g = (sx * y2 - x2 * sy) / D, i = (x1 * sy - sx * y1) / D;
  const m = [b[0] - a[0] + g * b[0], d[0] - a[0] + i * d[0], a[0], b[1] - a[1] + g * b[1], d[1] - a[1] + i * d[1], a[1], g, i];
  el.style.transform = `matrix3d(${[m[0] / w, m[3] / w, 0, m[6] / w, m[1] / h, m[4] / h, 0, m[7] / h, 0, 0, 1, 0, m[2], m[5], 0, 1].map((v) => +v.toFixed(7)).join()})`;
}
