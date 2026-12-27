// The three rooms on the page share one canvas, which moves to the stage in view and keeps its pictures.
const glOn = full && room.start();
const theme = { t: dark() ? 1 : 0, to: dark() ? 1 : 0 };
addEventListener("cc:theme", () => { theme.to = dark() ? 1 : 0; room.ask(room.set([0, 1, 2, 3])); if (!glOn) theme.t = theme.to; stir(); });
const ptr = { x: 0, y: 0, tx: 0, ty: 0 };
if (matchMedia("(hover: hover) and (pointer: fine)").matches) addEventListener("pointermove", (e) => { ptr.tx = e.clientX / innerWidth * 2 - 1; ptr.ty = e.clientY / innerHeight * 2 - 1; }, { passive: true });

// Where the phone's four corners are, for a camera. It leans back five degrees.
function phoneAt(s, up = 0) {
  const b = M.rooms[room.shape].anchors.phone, a = { ...b, y: b.y - 3.4 * up * up, x: b.x + .3 * up }, z0 = SILL - 2.6 * up * up + .22 * Math.sin(Math.min(1, up * 2.2) * Math.PI) * (1 - up), c = Math.cos(.0873), n = Math.sin(.0873), at = (u, w) => { const y = a.y - .04 * a.scale + n * w * a.scale, k = s.F / Math.max(.05, y - s.cam[1]); return [s.X0 + (a.x + u * a.scale - s.cam[0]) * k, s.Y0 - (z0 + c * w * a.scale - s.cam[2]) * k]; };
  return [at(-.42, 1.8), at(.42, 1.8), at(.42, 0), at(-.42, 0)];
}
// up: 0 it stands on the sill, 1 you have picked it up and hold it below the edge of the screen
const putPhone = (el, s, up = 0) => { const a = M.rooms[room.shape].anchors.phone; if (!el) return; const away = up >= 1 || a.y - 3.4 * up * up - s.cam[1] < .9; el.style.visibility = away ? "hidden" : ""; if (!away) onto(el, phoneAt(s, up)); };
let owner = null, clock = 0, came = 0;
function shoot(stage, s, dt, now) {
  if (!glOn || room.lost || slow.off) { stage.classList.remove("live"); return false; }
  if (owner !== stage) { owner = stage; stage.insertBefore(room.canvas, [...stage.children].find((n) => n.matches(".actors,.sill-ph")) || null); }
  clock += dt / 1000; room.draw(s, clock);
  stage.classList.add("live"); return true;
}
const shot = (home, h) => ({ ...home, ...light(h) });

