(() => {
const root = document.documentElement;
const $ = (s, el = document) => el.querySelector(s), $$ = (s, el = document) => [...el.querySelectorAll(s)];
const store = (k, v) => { try { localStorage.setItem(k, v); } catch { /* private mode */ } };
const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v));
const calm = () => root.dataset.tier === "still";
const tell = (name, detail) => dispatchEvent(new CustomEvent("cc:" + name, { detail }));
const system = () => (matchMedia("(prefers-color-scheme: dark)").matches ? "dark" : "light");
function dress() {
const dark = root.dataset.theme === "dark", same = root.dataset.theme === system();
if (!same || root.dataset.own) {
root.dataset.own = "1";
for (const s of $$("source[data-dark]")) { s.dataset.was ??= s.media; s.media = dark ? "all" : "not all"; }
}
for (const b of $$("[data-lamp]")) b.checked = dark;
}
async function change(from, set) {
const r = from && from.getBoundingClientRect(), run = async () => { set(); dress(); if (window.__cc && window.__cc.ready) await window.__cc.dress().catch(() => {}); };
if (r && r.width) { root.style.setProperty("--vx", `${r.left + r.width / 2}px`); root.style.setProperty("--vy", `${r.top + r.height / 2}px`); }
if (!r || calm() || !document.startViewTransition || document.hidden) return run();
await new Promise((ok) => { const i = new Image(), k = `${from.name === "accent" ? from.value : root.dataset.accent || "plum"}-${from.name === "accent" ? root.dataset.theme : root.dataset.theme === "dark" ? "light" : "dark"}`; i.onload = i.onerror = ok; i.src = data ? data.walls[k] : ""; if (!data) ok(); setTimeout(ok, 500); });
const t = document.startViewTransition(run); t.finished.finally(() => { root.style.removeProperty("--vx"); root.style.removeProperty("--vy"); });
}
const data = $("#data") && JSON.parse($("#data").textContent);
dress();
for (const b of $$("[data-lamp]")) b.onchange = () => change(b, () => { const v = b.checked ? "dark" : "light"; root.dataset.theme = v; store("theme", v); });
matchMedia("(prefers-color-scheme: dark)").addEventListener("change", () => change(null, () => { root.dataset.theme = system(); }));
for (const b of $$("[name=accent]")) b.onchange = () => change(b, () => { root.dataset.accent = b.value; });
for (const m of $$("[data-motion]")) { m.checked = !calm(); m.onchange = () => { store("motion", m.checked ? "full" : "still"); location.reload(); }; }
const counter = document.body.dataset.count;
if (counter && !navigator.webdriver && !navigator.globalPrivacyControl && navigator.doNotTrack !== "1" && location.origin === new URL($("link[rel=canonical]")?.href || location.href).origin) {
const count = (q) => { try { fetch(counter + "?" + new URLSearchParams({ ...q, rnd: Math.random().toString(36).slice(2, 8) }), { mode: "no-cors", keepalive: true, credentials: "omit", referrerPolicy: "no-referrer" }).catch(() => {}); } catch { /* never in the way */ } };
let from = ""; try { const u = new URL(document.referrer); if (u.host !== location.host) from = u.origin; } catch { /* none */ }
count({ p: location.pathname, t: document.title, r: from, s: `${screen.width},${screen.height},1` });
for (const a of $$("a[data-download]")) a.addEventListener("click", () => count({ p: "download", t: "Pressed the download", e: "true" }));
}
const menu = $("#menu"), key = $("#menu-key");
if (menu && key) {
key.onclick = () => { const r = $(".dayring", key).getBoundingClientRect(); menu.style.setProperty("--mx", `${r.left + r.width / 2}px`); menu.showModal(); };
$("#menu-shut").onclick = () => menu.close();
menu.addEventListener("click", (e) => { if (e.target.closest("a")) menu.close(); });
const links = $$("a", menu);
menu.addEventListener("keydown", (e) => {
const d = { ArrowDown: 1, ArrowUp: -1 }[e.key]; if (!d) return;
e.preventDefault(); links[(links.indexOf(document.activeElement) + d + links.length) % links.length].focus();
});
}
const bar = $("#bar"), dock = $("#dock"), ring = $("#dayring"), num = $("b", ring);
let last = scrollY, down = 0, tick = false, H = innerHeight, full = 1;
const topOf = (el) => el.getBoundingClientRect().top + scrollY;
let deeps = [];
function measure() { H = innerHeight; full = Math.max(1, root.scrollHeight - H); deeps = $$(".deep").map((e) => [topOf(e), topOf(e) + e.offsetHeight]); }
function onScroll() {
tick = false; const y = scrollY, p = clamp(y / full); down = y > last ? down + y - last : 0; last = y;
const over = (at) => deeps.some(([a, b]) => at > a && at < b); bar.classList.toggle("on-deep", over(y + 46)); if (dock) dock.classList.toggle("on-deep", over(y + H - 46));
bar.classList.toggle("away", down > 480 && y > 200);
ring.style.setProperty("--p", (Math.floor(p * 28 + .001) / 28 + (p > 0 ? 1 / 56 : 0)).toFixed(3));
if (num) { const d = String(Math.min(28, 1 + Math.floor(p * 28))); if (num.textContent !== d) num.textContent = d; }
}
addEventListener("scroll", () => { if (!tick) { tick = true; requestAnimationFrame(onScroll); } }, { passive: true });
new ResizeObserver(() => { measure(); onScroll(); }).observe(document.body); measure(); onScroll();
if (dock) {
const big = [...$$("main .btn.go"), $("#foot")], seen = new Set(big.slice(0, 1));
const io = new IntersectionObserver((es) => { for (const e of es) e.isIntersecting ? seen.add(e.target) : seen.delete(e.target); dock.classList.toggle("away", seen.size > 0 || document.body.classList.contains("page-404")); });
if (big.length) big.forEach((b) => io.observe(b)); else dock.classList.remove("away");
const secs = [["#today", 0], ["#insights", 1], ["#stages", 0], ["#privacy", 2], ["#start", -1]].map(([s, i]) => [$(s), i]).filter(([e]) => e), as = $$("nav a", dock);
if (secs.length) addEventListener("scrollend", () => { let on = -1; for (const [e, i] of secs) if (topOf(e) < scrollY + H * .6) on = i; as.forEach((a, i) => (i === on ? a.setAttribute("aria-current", "true") : a.removeAttribute("aria-current"))); });
}
const brands = navigator.userAgentData && navigator.userAgentData.brands || [];
function bend() {
const el = $(".bar-in"), w = el.offsetWidth, h = el.offsetHeight, k = 2, c = document.createElement("canvas"); c.width = w / k; c.height = h / k;
const x = c.getContext("2d"), im = x.createImageData(c.width, c.height), r = h / 2, band = 17;
for (let j = 0, i = 0; j < c.height; j++) for (let q = 0; q < c.width; q++, i += 4) {
const X = q * k + 1, Y = j * k + 1, cx = clamp(X, r, w - r), dx = X - cx, dy = Y - r, d = Math.hypot(dx, dy) || 1, e = clamp(1 - (r - d) / band), f = e * e * (3 - 2 * e);
im.data[i] = 128 - dx / d * f * 127; im.data[i + 1] = 128 - dy / d * f * 127; im.data[i + 2] = 128; im.data[i + 3] = 255;
}
x.putImageData(im, 0, 0);
$(".lensdef").innerHTML = `<filter id="bend" x="0" y="0" width="100%" height="100%" color-interpolation-filters="sRGB"><feImage href="${c.toDataURL()}" x="0" y="0" width="${w}" height="${h}" preserveAspectRatio="none" result="m"/><feDisplacementMap in="SourceGraphic" in2="m" scale="44" xChannelSelector="R" yChannelSelector="G"/></filter>`;
el.classList.add("bent");
}
if (brands.some((b) => b.brand === "Chromium") && root.dataset.tier === "full" && innerWidth > 1023) { bend(); let t = 0; addEventListener("resize", () => { clearTimeout(t); t = setTimeout(bend, 200); }); }
const day = $("#day");
if (day) {
const read = $(".read"), mark = $(".mark"), bd = $$(".ring-pic .bd");
const set = (d) => {
const [a, b, c] = data.ring[d - 1];
$("b span", read).textContent = d; $(".r1", read).textContent = a; $(".r2", read).textContent = b; $(".r3", read).textContent = c;
if (mark) mark.style.rotate = `${(d - .5) / 28 * 360}deg`; bd.forEach((el, i) => el.classList.toggle("on", i === d - 1));
day.setAttribute("aria-valuetext", `Day ${d}. ${a}. ${b}.${c ? ` ${c}.` : ""}`); tell("day", d);
};
day.oninput = () => set(+day.value); set(+day.value);
const pic = $(".ring-pic"); let held = null;
const at = (e) => { const r = pic.getBoundingClientRect(), x = e.clientX - r.left - r.width / 2, y = e.clientY - r.top - r.height / 2; return { d: Math.floor(((Math.atan2(x, -y) / Math.PI / 2 + 1) % 1) * 28) + 1, r: Math.hypot(x, y) / r.width * 2 }; };
const move = (d) => { if (+day.value !== d) { day.value = d; set(d); } }, on = (p) => p.r > .45 && p.r < 1.2;
pic.addEventListener("pointerdown", (e) => { const p = at(e); if (on(p) && e.isPrimary) { held = e.pointerId; if (e.pointerType === "mouse") { e.preventDefault(); pic.setPointerCapture(held); move(p.d); pic.style.cursor = "grabbing"; } } });
pic.addEventListener("pointermove", (e) => { const p = at(e); if (held === null) pic.style.cursor = on(p) ? "grab" : ""; if (e.pointerId === held) move(p.d); });
pic.addEventListener("pointerup", (e) => { if (e.pointerId === held) { const p = at(e); if (p.r > .3) move(p.d); } held = null; pic.style.cursor = ""; });
pic.addEventListener("pointercancel", () => { held = null; });
}
const row = $(".days-row");
if (row) {
const sets = JSON.parse(row.dataset.sets), beads = $$("i", row);
for (const r of $$("[name=vary]")) r.onchange = () => {
const [a, m, b] = sets[r.value];
beads.forEach((el, n) => { el.classList.toggle("on", n >= a && n <= b); el.toggleAttribute("data-m", n === m); el.style.setProperty("--far", Math.abs(n - m)); });
for (const p of $$(".when")) p.hidden = p.dataset.v !== r.value;
};
}
const says = $$("[data-say]"), next = $("#say-next");
if (next) next.onclick = () => { const i = says.findIndex((s) => !s.hidden); says[i].hidden = true; const s = says[(i + 1) % says.length]; s.hidden = false; tell("say", s); };
const tabs = $$("#stage-tabs button"), ph = $("#stage-phone");
if (tabs.length) {
const list = $("#stage-tabs"), say = $("#stage-say"); list.setAttribute("role", "tablist"); list.setAttribute("aria-orientation", "vertical"); list.setAttribute("aria-labelledby", "h-stages");
ph.id = "stage-panel"; ph.setAttribute("role", "tabpanel"); ph.tabIndex = 0;
const pick = (i, focus) => {
tabs.forEach((t, n) => { t.setAttribute("aria-selected", n === i); t.tabIndex = n === i ? 0 : -1; t.classList.toggle("on", n === i); });
list.style.setProperty("--at", i); say.textContent = $("span", tabs[i]).textContent; ph.setAttribute("aria-labelledby", tabs[i].id);
const now = $(`[data-screen="${tabs[i].dataset.stage}"]`, ph), before = $(".top", ph) || $("[data-screen]:not([hidden])", ph);
if (focus) tabs[i].focus({ preventScroll: true });
if (list.scrollWidth > list.clientWidth + 4 && focus !== undefined) list.scrollTo({ left: tabs[i].parentNode.offsetLeft - 60, behavior: calm() ? "auto" : "smooth" });
if (now === before) return;
for (const s of $$("[data-screen]", ph)) { s.classList.remove("top", "under"); s.hidden = s !== now && s !== before; }
before.classList.add("under"); now.classList.add("top");
if (!calm() && now.animate) now.animate([{ clipPath: "circle(0 at 0 50%)" }, { clipPath: "circle(150% at 0 50%)" }], { duration: 720, easing: "cubic-bezier(.5,0,.3,1)" });
};
const start = tabs.findIndex((t) => t.classList.contains("on"));
tabs.forEach((t, i) => {
t.parentNode.setAttribute("role", "presentation"); t.setAttribute("role", "tab"); t.setAttribute("aria-controls", "stage-panel");
t.onclick = () => pick(i, false);
t.onkeydown = (e) => { const n = { ArrowDown: i + 1, ArrowRight: i + 1, ArrowUp: i - 1, ArrowLeft: i - 1, Home: 0, End: tabs.length - 1 }[e.key]; if (n !== undefined) { e.preventDefault(); pick((n + tabs.length) % tabs.length, true); } };
});
pick(start); list.scrollLeft = tabs[start].parentNode.offsetLeft - 60;
const dial = $(".dial"); let y0 = null, at0 = 0, moved = false;
dial.addEventListener("pointerdown", (e) => { if (e.pointerType === "mouse" && innerWidth > 1023) { y0 = e.clientY; at0 = tabs.findIndex((t) => t.classList.contains("on")); moved = false; } });
dial.addEventListener("pointermove", (e) => { if (y0 === null) return; const n = clamp(at0 + Math.round((y0 - e.clientY) / 90), 0, tabs.length - 1); if (Math.abs(e.clientY - y0) > 8 && !moved) { moved = true; dial.setPointerCapture(e.pointerId); } if (!tabs[n].classList.contains("on")) pick(n); });
for (const k of ["pointerup", "pointercancel"]) dial.addEventListener(k, () => { y0 = null; });
dial.addEventListener("click", (e) => { if (moved) { e.stopPropagation(); e.preventDefault(); moved = false; } }, true);
}
for (const b of $$(".sound")) {
let a; const t = $("small", b);
b.onclick = () => {
if (!a) { a = new Audio(); a.loop = true; a.preload = "auto"; a.src = a.canPlayType('audio/ogg; codecs="vorbis"') || a.canPlayType('audio/ogg; codecs="opus"') ? b.dataset.sound : b.dataset.alt; a.volume = .7; }
const on = b.getAttribute("aria-pressed") !== "true"; b.setAttribute("aria-pressed", on); t.textContent = on ? "Playing. Press to stop" : "Play";
if (on) a.play().catch(() => { b.setAttribute("aria-pressed", false); t.textContent = "Your browser would not play it"; }); else a.pause();
};
}
const breath = $("#breath");
if (breath) {
const box = $(".breathe"), say = $("#breath-say"); let t = 0;
const turn = (on) => {
clearTimeout(t); box.classList.toggle("breathing", on); breath.setAttribute("aria-pressed", on); $("span", breath).textContent = on ? "Stop" : "Breathe with the flower"; say.textContent = ""; tell("breath", on);
const step = (i) => { say.textContent = i ? "Breathe out" : "Breathe in"; t = setTimeout(step, i ? 6000 : 4000, 1 - i); }; if (on) step(0);
};
breath.onclick = () => turn(!box.classList.contains("breathing"));
new IntersectionObserver((es) => { if (!es[0].isIntersecting && box.classList.contains("breathing")) turn(false); }).observe(box);
}
const coin = $("#coin");
if (coin) {
const looks = JSON.parse(coin.dataset.looks), im = $$("img", coin), name = $("#coin-name"); let k = 0;
coin.onclick = () => { k++; const l = looks[k % looks.length]; im[k % 2].src = l[0]; $("span", coin).style.setProperty("--k", k); name.textContent = l[1]; };
}
const noteEl = $("#note"), late = $("#late");
if (noteEl) {
const line = (k) => $(`.ln[data-ln="${k}"]`, noteEl), sw = $$(".can input[data-ln]");
const show = (el, on) => {
if (on === el.classList.contains("on")) return;
el.classList.toggle("on", on); const s = $("span", el);
if (on) { el.hidden = false; if (!calm()) { s.classList.remove("write"); void s.offsetWidth; s.classList.add("write"); } }
else if (calm()) el.hidden = true;
else s.animate([{ opacity: 1, filter: "none" }, { opacity: 0, filter: "blur(2px)" }], { duration: 260 }).onfinish = () => { if (!el.classList.contains("on")) el.hidden = true; };
};
const draw = () => {
const isLate = late.getAttribute("aria-pressed") === "true", on = (k) => sw.find((i) => i.dataset.ln === k).checked;
const cycle = on("phase") || on("est"), any = sw.some((i) => i.checked);
show(line("phase"), on("phase") && !isLate); show(line("est"), on("est") && !isLate);
show(line("mood"), on("mood")); show(line("help"), on("help"));
show(line("late"), isLate && cycle); show(line("none"), !any);
$("#late-note").classList.toggle("on", isLate && cycle);
};
sw.forEach((i) => (i.onchange = draw));
late.onclick = () => { late.setAttribute("aria-pressed", late.getAttribute("aria-pressed") !== "true"); draw(); };
}
const deck = $("#deck");
if (deck) {
const list = JSON.parse(deck.dataset.cards), top = $("#card"), under = $(".c2", deck); let n = 0, busy = false;
const put = (el, i) => ($("p", el).textContent = list[(i + list.length) % list.length]);
put(under, 1);
const draw = (dir = 1) => {
if (busy) return; n++;
if (calm() || !top.animate) { put(top, n); put(under, n + 1); return; }
busy = true; deck.classList.add("turning");
top.animate([{ transform: "none" }, { transform: `translate3d(${dir * 34}%,-16%,160px) rotateY(${dir * 96}deg) rotateZ(${dir * 5}deg)`, offset: .46 }, { transform: `translate3d(${dir * 74}%,6%,20px) rotateY(${dir * 180}deg) rotateZ(${dir * -4}deg)`, opacity: 1, offset: .9 }, { transform: `translate3d(${dir * 80}%,9%,0) rotateY(${dir * 182}deg) rotateZ(${dir * -4}deg)`, opacity: 0 }], { duration: 640, easing: "cubic-bezier(.4,.05,.3,1)" })
.onfinish = () => { put(top, n); put(under, n + 1); busy = false; deck.classList.remove("turning"); };
};
$("#card-next").onclick = () => draw();
let x0 = null; top.addEventListener("pointerdown", (e) => { x0 = e.clientX; });
top.addEventListener("pointerup", (e) => { if (x0 !== null) draw(e.clientX < x0 - 20 ? -1 : 1); x0 = null; }); top.addEventListener("pointercancel", () => { x0 = null; });
}
const plane = $("#plane");
if (plane) {
const nets = $$("[data-net] em"), only = $("#only"), off = $("#privacy"); let t = 0;
const set = () => { off.classList.toggle("flying", plane.checked); nets.forEach((e) => (e.textContent = plane.checked ? "needs the internet" : "works")); clearTimeout(t); only.textContent = ""; if (plane.checked) t = setTimeout(() => (only.textContent = "Those are the only two things in the app that need it."), calm() ? 0 : 700); tell("plane", plane.checked); };
plane.onchange = set; plane.checked = false; set();
}
const slip = $(".slip");
if (slip) {
slip.hidden = false;
const write = () => {
const all = performance.getEntriesByType("resource"), here = all.filter((e) => e.name.startsWith(location.origin)), doc = performance.getEntriesByType("navigation")[0];
const kb = (l) => l.reduce((n, e) => n + (e.encodedBodySize || 0), 0), of = (re) => here.filter((e) => re.test(e.name.split("?")[0]));
const rows = [["This page", 1, doc ? doc.encodedBodySize : 0], ["Pictures", of(/\.(avif|webp|svg|png)$/)], ["Type", of(/\.woff2$/)], ["Style and script", of(/\.(css|js)$/)], ["Sound", of(/\.(ogg|m4a)$/)]].map(([t, l, s]) => (Array.isArray(l) ? [t, l.length, kb(l)] : [t, l, s]));
const total = rows.reduce((n, r) => n + r[2], 0), size = (b) => (b > 1e6 ? `${(b / 1e6).toFixed(1)} MB` : `${Math.round(b / 1000)} KB`);
const dl = $("#slip"); dl.textContent = "";
const line = (a, b, cls) => { const d = document.createElement("div"); if (cls) d.className = cls; d.innerHTML = "<dt></dt><dd></dd>"; d.firstChild.textContent = a; d.lastChild.textContent = b; dl.append(d); };
rows.forEach(([t, n, s]) => line(t, `${n} ${n === 1 ? "file" : "files"}, ${size(s)}`)); line("In all", size(total)); line("From other companies", String(all.length - here.length), "zero");
};
new IntersectionObserver((es, o) => { if (es[0].isIntersecting) { write(); slip.classList.add("print"); o.disconnect(); addEventListener("scrollend", write); } }, { threshold: .3 }).observe(slip);
}
for (const a of $$(".hero a[href*='#']")) a.addEventListener("click", (e) => { const t = $(a.hash); if (!t || calm()) return; e.preventDefault(); history.pushState(null, "", a.hash); t.scrollIntoView({ behavior: "smooth" }); });
const done = new Set([location.pathname]);
const near = (e) => { const a = e.target.closest && e.target.closest("a[href^='/']"); if (!a || done.has(a.pathname)) return; done.add(a.pathname); const l = document.createElement("link"); l.rel = "prefetch"; l.href = a.pathname; document.head.append(l); };
addEventListener("pointerover", near, { passive: true }); addEventListener("touchstart", near, { passive: true });
if (data && calm()) $("#gl").remove();
if (data && !calm()) {
const go = () => { if (root.dataset.film !== undefined) { const s = document.createElement("script"); s.type = "module"; s.src = data.stage; s.onerror = () => root.removeAttribute("data-film"); document.head.append(s); } else $("#gl").remove(); };
const soon = () => (window.requestIdleCallback || setTimeout)(go, { timeout: 600 });
document.readyState === "complete" ? soon() : addEventListener("load", soon);
}
})();
(() => {
const root = document.documentElement, $ = (s, el = document) => el.querySelector(s), $$ = (s, el = document) => [...el.querySelectorAll(s)];
const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v)), part = (t, a, b) => clamp((t - a) / (b - a)), lerp = (a, b, t) => a + (b - a) * t;
const io = (t) => { t = clamp(t); return t * t * t * (t * (6 * t - 15) + 10); };
const near = (v, to, dt, tau) => { const n = to + (v - to) * Math.exp(-dt / tau); return Math.abs(n - to) < 4e-4 * Math.max(1, Math.abs(to)) ? to : n; };
if (root.dataset.tier === "still") return;
const el = $("#field");
if (el) new IntersectionObserver((es, o) => { if (es[0].isIntersecting) { o.disconnect(); lens(el); } }, { rootMargin: "120% 0px" }).observe(el);
function lens(el) {
const c = document.createElement("canvas"), gl = c.getContext("webgl2", { alpha: true, antialias: false, premultipliedAlpha: true }); if (!gl) return el.classList.add("flat");
const cols = +el.dataset.cols, rows = +el.dataset.rows, names = JSON.parse(el.dataset.names), tag = $("#lens-name");
const sh = (t, s) => { const o = gl.createShader(t); gl.shaderSource(o, s); gl.compileShader(o); return o; }, pr = gl.createProgram();
gl.attachShader(pr, sh(gl.VERTEX_SHADER, "#version 300 es\nin vec2 p; void main(){ gl_Position=vec4(p,0.,1.); }"));
gl.attachShader(pr, sh(gl.FRAGMENT_SHADER, `#version 300 es
precision highp float; uniform sampler2D s; uniform vec2 v,g,l; uniform float cell,shift,R,dark; out vec4 o;
vec4 at(vec2 p,float bias){ float r=floor(p.y/cell); float dir=mod(r,2.)*2.-1.; float x=p.x+shift*dir*(.6+.22*mod(r*2.,3.))+r*cell*.37; vec2 q=vec2(x,p.y)/cell; q.y=mod(q.y+g.y*4.,g.y); q.x=mod(q.x+r*5.,g.x);
vec2 dx=vec2(1./cell,0.)*exp2(bias); return textureGrad(s,q/g,dx/g.x,vec2(0.,dx.x/g.y)); }
void main(){ vec2 p=vec2(gl_FragCoord.x,v.y-gl_FragCoord.y); vec2 d=p-l; float r=length(d)/R; vec4 c=at(p,0.); float px=1.5/R;
float sh=exp(-pow(max(length(d-vec2(0.,R*.16))/R-.86,0.)*4.2,2.)); vec4 back=vec4(c.rgb,c.a);
back=mix(back,vec4(vec3(.20,.05,.14)*.0,1.)*vec4(1.,1.,1.,.0)+vec4(vec3(.24,.09,.17),1.)*.30,sh*.55*(1.-dark*.2));
if(r<1.+px){ float z=sqrt(max(0.,1.-r*r)); float k=mix(1.55,.50,pow(z,.62)); vec2 q=l+d*k; float e=pow(r,7.)*.05;
vec4 a=at(l+d*(k-e),-.8), b=at(q,-.8), f=at(l+d*(k+e),-.8); vec4 G=vec4(a.r,b.g,f.b,(a.a+b.a+f.a)/3.);
vec3 body=mix(vec3(1.,.975,.985),vec3(.27,.17,.23),dark); float veil=mix(.60,.72,dark); G=G+vec4(body*veil,veil)*(1.-G.a);
vec3 n=vec3(d/R,z); float rim=smoothstep(.86,1.,r); vec3 ir=.5+.5*cos(6.283*(vec3(0.,.33,.67)+r*1.1+n.x*.3)); G.rgb+=ir*rim*.10; G.rgb*=1.-.26*smoothstep(.80,.97,r)*(1.-smoothstep(.97,1.,r));
float hi=smoothstep(.16,.02,abs(length(n.xy-vec2(-.18,-.22))-.62))*smoothstep(-.2,.75,dot(normalize(n.xy+1e-4),normalize(vec2(-.62,-.78)))); G+=vec4(hi*.62); G+=vec4(smoothstep(.955,.985,r)*.42*(.5-.5*dot(n.xy,vec2(.5,.8)))+smoothstep(.95,1.,r)*.12);
G=min(G,vec4(1.)); c=mix(G,back,smoothstep(1.-px,1.+px,r)); } else c=back;
float edge=1.; o=c*edge; }`)); gl.linkProgram(pr); if (!gl.getProgramParameter(pr, gl.LINK_STATUS)) return el.classList.add("flat"); gl.useProgram(pr);
gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer()); gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), gl.STATIC_DRAW); const pl = gl.getAttribLocation(pr, "p"); gl.enableVertexAttribArray(pl); gl.vertexAttribPointer(pl, 2, gl.FLOAT, false, 0, 0);
const U = Object.fromEntries(["v", "g", "l", "cell", "shift", "R", "dark"].map((k) => [k, gl.getUniformLocation(pr, k)]));
const im = new Image(); im.src = el.dataset.sheet;
im.decode().then(() => {
gl.bindTexture(gl.TEXTURE_2D, gl.createTexture()); gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL, true); gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, im); gl.generateMipmap(gl.TEXTURE_2D);
gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR_MIPMAP_LINEAR); const an = gl.getExtension("EXT_texture_filter_anisotropic"); if (an) gl.texParameteri(gl.TEXTURE_2D, an.TEXTURE_MAX_ANISOTROPY_EXT, 4);
el.append(c, tag); start();
}).catch(() => el.classList.add("flat"));
let W = 1, HH = 1, D = 1, x = .3, y = .5, hx = null, hy = null, seen = false, awake = false, last = 0, sh0 = null, said = "";
const size = () => { D = Math.min(devicePixelRatio, 1.5); W = el.clientWidth; HH = el.clientHeight; c.width = W * D; c.height = HH * D; };
const wake = () => { if (!awake && seen) { awake = true; last = performance.now(); requestAnimationFrame(tick); } };
function tick(now) {
awake = false; if (!c.isConnected) return; const dt = clamp(now - last, 1, 50); last = now; const r = el.getBoundingClientRect(), p = clamp((innerHeight - r.top) / (innerHeight + r.height)), cell = HH / (HH > 520 ? 5 : 4.4), R = Math.min(HH * .30, W * .30);
const to = p * cell * 9, tx = hx ?? lerp(.16, .84, io(part(p, .22, .80))), ty = hy ?? .5 + .16 * Math.sin(p * 9); sh0 ??= to;
const b = [x, y, sh0].join(); x = near(x, tx, dt, hx === null ? 130 : 60); y = near(y, ty, dt, hy === null ? 130 : 60); sh0 = near(sh0, to, dt, 90);
gl.viewport(0, 0, c.width, c.height); gl.uniform2f(U.v, c.width, c.height); gl.uniform2f(U.g, cols, rows); gl.uniform2f(U.l, x * c.width, y * c.height); gl.uniform1f(U.cell, cell * D); gl.uniform1f(U.shift, (sh0 + W) * D); gl.uniform1f(U.R, R * D); gl.uniform1f(U.dark, root.dataset.theme === "dark" ? 1 : 0); gl.drawArrays(gl.TRIANGLES, 0, 3);
const row = Math.floor(y * HH / cell), dir = (row % 2) * 2 - 1, X = x * W + (sh0 + W) * dir * (.6 + .22 * ((row * 2) % 3)) + row * cell * .37, m = (a, n) => ((a % n) + n) % n, name = names[m(row, rows) * cols + Math.floor(m(X / cell + row * 5, cols))];
if (name !== said) { said = name; tag.textContent = name; tag.hidden = false; }
tag.style.transform = `translate(${clamp(x * W, 80, W - 80).toFixed(1)}px,${Math.min(HH - 46, y * HH + R + 16).toFixed(1)}px)`;
if (b !== [x, y, sh0].join()) wake();
}
function start() {
el.classList.add("live"); size(); new IntersectionObserver((es) => { seen = es[0].isIntersecting; wake(); }).observe(el); addEventListener("scroll", wake, { passive: true }); new ResizeObserver(() => { size(); wake(); }).observe(el);
new MutationObserver(wake).observe(root, { attributes: true, attributeFilter: ["data-theme"] });
const hand = (e) => { const r = el.getBoundingClientRect(); hx = clamp((e.clientX - r.left) / r.width); hy = clamp((e.clientY - r.top) / r.height, .1, .9); wake(); };
el.addEventListener("pointermove", hand); el.addEventListener("pointerdown", hand); for (const k of ["pointerleave", "pointercancel"]) el.addEventListener(k, () => { hx = hy = null; wake(); });
}
}
const log = $(".log");
if (log) {
const stage = $(".stage", log); let G = {}, v = -1, bits = [], awake = false, last = 0, seen = false; const topOf = (e) => e.getBoundingClientRect().top + scrollY;
const measure = () => {
const say = $(".say:not([hidden])", log), pinned = getComputedStyle(stage).position === "sticky", VH = innerHeight; v = -1;
bits = $$("li[data-w]", say).map((li) => ({ li, im: $("img", li), mk: $(`mark[data-w="${li.dataset.w}"]`, say) }));
for (const b of bits) { b.li.style.cssText = ""; b.im.style.cssText = ""; b.mk.style.cssText = ""; }
for (const b of bits) { const a = b.mk.getBoundingClientRect(), c = b.im.getBoundingClientRect(); b.dx = a.left + a.width / 2 - c.left - c.width / 2; b.dy = a.top + a.height / 2 - c.top - c.height / 2; }
const top = topOf(log), at = topOf(say); G = { ...G, from: pinned ? top + VH * .04 : at - VH * .62, to: pinned ? top + log.offsetHeight - VH * 1.12 : at - VH * .06 };
};
const wake = () => { if (!awake && seen) { awake = true; last = performance.now(); requestAnimationFrame(tick); } };
function tick(now) {
awake = false; const dt = clamp(now - last, 1, 50); last = now; const y = scrollY; let to = part(y, G.from, G.to), auto = false;
if (G.now) { const t = part(now - G.now, 0, 2400); auto = t < 1; to = t; if (!auto && y >= G.to) G.now = 0; }
if (v === to && !auto) return; v = v < 0 ? to : near(v, to, dt, 70); const n = bits.length, step = .84 / n;
bits.forEach((b, i) => {
const ink = part(v, i * step, i * step + .10), t = io(part(v, i * step + .07, i * step + .35)), k = 1 - t, lift = Math.sin(t * Math.PI);
b.mk.style.backgroundSize = `${ink * 100}% 3px`; b.mk.style.opacity = lerp(1, .55, t);
b.im.style.transform = t >= 1 ? "" : `translate(${b.dx * k}px,${b.dy * k - lift * 90}px) scale(${lerp(.55, 1, t) + lift * .5}) rotate(${lift * -9}deg)`; b.im.style.opacity = part(t, 0, .10);
b.li.style.setProperty("--in", part(t, .82, 1).toFixed(3)); b.li.style.zIndex = t > 0 && t < 1 ? 3 : "";
});
if (v !== to || auto) wake();
}
new IntersectionObserver((es) => { seen = es[0].isIntersecting; if (seen) { measure(); wake(); } }, { rootMargin: "20% 0px" }).observe(log);
addEventListener("scroll", wake, { passive: true }); addEventListener("resize", () => { measure(); wake(); }); addEventListener("cc:say", () => { measure(); G.now = performance.now(); wake(); });
}
})();
