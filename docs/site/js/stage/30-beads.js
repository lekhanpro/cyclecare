// Twenty-eight enamel beads: a glossy coat over a wooden core that shows at the edges, one window reflected in each.
const BVS = `layout(location=0) in vec3 n; layout(location=1) in vec3 s; layout(location=2) in vec3 c; layout(location=3) in vec3 X; layout(location=4) in vec3 Y; layout(location=5) in vec4 h; layout(location=6) in vec4 col;
uniform vec2 V; uniform float F; out vec3 N, P, L; out vec4 C; flat out float id;
void main(){ vec3 Z = normalize(cross(X, Y)), l = s*max(h.xyz-h.w, 0.)+n*h.w; P = c+X*l.x+Y*l.y+Z*l.z; N = X*n.x+Y*n.y+Z*n.z; C = col; L = l/h.xyz; id = float(gl_InstanceID);
  float w = (F-P.z)/F; gl_Position = vec4(P.x/(V.x*.5), -P.y/(V.y*.5), -P.z/3000.*w, w); }`;
const BFS = `in vec3 N, P, L; in vec4 C; flat in float id; out vec4 o; uniform float F, night;
float h1(vec2 p){ p = fract(p*vec2(123.34, 456.21)); p += dot(p, p+45.32); return fract(p.x*p.y); }
float vn(vec2 p){ vec2 i = floor(p), f = fract(p); f = f*f*(3.-2.*f); return mix(mix(h1(i), h1(i+vec2(1,0)), f.x), mix(h1(i+vec2(0,1)), h1(i+vec2(1,1)), f.x), f.y); }
void main(){
  vec3 v = normalize(vec3(-P.xy*.35, F)-P), m = normalize(N), u = vec3(m.x, -m.y, m.z), key = normalize(vec3(-.45, .75, .60));
  vec3 r = reflect(-v, m); r.y = -r.y; float nv = max(dot(m, v), 0.), fr = .04+.96*pow(1.-nv, 5.);
  // Enamel pools in the middle and thins towards the edge, where the wood shows.
  float edge = smoothstep(.80, .97, abs(L.z)+.10*vn(L.xy*7.+id*3.)); vec3 wood = mix(vec3(.60, .36, .19), vec3(.78, .53, .31), vn(vec2(L.x*3.+id, L.y*26.)));
  float side = 1.-smoothstep(.32, .62, abs(L.z)); 
  vec3 base = mix(C.rgb*C.rgb, wood*wood, side*.92); base *= .96+.08*vn(L.xy*9.+id*5.);
  float dif = max(dot(u, key), 0.), wrap = .5+.5*dot(u, key); vec3 sun = mix(vec3(1.30, 1.18, 1.02), vec3(1.15, .78, .46), night), sky = mix(vec3(.62, .60, .62), vec3(.24, .17, .27), night);
  vec3 k = base*(sun*mix(dif, wrap*wrap, .45)+sky*(.55+.45*u.y));
  k += base*vec3(.9, .5, .35)*.10*pow(max(-u.y, 0.), 2.);
  // The window: four soft panes, high on the left.
  vec3 wd = normalize(vec3(-.42, .62, .66)), wr = normalize(cross(vec3(0,1,0), wd)), wu = cross(wd, wr); vec2 q = vec2(dot(r, wr), dot(r, wu))/max(dot(r, wd), .001); float on = step(0., dot(r, wd));
  vec2 a = abs(q); float pane = smoothstep(.30, .26, a.x)*smoothstep(.34, .30, a.y)*smoothstep(.014, .034, a.x)*smoothstep(.014, .034, a.y)*on;
  k += pane*mix(vec3(1., .97, .90)*.78, vec3(1., .74, .42)*.62, night)*(1.-side*.6);
  k += fr*mix(vec3(.92, .88, .84), vec3(.42, .28, .34), night)*smoothstep(-.4, .7, r.y)*.8;
  k = max(1.055*pow(clamp(k, 0., 1.), vec3(.41667))-.055, 0.);
  float al = C.a < .99 ? clamp(C.a+fr*.5+pane*.5*on, 0., 1.) : 1.; o = vec4(k*al, al);
}`;
const SVS = `layout(location=0) in vec2 g; layout(location=2) in vec3 c; layout(location=3) in vec3 X; layout(location=4) in vec3 Y; layout(location=5) in vec4 h; layout(location=6) in vec4 col; uniform vec2 V; uniform float F; out vec2 q, b; out float a;
void main(){ float up = 1.+max(c.z, 0.)*.012; b = h.xy; q = g*(h.xy+34.*up); a = col.a*.42/up; vec3 P = c+X*q.x+Y*q.y+vec3(7., 13.*up, -h.z-1.); float w = (F-P.z)/F; gl_Position = vec4(P.x/(V.x*.5), -P.y/(V.y*.5), 0., w); }`;
const SFS = `in vec2 q, b; in float a; out vec4 o; uniform float sh, night; void main(){ vec2 e = abs(q)-b*.7; float d = length(max(e, 0.)), k = a*sh*(.62*exp(-d*d/290.)+.38*exp(-d*d/40.)); o = vec4(mix(vec3(.33, .19, .12), vec3(.05, .01, .04), night)*k, k); }`;
const STRIDE = 17, N28 = 28;
function beadMesh() { // a sphere cut at its three planes, so that it can stretch into a rounded tile
  const lat = [], lon = [], n = 7, v = [], ix = [], sg = [[1, 1], [-1, 1], [-1, -1], [1, -1]];
  for (let o = 0; o < 2; o++) for (let i = 0; i <= n; i++) lat.push([(o + i / n) * Math.PI / 2, o ? -1 : 1]);
  for (let o = 0; o < 4; o++) for (let i = 0; i <= n; i++) lon.push([(o + i / n) * Math.PI / 2, sg[o]]);
  lon.push([0, sg[0]]);
  for (const [a, sz] of lat) for (const [b, [sx, sy]] of lon) v.push(Math.sin(a) * Math.cos(b), Math.sin(a) * Math.sin(b), Math.cos(a), sx, sy, sz);
  const w = lon.length;
  for (let i = 0; i < lat.length - 1; i++) for (let j = 0; j < w - 1; j++) { const a = i * w + j; ix.push(a, a + w, a + 1, a + 1, a + w, a + w + 1); }
  for (const row of [0, lat.length - 1]) { const q = [0, 1, 2, 3].map((o) => row * w + o * (n + 1)); ix.push(q[0], q[1], q[2], q[0], q[2], q[3]); }
  return { v: new Float32Array(v), ix: new Uint16Array(ix) };
}
function beadStage(canvas) {
  const gl = canvas.getContext("webgl2", { alpha: true, antialias: true, powerPreference: "low-power" }); if (!gl) return null;
  let A, B, va, vb, inst, len; const api = { lost: false };
  const setup = () => {
    A = program(gl, BVS, BFS); B = program(gl, SVS, SFS); const m = beadMesh(); len = m.ix.length;
    inst = gl.createBuffer(); gl.bindBuffer(gl.ARRAY_BUFFER, inst); gl.bufferData(gl.ARRAY_BUFFER, N28 * STRIDE * 4, gl.DYNAMIC_DRAW);
    const each = () => { gl.bindBuffer(gl.ARRAY_BUFFER, inst); let off = 0; [3, 3, 3, 4, 4].forEach((z, i) => { gl.enableVertexAttribArray(2 + i); gl.vertexAttribPointer(2 + i, z, gl.FLOAT, false, STRIDE * 4, off * 4); gl.vertexAttribDivisor(2 + i, 1); off += z; }); };
    const buf = (t, d) => { gl.bindBuffer(t, gl.createBuffer()); gl.bufferData(t, d, gl.STATIC_DRAW); };
    va = gl.createVertexArray(); gl.bindVertexArray(va); buf(gl.ARRAY_BUFFER, m.v); for (const i of [0, 1]) { gl.enableVertexAttribArray(i); gl.vertexAttribPointer(i, 3, gl.FLOAT, false, 24, i * 12); } each(); buf(gl.ELEMENT_ARRAY_BUFFER, m.ix);
    vb = gl.createVertexArray(); gl.bindVertexArray(vb); buf(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 1, -1, -1, 1, 1, 1])); gl.enableVertexAttribArray(0); gl.vertexAttribPointer(0, 2, gl.FLOAT, false, 0, 0); each();
    gl.bindVertexArray(null); gl.enable(gl.BLEND); gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA);
  };
  setup(); let W = 1, H = 1;
  api.size = (w, h, d) => { W = w; H = h; canvas.width = Math.round(w * d); canvas.height = Math.round(h * d); gl.viewport(0, 0, canvas.width, canvas.height); };
  api.draw = (data, sh, night) => {
    if (api.lost) return; gl.bindBuffer(gl.ARRAY_BUFFER, inst); gl.bufferSubData(gl.ARRAY_BUFFER, 0, data); gl.clearColor(0, 0, 0, 0); gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);
    const set = (P) => { gl.useProgram(P.p); gl.uniform2f(P.at("V"), W, H); gl.uniform1f(P.at("F"), 1500); gl.uniform1f(P.at("night"), night); };
    gl.disable(gl.DEPTH_TEST); set(B); gl.uniform1f(B.at("sh"), sh); gl.bindVertexArray(vb); gl.drawArraysInstanced(gl.TRIANGLE_STRIP, 0, 4, N28);
    gl.enable(gl.DEPTH_TEST); gl.enable(gl.CULL_FACE); gl.cullFace(gl.FRONT); set(A); gl.bindVertexArray(va); gl.drawElementsInstanced(gl.TRIANGLES, len, gl.UNSIGNED_SHORT, 0, N28); gl.disable(gl.CULL_FACE);
  };
  canvas.addEventListener("webglcontextlost", (e) => { e.preventDefault(); api.lost = true; });
  canvas.addEventListener("webglcontextrestored", () => { setup(); api.lost = false; resize(); });
  return api;
}
// Turn about x by tilt, then about z by roll. A strip bent to curvature k: 1/R is the ring, 0 is a line.
const turn = ([x, y, z], tilt, roll) => { const a = y * Math.cos(tilt) - z * Math.sin(tilt), b = y * Math.sin(tilt) + z * Math.cos(tilt); return [x * Math.cos(roll) - a * Math.sin(roll), x * Math.sin(roll) + a * Math.cos(roll), b]; };
const strip = (s, k) => (Math.abs(k) < 1e-6 ? [s, 0, 0] : [Math.sin(s * k) / k, (1 - Math.cos(s * k)) / k, s * k]);
const mix3 = (a, b, t) => [lerp(a[0], b[0], t), lerp(a[1], b[1], t), lerp(a[2], b[2], t)];
const norm = (v) => { const l = Math.hypot(...v) || 1; return v.map((x) => x / l); };
const TONES = { p: "#D9607F", e: "#B7CFA6", f: "#6FA98B", o: "#7E69BE", l: "#DDB4C6" };