function todayScene() {
  const el = $(".scene-today"), stage = $(".stage", el), ph = $("#hero-phone"), still = $(".still", stage), caps = $$(".cap", el), screens = $$(".late", ph), state = $(".hero .state"), lamp = $(".lampkey");
  let G = {}, S = { v: -1 }, ambient = 0, born = 0, beadFrom = scrollY < 10 ? 20 : 23;
  const measure = () => { G = { top: topOf(el), len: el.offsetHeight - VH, home: HOME(), caps: caps.map((c) => ({ top: topOf(c), h: c.offsetHeight, in: $(".cap-in", c) })) }; S.v = -1; };
  listeners.push(measure); screens.forEach((s) => { s.hidden = false; s.style.clipPath = "circle(0 at 50% 50%)"; });
  const from = [["50%", "35.5%"], ["33%", "94%"]];
  scenes.push({ frame(y, dt, now) {
    if (y > G.top + G.len + VH) return false;
    const to = clamp((y - G.top) / G.len), p = (S.v = S.v < 0 ? to : follow(S.v, to, dt)), moving = p !== to, H = G.home, A = M.rooms[room.shape].anchors.phone;
    if (theme.t !== theme.to && room.got(room.set([0, 1, 2, 3]))) theme.t = theme.to > theme.t ? Math.min(theme.to, theme.t + dt / 1400) : Math.max(theme.to, theme.t - dt / 1400);
    const T = io(theme.t), t = io(part(p, .06, .30)), s = shot(H, 3 * T), size = tall ? .60 : .80, tx = VW * (tall ? .5 : .69), ty = VH * (tall ? .655 : .525);
    const yc = A.y + .078 * A.scale, dist = H.F * 1.8 * A.scale / (size * VH), zc = SILL + .9 * A.scale, cam = [A.x - (tx - H.X0) / H.F * dist, yc - dist, zc + (ty - H.Y0) / H.F * dist];
    const drift = part(p, .30, .94); cam[1] += drift * .12; cam[0] -= drift * .03;
    ptr.x = follow(ptr.x, ptr.tx, dt, 220); ptr.y = follow(ptr.y, ptr.ty, dt, 220);
    s.cam = [0, 1, 2].map((i) => lerp(H.cam[i], cam[i], t)); s.cam[0] += ptr.x * .10 * (1 - t * .6); s.cam[2] -= ptr.y * .05 * (1 - t * .6);
    const tip = part(p, .955, 1); if (tip) { const k = s.F / (-1.2 - s.cam[1]); s.Y0 += (VH - (s.Y0 - (-1.93 - s.cam[2]) * k)) * tip; }
    s.soft = 2.1 * t; s.light = [...s.light]; s.light[3] *= 1 - .42 * t; s.light[4] *= 1 - .3 * t;
    if (beadFrom < 23 && born) { const q = part(now - born, 500, 1400); s.bead = lerp(20, 23, back(q, 1.1)); if (q >= 1) beadFrom = 23; } else s.bead = 23;
    putPhone(ph, s); const lit = lerp(1, .93, T); ph.style.filter = lit < .999 ? `brightness(${lit.toFixed(3)})` : "";
    const need = room.set([theme.t > .5 ? 3 : 0]); room.ask(need);
    let live = false; if (room.got(need) || born) { if (!born) born = now; live = shoot(stage, s, dt, now); }
    if (!live) { const k0 = H.F / (A.y - H.cam[1]), k1 = s.F / (A.y - s.cam[1]), z = k1 / k0, hx = H.X0 + A.x * k0, hy = H.Y0 - (zc - H.cam[2]) * k0, nx = s.X0 + (A.x - s.cam[0]) * k1, ny = s.Y0 - (zc - s.cam[2]) * k1, L = still.offsetLeft, U = still.offsetTop; still.style.transformOrigin = "0 0"; still.style.transform = `translate(${nx - L - z * (hx - L)}px,${ny - U - z * (hy - U)}px) scale(${z})`; }
    if (tall) state.style.opacity = (1 - part(y - G.top, 0, 70)).toFixed(2);
    lamp.style.visibility = p > .05 ? "hidden" : "";
    G.caps.forEach((c, i) => {
      if (i) { const mid = (c.top + c.h / 2 - y) / VH, q = tall ? 1 - part((c.top - y) / VH, .10, .42) : 1 - part(mid, .56, .84); const e = q * q * (3 - 2 * q); screens[i - 1].style.clipPath = e >= 1 ? "none" : `circle(${(e * 118).toFixed(2)}% at ${from[i - 1].join(" ")})`; screens[i - 1].style.visibility = e <= 0 ? "hidden" : ""; }
      const a = 1 - part((c.top - y) / VH, .06, tall ? .22 : .30), b = i === 2 ? 1 : part((c.top + c.h - y) / VH, tall ? .30 : .34, tall ? .44 : .56); c.in.style.opacity = (a * b).toFixed(3);
    });
    const breathe = live && present(now) && p < .999; // steam at rest is drawn at half rate
    return moving || theme.t !== theme.to || beadFrom < 23 && !!born || ptr.x !== ptr.tx || ptr.y !== ptr.ty || breathe;
  } });
}

function lakeScene() {
  const el = $(".scene-lake"), stage = $(".stage", el), words = $(".stages .week", el), two = $(".two", el), ph = $(".sill-ph", stage), lake = $(".st-lake", stage), dusk = $(".st-dusk", stage);
  let G = {}, S = { v: -1, lamp: 0, wick: 0 };
  const say = $(".two-copy", el);
  const measure = () => { const top = topOf(el), a = topOf(words) - top, b = a + words.offsetHeight; G = { top, len: el.offsetHeight - VH, home: HOME(), say: topOf(say) - top, f0: VH * .22, f1: a - VH * .92, d1: a - VH * .2, r0: b - VH * .38, r1: b + VH * .62 }; S.v = -1; };
  listeners.push(measure);
  scenes.push({ frame(y, dt, now) {
    if (glOn && y > G.top - VH * 2.5 && y < G.top + G.len) room.ask(room.set(dark() ? [3] : [0, 1, 2]));
    if (y < G.top - VH || y > G.top + G.len + VH) return false;
    const to = clamp(y - G.top, 0, G.len), v = (S.v = S.v < 0 ? to : Math.abs(S.v - to) < .4 ? to : follow(S.v, to, dt)), H = G.home, night = io(theme.to);
    const f = part(v, G.f0, G.f1), r = part(v, G.r0, G.r1), diag = Math.hypot(VW, VH) / 2, d = H.F * GLASS / (1.06 * diag), g = walk(f), far = part(v, G.f1, G.d1), out = 1 - (1 - far) ** 3;
    const end = { cam: [0, -d * lerp(1, .82, out), .10], X0: VW / 2, Y0: VH / 2 };
    const h = night ? 3 : r > 0 ? lerp(1, 2, part(r, .05, .8)) : f, s = shot(H, h);
    let only = false; say.style.opacity = (1 - part((G.say - y + G.top) / VH, .30, tall ? .5 : .46)).toFixed(3);
    if (r <= 0) {
      s.cam = [0, lerp(-DIST, -d, g), lerp(CAMZ, .10, g)]; s.X0 = lerp(H.X0, end.X0, g); s.Y0 = lerp(H.Y0 - (tall ? VH * .13 : 0), end.Y0, g);
      if (f >= 1) { s.cam = end.cam; only = true; }
      const rim = GLASS * s.F / -s.cam[1] / diag; s.lens = Math.sin(Math.PI * part(rim, .72, 1.12)); s.soft = 1.6 * part(g, .1, .7);
    } else { // the lake closes like an iris into the round window, and the room is there around it
      const q = io(r), k = H.F / DIST, view = { ...s, cam: [0, lerp(end.cam[1], -DIST, q), lerp(.10, CAMZ, q)], X0: lerp(end.X0, H.X0, q), Y0: lerp(end.Y0, H.Y0, q) };
      if (r < 1) { s.view = view; s.iris = [lerp(VW / 2, H.X0, q), lerp(VH / 2, H.cy, q), lerp(diag * 1.08, GLASS * k * 1.004, q)]; }
    }
    // Somebody lights the lamp: two small steps, like a real switch.
    const on = night || r > .66 ? 1 : 0; S.lamp = follow(S.lamp, on, dt, 70); S.wick = follow(S.wick, night || r > .8 ? 1 : 0, dt, 160);
    if (!night) { const base = r > 0 ? 0 : s.light[3]; s.light = [...s.light]; s.light[3] = r > 0 ? (S.lamp > .55 ? S.lamp : S.lamp * .5) : base; s.light[4] = r > 0 ? S.wick : 0; const w = r > 0 ? part(r, 0, .5) : 1; if (r > 0 && r < .5) s.light[3] = Math.max(s.light[3], .25 * (1 - w)); }
    s.only = only; if (only && !s.iris) s.cam = end.cam;
    const need = room.set(night ? [3] : r > 0 ? [1, 2] : f > 0 ? [0, 1] : [0]); let live = false;
    if (glOn && room.got(need)) live = shoot(stage, s, dt, now); else if (owner === stage) stage.classList.remove("live");
    if (ph) { const hide = only || (r > 0 && r < .55); putPhone(ph, s, hide ? 1 : r > 0 ? 1 - io(part(r, .5, .92)) : part(f, .05, .34)); }
    if (!live) { // no 3D: the still of the lake opens and closes as a circle over the room
      dusk.style.opacity = 1; const k = r > 0 ? 1 - io(r) : g, R = lerp(GLASS * H.F / DIST, diag * 1.1, k), x = lerp(H.cx, VW / 2, k), yy = lerp(H.cy, VH / 2, k); lake.style.clipPath = `circle(${R}px at ${x}px ${yy}px)`; lake.style.zIndex = 1;
    }
    return v !== to || S.lamp !== on || S.wick !== (night || r > .8 ? 1 : 0) || (live && present(now));
  } });
}

