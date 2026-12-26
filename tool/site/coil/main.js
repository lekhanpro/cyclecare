// The ring on the home page. One rule: recorded days are clay, days the next
// period could start are glass, days in between are small unfired pebbles.
//
// Every shape is made here, in code. The page works without this file: each
// .slot holds a still picture of its pose (tool/site/posters.mjs takes them).
// Frames are drawn only while something moves.
import {
  AdditiveBlending, BufferAttribute, CanvasTexture, Color, DoubleSide, DynamicDrawUsage,
  ExtrudeGeometry, FrontSide, Group, InstancedBufferAttribute, InstancedMesh, MathUtils, Matrix4,
  Mesh, MeshBasicMaterial, MeshMatcapMaterial, Path, PerspectiveCamera, PlaneGeometry, Quaternion,
  Scene, ShaderMaterial, Shape, SphereGeometry, SRGBColorSpace, TextureLoader, Vector3, WebGLRenderer,
} from 'three';

const TAU = Math.PI * 2;
const { clamp, lerp, smoothstep, degToRad } = MathUtils;
const MAX = 44;
const C = {
  oat: new Color('#f7eadb'), oat2: new Color('#ecdac7'), rose: new Color('#cf6f8e'),
  pale: new Color('#f8f1ea'), sage: new Color('#9db296'), honey: new Color('#e3b25c'),
  violet: new Color('#9d8bc4'), plum: new Color('#8d4a68'),
};
/// The same small unevenness every time: made by hand, not by dice.
const rnd = (i, k = 0) => {
  const s = Math.sin(i * 127.1 + k * 311.7) * 43758.5453;
  return s - Math.floor(s);
};

// ── Materials ──────────────────────────────────────────────────────────────

/// Soft window light from the upper left, the light the companions stand in.
/// Shadows turn warm, as they do in clay.
function clayLight() {
  const n = 256, c = document.createElement('canvas');
  c.width = c.height = n;
  const g = c.getContext('2d'), img = g.createImageData(n, n);
  const key = new Vector3(-0.5, 0.68, 0.62).normalize();
  const v = new Vector3(), h = new Vector3();
  for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) {
    let nx = (x + .5) / n * 2 - 1, ny = 1 - (y + .5) / n * 2;
    const r = Math.hypot(nx, ny);
    if (r > .995) { nx *= .995 / r; ny *= .995 / r; }
    v.set(nx, ny, Math.sqrt(Math.max(0, 1 - nx * nx - ny * ny)));
    const d = v.dot(key);
    const wrap = Math.pow(clamp((d + .55) / 1.55, 0, 1), 1.25);
    const sky = .5 + .5 * ny;
    h.copy(key).add(new Vector3(0, 0, 1)).normalize();
    const spec = Math.pow(Math.max(0, v.dot(h)), 26) * .1;
    const bounce = Math.pow(clamp(-ny * .8 + nx * .35, 0, 1), 2) * .16;
    const s = clamp(.12 + wrap * .8 + sky * .1, 0, 1.05);
    const i = (y * n + x) * 4;
    img.data[i] = 255 * clamp(lerp(.64, 1.0, s) + spec + bounce, 0, 1);
    img.data[i + 1] = 255 * clamp(lerp(.47, .985, s) + spec + bounce * .62, 0, 1);
    img.data[i + 2] = 255 * clamp(lerp(.46, .965, s) + spec + bounce * .66, 0, 1);
    img.data[i + 3] = 255;
  }
  g.putImageData(img, 0, 0);
  const t = new CanvasTexture(c);
  t.colorSpace = SRGBColorSpace;
  return t;
}

const NOISE = `
float h3(vec3 p){p=fract(p*.3183099+.1);p*=17.;return fract(p.x*p.y*p.z*(p.x+p.y+p.z));}
float n3(vec3 x){vec3 i=floor(x),f=fract(x);f=f*f*(3.-2.*f);
return mix(mix(mix(h3(i),h3(i+vec3(1,0,0)),f.x),mix(h3(i+vec3(0,1,0)),h3(i+vec3(1,1,0)),f.x),f.y),
mix(mix(h3(i+vec3(0,0,1)),h3(i+vec3(1,0,1)),f.x),mix(h3(i+vec3(0,1,1)),h3(i+vec3(1,1,1)),f.x),f.y),f.z);}`;

