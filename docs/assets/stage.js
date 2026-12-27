(()=>{
const root = document.documentElement;
const $ = (s, el = document) => el.querySelector(s), $$ = (s, el = document) => [...el.querySelectorAll(s)];
const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v)), lerp = (a, b, t) => a + (b - a) * t;
const io = (t) => { t = clamp(t); return t * t * t * (t * (6 * t - 15) + 10); };
const part = (t, a, b) => clamp((t - a) / (b - a));
const back = (t, c = 1.2) => (t >= 1 ? 1 : t <= 0 ? 0 : 1 + (c + 1) * (t - 1) ** 3 + c * (t - 1) ** 2);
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
const present = (now) => now - stirred < 20000 && !document.hidden;
const stir = () => { stirred = performance.now(); wake(); };
for (const e of ["scroll", "pointermove", "keydown", "touchstart"]) addEventListener(e, stir, { passive: true });
document.addEventListener("visibilitychange", () => { if (!document.hidden) stir(); });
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
function onto(el, q) {
const w = el.offsetWidth, h = el.offsetHeight, L = el.offsetLeft, T = el.offsetTop, [a, b, c, d] = q.map(([x, y]) => [x - L, y - T]);
const x1 = b[0] - c[0], y1 = b[1] - c[1], x2 = d[0] - c[0], y2 = d[1] - c[1], sx = a[0] - b[0] + c[0] - d[0], sy = a[1] - b[1] + c[1] - d[1], D = x1 * y2 - x2 * y1;
const g = (sx * y2 - x2 * sy) / D, i = (x1 * sy - sx * y1) / D;
const m = [b[0] - a[0] + g * b[0], d[0] - a[0] + i * d[0], a[0], b[1] - a[1] + g * b[1], d[1] - a[1] + i * d[1], a[1], g, i];
el.style.transform = `matrix3d(${[m[0] / w, m[3] / w, 0, m[6] / w, m[1] / h, m[4] / h, 0, m[7] / h, 0, 0, 1, 0, m[2], m[5], 0, 1].map((v) => +v.toFixed(7)).join()})`;
}
function program(gl, vs, fs) {
const p = gl.createProgram();
for (const [t, s] of [[gl.VERTEX_SHADER, vs], [gl.FRAGMENT_SHADER, fs]]) {
const x = gl.createShader(t); gl.shaderSource(x, `#version 300 es\n${t === gl.FRAGMENT_SHADER ? "#define FRAG\n" : ""}precision highp float;\n${s}`); gl.compileShader(x);
if (!gl.getShaderParameter(x, gl.COMPILE_STATUS) && !gl.isContextLost()) throw Error(gl.getShaderInfoLog(x));
gl.attachShader(p, x);
}
gl.linkProgram(p); const u = {};
return { p, at: (n) => (n in u ? u[n] : (u[n] = gl.getUniformLocation(p, n))) };
}
function context(canvas, opts) {
const gl = canvas.getContext("webgl2", { alpha: true, antialias: false, powerPreference: "high-performance", failIfMajorPerformanceCaveat: false, ...opts });
if (!gl) return null;
const info = gl.getExtension("WEBGL_debug_renderer_info"), name = info ? String(gl.getParameter(info.UNMASKED_RENDERER_WEBGL)) : "";
if (/swiftshader|llvmpipe|software/i.test(name) && !/force3d/.test(location.search)) return null;
return gl;
}
const waiting = [];
function picture(url) {
const im = new Image(); im.decoding = "async"; im.src = url;
return im.decode().then(() => im);
}
function texture(gl, unit, im) {
const t = gl.createTexture(); gl.activeTexture(gl.TEXTURE0 + 15); gl.bindTexture(gl.TEXTURE_2D, t);
gl.pixelStorei(gl.UNPACK_COLORSPACE_CONVERSION_WEBGL, gl.NONE); gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL, false);
gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, im);
gl.generateMipmap(gl.TEXTURE_2D);
gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR_MIPMAP_LINEAR); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
return t;
}
const DIST = 9, CAMZ = 1.3, SILL = -1.8, GLASS = 1.345;
const HOURS = [ // day gold night lamp candle cottage
[1, 0, 0, 0, 0, 0], [0, 1, 0, .25, 0, .7], [0, .3, .7, 1, .9, 1], [0, 0, 1, 1, 1, 1], [.35, .2, .45, .3, 0, .4]];
const SKY = [["#8FC1E3", "#BFDDEA", "#F3ECDC"], ["#8D7FB6", "#EFA79A", "#FFD79A"], ["#4A4582", "#A878A0", "#F0B08E"], ["#1B2150", "#343A78", "#6C6299"], ["#5C6AA6", "#C79BB4", "#F7CDA6"]].map((s) => s.map(hexl));
const SUNY = [-.9, .12, 1.2, 1.4, 1.4], MOONY = [1.2, 1.1, .22, -.06, .4];
const VIEW = M.view, BOX = {}, DEEP = {};
for (const l of [...VIEW.layers, { name: "cloud", ...VIEW.cloud }]) { BOX[l.name] = l.box; DEEP[l.name] = l.y; }
const TRI = `void main(){ vec2 p = vec2((gl_VertexID<<1)&2, gl_VertexID&2); gl_Position = vec4(p*2.-1., 0., 1.); }`;
const COMMON = `
uniform vec2 V; uniform float dpr; uniform vec3 cam; uniform vec3 pp; // X0 Y0 F
vec3 lin(vec3 c){ return c*(c*(c*.305306011+.682171111)+.012522878); }
vec3 enc(vec3 c){ c = clamp(c, 0., 1.); return max(1.055*pow(c, vec3(.416666667))-.055, 0.); }
vec3 bend(vec3 x){ return mix(x, .9+.1*(1.-exp(-(x-.9)/.1)), step(.9, x)); }
float h1(vec2 p){ p = fract(p*vec2(123.34, 456.21)); p += dot(p, p+45.32); return fract(p.x*p.y); }
float vn(vec2 p){ vec2 i = floor(p), f = fract(p); f = f*f*(3.-2.*f); return mix(mix(h1(i), h1(i+vec2(1,0)), f.x), mix(h1(i+vec2(0,1)), h1(i+vec2(1,1)), f.x), f.y); }
#ifdef FRAG
vec2 here(){ return vec2(gl_FragCoord.x/dpr, V.y-gl_FragCoord.y/dpr); }
vec3 ray(vec2 s){ return vec3((s.x-pp.x)/pp.z, 1., -(s.y-pp.y)/pp.z); }
vec3 dith(vec3 c){ return c + (h1(gl_FragCoord.xy*.137)-.5)/255.; }
#endif
`;
const FVIEW = `${COMMON}
uniform sampler2D fd, fg, fn, md, mg, mn, nd, ng, nn, cl, wt, ho;
uniform vec3 w; uniform float cot, time, soft, lens, hasW; uniform vec3 s0, s1, s2; uniform vec3 sun, moon; uniform vec3 hole; // x y r on screen
uniform vec4 bf, bm, bn, bc, bh; uniform vec4 dp; out vec4 o;
vec3 sky(float v){ v = clamp(v, 0., 1.); float t = v/.55; return v < .55 ? mix(s0, s1, smoothstep(0., 1., t)*.5+t*.5) : mix(s1, s2, (v-.55)/.45); }
vec2 at(vec3 d, float y, vec4 b, out vec2 h){ float f = 9./(9.+y); h = vec2((cam.x+d.x*(y-cam.y))*f, (cam.z+d.z*(y-cam.y)-1.3)*f+1.3); return vec2((h.x-b.x)/(b.y-b.x), (b.w-h.y)/(b.w-b.z)); }
vec4 mixed(sampler2D a, sampler2D b, sampler2D c, vec2 q, float e){
vec4 r = vec4(0.); float k = 0.;
if (w.x > .002) { vec4 t = texture(a, q, e); r += vec4(lin(t.rgb)*w.x, t.a*w.x); k += w.x; }
if (w.y > .002) { vec4 t = texture(b, q, e); r += vec4(lin(t.rgb)*w.y, t.a*w.y); k += w.y; }
if (w.z > .002) { vec4 t = texture(c, q, e); r += vec4(lin(t.rgb)*w.z, t.a*w.z); k += w.z; }
r.a /= max(k, .001); if (q.y < 0.) r.a = 0.; return r; }
void orb(inout vec3 s, vec2 uv, vec3 b, bool warm){
if (b.z < .01) return; float d = length(uv-b.xy); vec3 k = warm ? vec3(1., .87, .54) : vec3(.92, .83, .60); float g = warm ? 1.25 : .5;
s += b.z*(exp(-d/.30)*.55*g+exp(-d/.09)*.35*g)*k*(warm ? vec3(1., .72, .45) : vec3(.3, .325, .5));
float e = clamp((.115-d)*pp.z*.149+.5, 0., 1.)*b.z; vec3 c = k*1.02;
if (!warm) { vec2 m = (uv-b.xy)/.115; c = k*(.80+.28*sqrt(max(0., 1.-dot(m, m))));
c *= 1.-.13*(smoothstep(.30, .22, length(m-vec2(-.30, -.25)))+smoothstep(.22, .14, length(m-vec2(.30, .10)))+smoothstep(.24, .16, length(m-vec2(-.05, .42)))+smoothstep(.16, .08, length(m-vec2(.12, -.48)))); }
s = mix(s, c, e); }
void main(){
vec2 s = here(); vec2 q = s-hole.xy; float r = length(q);
if (r > hole.z+2.) discard;
float e = max(0., r/hole.z-.74)/.26; s -= q/max(r, 1.)*(.035*e*e*hole.z*(1.-lens)) ;
s -= normalize(q+.001)*lens*14.*sin(clamp(r/hole.z, 0., 1.)*3.14159);
vec3 d = ray(s); vec2 uv = vec2(d.x, -d.z)*6.6914-vec2(0., .96654);
vec3 c = sky((uv.y+1.)/1.45); c *= c;
if (w.z > .05) { vec2 g = uv*26.; vec2 i = floor(g); float a = h1(i+3.1); if (a > .80) { vec2 p = i+.2+.6*vec2(h1(i+7.), h1(i+11.)); float z = .035+.05*h1(i+5.); c += exp(-dot(g-p, g-p)/(z*z*2.))*(.3+.7*h1(i+9.))*w.z*w.z*smoothstep(.25, -.5, uv.y)*vec3(1., .95, .85); } }
orb(c, uv, sun, true); orb(c, uv, moon, false);
vec2 h; vec2 p = at(d, dp.x, bc, h); p.x += fract(time*.0016)*.0; vec4 t = texture(cl, p+vec2(-sin(time*.021)*.018, 0.), soft);
if (p.x > 0. && p.x < 1. && p.y > 0. && p.y < 1.) { float a = t.a*(w.x*.95+w.y*.85+w.z*.6); c = mix(c, lin(t.rgb)*(w.x*vec3(1.)+w.y*vec3(1., .74, .72)+w.z*vec3(.22, .24, .48)), a); }
p = at(d, dp.y, bf, h); t = mixed(fd, fg, fn, p, soft); c = mix(c, t.rgb, t.a);
p = at(d, dp.z, bm, h); float wm = hasW > .5 ? texture(wt, p).r : 0.;
if (wm > .01) p += wm*vec2(sin(h.y*150.+time*1.1)*.0009+sin(h.y*61.-time*.7)*.0007, sin(h.x*40.+time*.9)*.0006);
t = mixed(md, mg, mn, p, soft); if (cot > .001) { vec2 g = vec2((h.x-bh.x)/(bh.y-bh.x), (bh.w-h.y)/(bh.w-bh.z)); if (g.x > 0. && g.x < 1. && g.y > 0. && g.y < 1.) { if (wm > .01) g.x += sin(h.y*150.+time*1.1)*.006; t.rgb += cot*lin(texture(ho, g).rgb); } }
if (wm > .01) { for (int i = 0; i < 2; i++) { vec3 b = i == 0 ? sun : moon; if (b.z < .01) continue; float sx = b.x*.14944, dep = clamp((BMZ-h.y)/.9, 0., 1.);
float n = vn(vec2(h.x*15./(.25+dep), log(dep+.05)*34.+time*.5))*.6+vn(vec2(h.x*34./(.25+dep)+7., log(dep+.05)*61.-time*.8))*.4;
float wd = (.010+.055*dep)*(i == 0 ? 1. : .8), k = (d.x-sx)/wd; float g = exp(-k*k)*(smoothstep(.50-.30*exp(-dep*6.), .74, n)+.10)*(1.-.55*dep)*wm;
t.rgb += g*b.z*(i == 0 ? .85*vec3(1., .74, .36) : .55*vec3(.82, .79, .89)); } }
c = mix(c, t.rgb, t.a);
p = at(d, dp.w, bn, h); p.x += .0012*sin(time*.8+h.x*9.)*smoothstep(.55, .1, p.y); t = mixed(nd, ng, nn, p, soft); c = mix(c, t.rgb, t.a);
o = vec4(dith(enc(bend(c))), 1.);
}`;
const FWALL = `${COMMON}
uniform sampler2D pd, pg, pn, pl, pc, gd, gn; uniform float w[5]; uniform vec4 box; uniform vec4 iris; uniform float soft, hasG; out vec4 o;
void main(){
vec2 s = here(); if (iris.w > .5 && length(s-iris.xy) < iris.z-1.) discard;
vec3 d = ray(s), P = cam+d*(-cam.y); float y = 0.; bool wall = true;
float ts = (-1.8-cam.z)/min(d.z, -1e-6), ys = cam.y+ts;
if (d.z < 0. && ys < 0. && ys > -1.2) { P = vec3(cam.x+d.x*ts, ys, -1.8); y = ys; wall = false; }
else { float zf = cam.z+d.z*(-1.2-cam.y);
if (zf <= -1.8) { wall = false; y = zf > -1.93 ? -1.2 : -1.13; P = cam+d*(y-cam.y); } }
float f = 9./(9.+y); vec2 h = vec2(P.x*f, (P.z-1.3)*f+1.3), q = vec2((h.x-box.x)/(box.y-box.x), (box.w-h.y)/(box.w-box.z));
float hole = 0., a = 1.;
if (wall) { float q1 = -.085-cam.y, q2 = .32-cam.y; hole = min(clamp((1.333-length(cam.xz+d.xz*q1))*pp.z/q1+.5, 0., 1.), clamp((1.349-length(cam.xz+d.xz*q2))*pp.z/q2+.5, 0., 1.)); }
vec3 c = vec3(0.);
if (hole < 1.) {
if (w[0] > .002) c += w[0]*lin(texture(pd, q, soft).rgb);
if (w[1] > .002) c += w[1]*lin(texture(pg, q, soft).rgb);
if (w[2] > .002) c += w[2]*lin(texture(pn, q, soft).rgb);
if (w[3] > .002) c += w[3]*lin(texture(pl, q, soft).rgb);
if (w[4] > .002) c += w[4]*lin(texture(pc, q, soft).rgb);
c = enc(bend(c))*(1.-hole);
}
if (hole > 0.) { vec2 g = P.xz; float r = length(g+vec2(.04, -.05))/1.345, shade = .22*smoothstep(.80, 1.04, r); vec3 l = vec3(0.); vec2 u = vec2(g.x/2.8+.5, .5-g.y/2.8);
if (hasG > .5) l = enc((w[0]+.6*w[1])*.6*lin(texture(gd, u).rgb)+w[3]*.6*lin(texture(gn, u).rgb));
c += l*hole; a = 1.-hole+hole*shade; }
if (iris.w > .5) { float k = clamp(length(s-iris.xy)-iris.z+.5, 0., 1.); c *= k; a *= k; }
o = vec4(dith(c)*step(.001, a), a);
}`;
const VQUAD = `${COMMON}
uniform vec4 box; uniform float y; out vec2 uv;
void main(){ vec2 g = vec2(gl_VertexID&1, gl_VertexID>>1); uv = g; float f = 9./(9.+y);
float x = mix(box.x, box.y, g.x)/f, z = (mix(box.w, box.z, g.y)-1.3)/f+1.3, k = pp.z/(y-cam.y);
vec2 s = vec2(pp.x+(x-cam.x)*k, pp.y-(z-cam.z)*k); gl_Position = vec4(s.x/V.x*2.-1., 1.-s.y/V.y*2., 0., 1.); }`;
const FQUAD = `${COMMON}
in vec2 uv; uniform sampler2D pd, pg, pn, pl, pc; uniform float w[5]; uniform vec4 rect; uniform float soft, sway, time; uniform vec4 iris; out vec4 o;
void main(){
if (iris.w > .5 && length(here()-iris.xy) < iris.z) discard;
vec2 g = uv; g.x += sway*sin(time*.6+g.y*3.)*g.y*g.y; vec2 q = rect.xy+g*rect.zw; vec4 t; vec3 c = vec3(0.); float a = 0.;
if (w[0] > .002) { t = texture(pd, q, soft); c += w[0]*lin(t.rgb); a = max(a, t.a); }
if (w[1] > .002) { t = texture(pg, q, soft); c += w[1]*lin(t.rgb); a = max(a, t.a); }
if (w[2] > .002) { t = texture(pn, q, soft); c += w[2]*lin(t.rgb); a = max(a, t.a); }
if (w[3] > .002) c += w[3]*lin(texture(pl, q, soft).rgb);
if (w[4] > .002) c += w[4]*lin(texture(pc, q, soft).rgb);
o = vec4(enc(bend(c))*a, a);
}`;
const FPET = `${COMMON}
in vec2 uv; uniform sampler2D pd; uniform vec3 tint; uniform vec4 rect; uniform vec4 iris; out vec4 o;
void main(){ if (iris.w > .5 && length(here()-iris.xy) < iris.z) discard; vec4 t = texture(pd, rect.xy+uv*rect.zw); o = vec4(t.rgb*tint*t.a, t.a); }`;
const FAIR = `${COMMON}
in vec2 uv; uniform float time, kind, amt, seed; uniform vec4 iris; out vec4 o;
void main(){
if (iris.w > .5 && length(here()-iris.xy) < iris.z) discard;
if (kind < .5) { // steam: thin sheets that rise, lean and part
float v = 1.-uv.y, x = uv.x-.5, m = 0.; float n = vn(vec2(uv.x*5.+seed, v*4.-time*.45))-.5;
for (int i = 0; i < 3; i++) { float q = float(i); float c = (q-1.)*.11*(1.-v*.4)+.085*v*sin(v*(6.5+q)-time*.7+seed*1.7+q*2.1)+.10*n*v, w = .026+.085*v; float k = (x-c)/w; m += exp(-k*k)*(.55+.35*sin(v*9.-time*.9+q*2.+seed)); }
float a = clamp(m, 0., 1.)*clamp(v*7., 0., 1.)*pow(clamp(1.-v, 0., 1.), 1.35)*amt; o = vec4(vec3(1., .985, .965)*a, a); }
else { // flame: blue foot, clear body, white heart, round glow. Three flame heights to a side, wick in the middle
vec2 p = (uv-.5)*6.4; float v = -p.y+.04, vv = clamp(v, 0., 1.), lean = (vn(vec2(time*1.3, seed))-.5)*.9+(vn(vec2(time*5., 3.))-.5)*.22; float x = p.x-lean*pow(vv, 1.8)*.30;
float w = .165*pow(max(sin(3.14159*pow(vv, .60)), 0.), .80)*(1.-.28*vv); float e = .06, q = smoothstep(0., 1., (w-abs(x))/e)*step(0., v)*step(v, 1.);
float core = smoothstep(0., 1., (w*.80-abs(x))/.09)*smoothstep(.02, .30, vv)*clamp(1.25-vv, 0., 1.), foot = clamp(1.-vv/.26, 0., 1.);
vec3 A = vec3(1., .56, .17), H = vec3(1., .955, .80); vec3 c = mix(A, H, core)*(1.-.45*foot)+vec3(.15, .26, .60)*foot*.7; float a = q*(1.-.55*foot)*.96*amt;
float d = length(vec2(p.x, v-.42)), g = (exp(-d/.28)*.30+exp(-d/.85)*.16)*clamp(3.-d, 0., 1.)*amt; o = vec4(c*a+vec3(1., .62, .28)*g*(1.-a), a); }
}`;
const room = {
canvas: null, gl: null, tex: {}, want: new Set(), have: new Set(), lost: false, sky: null,
start() {
const c = document.createElement("canvas"); c.className = "gl"; c.setAttribute("aria-hidden", "true");
const gl = context(c); if (!gl) return false;
this.canvas = c; this.gl = gl; this.build();
c.addEventListener("webglcontextlost", (e) => { e.preventDefault(); this.lost = true; $$(".stage.live").forEach((s) => s.classList.remove("live")); });
c.addEventListener("webglcontextrestored", () => { this.lost = false; this.build(); const w = [...this.want]; this.want.clear(); this.have.clear(); this.tex = {}; w.forEach((k) => this.load(k)); });
return true;
},
build() {
const gl = this.gl;
this.P = { view: program(gl, TRI, FVIEW.replace("BMZ", VIEW.shore.toFixed(4))), wall: program(gl, TRI, FWALL), quad: program(gl, VQUAD, FQUAD), pet: program(gl, VQUAD, FPET), air: program(gl, VQUAD, FAIR) };
gl.bindVertexArray(gl.createVertexArray()); gl.enable(gl.BLEND); gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA);
const t = gl.createTexture(); gl.bindTexture(gl.TEXTURE_2D, t); gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, 1, 1, 0, gl.RGBA, gl.UNSIGNED_BYTE, new Uint8Array(4)); this.none = t;
},
get shape() { return tall ? "tall" : "desk"; },
key(n) { const k = `${this.shape}/${n}`; return DATA.files[k] ? k : DATA.files[n] ? n : null; },
load(k) {
if (!this.gl || !k || this.want.has(k)) return; this.want.add(k);
picture(fileOf(k)).then((im) => { waiting.push([k, im]); wake(); }, () => {});
},
upload() {
if (!waiting.length || this.lost) return false;
const [k, im] = waiting.shift(); this.tex[k] = texture(this.gl, 0, im); this.have.add(k); return true;
},
ask(names) { for (const n of names) this.load(this.key(n)); },
got(names) { return names.every((n) => { const k = this.key(n); return !k || this.have.has(k); }); },
set(hours) { // the plates an hour needs
const w = hours.reduce((a, h) => HOURS[h].map((v, i) => Math.max(v, a[i])), [0, 0, 0, 0, 0, 0]), N = ["day", "gold", "night", "lamp", "candle"], out = ["view_cloud", "water", "cottage_lit", "luna", "bead_day", "bead_night"];
N.forEach((n, i) => { if (w[i]) { out.push(`wall_${n}`, `things_${n}`, `curtain_${n}`); if (i < 3) out.push(`view_far_${n}`, `view_mid_${n}`, `view_near_${n}`); } });
if (w[0] || w[1]) out.push("glass_day"); if (w[3]) out.push("glass_night");
return out;
},
size() {
if (!this.gl) return;
let d = Math.min(devicePixelRatio, tall ? 2 : 1.5); const cap = tall ? 1.6e6 : 2.6e6; d = Math.min(d, Math.sqrt(cap / (VW * VH))) * slow.scale;
this.dpr = Math.max(.5, d); this.canvas.width = Math.round(VW * this.dpr); this.canvas.height = Math.round(VH * this.dpr);
},
bind(P, unit, name, key) { const gl = this.gl; gl.activeTexture(gl.TEXTURE0 + unit); gl.bindTexture(gl.TEXTURE_2D, (key && this.tex[key]) || this.none); gl.uniform1i(P.at(name), unit); },
common(P, s) { const gl = this.gl; gl.useProgram(P.p); gl.uniform2f(P.at("V"), VW, VH); gl.uniform1f(P.at("dpr"), this.dpr); gl.uniform3f(P.at("cam"), ...s.cam); gl.uniform3f(P.at("pp"), s.X0, s.Y0, s.F); },
draw(s, time) {
if (this.lost) return; const gl = this.gl, K = (n) => this.key(n), L = s.light; stats.draws++;
gl.viewport(0, 0, this.canvas.width, this.canvas.height); gl.clearColor(0, 0, 0, 0); gl.clear(gl.COLOR_BUFFER_BIT);
const N = ["day", "gold", "night"], o = s.view || s;
let P = this.P.view; this.common(P, o);
N.forEach((n, i) => { this.bind(P, i, "f" + n[0], K(`view_far_${n}`)); this.bind(P, 3 + i, "m" + n[0], K(`view_mid_${n}`)); this.bind(P, 6 + i, "n" + n[0], K(`view_near_${n}`)); });
this.bind(P, 9, "cl", K("view_cloud")); this.bind(P, 10, "wt", K("water")); this.bind(P, 11, "ho", K("cottage_lit"));
gl.uniform1f(P.at("hasW"), K("water") && this.tex[K("water")] ? 1 : 0); gl.uniform3f(P.at("w"), L[0], L[1], L[2]); gl.uniform1f(P.at("cot"), s.cottage ?? L[5]);
gl.uniform1f(P.at("time"), time); gl.uniform1f(P.at("soft"), (s.soft || 0) * .5); gl.uniform1f(P.at("lens"), s.lens || 0);
s.sky.forEach((c, i) => gl.uniform3f(P.at("s" + i), ...c.map(Math.sqrt))); gl.uniform3f(P.at("sun"), ...s.sun); gl.uniform3f(P.at("moon"), ...s.moon);
for (const [u, n] of [["bf", "far"], ["bm", "mid"], ["bn", "near"], ["bc", "cloud"]]) gl.uniform4f(P.at(u), ...BOX[n]);
gl.uniform4f(P.at("bh"), ...VIEW.cottage);
gl.uniform4f(P.at("dp"), DEEP.cloud, DEEP.far, DEEP.mid, DEEP.near);
const k0 = s.F / (.32 - s.cam[1]); let hx = s.X0 - s.cam[0] * k0, hy = s.Y0 + s.cam[2] * k0, hr = 1.37 * k0;
if (s.iris) { hx = s.iris[0]; hy = s.iris[1]; hr = s.iris[2]; }
gl.uniform3f(P.at("hole"), hx, hy, hr); gl.drawArrays(gl.TRIANGLES, 0, 3);
if (s.only) return;
const iris = s.iris ? [...s.iris, 1] : [0, 0, 0, 0], five = ["day", "gold", "night", "lamp", "candle"];
P = this.P.wall; this.common(P, s); five.forEach((n, i) => this.bind(P, i, "p" + n[0], K(`wall_${n}`))); this.bind(P, 5, "gd", K("glass_day")); this.bind(P, 6, "gn", K("glass_night"));
gl.uniform1f(P.at("hasG"), this.tex[K("glass_day")] || this.tex[K("glass_night")] ? 1 : 0);
const R = M.rooms[this.shape], pl = R.plate; gl.uniform1fv(P.at("w"), L.slice(0, 5)); gl.uniform4f(P.at("box"), ...pl); gl.uniform4f(P.at("iris"), ...iris); gl.uniform1f(P.at("soft"), s.soft || 0);
gl.drawArrays(gl.TRIANGLES, 0, 3);
const list = [], pet = R.anchors.companion, kd = this.tex[K("things_day")] || this.tex[K("things_gold")] || this.tex[K("things_night")];
if (R.curtain) list.push({ y: R.curtain.y, q: "curtain", box: R.curtain.box, rect: [0, 0, 1, 1] });
if (kd) for (const t of R.things) list.push({ y: t.y, q: "things", box: t.box, rect: t.uv });
if (this.tex.luna) list.push({ y: pet.y, pet });
if (this.tex[K("bead_day")] && M.bead) { const a = (s.bead ?? 23) - .5, q = a / 28 * Math.PI * 2, f = 9 / (9 - .125), x = 1.48 * Math.sin(q) * f, z = (1.48 * Math.cos(q) - CAMZ) * f + CAMZ, h = .1 * f; list.push({ y: -.125, q: "bead", box: [x - h, x + h, z - h, z + h], rect: [0, 0, 1, 1] }); }
list.sort((a, b) => b.y - a.y);
for (const t of list) {
if (t.y - s.cam[1] < .15) continue; const near = clamp((2.6 - (t.y - s.cam[1])) / 1.6);
if (t.pet) {
P = this.P.pet; this.common(P, s); this.bind(P, 0, "pd", "luna"); const c = LUNA, f = 9 / (9 + t.y), h = pet.h * f, w = h * c.w / c.h, z = (SILL - .03 - CAMZ) * f + CAMZ, x = pet.x * f;
gl.uniform4f(P.at("box"), x - w / 2, x + w / 2, z, z + h); gl.uniform1f(P.at("y"), t.y); gl.uniform4f(P.at("rect"), c.x, c.y, c.w, c.h); gl.uniform3f(P.at("tint"), ...s.tint); gl.uniform4f(P.at("iris"), ...iris);
} else {
P = this.P.quad; this.common(P, s); five.forEach((n, i) => { const k = K(`${t.q}_${n}`); this.bind(P, i, "p" + n[0], k); });
const w = L.slice(0, 5); if (t.q === "bead") { w[0] += w[1] * .8; w[1] = 0; w[2] = Math.max(w[2] * .9, 0); w[3] = w[4] = 0; } if (!K(`${t.q}_candle`)) w[4] = 0;
gl.uniform1fv(P.at("w"), w); gl.uniform4f(P.at("box"), ...t.box); gl.uniform1f(P.at("y"), t.y); gl.uniform4f(P.at("rect"), ...t.rect); gl.uniform1f(P.at("soft"), (s.soft || 0) + near * 3); gl.uniform1f(P.at("sway"), t.q === "curtain" ? .004 + (s.sway || 0) : 0); gl.uniform1f(P.at("time"), time); gl.uniform4f(P.at("iris"), ...iris);
}
gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
}
P = this.P.air; this.common(P, s); gl.uniform1f(P.at("time"), time); gl.uniform4f(P.at("iris"), ...iris);
const air = (x, y, z, w, up, kind, amt, seed) => { if (amt < .01 || y - s.cam[1] < .4) return; const f = 9 / (9 + y), X = x * f, Z = (z - CAMZ) * f + CAMZ; gl.uniform4f(P.at("box"), X - w / 2 * f, X + w / 2 * f, Z - (1 - up) * w * f, Z + up * w * f); gl.uniform1f(P.at("y"), y); gl.uniform1f(P.at("kind"), kind); gl.uniform1f(P.at("amt"), amt); gl.uniform1f(P.at("seed"), seed); gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4); };
const wk = R.anchors.wick; if (wk) air(wk.x, wk.y, wk.z, .96, .5, 1, L[4], 1);
if (s.air !== 0) R.anchors.steam.forEach((a, i) => air(a.x, a.y, a.z, .62, 1, 0, .24 * L[0] + .18 * L[1] + .17 * L[2], 3 + 3 * i));
},
};
const LUNA = { x: .1621, y: .0215, w: .6621, h: .9531 };
const TINT = [[1, .985, .96], [1, .86, .76], [.84, .69, .67], [.82, .66, .62], [.80, .70, .74]];
const HOME = () => {
const ppu = tall ? Math.max(VH / 8.91, VW / 5.2) : Math.max(VH / 4.945, VW / 9.6);
const cx = tall ? VW / 2 : VW * .7085, cy = tall ? VH * .678 : Math.min(VH * .4445, VH * .935 - 2.42 * ppu);
return { ppu, cx, cy, F: DIST * ppu, X0: cx, Y0: cy - CAMZ * ppu, cam: [0, -DIST, CAMZ] };
};
function light(h) {
const i = Math.min(3, Math.floor(h)), t = h - i, m = (a, b) => a.map((v, k) => lerp(v, b[k], t));
return { light: m(HOURS[i], HOURS[i + 1]), sky: SKY[i].map((c, k) => m(c, SKY[i + 1][k])), tint: m(TINT[i], TINT[i + 1]),
sun: [.34, lerp(SUNY[i], SUNY[i + 1], t), h > 0 && h < 2 ? (h < 1 ? part(h, .2, .9) : part(2 - h, .1, .8)) : 0], moon: [-.60, lerp(MOONY[i], MOONY[i + 1], t), h > 1.6 && h < 4 ? part(h, 1.7, 2) * (h > 3 ? 4 - h : 1) : 0] };
}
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
float edge = smoothstep(.80, .97, abs(L.z)+.10*vn(L.xy*7.+id*3.)); vec3 wood = mix(vec3(.60, .36, .19), vec3(.78, .53, .31), vn(vec2(L.x*3.+id, L.y*26.)));
float side = 1.-smoothstep(.32, .62, abs(L.z)); 
vec3 base = mix(C.rgb*C.rgb, wood*wood, side*.92); base *= .96+.08*vn(L.xy*9.+id*5.);
float dif = max(dot(u, key), 0.), wrap = .5+.5*dot(u, key); vec3 sun = mix(vec3(1.30, 1.18, 1.02), vec3(1.15, .78, .46), night), sky = mix(vec3(.62, .60, .62), vec3(.24, .17, .27), night);
vec3 k = base*(sun*mix(dif, wrap*wrap, .45)+sky*(.55+.45*u.y));
k += base*vec3(.9, .5, .35)*.10*pow(max(-u.y, 0.), 2.);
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
function wordScene() {
const el = $(".scene-log"); if (!el) return; const stage = $(".stage", el); let G = {}, v = -1, bits = [];
const measure = () => {
const say = $(".say:not([hidden])", el), pinned = getComputedStyle(stage).position === "sticky"; v = -1;
bits = $$("li[data-w]", say).map((li) => { const im = $("img", li), mk = $(`mark[data-w="${li.dataset.w}"]`, say); return { li, im, mk }; });
for (const b of bits) { b.li.style.cssText = ""; b.im.style.cssText = ""; b.mk.style.cssText = ""; }
for (const b of bits) { const a = b.mk.getBoundingClientRect(), c = b.im.getBoundingClientRect(); b.dx = a.left + a.width / 2 - c.left - c.width / 2; b.dy = a.top + a.height / 2 - c.top - c.height / 2; }
const top = topOf(el), at = topOf(say); G = pinned ? { from: top + VH * .04, to: top + el.offsetHeight - VH * 1.12 } : { from: at - VH * .62, to: at - VH * .06 };
};
listeners.push(measure); addEventListener("cc:say", () => { measure(); G.now = performance.now(); wake(); });
scenes.push({ frame(y, dt, now) {
if (!bits.length) return false; let to = part(y, G.from, G.to), auto = false;
if (G.now) { const t = part(now - G.now, 0, 2400); auto = t < 1; to = Math.max(t, 0); if (!auto && y >= G.to) G.now = 0; if (!auto) to = 1; }
if (v === to && !auto) return false; v = v < 0 ? to : follow(v, to, dt, 70); const n = bits.length, step = .84 / n;
bits.forEach((b, i) => {
const ink = part(v, i * step, i * step + .10), t = io(part(v, i * step + .07, i * step + .07 + .28)), k = 1 - t, lift = Math.sin(t * Math.PI);
b.mk.style.backgroundSize = `${ink * 100}% 3px`; b.mk.style.opacity = lerp(1, .5, t);
b.im.style.transform = t >= 1 ? "" : `translate(${b.dx * k}px,${b.dy * k - lift * 90}px) scale(${lerp(.55, 1, t) + lift * .35}) rotate(${lift * -9}deg)`; b.im.style.opacity = part(t, 0, .10);
b.li.style.setProperty("--in", part(t, .82, 1).toFixed(3)); b.li.style.zIndex = t > 0 && t < 1 ? 3 : "";
});
return v !== to || auto;
} });
}
function sillScene() {
const el = $(".scene-sill"); if (!el) return; const stage = $(".stage", el), pics = $$(".fr", el);
const canvas = document.createElement("canvas"); canvas.className = "film"; canvas.setAttribute("aria-hidden", "true"); stage.append(canvas);
const cx = canvas.getContext("2d"); let G = {}, v = -1, drawn = -1, frames = [], shape = "", asked = false, came = 0;
const n = () => DATA.frames[shape] || 0;
const load = () => {
if (asked || !full) return; asked = true; const list = [], N = n(), mine = frames;
for (const step of [4, 2, 1]) for (let i = 0; i < N; i += step) if (!list.includes(i)) list.push(i);
if (!list.includes(N - 1)) list.splice(1, 0, N - 1);
const next = () => { if (!list.length || mine !== frames) return; const i = list.shift(); picture(fileOf(`sill/${shape}/f${String(i).padStart(2, "0")}`)).then((im) => { mine[i] = im; came++; drawn = -1; wake(); }, () => {}).then(next); };
for (let k = 0; k < 4; k++) next();
};
const measure = () => {
G = { top: topOf(el), len: el.offsetHeight - VH, W: VW, H: VH }; const s = tall ? "tall" : "desk"; if (s !== shape) { shape = s; frames = []; asked = false; came = 0; }
const d = Math.min(devicePixelRatio, tall ? 2 : 1.5); canvas.width = Math.round(VW * d); canvas.height = Math.round(VH * d); drawn = -1; v = -1;
};
listeners.push(measure);
const near = (i) => { for (let k = 0; k < frames.length + 1; k++) { if (frames[i - k]) return frames[i - k]; if (frames[i + k]) return frames[i + k]; } return null; };
const cover = (im, a) => { const W = canvas.width, H = canvas.height, s = Math.max(W / im.width, H / im.height), w = im.width * s, h = im.height * s; cx.globalAlpha = a; cx.drawImage(im, (W - w) / 2, (H - h) * .62, w, h); };
const pos = { x: 0, y: 0 };
scenes.push({ frame(y, dt) {
if (y > G.top - G.H * 2.5 && y < G.top + G.len + G.H) load();
if (y < G.top - G.H || y > G.top + G.len + G.H) return false;
const last = Math.max(1, n() - 1), to = Math.round(part(clamp((y - G.top) / G.len), .06, .94) * last) / last; v = // it always comes to rest on a whole frame
v < 0 ? to : follow(v, to, dt, 110);
const film = full && !slow.off && came > 3; stage.classList.toggle("live", film); canvas.style.opacity = film ? 1 : 0;
if (film) {
const f = v * (n() - 1), i = Math.floor(f), q = f - i, t = clamp((q - .25) / .5), id = Math.round(f * 20) / 20;
if (id !== drawn) { drawn = id; const a = near(i), b = frames[i + 1]; if (a) { cover(a, 1); if (b && t > .04 && a === frames[i]) cover(b, t); } }
} else pics.forEach((p, k) => { p.style.opacity = k === 0 ? 1 : part(v, k * .5 - .32, k * .5 - .1).toFixed(3); });
return v !== to;
} });
}
function gardenScene() {
const el = $(".scene-garden"); if (!el) return; const stage = $(".stage", el), canvas = $(".grow", el), cx = canvas.getContext("2d"), first = $(".bed-first", el), night = $(".bed-night", el), lip = $(".lip", el), pals = $$(".pal", el), copy = $(".friends .stack"), start = $(".close");
let G = {}, S = { v: -1 }, sheet = null, asked = false, drawn = ""; const spots = M.garden, P = DATA.plants;
const measure = () => {
const W = VW, H = VH, s = spots[tall ? "tall" : "desk"], [bw, bh] = s.size, k = Math.max(W / bw, H / bh), ox = (W - bw * k) / 2, oy = H - bh * k; G = { W, H, top: topOf(el), len: el.offsetHeight - H, s, k, ox, oy }; S.v = -1; drawn = "";
const d = Math.min(devicePixelRatio, 2); canvas.width = Math.round(W * d); canvas.height = Math.round(H * d); G.d = d;
pals.forEach((p, i) => { const [x, y, h] = s.pals[i], w = h * k * bh; p.style.width = `${w}px`; p.style.left = `${ox + x * bw * k - w / 2}px`; p.style.top = `${oy + y * bh * k - w * .985}px`; });
if (lip) { lip.style.left = `${ox}px`; lip.style.width = `${bw * k}px`; lip.style.right = "auto"; }
};
listeners.push(measure);
scenes.push({ frame(y, dt) {
if (!asked && y > G.top - G.H * 2.5) { asked = true; picture(fileOf("plants")).then((im) => { sheet = im; drawn = ""; wake(); }, () => {}); }
if (y < G.top - G.H || y > G.top + G.len + G.H) return false;
const to = clamp((y - G.top + G.H * .35) / (G.len + G.H * .35)), v = (S.v = S.v < 0 ? to : follow(S.v, to, dt)), now = `${v.toFixed(4)}${root.dataset.theme}`;
if (now === drawn) return v !== to; drawn = now;
const day = part(v, .22, .62), lit = dark() ? day * .72 : day; if (first) first.style.opacity = lit.toFixed(3); if (night) night.style.visibility = lit > .999 ? "hidden" : "";
const dim = lerp(.50, 1, lit); for (const p of pals) p.style.filter = lit > .995 ? "" : `brightness(${dim.toFixed(3)}) saturate(${lerp(.8, 1, lit).toFixed(2)})`;
copy.style.color = `rgb(${[0, 1, 2].map((i) => Math.round(lerp([246, 236, 238][i], [46, 38, 44][i], part(lit, .25, .5)))).join()})`; $(".t2", copy).style.color = "inherit";
start.style.opacity = (1 - part(start.getBoundingClientRect().top / VH, tall ? .10 : .16, tall ? .34 : .40)).toFixed(3); 
if (sheet) {
const { d, k, ox, oy, s } = G; cx.setTransform(d, 0, 0, d, 0, 0); cx.clearRect(0, 0, G.W, G.H);
const order = s.places.map((p, i) => [p, i]).sort((a, b) => a[0].y - b[0].y);
for (const [p, i] of order) {
if (p.empty) continue; const t = part(v, .018 * i + .04, .018 * i + .20); if (t <= 0) continue;
const st = t < .42 ? 0 : t < .76 ? 1 : 2, [r, a] = P[p.plant][st], local = back(part(t, [0, .42, .76][st], [.30, .66, 1][st]), 1.4), q = p.scale * s.unit * k * (st ? lerp(.72, 1, local) : local);
cx.save(); cx.translate(ox + p.x * s.size[0] * k, oy + p.y * s.size[1] * k); cx.rotate((1 - local) * (i % 2 ? .05 : -.05)); cx.drawImage(sheet, r[0], r[1], r[2], r[3], -a[0] * q, -a[1] * q, r[2] * q, r[3] * q); cx.restore();
}
if (lit < .995) { cx.globalCompositeOperation = "source-atop"; cx.fillStyle = `rgba(28,24,62,${((1 - lit) * .56).toFixed(3)})`; cx.fillRect(0, 0, G.W, G.H); cx.globalCompositeOperation = "source-over"; }
}
return v !== to;
} });
}
const glOn = full && room.start();
const theme = { t: dark() ? 1 : 0, to: dark() ? 1 : 0 };
addEventListener("cc:theme", () => { theme.to = dark() ? 1 : 0; room.ask(room.set([0, 1, 2, 3])); if (!glOn) theme.t = theme.to; stir(); });
const ptr = { x: 0, y: 0, tx: 0, ty: 0 };
if (matchMedia("(hover: hover) and (pointer: fine)").matches) addEventListener("pointermove", (e) => { ptr.tx = e.clientX / innerWidth * 2 - 1; ptr.ty = e.clientY / innerHeight * 2 - 1; }, { passive: true });
function phoneAt(s, up = 0) {
const b = M.rooms[room.shape].anchors.phone, a = { ...b, y: b.y - 3.4 * up * up, x: b.x + .3 * up }, z0 = SILL - 2.6 * up * up + .22 * Math.sin(Math.min(1, up * 2.2) * Math.PI) * (1 - up), c = Math.cos(.0873), n = Math.sin(.0873), at = (u, w) => { const y = a.y - .04 * a.scale + n * w * a.scale, k = s.F / Math.max(.05, y - s.cam[1]); return [s.X0 + (a.x + u * a.scale - s.cam[0]) * k, s.Y0 - (z0 + c * w * a.scale - s.cam[2]) * k]; };
return [at(-.42, 1.8), at(.42, 1.8), at(.42, 0), at(-.42, 0)];
}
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
})();
