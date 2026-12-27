// The walk along the sill: frames from Blender on a 2D canvas. Every fourth frame comes first, then the gaps,
// so there is always one near enough to show.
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