/// Clay: thumbed and slightly uneven, darker where one stone presses the next.
function clay(matcap, { press = 1, grain = 1, side = FrontSide } = {}) {
  const m = new MeshMatcapMaterial({ matcap, side });
  m.onBeforeCompile = (s) => {
    s.vertexShader = s.vertexShader
      .replace('#include <common>', '#include <common>\nvarying vec3 vP;varying float vI;')
      .replace('#include <begin_vertex>', `#include <begin_vertex>
        vP=position;
        #ifdef USE_INSTANCING
        vI=float(gl_InstanceID);
        #else
        vI=0.;
        #endif`);
    s.fragmentShader = s.fragmentShader
      .replace('#include <common>', `#include <common>\nvarying vec3 vP;varying float vI;${NOISE}`)
      .replace('#include <normal_fragment_maps>', `#include <normal_fragment_maps>
        {vec3 q=vP*2.6+vI*7.3;float e=.09;
        vec3 g=vec3(n3(q+vec3(e,0,0)),n3(q+vec3(0,e,0)),n3(q+vec3(0,0,e)))-n3(q);
        vec3 q2=vP*11.+vI*3.1;
        vec3 g2=vec3(n3(q2+vec3(.2,0,0)),n3(q2+vec3(0,.2,0)),n3(q2+vec3(0,0,.2)))-n3(q2);
        normal=normalize(normal-(g*1.5+g2*.16)*${grain.toFixed(2)});}`)
      .replace('#include <opaque_fragment>', `
        outgoingLight*=mix(vec3(1.),vec3(.70,.56,.55),${press.toFixed(2)}*smoothstep(.5,1.,abs(vP.x)));
        outgoingLight*=.97+.05*n3(vP*5.+vI);
        #include <opaque_fragment>`);
  };
  return m;
}

/// Glass without reading the page behind it: a bright rim, one highlight and
/// light gathered on the far side.
function glass() {
  return new ShaderMaterial({
    transparent: true, depthWrite: false, side: FrontSide,
    vertexShader: `varying vec3 vN,vV;varying vec3 vC;
      void main(){vC=instanceColor;vec4 p=modelViewMatrix*instanceMatrix*vec4(position,1.);
      vN=normalize(normalMatrix*mat3(instanceMatrix)*(normal/vec3(dot(instanceMatrix[0].xyz,instanceMatrix[0].xyz),dot(instanceMatrix[1].xyz,instanceMatrix[1].xyz),dot(instanceMatrix[2].xyz,instanceMatrix[2].xyz))));
      vV=normalize(-p.xyz);gl_Position=projectionMatrix*p;}`,
    fragmentShader: `varying vec3 vN,vV;varying vec3 vC;
      void main(){vec3 n=normalize(vN);float f=pow(1.-max(dot(n,vV),0.),2.1);
      vec3 l=normalize(vec3(-.5,.68,.62));vec3 h=normalize(l+vV);
      float s=smoothstep(.955,.99,dot(n,h));
      float s2=pow(max(dot(n,normalize(vec3(.62,-.55,.5))),0.),5.);
      float top=smoothstep(-.2,1.,n.y);
      vec3 body=mix(vC*.86,vec3(1.,.93,.95),.32+.3*top);
      vec3 c=mix(body,vec3(1.,.985,.98),clamp(f*1.15,0.,1.));
      c+=s2*vec3(1.,.72,.78)*.5;c=mix(c,vec3(1.),s);
      float a=.30+.62*f+.30*s2+.9*s;
      gl_FragColor=vec4(c,clamp(a,0.,.96));
      #include <colorspace_fragment>
      }`,
  });
}

/// A blurred ring or disc: where the clay rests on the page.
function shadowTexture(disc) {
  const n = 256, c = document.createElement('canvas');
  c.width = c.height = n;
  const g = c.getContext('2d');
  const grad = g.createRadialGradient(n / 2, n / 2, 0, n / 2, n / 2, n / 2);
  const stops = disc ? [[0, .9], [.45, .62], [.75, .16], [1, 0]]
    : [[0, 0], [.42, 0], [.56, .3], [.68, .92], [.76, .6], [.88, .12], [1, 0]];
  for (const [at, a] of stops) grad.addColorStop(at, `rgba(255,255,255,${a})`);
  g.fillStyle = grad;
  g.fillRect(0, 0, n, n);
  return new CanvasTexture(c);
}

function heartShape() {
  const s = new Shape();
  const p = (x, y) => [(x - 256) / 100, -(y - 254) / 100];
  s.moveTo(...p(256, 324));
  s.bezierCurveTo(...p(214, 292), ...p(176, 262), ...p(176, 226));
  s.bezierCurveTo(...p(176, 200), ...p(196, 184), ...p(218, 184));
  s.bezierCurveTo(...p(236, 184), ...p(250, 196), ...p(256, 210));
  s.bezierCurveTo(...p(262, 196), ...p(276, 184), ...p(294, 184));
  s.bezierCurveTo(...p(316, 184), ...p(336, 200), ...p(336, 226));
  s.bezierCurveTo(...p(336, 262), ...p(298, 292), ...p(256, 324));
  return s;
}

/// A sphere a potter has pressed between two neighbours.
function stone(w, h) {
  const g = new SphereGeometry(1, w, h), a = g.attributes.position;
  const e = (v, k) => Math.sign(v) * Math.abs(v) ** k;
  for (let i = 0; i < a.count; i++) a.setXYZ(i, e(a.getX(i), .8), e(a.getY(i), .9), e(a.getZ(i), .9));
  g.computeVertexNormals();
  // The seam of a sphere would show as a line in the light.
  const n = g.attributes.normal, row = w + 1;
  for (let y = 0; y <= h; y++) {
    const i = y * row, j = i + w, v = new Vector3().fromBufferAttribute(n, i).add(new Vector3().fromBufferAttribute(n, j)).normalize();
    n.setXYZ(i, v.x, v.y, v.z); n.setXYZ(j, v.x, v.y, v.z);
  }
  return g;
}