function offlineScene() {
  const el = $(".scene-offline"), stage = $(".stage", el), ph = $(".sill-ph", stage); let G = {}, S = { cot: 1, to: 1, at: 0 };
  const measure = () => { G = { top: topOf(el), len: el.offsetHeight - VH, home: HOME() }; };
  listeners.push(measure); addEventListener("cc:plane", (e) => { S.to = e.detail ? 0 : 1; S.at = performance.now(); wake(); });
  scenes.push({ frame(y, dt, now) {
    if (glOn && y > G.top - VH * 2.5) room.ask(room.set([3]));
    if (y < G.top - VH || y > G.top + G.len + VH) return false;
    const s = shot(G.home, 3), t = now - S.at, half = t < 180; // one window, then the other
    S.cot = S.to ? (half ? .5 : 1) : half ? .5 : 0; if (!S.at) S.cot = 1;
    ptr.x = follow(ptr.x, ptr.tx, dt, 220); const p = clamp((y - G.top) / G.len); if (tall) s.Y0 += VH * .08; // the list needs the wall
    s.cam = [(tall ? .12 : -.45) + ptr.x * .06, lerp(-DIST, -DIST + .5, p), CAMZ]; s.cottage = S.cot;
    let live = false; if (glOn && room.got(room.set([3]))) live = shoot(stage, s, dt, now); else if (owner === stage) stage.classList.remove("live");
    putPhone(ph, s, tall ? 1 : 0);
    return half || ptr.x !== ptr.tx || (live && present(now));
  } });
}

slow.scale = 1;
listeners.push(() => room.size());
if (glOn || !full) root.classList.add("staged");
todayScene(); ringScene(); wordScene(); lakeScene(); sillScene(); offlineScene(); gardenScene();
let wide = innerWidth, high = innerHeight;
addEventListener("resize", () => { if (innerWidth !== wide || Math.abs(innerHeight - high) > 120 || matchMedia("(pointer: fine)").matches) { wide = innerWidth; high = innerHeight; resize(); } });
let lastH = 0; new ResizeObserver(() => { const h = document.body.offsetHeight; if (h !== lastH) { lastH = h; resize(); } }).observe(document.body);
function pump() { if (room.upload()) wake(); }
scenes.push({ frame: () => { pump(); return waiting.length > 0; } });
if (glOn) { room.ask(room.set([dark() ? 3 : 0])); setTimeout(() => (window.requestIdleCallback || setTimeout)(() => room.ask(room.set(dark() ? [3, 4] : [0, 1, 2, 3]))), 2500); }
document.fonts.ready.then(resize); resize();
window.ccStage = { stats, room, slow, wake, resize, light };
