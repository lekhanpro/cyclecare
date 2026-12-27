// The room. Every plate was rendered once from the home camera; here it is thrown back onto simple geometry,
// so a moving camera sees true perspective. Units, depths and the hours of light: PLAN.md, sections 3 and 10.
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
  // The pane bends the world a little at its rim, and wholly for one breath as we pass through it.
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
  // Asks for a picture once; draws again when it has come. One upload a frame, so nothing stalls.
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
  // s: a shot. cam, X0, Y0, F, light[6], sky, sun, moon, soft, lens, iris?, view? (another shot for what is outside)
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
    // Things, from the wall towards us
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
    // Air: flame and steam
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
// The light at an hour between two of the five.
function light(h) {
  const i = Math.min(3, Math.floor(h)), t = h - i, m = (a, b) => a.map((v, k) => lerp(v, b[k], t));
  return { light: m(HOURS[i], HOURS[i + 1]), sky: SKY[i].map((c, k) => m(c, SKY[i + 1][k])), tint: m(TINT[i], TINT[i + 1]),
    sun: [.34, lerp(SUNY[i], SUNY[i + 1], t), h > 0 && h < 2 ? (h < 1 ? part(h, .2, .9) : part(2 - h, .1, .8)) : 0], moon: [-.60, lerp(MOONY[i], MOONY[i + 1], t), h > 1.6 && h < 4 ? part(h, 1.7, 2) * (h > 3 ? 4 - h : 1) : 0] };
}
