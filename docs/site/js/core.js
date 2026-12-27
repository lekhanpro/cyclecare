// Controls: theme, header, menu, tabs, switches, cards. The scroll pictures are in stage.js, loaded after the first paint.
(() => {
  const root = document.documentElement;
  const $ = (s, el = document) => el.querySelector(s), $$ = (s, el = document) => [...el.querySelectorAll(s)];
  const store = (k, v) => { try { localStorage.setItem(k, v); } catch { /* private mode */ } };
  const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v));
  const calm = () => root.dataset.tier === "still";
  const tell = (name, detail) => dispatchEvent(new CustomEvent("cc:" + name, { detail }));

  // ── The lamp is the theme switch ──
  const system = () => (matchMedia("(prefers-color-scheme: dark)").matches ? "dark" : "light");
  function dress() {
    const dark = root.dataset.theme === "dark", same = root.dataset.theme === system();
    // Pictures follow the system by themselves. When the lamp disagrees, their sources are told.
    if (!same || root.dataset.own) {
      root.dataset.own = "1";
      for (const s of $$("source[data-dark]")) {
        s.dataset.was ??= s.media;
        s.media = dark ? s.dataset.was.replace(/\(prefers-color-scheme: dark\)( and )?/, "") || "all" : "not all";
      }
    }
    for (const b of $$("[data-lamp]")) {
      if (b.type === "checkbox") b.checked = dark; else b.setAttribute("aria-pressed", dark);
      const t = $("span", b);
      if (b.classList.contains("lampkey")) t.textContent = dark ? "Turn off the lamp" : "Light the lamp";
    }
  }
  function lamp(v) {
    root.dataset.theme = v; store("theme", v); dress(); tell("theme", v);
  }
  dress();
  for (const b of $$("[data-lamp]")) b.addEventListener(b.type === "checkbox" ? "change" : "click", () => lamp(root.dataset.theme === "dark" ? "light" : "dark"));
  matchMedia("(prefers-color-scheme: dark)").addEventListener("change", () => { root.dataset.theme = system(); dress(); tell("theme", root.dataset.theme); });

  // ── Menu ──
  const menu = $("#menu"), key = $("#menu-key");
  if (menu && key) {
    key.onclick = () => menu.showModal();
    $("#menu-shut").onclick = () => menu.close();
    menu.addEventListener("click", (e) => { if (e.target.closest("a")) menu.close(); });
    const links = $$("a", menu);
    menu.addEventListener("keydown", (e) => {
      const d = { ArrowDown: 1, ArrowUp: -1 }[e.key]; if (!d) return;
      e.preventDefault(); links[(links.indexOf(document.activeElement) + d + links.length) % links.length].focus();
    });
    const m = $("#motion"); m.checked = !calm();
    m.onchange = () => { store("motion", m.checked ? "full" : "still"); location.reload(); };
  }

  // ── Header: hides on the way down, comes back on the way up ──
  const bar = $("#bar"), dock = $("#dock"), rail = $(".rail"), tones = $$("[data-tone]");
  let marks = [], last = scrollY, down = 0, tick = false, H = innerHeight, full = 1;
  const topOf = (el) => el.getBoundingClientRect().top + scrollY;
  function measure() {
    H = innerHeight; full = Math.max(1, root.scrollHeight - H);
    marks = tones.map((el) => ({ top: topOf(el), end: topOf(el) + el.offsetHeight, tone: el.dataset.tone })).sort((a, b) => a.top - b.top);
    if (!rail) return;
    const items = $$("li", rail), w = rail.offsetWidth; let min = 0;
    items.forEach((li, i) => {
      const hash = $("a", li).hash, t = hash && $(hash);
      let x = t ? clamp(topOf(t) / full) * w : w;
      const lw = li.offsetWidth; x = Math.max(x, min); min = x + lw;
      const room = items.slice(i + 1).reduce((n, l) => n + l.offsetWidth, 0);
      if (i < items.length - 1) li.style.setProperty("--at", Math.min(x, w - room - lw * .5) / w);
    });
  }
  const num = rail && $("b", rail);
  function onScroll() {
    tick = false; const y = scrollY;
    down = y > last ? down + y - last : 0; last = y;
    const at = y + 40; let tone = "panel";
    for (const m of marks) if (at >= m.top && at < m.end) tone = m.tone;
    const night = tone.includes("night"), room = tone.startsWith("room") || tone === "garden";
    // It has no ground only over the very first view. Later, words pass below it, so it is painted.
    bar.dataset.on = room && y < 40 ? "room" : "panel"; bar.classList.toggle("night", night);
    bar.classList.toggle("away", down > (room ? 60 : 600));
    if (down === 0) bar.classList.remove("away");
    if (rail) { const p = clamp(y / full); rail.style.setProperty("--p", p); const d = String(Math.min(28, 1 + Math.floor(p * 28))); if (num.textContent !== d) num.textContent = d; }
    if (y < 40) bar.classList.remove("away");
  }
  if (tones.length) {
    addEventListener("scroll", () => { if (!tick) { tick = true; requestAnimationFrame(onScroll); } }, { passive: true });
    new ResizeObserver(() => { measure(); onScroll(); }).observe(document.body);
    measure(); onScroll();
  } else bar.dataset.on = root.dataset.head = "panel";
  if (dock) {
    const big = $$("main .btn.go"), seen = new Set(big);
    const io = new IntersectionObserver((es) => { for (const e of es) e.isIntersecting ? seen.add(e.target) : seen.delete(e.target); dock.classList.toggle("away", seen.size > 0 || document.body.classList.contains("page-404")); });
    if (big.length) big.forEach((b) => io.observe(b)); else dock.classList.remove("away");
    const secs = [["#two", 1], ["#leaves", 2], ["#today", 0]].map(([s, i]) => [$(s), i]).filter(([e]) => e);
    const as = $$("nav a", dock);
    if (secs.length) addEventListener("scrollend", () => { let on = -1, best = -1; for (const [e, i] of secs) { const t = topOf(e); if (t < scrollY + H * .6 && t > best) { best = t; on = i; } } as.forEach((a, i) => (i === on ? a.setAttribute("aria-current", "true") : a.removeAttribute("aria-current"))); });
  }

  // ── The ring: one input, whatever moves it ──
  const data = $("#data") && JSON.parse($("#data").textContent), day = $("#day");
  if (day) {
    const read = $(".read"), mark = $(".mark"), bd = $$(".ring-pic .bd"); let quiet = 0;
    const set = (d) => {
      const [a, b, c] = data.ring[d - 1];
      $("b span", read).textContent = d; $(".r1", read).textContent = a; $(".r2", read).textContent = b; $(".r3", read).textContent = c;
      mark.style.rotate = `${(d - .5) / 28 * 360}deg`; bd.forEach((el, i) => el.classList.toggle("on", i === d - 1));
      day.setAttribute("aria-valuetext", `Day ${d}. ${a}. ${b}.${c ? ` ${c}.` : ""}`); tell("day", d);
      clearTimeout(quiet);
    };
    day.oninput = () => set(+day.value); set(+day.value);
    // Dragging near the ring turns it. A finger that moves more down than sideways keeps scrolling the page.
    const pic = $(".ring-pic"); let held = null;
    const at = (e) => { const r = pic.getBoundingClientRect(), x = e.clientX - r.left - r.width / 2, y = e.clientY - r.top - r.height / 2; return { d: Math.floor(((Math.atan2(x, -y) / Math.PI / 2 + 1) % 1) * 28) + 1, r: Math.hypot(x, y) / r.width * 2 }; };
    const move = (d) => { if (+day.value !== d) { day.value = d; set(d); } };
    pic.addEventListener("pointerdown", (e) => { const p = at(e); if (p.r > .6 && p.r < 1.14 && e.isPrimary) { held = e.pointerId; if (e.pointerType === "mouse") { pic.setPointerCapture(held); move(p.d); } } });
    pic.addEventListener("pointermove", (e) => { const p = at(e); pic.style.cursor = p.r > .6 && p.r < 1.14 ? "grab" : ""; if (e.pointerId === held) move(p.d); });
    pic.addEventListener("pointerup", (e) => { if (e.pointerId === held) { const p = at(e); if (p.r > .5) move(p.d); } held = null; });
    pic.addEventListener("pointercancel", () => { held = null; });
  }

  // ── How much do your cycles vary? ──
  const row = $(".days-row");
  if (row) {
    const sets = JSON.parse(row.dataset.sets), beads = $$("i", row);
    for (const r of $$("[name=vary]")) r.onchange = () => {
      const [a, m, b] = sets[r.value];
      beads.forEach((el, n) => { el.classList.toggle("on", n >= a && n <= b); el.toggleAttribute("data-m", n === m); el.style.setProperty("--far", Math.abs(n - m)); });
      for (const p of $$(".when")) p.hidden = p.dataset.v !== r.value;
    };
  }

  // ── Another sentence ──
  const says = $$("[data-say]"), next = $("#say-next");
  if (next) next.onclick = () => { const i = says.findIndex((s) => !s.hidden); says[i].hidden = true; const s = says[(i + 1) % says.length]; s.hidden = false; tell("say", s); };

  // ── Stages: a real tab list ──
  const tabs = $$("#stage-tabs button"), ph = $("#stage-phone");
  if (tabs.length) {
    const list = $("#stage-tabs"); list.setAttribute("role", "tablist"); list.setAttribute("aria-orientation", "vertical"); list.setAttribute("aria-labelledby", "h-stages");
    ph.id = "stage-panel"; ph.setAttribute("role", "tabpanel");
    const pick = (i, focus) => {
      tabs.forEach((t, n) => { t.setAttribute("aria-selected", n === i); t.tabIndex = n === i ? 0 : -1; t.classList.toggle("on", n === i); });
      ph.setAttribute("aria-labelledby", tabs[i].id);
      const now = $(`[data-screen="${tabs[i].dataset.stage}"]`, ph), before = $(".top", ph) || $("[data-screen]", ph);
      if (focus) tabs[i].focus({ preventScroll: true });
      if (now === before) return;
      for (const s of $$("[data-screen]", ph)) { s.classList.remove("top", "under"); s.hidden = s !== now && s !== before; }
      before.classList.add("under"); now.classList.add("top");
      if (!calm() && now.animate) now.animate([{ clipPath: "circle(0 at 50% 34%)" }, { clipPath: "circle(120% at 50% 34%)" }], { duration: 700, easing: "cubic-bezier(.5,0,.3,1)" });
    };
    tabs.forEach((t, i) => {
      t.parentNode.setAttribute("role", "presentation"); t.setAttribute("role", "tab"); t.setAttribute("aria-controls", "stage-panel");
      t.onclick = () => pick(i);
      t.onkeydown = (e) => { const n = { ArrowDown: i + 1, ArrowRight: i + 1, ArrowUp: i - 1, ArrowLeft: i - 1, Home: 0, End: tabs.length - 1 }[e.key]; if (n !== undefined) { e.preventDefault(); pick((n + tabs.length) % tabs.length, true); } };
    });
    pick(0);
  }

  // ── The note ──
  const noteEl = $("#note"), late = $("#late");
  if (noteEl) {
    const line = (k) => $(`.ln[data-ln="${k}"]`, noteEl), sw = $$(".can input[data-ln]");
    const show = (el, on) => {
      if (on === el.classList.contains("on")) return;
      el.classList.toggle("on", on); const s = $("span", el);
      if (on) { el.hidden = false; if (!calm()) { const lines = Math.max(1, Math.round(s.offsetHeight / parseFloat(getComputedStyle(s).lineHeight))); s.style.setProperty("--n", lines); s.classList.remove("write"); void s.offsetWidth; s.classList.add("write"); } }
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

  // ── Draw a card ──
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

  // ── Airplane mode ──
  const plane = $("#plane");
  if (plane) {
    const nets = $$("[data-net] em"), only = $("#only"), off = $("#offline"); let t = 0;
    const set = () => { off.classList.toggle("flying", plane.checked); nets.forEach((e) => (e.textContent = plane.checked ? "needs the internet" : "works")); clearTimeout(t); only.textContent = ""; if (plane.checked) t = setTimeout(() => (only.textContent = "Those are the only two things in the app that need it."), calm() ? 0 : 700); tell("plane", plane.checked); };
    plane.onchange = set; plane.checked = false; set();
  }

  // ── The receipt: really counted, so a mistake of ours would show ──
  const slip = $(".slip");
  if (slip) {
    slip.hidden = false;
    const write = () => {
      const all = performance.getEntriesByType("resource"), here = all.filter((e) => e.name.startsWith(location.origin)), doc = performance.getEntriesByType("navigation")[0];
      const kb = (l) => l.reduce((n, e) => n + (e.encodedBodySize || 0), 0), of = (re) => here.filter((e) => re.test(e.name.split("?")[0]));
      const rows = [["This page", 1, doc ? doc.encodedBodySize : 0], ["Pictures", of(/\.(avif|webp|svg|png)$/)], ["Type", of(/\.woff2$/)], ["Style and script", of(/\.(css|js)$/)]].map(([t, l, s]) => (Array.isArray(l) ? [t, l.length, kb(l)] : [t, l, s]));
      const total = rows.reduce((n, r) => n + r[2], 0), size = (b) => (b > 1e6 ? `${(b / 1e6).toFixed(1)} MB` : `${Math.round(b / 1000)} KB`);
      const dl = $("#slip"); dl.textContent = "";
      const line = (a, b, cls) => { const d = document.createElement("div"); if (cls) d.className = cls; d.innerHTML = "<dt></dt><dd></dd>"; d.firstChild.textContent = a; d.lastChild.textContent = b; dl.append(d); };
      rows.forEach(([t, n, s]) => line(t, `${n} ${n === 1 ? "file" : "files"}, ${size(s)}`)); line("In all", size(total)); line("From other companies", String(all.length - here.length), "zero");
    };
    new IntersectionObserver((es, o) => { if (es[0].isIntersecting) { write(); slip.classList.add("print"); o.disconnect(); addEventListener("scrollend", write); } }, { threshold: .3 }).observe(slip);
  }

  // ── Same-origin pages are fetched when a finger or pointer comes near ──
  const done = new Set([location.pathname]);
  const near = (e) => { const a = e.target.closest && e.target.closest("a[href^='/']"); if (!a || done.has(a.pathname)) return; done.add(a.pathname); const l = document.createElement("link"); l.rel = "prefetch"; l.href = a.pathname; document.head.append(l); };
  addEventListener("pointerover", near, { passive: true }); addEventListener("touchstart", near, { passive: true });

  // ── The pictures that move ──
  if (data && !calm()) {
    const go = () => { const s = document.createElement("script"); s.src = data.stage; document.head.append(s); };
    const soon = () => (window.requestIdleCallback || setTimeout)(go, { timeout: 1200 });
    document.readyState === "complete" ? soon() : addEventListener("load", soon);
  }
})();
