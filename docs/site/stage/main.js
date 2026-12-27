// The stage: one fixed canvas behind the page. It paints the wallpaper and what stands in front of it, follows the
// scroll, and sleeps when nothing moves. The page owns the scroll; nothing here ever changes it.
import * as THREE from "three";
import { page, col, clamp, lerp, part, io, out, studioEnv, wall as makeWall, flower, petalUniforms } from "./kit.js";
import { glassRing } from "./glassring.js";
import { phone as makePhone, glassPetals } from "./phone.js";
import { garden as makeGarden } from "./garden.js";

const root = document.documentElement, $ = (s, el = document) => el.querySelector(s), $$ = (s, el = document) => [...el.querySelectorAll(s)];
const canvas = $("#gl"), DATA = JSON.parse($("#data").textContent), shot = new URLSearchParams(location.search).has("shot");
const CAMZ = 8.6, FOV = 28, UNIT = 2 * Math.tan(FOV * Math.PI / 360) * CAMZ;   // height of the view, in units, at z = 0
const giveUp = () => { root.removeAttribute("data-film"); root.dataset.gl = "off"; canvas?.remove(); dispatchEvent(new Event("resize")); };

try { boot(); } catch (e) { giveUp(); }

function boot() {
  const renderer = new THREE.WebGLRenderer({ canvas, antialias: true, alpha: shot, powerPreference: "default", stencil: false, failIfMajorPerformanceCaveat: false });
  renderer.toneMapping = THREE.NeutralToneMapping; renderer.shadowMap.enabled = true; renderer.shadowMap.type = THREE.PCFShadowMap; renderer.info.autoReset = false;
  const scene = new THREE.Scene(), camera = new THREE.PerspectiveCamera(FOV, 1, .1, 60); camera.position.z = CAMZ;
  scene.environment = studioEnv(renderer);
  const wall = makeWall(); scene.add(wall.mesh);
  const key = new THREE.DirectionalLight("#fff3ec", 3.1), sky = new THREE.HemisphereLight("#fff1f4", "#e59bb0", .5); key.position.set(-3.2, 4.6, 4.4); key.castShadow = true;
  key.shadow.mapSize.set(1024, 1024); Object.assign(key.shadow.camera, { left: -2.1, right: 2.1, top: 2.4, bottom: -2.1, near: 1, far: 14 }); key.shadow.radius = 5; key.shadow.normalBias = .02; key.shadow.bias = -.0006; key.shadow.intensity = .75;
  scene.add(key, key.target, sky);

  // ── What stands on the stage ──
  const day = (d) => ({ p: "#CC758D", e: "#CBD9C1", o: "#8371B0", f: "#5F9079", l: "#EBCAD3" })[DATA.tones[d - 1]];
  const R = 1.62, ring = glassRing({ R, r: .235, beadR: .142, colours: Array.from({ length: 28 }, (_, i) => day(i + 1)), tints: ["#ffdfe6", "#e9f5ea", "#ece6fb", "#fdeae6"], quality: 2, segs: [36, 150] });
  const uF = petalUniforms(), pa = col("#F4B7C6"), pb = col("#E58FA8"), pc = col("#FBE3DF");
  const fl = flower(28, uF, (i, f, c) => c.copy(pb).lerp(pa, Math.min(1, f * 1.6)).lerp(pc, Math.max(0, f - .55) * 1.2), 1.2); fl.rotation.x = Math.PI / 2; fl.position.z = -.25;
  const world = new THREE.Group(); world.add(ring.mesh, fl); scene.add(world); ring.mesh.renderOrder = 2;
  const ph = makePhone(); scene.add(ph.group); const petals = glassPetals(ph); scene.add(petals.mesh);
  const gd = makeGarden(), base = glassRing({ R: 1.4, r: .15, beadR: .092, colours: Array.from({ length: 28 }, (_, i) => day(i + 1)), tints: ["#ffdfe6", "#e9f5ea", "#ece6fb", "#fdeae6"], quality: 1, segs: [24, 130] });
  base.mesh.rotation.x = -Math.PI / 2; base.mesh.position.y = -.17; const bed = new THREE.Group(); bed.add(gd.group, base.mesh); scene.add(bed);

  // ── Wallpaper, light and screens ──
  const loader = new THREE.TextureLoader(), store = new Map();
  const load = (url, srgb) => store.get(url) ?? store.set(url, new Promise((ok, no) => loader.load(url, (t) => { if (srgb) { t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 8; } else { t.generateMipmaps = false; t.minFilter = THREE.LinearFilter; t.colorSpace = THREE.NoColorSpace; } renderer.initTexture(t); ok(t); }, undefined, no))).get(url);
  let screens = [];
  async function dress() {
    const dark = root.dataset.theme === "dark", mode = dark ? "dark" : "light", accent = root.dataset.accent || "plum";
    const [w, ...s] = await Promise.all([load(DATA.walls[`${accent}-${mode}`], false), ...DATA.film.map((n) => load(`/assets/shots/${n}-${mode}-780.avif`, true).catch(() => null))]);
    page.uWall.value = w; page.uNight.value = dark ? 1 : 0; screens = s; if (!ph.map && s[0]) ph.map = s[0];
    key.intensity = dark ? 2.5 : 3.1; scene.environmentIntensity = dark ? .42 : .7; ph.metal.color.set(dark ? "#8d6a7c" : "#d9b6c0"); dirty = true;
  }

  // ── Where everything is on the page ──
  let VW = 1, VH = 1, asp = 1, tall = false, scale = 1, dirty = true; const at = {};
  const film = $("#top"), turn = $("#calendar"), last = $("#start"), puff = $(".breathe .p-flower"), one = $(".one"), two = $(".one .b"), cap1 = $(".cap"), topOf = (el) => (el ? el.getBoundingClientRect().top + scrollY : 1e9);
  const beads = $$(".beadset i"), G = {};
  function measure() {
    for (const e of [one, two, cap1]) e.style.opacity = ""; VW = canvas.clientWidth; VH = canvas.clientHeight; asp = VW / VH; tall = asp <= .95; page.uAspect.value = asp;
    camera.aspect = asp; camera.updateProjectionMatrix(); renderer.setPixelRatio(Math.min(devicePixelRatio, tall ? 2 : 1.5) * scale); renderer.setSize(VW, VH, false);
    at.film = topOf(film); at.filmEnd = at.film + film.offsetHeight; at.turn = topOf(turn); at.turnEnd = at.turn + turn.offsetHeight; at.puff = topOf(puff); at.puffH = puff ? puff.offsetHeight : 0; at.puffX = puff ? puff.getBoundingClientRect().left + puff.offsetWidth / 2 : 0; at.last = topOf(last); at.lastEnd = at.last + last.offsetHeight;
    const side = parseFloat(getComputedStyle(root).getPropertyValue("--side-px")) || Math.max(20, VW * .039), n = beads.length;
    const cell = tall ? Math.min((VW - 40) / 7, 52) : Math.min(VH * .108, VW * .058, 96), dot = cell * .80; G.dot = dot;
    // The line: straight on a wide screen, a slow wave on a narrow one, with the beads at even steps along it.
    const x0 = side + dot * .2, x1 = VW - side - dot * .2, wave = (u) => (tall ? .10 * VH * Math.sin(u * Math.PI * 3) : 0), run = [0], K = 400;
    for (let i = 1; i <= K; i++) run.push(run[i - 1] + Math.hypot((x1 - x0) / K, wave(i / K) - wave((i - 1) / K)));
    const step1 = run[K] / (n - 1); let j = 0; G.x0 = x0; G.x1 = x1; G.y = VH * (tall ? .56 : .60); G.step = (x1 - x0) / (n - 1);
    G.line = beads.map((_, i) => { while (j < K && run[j] < step1 * i - .01) j++; return { x: lerp(x0, x1, j / K), y: G.y + wave(j / K), s: Math.min(1, step1 * .86 / dot) }; });
    const mx = tall ? VW / 2 - cell * 3 : VW * .955 - side * .5 - cell * 6, my = tall ? VH * (VH < 740 ? .50 : .46) : VH * .34;
    G.month = beads.map((_, i) => { const c = i + 3 + 1; return { x: mx + (c % 7) * cell, y: my + Math.floor(c / 7) * cell, s: 1 }; });
    const grid = $(".month-grid"); if (grid) { grid.style.setProperty("--cell", cell + "px"); grid.style.left = mx - cell / 2 + "px"; grid.style.top = my - cell / 2 + "px"; }
    for (const b of beads) { b.style.width = b.style.height = dot + "px"; b.style.margin = `${-dot / 2}px 0 0 ${-dot / 2}px`; b.style.fontSize = dot * .36 + "px"; }
    dirty = true;
  }

  // ── The scroll, turned into a picture ──
  const S = { b: .3, f: 0, g: -1, h: -1, day: DATA.day, open: 1, px: 0, py: 0, t: 1, life: 1 };
  let inhale = 0, px = 0, py = 0, wantDay = DATA.day, held = false, beadsOn = null, stirred = performance.now();
  const near = (v, to, dt, tau, eps = 5e-4) => { const n = to + (v - to) * Math.exp(-dt / tau); return Math.abs(n - to) < eps ? to : n; };
  const V3 = new THREE.Vector3();

  function compose() {
    const y = scrollY, f = S.f, g = S.g, h = S.h; let ringOn = false, phoneOn = false, bedOn = false, puffOn = false; ring.mesh.visible = true;
    uF.uTime.value = S.t; uF.uFly.value = 0; uF.uDroop.value = 0; ring.u.uAlpha.value = 1; petals.u.uAlpha.value = 1;
    wall.u.uRingK.value = wall.u.uPhoneK.value = wall.u.uDomeK.value = wall.u.uPuffK.value = 0; fl.rotation.set(Math.PI / 2, 0, 0); fl.position.set(0, 0, -.25);
    const lead = (x, s) => { world.scale.setScalar(s); world.position.set(x[0], x[1], x[2] ?? 0); };
    const breathe = .02 * Math.sin(S.t * .6);

    // 1. Opening and the way through the ring
    const through = io(part(f, 1.55, 2.5));
    if (y < at.filmEnd && through < 1) {
      ringOn = true; const a = io(part(f, .05, 1.02)), b = through, o = part(f, .02, 1.1);
      uF.uOpen.value = lerp(.47, 1, io(o)); fl.rotation.set(Math.PI / 2 + lerp(.40, 0, a), 0, lerp(.30, 0, a)); fl.position.set(lerp(-.05, 0, a), lerp(-.02, 0, a), lerp(-.55, -.25, a)); uF.uFly.value = b * 1.9; const low = VH < 740, s0 = tall ? (low ? .48 : .56) : 1.10, s1 = tall ? .50 : .82;
      const from = tall ? [.14, low ? -1.32 : -1.10] : [Math.min(1.72, asp * 1.08), -.10], drift = (y - at.film) / VH - f;
      lead([lerp(from[0], 0, a), lerp(from[1], 0, a) + (tall ? drift * 0 : 0), b * b * 5.4], lerp(s0, s1, a) * (1 + b * .7));
      world.rotation.set(lerp(-.70, -.10, a) + S.py * .10 * (1 - b) + breathe, lerp(.56, .06, a) + S.px * .16 * (1 - b), lerp(-.10, 0, a) - b * .9);
      ring.u.uToday.value = .5 + clamp(f / 1.5) * 27; wall.u.uRingK.value = 1 - b;
      wall.u.uPuff.value.set(world.position.x / UNIT, world.position.y / UNIT, .26 * world.scale.x); wall.u.uPuffK.value = .5 * (1 - b);
      fl.visible = b < .98; fl.stamens.visible = a > .35 && b < .35; fl.scale.setScalar(lerp(.88, 1, a));
    }
    if (tall) one.style.opacity = (part(f, .78, .92) * (1 - part(f, 1.46, 1.62))).toFixed(3), cap1.style.opacity = (1 - part(f, 3.38, 3.54)).toFixed(3); else two.style.opacity = part(f, .74, .92).toFixed(3), cap1.style.opacity = part(f, 2.26, 2.50).toFixed(3);
    // 2. The phone
    const born = part(f, 1.86, 2.62);
    if (born > 0 && y < at.filmEnd) {
      phoneOn = true; const c = io(born), go = io(part(f, 2.08, 2.64)), flip = io(part(f, 3.28, 4.0)), away = Math.max(0, (y - (at.filmEnd - VH)) / VH) * UNIT, k = tall ? .70 : 1;
      const x = tall ? 0 : lerp(0, Math.min(1.5, asp * .95), go), up = tall ? lerp(0, .62, go) : 0;
      ph.group.visible = true; ph.group.scale.setScalar(lerp(.12, 1, c) * k); ph.group.position.set(x, up + away + .03 * Math.sin(S.t * .7) + (tall ? 0 : Math.sin(flip * Math.PI) * .12), lerp(-3.4, 0, c));
      ph.group.rotation.set(lerp(.5, -.05, c) + .06 * (f - 3.4) + S.py * .06, lerp(-1.5, -.30, c) + .16 * (f - 2.6) + S.px * .12 - flip * Math.PI * 2 * 1, lerp(.3, .045, c));
      const m = screens[flip > .5 ? 1 : 0]; if (m) ph.map = m;
      ph.group.updateMatrixWorld(); petals.look(); petals.place({ born: part(f, 1.95, 2.75), rise: (f - 3.3) * (tall ? .5 : .62), t: S.t, x, y: up + away, k: tall ? .64 : 1, px: S.px });
      const w = ph.W / UNIT * k / 2; wall.u.uPhone.value.set(x / UNIT, (up + away) / UNIT, w * Math.max(.12, Math.abs(Math.cos(ph.group.rotation.y))), k); wall.u.uPhoneK.value = part(born, .55, 1);
    }
    // 3. The ring to turn, and what it unrolls into
    const show = y > at.turn - VH * 1.02 && y < at.turnEnd;
    if (show && g < 1.02) {
      ringOn = true; const below = Math.min(0, (y - at.turn) / VH) * UNIT, k = tall ? .47 : .93, d = S.day, gone = io(part(g, .62, 1.0));
      const x = tall ? 0 : Math.min(1.42, asp * .92), yy = tall ? .60 : -.02;
      const o = d < 16 ? lerp(.34, 1, io((d - 1) / 14)) : 1; uF.uOpen.value = lerp(o, 0, gone); uF.uDroop.value = io(part(d, 17, 28)) * (1 - gone); uF.uFly.value = 0;
      lead([x, yy + below], k); world.rotation.set(-.12 + S.py * .06, .10 + S.px * .10 - (d - 14) * .006, 0); fl.visible = gone < .97; fl.stamens.visible = gone < .5; fl.scale.setScalar(1 - gone * .75);
      ring.u.uToday.value = d - .5; ring.u.uAlpha.value = 1 - part(g, .80, .98); wall.u.uRingK.value = 1 - gone;
    }
    if (beads.length && show) layBeads(g);
    else if (beadsOn !== false && beads.length) { beadsOn = false; root.removeAttribute("data-beads"); }
    // The flower that breathes: the same one, without its ring
    const py0 = at.puff - y;
    if (py0 < VH && py0 + at.puffH > 0) {
      puffOn = true; ring.mesh.visible = false; const b = S.b, k = at.puffH / VH * 1.72 * lerp(.80, 1.04, b);
      lead([(at.puffX / VW - .5) * asp * UNIT, (.5 - (py0 + at.puffH / 2) / VH) * UNIT], k); world.rotation.set(-.42 + S.py * .08 + breathe, .22 + S.px * .14, .10 - b * .42);
      uF.uOpen.value = lerp(.50, 1, b); fl.visible = fl.stamens.visible = true; fl.scale.setScalar(1);
      wall.u.uPuff.value.set(world.position.x / UNIT + .012, world.position.y / UNIT - .035, lerp(.20, .27, b) * k); wall.u.uPuffK.value = 1;
    }
    // 4. The garden
    if (y > at.last - VH * 1.05) {
      bedOn = true; const below = Math.min(0, (y - at.last) / VH) * UNIT, gone = Math.max(0, (y - (at.lastEnd - VH)) / VH) * UNIT, k = tall ? .66 : 1.12;
      const x = tall ? 0 : Math.min(1.5, asp * .92), yy = tall ? -1.30 : -.98;
      bed.position.set(x, yy + below + gone, 0); bed.scale.setScalar(k); bed.rotation.set(.17, 0, 0); gd.group.rotation.y = -.5 + h * .55 + S.px * .12; base.mesh.rotation.z = -h * .55; base.u.uToday.value = .5 + clamp(h / 1.45) * 27; gd.update(clamp(h / 1.45, 0, 1), S.t);
      wall.u.uDome.value.set(x / UNIT, (yy + below + gone) / UNIT - .062 * k, k); wall.u.uDomeK.value = 1;
    }
    world.visible = ringOn || puffOn; ph.group.visible = petals.mesh.visible = phoneOn; bed.visible = bedOn;
    renderer.shadowMap.autoUpdate = ringOn || bedOn || puffOn; key.target.position.set(bedOn ? bed.position.x : world.position.x, bedOn ? bed.position.y + .6 : world.position.y, 0); key.position.copy(key.target.position).add(V3.set(-3.2, 4.6, 4.4));
    if (ringOn) { const e = world.rotation, s = world.scale.x * CAMZ / (CAMZ - world.position.z); wall.u.uRing.value.set(world.position.x / UNIT, world.position.y / UNIT, R * s / UNIT * Math.cos(e.y), R * s / UNIT * Math.cos(e.x)); wall.u.uRot.value = e.z; }
    const pxl = 2.2 * CAMZ * Math.tan(FOV * Math.PI / 360) / renderer.domElement.height; ring.u.uPx.value = pxl / world.scale.x; base.u.uPx.value = pxl / bed.scale.x;
    return ringOn || phoneOn || bedOn || puffOn;
  }

  // 28 beads leave the glass. The ring rolls along under a line and lays its days down on it, one after the other,
  // so it is always a whole ring, only a smaller one. Then the line folds into the month.
  function layBeads(g) {
    if (beadsOn !== true) { beadsOn = true; root.dataset.beads = ""; }
    world.updateMatrixWorld(); const n = beads.length, W = world.scale.x, TAU = Math.PI * 2;
    const pad = Math.min(0, (scrollY - at.turn)), t = io(part(g, .78, 1.46)), k = t * n, rpx = R * W / UNIT * VH, d = lerp(TAU * rpx / n, G.step, io(t * 1.5)), rho = (n - k) * d / TAU, soft = io(t * 9), w = io(part(g, 1.34, 1.62));
    const px0 = V3.set(0, 0, 0).applyMatrix4(world.matrixWorld).project(camera).x, X = lerp((px0 * .5 + .5) * VW, G.x1 + G.step / 2, t), Y = lerp((.5 - V3.y * .5) * VH - rpx, G.y, io(t * 1.55));
    beads.forEach((b, i) => {
      const a = Math.PI / 2 - (i + .5) / n * TAU; V3.set(Math.cos(a) * R, Math.sin(a) * R, 0).applyMatrix4(world.matrixWorld).project(camera);
      const e = i + .5 - k, h = e > 0 ? e / (n - k) * TAU : 0, L = G.line[i], M = G.month[i], q = io(part(g, 1.74 + i * .006, 2.18 + i * .006)), s0 = .142 * W * 2 / UNIT * VH / G.dot;
      let x = lerp((V3.x * .5 + .5) * VW, e > 0 ? X + rho * Math.sin(h) : X + e * d, soft), y = lerp((.5 - V3.y * .5) * VH + pad, e > 0 ? Y + rho * (1 - Math.cos(h)) : Y, soft), s = lerp(s0, L.s, io(t * 1.3));
      x = lerp(lerp(x, L.x, w), M.x, q); y = lerp(lerp(y, L.y, w), M.y, q) - Math.sin(q * Math.PI) * VH * .06; s = lerp(s, M.s, q);
      b.style.transform = `translate3d(${x.toFixed(1)}px,${y.toFixed(1)}px,0) scale(${s.toFixed(3)})`;
      b.style.setProperty("--q", q.toFixed(2)); b.style.setProperty("--p", tall ? "0" : clamp(1 - e * .5).toFixed(2));
    });
    turn.style.setProperty("--out", part(g, .55, .78).toFixed(3)); turn.style.setProperty("--l", (part(g, 1.0, 1.25) * (1 - part(g, 1.62, 1.8))).toFixed(3)); turn.style.setProperty("--m", part(g, 2.0, 2.3).toFixed(3));
    $(".beadset").style.opacity = part(g, .79, .86).toFixed(2); turn.classList.toggle("done", g > .7);
  }

  // ── One clock ──
  let awake = false, prev = 0, drew = false, ready = false; const stats = window.__cc = { frames: 0, ms: [], renderer, S, hold: false };
  function step(now, dt) {
    const y = scrollY, F = (y - at.film) / VH, g1 = (y - at.turn) / VH, h1 = (y - (at.last - VH * .55)) / VH;
    const before = JSON.stringify([S.f, S.g, S.h, S.day, S.px, S.py, S.b]); const jump = Math.abs(S.f - F) > 2.5;
    S.f = jump ? F : near(S.f, F, dt, 75); S.g = Math.abs(S.g - g1) > 2 ? g1 : near(S.g, g1, dt, 60); S.h = near(S.h, h1, dt, 110); S.day = near(S.day, wantDay, dt, 90, .004);
    const s4 = inhale ? ((now - inhale) / 1000) % 10 : 0; S.b = near(S.b, inhale ? (s4 < 4 ? .5 - .5 * Math.cos(s4 / 4 * Math.PI) : .5 + .5 * Math.cos((s4 - 4) / 6 * Math.PI)) : .3, dt, inhale ? 90 : 420, .002);
    S.px = near(S.px, px, dt, 260, .002); S.py = near(S.py, py, dt, 260, .002);
    const busy = before !== JSON.stringify([S.f, S.g, S.h, S.day, S.px, S.py, S.b]) || inhale > 0;
    const idle = now - stirred, life = document.hidden ? 0 : clamp(1 - (idle - 900) / 1300); S.t += dt / 1000 * life * life;
    return { busy, life };
  }
  function draw() { renderer.info.reset(); renderer.render(scene, camera); stats.frames++; }
  function tick(now) {
    awake = false; if (!ready || stats.hold) return; const dt = clamp(now - prev, 1, 50), gap = now - prev; prev = now; const { busy, life } = step(now, dt), y = scrollY;
    const on = compose();
    if (on || drew || dirty) { draw(); if (on) watch(gap); }
    drew = on; dirty = false; if (busy || (on && life > 0)) wake(false);
  }
  function wake(fresh = true) { if (awake) return; awake = true; if (fresh) prev = performance.now() - 8; requestAnimationFrame(tick); }
  const stir = () => { stirred = performance.now(); wake(!awake && prev < performance.now() - 100); };
  // If frames come slowly anyway, fewer pixels first, then the page without film.
  const slow = []; function watch(gap) { if (gap > 180) return; slow.push(gap); if (slow.length < 45) return; const m = slow.sort((a, b) => a - b)[24]; slow.length = 0; if (m > 21) { if (scale > .6) { scale = Math.max(.55, scale - .2); measure(); } else if (m > 42) giveUp(); } }

  addEventListener("scroll", stir, { passive: true }); addEventListener("keydown", stir, { passive: true });
  if (matchMedia("(hover:hover)").matches) addEventListener("pointermove", (e) => { px = e.clientX / innerWidth * 2 - 1; py = e.clientY / innerHeight * 2 - 1; if (S.f < 4.8 || (S.g > -1 && S.g < 1) || S.h > 0) stir(); }, { passive: true });
  addEventListener("cc:breath", (e) => { inhale = e.detail ? performance.now() : 0; stir(); });
  let rw = 0; addEventListener("resize", () => { cancelAnimationFrame(rw); rw = requestAnimationFrame(() => { if (!canvas.isConnected) return; measure(); stir(); }); });
  addEventListener("cc:day", (e) => { wantDay = e.detail; stir(); });
  new ResizeObserver(() => { const b = at.last; measure(); if (b !== at.last) stir(); }).observe(document.body);
  canvas.addEventListener("webglcontextlost", (e) => { e.preventDefault(); giveUp(); });
  stats.dress = async () => { await dress(); compose(); draw(); };
  stats.at = async (f, g, h, d = 14, t = 2) => { stats.hold = true; Object.assign(S, { f, g, h, day: d, t, px: 0, py: 0, b: 1 }); compose(); draw(); };

  // ── Start: compile, warm up, measure this machine, then show ──
  (async () => {
    measure(); await dress(); const all = [world, ph.group, petals.mesh, bed, fl, fl.stamens]; ph.group.updateMatrixWorld(); petals.look(); petals.place({ born: 1, rise: 0, t: 1, x: 0, y: 0, k: 1, px: 0 }); gd.update(1, 1);
    all.forEach((o) => (o.visible = true)); await renderer.compileAsync(scene, camera); renderer.setScissorTest(true); renderer.setScissor(0, 0, 2, 2); draw(); renderer.setScissorTest(false);
    const gl = renderer.getContext(), one = new Uint8Array(4), done = () => gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, one);
    Object.assign(S, { f: 1.2, g: -3, h: -3 }); compose(); world.visible = true; ph.group.visible = petals.mesh.visible = bed.visible = false; draw(); done(); const ts = [];
    for (let i = 0; i < 4; i++) { const t0 = performance.now(); S.t += .01; draw(); done(); ts.push(performance.now() - t0); await new Promise((r) => setTimeout(r, 12)); }
    const ms = ts.sort((a, b) => a - b)[1]; stats.first = ms; if (!shot) { if (ms > 60) return giveUp(); scale = clamp(Math.sqrt(8.5 / ms), .55, 1); }
    measure(); Object.assign(S, { f: (scrollY - at.film) / VH, g: (scrollY - at.turn) / VH, h: (scrollY - at.last + VH * .55) / VH }); ready = true; if (shot) { wall.mesh.visible = !new URLSearchParams(location.search).get("shot"); }
    compose(); draw(); root.dataset.gl = "on"; stats.ready = true; dispatchEvent(new Event("cc:stage")); stir();
  })().catch((e) => { stats.error = String(e); giveUp(); });
}