// ── Layouts: where each stone lies, as data ────────────────────────────────
// A stone is [x, y, z, turn, length, height, depth, clay, glass, r, g, b].

const N = 12;
const blank = () => new Float32Array(MAX * N);
function put(a, i, x, y, z, turn, l, h, d, isClay, isGlass, col) {
  a.set([x, y, z, turn, l, h, d, isClay, isGlass, col.r, col.g, col.b], i * N);
}

/// A cycle as a ring. The glass lies at three o'clock, where the logo opens.
function ring({ today = 24, from = 26, to = 32, period = 5, tones, mid = 0 }) {
  const a = blank(), n = Math.min(to, MAX), step = TAU / n;
  const centre = ((from + to) / 2 - .5) * step;
  for (let i = 0; i < MAX; i++) {
    const day = i + 1;
    if (day > n) { put(a, i, 0, 0, 0, 0, .001, .001, .001, 0, 0, C.pale); continue; }
    const at = -((i + .5) * step - centre) + mid;
    const isGlass = day >= from, wait = day > today && !isGlass;
    const j = 1 + (rnd(i) - .5) * .09, r = 1 + (rnd(i, 1) - .5) * .022;
    const l = step * .5 * 1.17, s = wait ? .52 : 1;
    const col = isGlass ? C.rose : wait ? C.pale : tones?.[day] ?? (day <= period ? C.rose : rnd(i, 2) > .5 ? C.oat : C.oat2);
    put(a, i, Math.cos(at) * r, Math.sin(at) * r, (rnd(i, 3) - .5) * .03, at + Math.PI / 2 + (rnd(i, 4) - .5) * .12,
      Math.min(l, .2) * (wait ? .62 : 1), .165 * j * s, .165 * j * s, isGlass ? 0 : 1, isGlass ? 1 : 0, col);
  }
  return a;
}
/// Forty weeks as one unbroken spiral: no estimate, so no glass.
function spiral(n, done) {
  const a = blank();
  for (let i = 0; i < MAX; i++) {
    if (i >= n) { put(a, i, 0, 0, 0, 0, .001, .001, .001, 0, 0, C.pale); continue; }
    const t = i / (n - 1), at = Math.PI * .5 - t * TAU * 2.15, r = 1.08 - t * .72;
    const now = i < done;
    put(a, i, Math.cos(at) * r, Math.sin(at) * r, 0, at + Math.PI / 2, .125, now ? .125 : .07, now ? .125 : .07, 1, 0,
      now ? (i % 4 === 3 ? C.sage : rnd(i) > .5 ? C.oat : C.oat2) : C.pale);
  }
  return a;
}
/// A few pebbles in a hand: not a cycle yet.
function handful() {
  const a = blank(), spots = [[-.42, .1], [0, -.12], [.44, .08], [-.18, .46], [.24, .44]];
  for (let i = 0; i < MAX; i++) {
    const s = spots[i];
    if (!s) { put(a, i, 0, 0, 0, 0, .001, .001, .001, 0, 0, C.pale); continue; }
    put(a, i, s[0], s[1], 0, rnd(i) * 1.6, .25, .19 + rnd(i, 1) * .04, .19, 1, 0, [C.oat, C.sage, C.oat2, C.honey, C.pale][i]);
  }
  return a;
}
/// A week in a row, today last. Its stone turns to clay as you say things.
function week(said) {
  const a = blank();
  for (let i = 0; i < MAX; i++) {
    if (i > 6) { put(a, i, 1.6, -.4, 0, 0, .001, .001, .001, 0, 0, C.pale); continue; }
    const last = i === 6, x = (i - 3) * .325 - .2 + (last ? .19 : 0), big = last ? 1.75 : 1;
    const isClay = !last || said > 0;
    put(a, i, x, -Math.cos((i - 3) * .32) * .16 + (last ? .06 : 0), 0, (i - 3) * .1, .19 * big, .175 * big * (.95 + rnd(i) * .1), .17 * big,
      1, 0, last ? (isClay ? C.oat : C.pale) : i === 2 ? C.rose : rnd(i, 2) > .5 ? C.oat : C.oat2);
  }
  return a;
}

const STAGES = {
  first: { stones: () => handful(), heart: 0, bead: 0 },
  track: { stones: () => ring({ today: 24, from: 28, to: 31 }), heart: 1, bead: 1 },
  trying: { stones: () => ring({ today: 11, from: 26, to: 32, tones: { 11: C.violet, 10: C.violet, 9: C.sage } }), heart: 1, bead: 1 },
  pregnant: { stones: () => spiral(40, 27), heart: .55, bead: 0 },
  after: { stones: () => ring({ today: 40, from: 99, to: 30, period: 0 }), heart: 1, bead: 0 },
  peri: { stones: () => ring({ today: 23, from: 25, to: 36 }), heart: 1, bead: 1 },
};

