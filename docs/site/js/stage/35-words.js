// Words become pictures. Each phrase is underlined in ink, then lifts off the paper, travels an arc and lands in the log.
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
