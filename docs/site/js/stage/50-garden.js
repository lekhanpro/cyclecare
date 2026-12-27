// First light. One bed, twenty-eight places: a plant for each day with something recorded, bare earth for the four without.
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