// ── Scenes ─────────────────────────────────────────────────────────────────
// tilt and spin in degrees; the rest 0 to 1.

const POSES = {
  hero: { travels: true, tilt: -63, spin: 142, roll: -7, heart: 0, luna: 1, bead: 1, shadow: .55, pot: 0, garden: 0, stones: (s) => ring(s.range0) },
  short: { travels: true, tilt: -30, spin: 30, roll: 12, heart: 1, luna: 0, bead: 1, shadow: .2, pot: 0, garden: 0, stones: (s) => ring(s.range0) },
  range: { tilt: 0, spin: 0, roll: 0, heart: 1, luna: 0, bead: 1, shadow: .3, pot: 0, garden: 0, stones: (s) => ring(s.range) },
  tell: { tilt: -12, spin: 0, roll: 0, heart: 0, luna: 0, bead: 0, shadow: 0, pot: 0, garden: 0, pellets: 1, stones: (s) => week(s.said) },
  stage: { tilt: -10, spin: 0, roll: 0, heart: 1, luna: 0, bead: 1, shadow: .3, pot: 0, garden: 0, stones: (s) => STAGES[s.stage].stones(), more: (s) => STAGES[s.stage] },
  year: { tilt: -68, spin: 20, roll: 0, heart: 0, luna: 0, bead: 0, shadow: .5, pot: 1, garden: 0, stones: (s) => ring(s.closed) },
  garden: { tilt: -74, spin: 60, roll: 0, heart: 0, luna: 0, bead: 0, shadow: .6, pot: 2, garden: 1, stones: (s) => ring(s.closed) },
};
const KEYS = ['tilt', 'spin', 'roll', 'heart', 'luna', 'bead', 'shadow', 'pot', 'garden', 'pellets'];

const CYCLES = [28, 30, 27, 33, 29, 26, 31, 28, 35, 29, 27];
const PLANTS = [ // name, x, z, height
  ['fern', -.62, -.25, .95], ['grass', -.28, -.5, 1.35], ['daisy', .16, -.42, 1.12], ['bell', .56, -.2, 1.15],
  ['clover', -.42, .16, .8], ['daisy', .42, .22, .86], ['berry', 0, .02, .92],
];
const FRIENDS = [ // name, x, depth, height
  ['maple', -2.05, .1, 1.72], ['miso', 1.98, .25, 1.6], ['luna', -1.28, 1.0, 1.5], ['pip', 1.22, 1.05, 1.42],
];