function ringScene() {
  const el = $(".scene-ring"); if (!el) return; const stage = $(".stage", el), pic = $(".ring-pic"), A = $(".ring-a"), B = $(".ring-b"), read = $(".read"), C = $(".ring-c");
  const lite = !full, tones = [...DATA.tones].map((t) => hex(TONES[t])), data = new Float32Array(N28 * STRIDE); let api = null, canvas = null, G = {}, S = { v: -1, day: 23, lift: 23 }, drawn = "", nums = null;
  if (full) {
    canvas = document.createElement("canvas"); canvas.className = "gl"; canvas.setAttribute("aria-hidden", "true"); api = beadStage(canvas);
    if (api) {
      stage.prepend(canvas); stage.classList.add("live"); nums = document.createElement("div"); nums.className = "nums"; nums.setAttribute("aria-hidden", "true");
      nums.innerHTML = Array.from({ length: 28 }, (_, i) => `<span${i > 22 ? " class=soon" : ""}>${i + 1}</span>`).join(""); stage.append(nums);
    }
  }
  const measure = () => {
    const W = VW, H = VH, small = W < 1024; G = { W, H, small, top: topOf(el), len: el.offsetHeight - H };
    let x = pic.offsetLeft, y = pic.offsetTop, p = pic.offsetParent; while (p && p !== stage) { x += p.offsetLeft; y += p.offsetTop; p = p.offsetParent; }
    const w = pic.offsetWidth; G.R = w / 2 * .8375; G.ox = x + w / 2 - W / 2; G.oy = y + w / 2 - H / 2;
    G.line = W * (small ? .96 : .88); G.ly = H * (small ? .04 : .10); G.cell = small ? Math.min((W - 40) / 7.7, H * .085) : Math.min(H * .128, W * .062); G.mx = small ? 0 : W * .215; G.my = small ? H * .06 : 0; S.v = -1; drawn = "";
    if (api) api.size(W, H, Math.min(devicePixelRatio, small ? 2 : 1.75) * slow.scale);
    if (nums) $$("span", nums).forEach((s, i) => { s.style.left = `${W / 2 + G.mx + (i % 7 - 3) * G.cell * 1.1}px`; s.style.top = `${H / 2 + G.my + (Math.floor(i / 7) - 1.5) * G.cell * 1.1}px`; });
  };
  listeners.push(measure); addEventListener("cc:day", (e) => { S.day = e.detail; wake(); });
  const show = (n, a) => { n.style.opacity = a.toFixed(3); n.inert = a < .4; };
  const pose = (s) => {
    const { W, small, R, line, ly, cell, mx, my, ox, oy } = G, up = io(part(s, 0, .12)), a = io(part(s, .40, .62)), TAU = Math.PI * 2;
    const tilt = lerp(1.08, 0, up) + Math.sin(a * Math.PI) * .5, L = lerp(TAU * R, line, io(part(s, .40, .60))), k = lerp(1 / R, 0, a ** .8), step = L / N28, cx = lerp(ox, 0, a), cy = lerp(oy + (1 - up) * 60, ly, a), top = lerp(-R, 0, a);
    for (let i = 0; i < N28; i++) {
      const u = (i + .5 - N28 / 2) * step, [bx, by, th] = strip(u, k), roll = Math.PI * (1 - a); // day 1 begins at twelve o'clock, so the ring opens at the top
      let p = turn([bx, by + top, 0], 0, roll); p = turn(p, tilt, 0); let X = turn(turn([Math.cos(th), Math.sin(th), 0], 0, roll), tilt, 0), Y = turn(turn([-Math.sin(th), Math.cos(th), 0], 0, roll), tilt, 0);
      const lift = Math.max(0, 1 - Math.min(Math.abs(i + 1 - S.lift), 28 - Math.abs(i + 1 - S.lift))) * (1 - part(s, .38, .44)), out = norm([p[0], p[1], 0]);
      let c = [p[0] + cx + out[0] * lift * R * .035, p[1] + cy + out[1] * lift * R * .035, p[2] + lift * R * .16];
      let h = [(step - (small ? 2 : 4)) / 2, lerp(R * .098, small ? 13 : 26, a), lerp(R * .05, small ? 5 : 11, a)], r = Math.min(h[2], h[0]) * .96;
      const row = Math.floor(i / 7), col = i % 7, t = io(part(part(s, .66, .88), row * .13 + col * .018, row * .13 + col * .018 + .5));
      if (t > 0) { c = mix3(c, [mx + (col - 3) * cell * 1.1, my + (row - 1.5) * cell * 1.1, 0], t); c[2] += Math.sin(t * Math.PI) * 170; const f = t * Math.PI * 2; X = [1, 0, 0]; Y = [0, Math.cos(f), Math.sin(f)]; h = mix3(h, [cell / 2, cell / 2, cell * .17], t); r = lerp(r, cell * .165, t); }
      const al = i >= 23 ? lerp(1, .34, part(s, .86, .96)) : 1;
      data.set([...c, ...norm(X), ...norm(Y), ...h, r, ...tones[i], al], i * STRIDE);
    }
  };
  scenes.push({ frame(y, dt) {
    if (y > G.top + G.len + G.H || y < G.top - G.H) return false;
    const to = clamp((y - G.top) / G.len), s = (S.v = S.v < 0 ? to : follow(S.v, to, dt)); let d = S.day - S.lift; if (Math.abs(d) > 14) d -= Math.sign(d) * 28; S.lift = Math.abs(d) < .01 ? S.day : S.lift + d * (1 - Math.exp(-dt / 90)); if (S.lift < .5) S.lift += 28; if (S.lift > 28.5) S.lift -= 28;
    const now = `${s.toFixed(4)}|${S.lift.toFixed(3)}|${root.dataset.theme}`;
    if (now !== drawn) {
      drawn = now; show(A, 1 - part(s, .39, .45)); read.style.opacity = part(s, .07, .12).toFixed(3); show(B, part(s, .565, .61) * (1 - part(s, .66, .70))); show(C, part(s, .78, .83));
      if (nums) nums.style.opacity = part(s, .90, .97).toFixed(3);
      if (api) { pose(s); api.draw(data, .9, dark() ? 1 : 0); }
    }
    return S.v !== to || S.lift !== S.day;
  } });
}