export function start(canvas, { still = false, onReady, onFail } = {}) {
  const phone = innerWidth < 760;
  let renderer;
  try {
    renderer = new WebGLRenderer({ canvas, alpha: true, antialias: true, powerPreference: 'default', failIfMajorPerformanceCaveat: !still, preserveDrawingBuffer: still });
  } catch (e) { onFail?.(e); return null; }
  renderer.setClearColor(0, 0);
  let dpr = still ? 1 : Math.min(devicePixelRatio || 1, phone ? 1.5 : 1.75);

  const scene = new Scene(), cam = new PerspectiveCamera(26, 1, .1, 400);
  const world = new Group(), turn = new Group(), flat = new Group();
  world.add(turn, flat);
  scene.add(world);

  const matcap = clayLight();
  const mClay = clay(matcap), mPot = clay(matcap, { grain: .8 }), mPlain = clay(matcap, { press: 0, grain: .5 });

  const geo = stone(28, 20);
  const clays = new InstancedMesh(geo, mClay, MAX), glasses = new InstancedMesh(geo, glass(), MAX);
  for (const m of [clays, glasses]) {
    m.instanceMatrix.setUsage(DynamicDrawUsage);
    m.instanceColor = new InstancedBufferAttribute(new Float32Array(MAX * 3), 3);
    m.instanceColor.setUsage(DynamicDrawUsage);
    m.frustumCulled = false;
  }
  glasses.renderOrder = 5;
  turn.add(clays, glasses);

  const hg = new ExtrudeGeometry(heartShape(), { depth: .16, bevelEnabled: true, bevelThickness: .17, bevelSize: .15, bevelSegments: 10, curveSegments: 24 });
  hg.translate(0, 0, -.08);
  const heart = new Mesh(hg, mPlain.clone());
  heart.material.onBeforeCompile = mPlain.onBeforeCompile;
  heart.material.color.copy(C.rose);
  turn.add(heart);

  const bead = new Mesh(new SphereGeometry(1, 28, 20), heart.material.clone());
  bead.material.onBeforeCompile = mPlain.onBeforeCompile;
  bead.material.color.set('#b94a70');
  turn.add(bead);

  const ringShadow = new Mesh(new PlaneGeometry(3.05, 3.05), new MeshBasicMaterial({ map: shadowTexture(false), color: '#2c0f1d', transparent: true, depthWrite: false, opacity: 0 }));
  ringShadow.position.set(.06, -.1, -.2);
  ringShadow.renderOrder = -2;
  turn.add(ringShadow);
  const floor = new Mesh(new PlaneGeometry(1, 1), new MeshBasicMaterial({ map: shadowTexture(true), color: '#2c0f1d', transparent: true, depthWrite: false, opacity: 0 }));
  floor.renderOrder = -3;
  flat.add(floor);

  // The year pot: one coil for each finished cycle, wide for a long one.
  const coils = phone ? 7 : 11, per = 34;
  const pot = new InstancedMesh(stone(16, 12), mPot, coils * per);
  pot.frustumCulled = false;
  const potGroup = new Group();
  potGroup.add(pot);
  turn.add(potGroup);
  const RISE = .245;
  const coilR = (i) => {
    const u = i / (coils - 1), len = CYCLES[i % CYCLES.length];
    return .70 + Math.sin(u * Math.PI * .82 + .25) * .30 + (len - 29) * .017;
  };
  const earth = new Mesh(new SphereGeometry(.92, 32, 12), mPlain.clone());
  earth.material.onBeforeCompile = mPlain.onBeforeCompile;
  earth.material.color.set('#6f4a3f');
  earth.scale.z = .16;
  turn.add(earth);

  // Pellets: one for each thing understood.
  const TONE = { symptomsBody: C.violet, mood: C.honey, flow: C.rose, sleepHours: C.sage, painLevel: C.rose };
  const pellets = Array.from({ length: 8 }, (_, i) => {
    const m = new Mesh(new SphereGeometry(1, 20, 14), mPlain.clone());
    m.material.onBeforeCompile = mPlain.onBeforeCompile;
    m.userData = { p: 0, to: 0, delay: 0 };
    turn.add(m);
    return m;
  });
  const lump = new Mesh(stone(20, 14), mPlain.clone());
  lump.material.onBeforeCompile = mPlain.onBeforeCompile;
  lump.material.color.set('#cbb9ab');
  lump.userData = { p: 0, to: 0 };
  turn.add(lump);

  // The companions and plants are the app's own artwork, standing in the scene.
  const loader = new TextureLoader(), cards = {};
  let waiting = 0;
  function card(name, order = 0) {
    const mat = new MeshBasicMaterial({ transparent: true, alphaTest: .35, side: DoubleSide, toneMapped: false });
    const m = new Mesh(new PlaneGeometry(1, 1), mat);
    m.visible = false;
    m.renderOrder = order;
    m.userData.name = name;
    return m;
  }
  const textures = {};
  function dress(m) {
    const name = m.userData.name;
    if (m.material.map || m.userData.asked) return;
    m.userData.asked = true;
    waiting++;
    (textures[name] ??= loader.loadAsync(`/assets/media/${name}.webp`)).then((t) => {
      t.colorSpace = SRGBColorSpace;
      t.anisotropy = 4;
      m.material.map = t;
      m.material.needsUpdate = true;
      m.userData.ratio = t.image.width / t.image.height;
    }).catch(() => {}).finally(() => { waiting--; ask(); });
  }
  const luna = card('luna');
  flat.add(luna);
  const plants = PLANTS.map(([n]) => { const m = card(n); flat.add(m); return m; });
  const friends = FRIENDS.map(([n]) => { const m = card(n); flat.add(m); return m; });

  // ── State ────────────────────────────────────────────────────────────────

  const state = {
    range0: { today: 24, from: 26, to: 32 }, range: { today: 24, from: 26, to: 32 },
    closed: { today: 40, from: 99, to: 29 }, stage: 'track', said: 0, year: 0, garden: 1,
  };
  const cur = { stones: blank(), first: true }, want = { stones: blank() };
  let beadAt = .5, beadTo = .5, beadV = 0, lengths = {};
  let dirty = true, raf = 0, last = 0, lost = false, frames = 0, slow = 0;

  let slots = [];
  function measure() {
    slots = [...document.querySelectorAll('.slot[data-pose]')].filter((el) => el.offsetWidth > 0).map((el) => {
      const pin = el.closest('.pin');
      return { el, pose: POSES[el.dataset.pose], pin };
    });
  }

  let W = 0, H = 0;
  function size() {
    const w = canvas.clientWidth, h = canvas.clientHeight;
    if (w === W && Math.abs(h - H) < 120 && H) return;
    W = w; H = h;
    renderer.setPixelRatio(dpr);
    renderer.setSize(w, h, false);
    cam.aspect = w / h;
    cam.position.z = h / 100 / (2 * Math.tan(degToRad(cam.fov / 2)));
    cam.updateProjectionMatrix();
    dirty = true;
  }

  /// Which slot the page is at, and how far on to the next.
  function where() {
    const vh = innerHeight, list = slots.map((s) => {
      const r = s.el.getBoundingClientRect(), box = s.pin?.getBoundingClientRect();
      // Still to scroll until this slot is in view, and until it is left.
      const mid = r.top + r.height / 2 - vh * .55;
      return { ...s, r, arrive: box ? box.top : mid, leave: box ? box.bottom - vh : mid };
    });
    let i = 0;
    while (i + 1 < list.length && list[i + 1].arrive <= 0) i++;
    const a = list[i], b = list[i + 1] ?? a;
    const gone = Math.max(0, -a.leave), whole = gone + Math.max(1, b.arrive);
    if (a === b) return { a, b, t: 0, size: 1 };
    const u = gone / whole;
    // It travels only where nothing is in its way: past the wide margin of the
    // first pages. Elsewhere it goes small with one page and comes up in the next,
    // so it never slides under words somebody is reading.
    if (a.pose.travels && W >= 860) return { a, b, t: smoothstep(u, .12, .88), size: 1 };
    const near = Math.min(vh * .42 / whole, .3);
    return { a, b, t: u > .5 ? 1 : 0, size: u > .5 ? smoothstep(u, .5, 1 - near) : 1 - smoothstep(u, near, .5) };
  }

  const M = new Matrix4(), Q = new Quaternion(), P = new Vector3(), S = new Vector3(), Z = new Vector3(0, 0, 1), col = new Color();

  function target() {
    if (!slots.length) return false;
    const { a, b, t, size } = where();
    const pa = a.pose, pb = b.pose, ma = pa.more?.(state), mb = pb.more?.(state);
    for (const k of KEYS) {
      if (k === 'pellets') { want[k] = lerp(pa[k] ?? 0, pb[k] ?? 0, t); continue; }
      want[k] = lerp(ma?.[k] ?? pa[k], mb?.[k] ?? pb[k], t);
    }
    const sa = pa.stones(state), sb = a === b ? sa : pb.stones(state);
    for (let i = 0; i < MAX; i++) {
      const u = smoothstep(t * 1.35 - i / MAX * .35, 0, 1);
      for (let k = 0; k < N; k++) want.stones[i * N + k] = lerp(sa[i * N + k], sb[i * N + k], u);
    }
    const ra = a.r, rb = b.r;
    want.x = lerp(ra.left + ra.width / 2, rb.left + rb.width / 2, t);
    want.y = lerp(ra.top + ra.height / 2, rb.top + rb.height / 2, t);
    want.w = lerp(ra.width, rb.width, t);
    want.size = size;
    // Glass span in the units of the ring, for the bead.
    const r = pa === POSES.range || pb === POSES.range ? state.range : state.range0;
    want.glass = Math.max(0, r.to - r.from) / r.to * TAU;
    // While small it takes its next shape at once.
    if (size < .02) cur.first = true;
    return size > .001 && want.y + want.w > -200 && want.y - want.w < H + 200;
  }

  function step(dt) {
    let moving = false;
    const soft = cur.first ? 1 : 1 - Math.exp(-dt * 11), quick = cur.first ? 1 : 1 - Math.exp(-dt * 16);
    const go = (o, k, v, s, eps) => {
      const d = v - o[k];
      if (Math.abs(d) < eps) o[k] = v; else { o[k] += d * s; moving = true; }
    };
    for (let i = 0; i < want.stones.length; i++) go(cur.stones, i, want.stones[i], soft, .0006);
    for (const k of KEYS) { cur[k] ??= want[k]; go(cur, k, want[k], soft, .0008); }
    cur.year ??= state.year; go(cur, 'year', state.year, soft, .001);
    cur.grow ??= 0; go(cur, 'grow', cur.garden > .5 ? 1 : 0, cur.first ? 1 : 1 - Math.exp(-dt * 3.2), .002);
    cur.glass ??= want.glass; go(cur, 'glass', want.glass, soft, .001);
    // The page itself moves the ring: no lag, or it would swim against the text.
    cur.x = want.x; cur.y = want.y; cur.w = want.w * Math.max(.0001, want.size);
    // The bead is the only thing with weight.
    if (cur.bead > .01) {
      const f = (beadTo - beadAt) * 22 - beadV * 5.2;
      beadV += f * dt; beadAt += beadV * dt;
      if (Math.abs(beadV) > .002 || Math.abs(beadTo - beadAt) > .002) moving = true; else { beadAt = beadTo; beadV = 0; }
    }
    for (const m of [...pellets, lump]) {
      const u = m.userData;
      if (u.delay > 0) { u.delay -= dt; moving = true; continue; }
      if (Math.abs(u.to - u.p) > .002) { u.p += (u.to - u.p) * (cur.first ? 1 : 1 - Math.exp(-dt * 9)); moving = true; } else u.p = u.to;
    }
    cur.first = false;
    return moving;
  }

  function place() {
    const tall = clamp(cur.pot, 0, 1) * cur.year * (1 - cur.garden);
    const k = cur.w / 100 / 2.62 * lerp(1, phone ? .82 : .7, tall);
    world.position.set((cur.x - W / 2) / 100, (H / 2 - cur.y) / 100, 0);
    world.scale.setScalar(k);
    const drift = cur.year;
    turn.rotation.set(degToRad(cur.tilt), 0, 0);
    turn.rotateZ(degToRad(cur.spin + drift * 70 * clamp(cur.pot, 0, 1)));
    world.rotation.z = degToRad(cur.roll);
    world.updateMatrixWorld();

    // The pot grows downward from the ring you know, so the ring stays the top.
    const up = cur.pot > .001 ? clamp(cur.pot, 0, 1) * (cur.pot > 1 ? 1 : cur.year) : 0;
    const shown = up * lerp(coils, Math.min(coils, 6), clamp(cur.pot - 1, 0, 1));
    const lift = shown * RISE * .5;
    clays.position.z = glasses.position.z = heart.position.z = lift;
    pot.visible = shown > .01;
    if (pot.visible) {
      let n = 0;
      for (let c = 0; c < coils; c++) {
        const p = clamp(shown - c, 0, 1), e = 1 - (1 - p) ** 3, R = coilR(c), len = CYCLES[c % CYCLES.length], count = Math.min(per, len);
        const z = lift - (c + 1) * RISE;
        for (let i = 0; i < per; i++) {
          if (i >= count || e <= 0) { M.makeScale(0, 0, 0); pot.setMatrixAt(n++, M); continue; }
          const at = i / count * TAU + c * .9, r = R + (rnd(i, c + 9) - .5) * .02;
          P.set(Math.cos(at) * r, Math.sin(at) * r, z + (1 - e) * -.5 + (rnd(i, c) - .5) * .02);
          Q.setFromAxisAngle(Z, at + Math.PI / 2 + (rnd(i, c + 2) - .5) * .08);
          S.set(Math.PI * R / count * 1.17, .16, .147).multiplyScalar(e);
          pot.setMatrixAt(n, M.compose(P, Q, S));
          const warm = i < 5 ? C.rose : (i * 7 + c * 5) % 29 === 0 ? C.honey : (i * 5 + c * 11) % 37 === 0 ? C.sage : rnd(i, c + 5) > .5 ? C.oat : C.oat2;
          pot.setColorAt(n++, warm);
        }
      }
      pot.instanceMatrix.needsUpdate = true;
      if (pot.instanceColor) pot.instanceColor.needsUpdate = true;
    }
    earth.visible = cur.garden > .02;
    earth.position.z = lift - .08;
    earth.scale.setScalar(Math.max(.001, cur.garden)); earth.scale.z = .17 * cur.garden;

    for (let i = 0; i < MAX; i++) {
      const s = cur.stones.subarray(i * N, i * N + N);
      P.set(s[0], s[1], s[2]);
      Q.setFromAxisAngle(Z, s[3]);
      const c = s[7], g = s[8];
      S.set(s[4], s[5], s[6]).multiplyScalar(Math.max(.0001, smoothstep(c, .0, .9)));
      clays.setMatrixAt(i, M.compose(P, Q, S));
      S.set(s[4], s[5], s[6]).multiplyScalar(Math.max(.0001, smoothstep(g, .1, 1) * 1.02));
      glasses.setMatrixAt(i, M.compose(P, Q, S));
      col.setRGB(s[9], s[10], s[11]);
      clays.setColorAt(i, col); glasses.setColorAt(i, col);
    }
    for (const m of [clays, glasses]) { m.instanceMatrix.needsUpdate = true; m.instanceColor.needsUpdate = true; }

    const beat = cur.heart * (1 - smoothstep(cur.luna, .1, .45));
    heart.visible = beat > .01;
    heart.scale.setScalar(.56 * beat);
    heart.rotation.z = -degToRad(cur.spin) * (1 - smoothstep(Math.abs(cur.tilt), 20, 60));
    bead.visible = cur.bead > .01;
    const at = (.5 - beadAt) * cur.glass;
    bead.position.set(Math.cos(at), Math.sin(at), 0);
    bead.scale.setScalar(.088 * cur.bead);
    bead.rotation.y = beadAt * 9;

    ringShadow.visible = cur.pot < .5;
    ringShadow.material.opacity = cur.shadow * .62 * (1 - clamp(cur.pot, 0, 1));
    const base = -Math.sin(degToRad(-cur.tilt)) * (lift + .12);
    floor.visible = cur.pot > .05;
    floor.scale.set(3.6 + cur.garden * 2.4, .8 + cur.garden * .35, 1);
    floor.position.set(.08, base - .16, -.6);
    floor.material.opacity = clamp(cur.pot, 0, 1) * .5;

    // Pellets press into today's stone.
    const T = cur.stones.subarray(6 * N, 7 * N);
    pellets.forEach((m, i) => {
      const { p } = m.userData, e = p;
      m.visible = p > .01 && cur.pellets > .4;
      const a = -1.9 + i * 1.13, far = 1 - e, r = (i % 2 ? .19 : .11);
      m.position.set(T[0] + Math.cos(a) * r, T[1] + Math.sin(a) * r * .8 + far * .9, .325 + far * .6 - r * .5);
      m.scale.setScalar(.07 * Math.min(1, p * 1.6)); m.scale.z *= .62;
    });
    lump.visible = lump.userData.p > .01 && cur.pellets > .4;
    lump.position.set(T[0] + .1, T[1] - .52 + (1 - lump.userData.p) * .25, .08);
    lump.scale.set(.13, .085, .085).multiplyScalar(lump.userData.p);

    // Upright artwork.
    luna.visible = cur.luna > .36 && !!luna.material.map;
    if (cur.luna > .02) {
      dress(luna);
      const h = 1.62 * lerp(.2, 1, smoothstep(cur.luna, .35, 1));
      luna.scale.set(h * (luna.userData.ratio || 1), h, 1);
      luna.position.set(.02, h * .5 - .34, .06);
    }
    const g = cur.garden;
    if (g > .02) [...plants, ...friends].forEach(dress);
    const top = Math.sin(degToRad(-cur.tilt)) * lift, back = Math.cos(degToRad(-cur.tilt));
    plants.forEach((m, i) => {
      const [, x, z, h] = PLANTS[i], u = clamp(cur.grow * 1.8 - i * .11, 0, 1), e = 1 - (1 - u) ** 3;
      m.visible = g > .05 && e > .02 && !!m.material.map;
      const hh = h * 1.12 * Math.max(.01, e);
      m.scale.set(hh * (m.userData.ratio || 1), hh, 1);
      m.position.set(x, top - .1 + hh * .45 - z * back * 1.1, z * 1.0);
      m.rotation.z = (1 - e) * (i % 2 ? .3 : -.3);
    });
    friends.forEach((m, i) => {
      const [, x, z, h] = FRIENDS[i], u = clamp(cur.grow * 1.7 - .25 - i * .1, 0, 1), e = 1 - (1 - u) ** 3;
      m.visible = g > .05 && e > .02 && !!m.material.map;
      m.scale.set(h * (m.userData.ratio || 1), h, 1);
      const narrow = W < 760 ? .74 : 1;
      m.position.set(x * narrow, base - .12 + h / 2 - z * .26 - (1 - e) * .3, .4 + z);
      m.material.opacity = e;
    });
  }

  function frame(now) {
    raf = 0;
    if (lost) return;
    const dt = Math.min(.05, (now - last) / 1000 || .016);
    last = now;
    size();
    const seen = target();
    if (!seen) { renderer.clear(); canvas.style.visibility = 'hidden'; return; }
    canvas.style.visibility = '';
    const moving = step(dt);
    place();
    renderer.render(scene, cam);
    // Slower than it should be: draw fewer pixels, and never climb back.
    if (!still && frames++ > 20) {
      slow = lerp(slow, dt * 1000, .05);
      if (slow > 24 && dpr > 1) { dpr = Math.max(1, dpr - .25); H = 0; frames = 0; slow = 0; }
    }
    if (moving) ask();
  }
  function ask() { if (!raf && !document.hidden) raf = requestAnimationFrame(frame); }
  function wake() { last = performance.now(); ask(); }

  addEventListener('scroll', () => { if (!raf) wake(); }, { passive: true });
  addEventListener('resize', () => { measure(); wake(); });
  document.addEventListener('visibilitychange', () => { if (!document.hidden) wake(); });
  canvas.addEventListener('webglcontextlost', (e) => { e.preventDefault(); lost = true; onFail?.(); });

  measure();
  size();
  renderer.compile(scene, cam);
  target(); step(0); place();
  const ready = () => { if (waiting && !still) { setTimeout(ready, 60); return; } wake(); onReady?.(); };
  ready();

  return {
    measure() { measure(); wake(); },
    /// How a control or the scroll changes the clay.
    set(k, v) { state[k] = v; wake(); },
    roll(to) { beadTo = clamp(to, .06, .94); wake(); },
    nudge() { beadAt = .06; beadTo = .62; beadV = .4; wake(); },
    say(kinds, unknown) {
      state.said = kinds.length;
      pellets.forEach((m, i) => {
        const u = m.userData, on = i < kinds.length ? 1 : 0;
        if (on) m.material.color.copy(TONE[kinds[i]] ?? C.honey);
        if (on && u.to !== 1) { u.p = 0; u.delay = .1 + i * .09; }
        u.to = on;
      });
      lump.userData.to = unknown ? 1 : 0;
      wake();
    },
    /// For tool/site/posters.mjs: one pose at rest, on a transparent ground.
    async poster(pose, change = {}) {
      Object.assign(state, change);
      const w = canvas.clientWidth;
      slots = [{ el: { getBoundingClientRect: () => ({ left: w * .5 - w * change.size / 2, top: H * change.cy - w * change.size / 2, width: w * change.size, height: w * change.size }) }, pose: POSES[pose] }];
      for (const m of [...pellets, lump]) m.userData.delay = 0;
      for (let i = 0; i < 3; i++) {
        cur.first = true; target(); step(0); cur.grow = POSES[pose].garden; cur.year = state.year; beadAt = beadTo = change.bead ?? .62;
        place();
        while (waiting) await new Promise((r) => setTimeout(r, 30));
      }
      place();
      renderer.render(scene, cam);
      return canvas.toDataURL('image/png');
    },
  };
}
