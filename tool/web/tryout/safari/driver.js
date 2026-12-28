// Walks the real app inside Safari on an iPhone simulator, where no tool can
// press for us: it finds things through what Flutter tells screen readers and
// gives the page the same finger events a browser would. The server takes a
// picture of the phone each time it is told to.
(() => {
  const wait = (ms) => new Promise((r) => setTimeout(r, ms));
  const tell = (path, body) => fetch(path, { method: 'POST', body: JSON.stringify(body) }).then((r) => r.text());
  const errors = [];
  addEventListener('webglcontextlost', () => errors.push('webglcontextlost at ' + Math.round(performance.now())), true);
  addEventListener('webglcontextrestored', () => errors.push('webglcontextrestored at ' + Math.round(performance.now())), true);
  addEventListener('securitypolicyviolation', (e) => errors.push(`policy: ${e.violatedDirective} ${e.blockedURI} ${e.sourceFile}:${e.lineNumber} ${e.sample}`));
  const get = HTMLCanvasElement.prototype.getContext; const kinds = [], surfaces = [];
  HTMLCanvasElement.prototype.getContext = function (k, ...r) { const c = get.call(this, k, ...r); if (c && /webgl/.test(k)) surfaces.push(c); kinds.push(`${k} ${this.width}x${this.height} ${c ? 'yes' : 'no'}`); return c; };
  if (window.OffscreenCanvas) { const g = OffscreenCanvas.prototype.getContext; OffscreenCanvas.prototype.getContext = function (k, ...r) { const c = g.call(this, k, ...r); kinds.push(`offscreen ${k} ${this.width}x${this.height} ${c ? 'yes' : 'no'}`); return c; }; }
  addEventListener('error', (e) => errors.push(String(e.message)));
  addEventListener('unhandledrejection', (e) => errors.push(String(e.reason)));
  const log = console.error; console.error = (...a) => { errors.push(a.map(String).join(' ')); log(...a); };
  Object.defineProperty(navigator, 'standalone', { get: () => true });
  if (!window.name.includes('seeded')) {
    const x = new XMLHttpRequest(); x.open('GET', '/seed.json', false); x.send();
    for (const [k, v] of Object.entries(JSON.parse(x.responseText))) localStorage.setItem('flutter.' + k, JSON.stringify(v));
    window.name = 'seeded';
  }
  const nodes = () => [...document.querySelectorAll('flt-semantics-host [id^="flt-semantic-node"]')].map((e) => {
    const own = [...e.childNodes].filter((n) => n.nodeType === 3 || (n.nodeType === 1 && !n.id?.startsWith('flt-semantic') && !n.querySelector('[id^="flt-semantic-node"]'))).map((n) => n.textContent).join(' ');
    const r = e.getBoundingClientRect();
    return { label: ((e.getAttribute('aria-label') ?? '') || own).replace(/[  ]/g, ' ').trim(), x: r.x, y: r.y, w: r.width, h: r.height };
  }).filter((n) => n.label && n.w > 0);
  const find = (re) => nodes().filter((n) => re.test(n.label)).sort((a, b) => a.w * a.h - b.w * b.h)[0];
  const finger = async (points, pace = 12) => {
    const view = document.querySelector('flutter-view') ?? document.body;
    const at = document.elementFromPoint(...points[0]) ?? view;
    const send = (type, [x, y]) => at.dispatchEvent(new PointerEvent(type, { pointerId: 7, pointerType: 'touch', isPrimary: true, bubbles: true, cancelable: true, composed: true, clientX: x, clientY: y, button: type === 'pointermove' ? -1 : 0, buttons: type === 'pointerup' ? 0 : 1, width: 20, height: 20, pressure: 0.5 }));
    send('pointerdown', points[0]);
    let [x, y] = points[0];
    for (const [a, b] of points.slice(1)) { const n = Math.max(1, Math.round(Math.hypot(a - x, b - y) / 14)); for (let i = 1; i <= n; i++) { send('pointermove', [x + ((a - x) * i) / n, y + ((b - y) * i) / n]); await wait(pace); } [x, y] = [a, b]; }
    await wait(80); send('pointerup', [x, y]);
  };
  const press = async (re) => {
    for (let i = 0; i < 14; i++) {
      const n = find(re);
      if (n && n.y + n.h / 2 > 0 && n.y + n.h / 2 < innerHeight - (/(Tab \d|^Log$)/.test(n.label) ? 0 : 110)) { await finger([[n.x + n.w / 2, n.y + n.h / 2]]); await wait(1400); return true; }
      await finger([[innerWidth / 2 + 20, innerHeight * 0.7], [innerWidth / 2 + 20, innerHeight * 0.3]]); await wait(500);
    }
    return false;
  };
  const scroll = async (by) => { await finger([[innerWidth / 2 + 20, innerHeight / 2 + by / 2], [innerWidth / 2 + 20, innerHeight / 2 - by / 2]]); await wait(700); };
  const missed = [];
  const go = async (re) => { if (!(await press(re))) missed.push(String(re)); };
  const shot = (name) => (errors.push(`-- ${name} at ${Math.round(performance.now())}`), 0) || tell('/shot', { name });
  addEventListener('load', async () => {
    try {
      for (let i = 0; i < 90 && !document.querySelector('flt-semantics-host [id^="flt-semantic-node"]'); i++) {
        const p = document.querySelector('flt-semantics-placeholder');
        if (p) { const r = p.getBoundingClientRect(); p.dispatchEvent(new MouseEvent('click', { bubbles: true, clientX: r.left + r.width / 2, clientY: r.top + r.height / 2 })); }
        await wait(1000);
      }
      const sheet = new CSSStyleSheet();
      sheet.replaceSync('flt-semantics-host, flt-semantics-host * { pointer-events: none !important; overflow: visible !important; }');
      document.adoptedStyleSheets = [...document.adoptedStyleSheets, sheet];
      await wait(4000);
      await shot('01-today'); await scroll(500); await shot('02-today-lower'); await scroll(-900);
      await go(/^Calendar\b[^]*Tab/); await shot('03-calendar');
      await go(/^Insights\b[^]*Tab/); await shot('04-insights');
      // What an iPhone short of memory does. The page has to come back by itself.
      let taken = 0; for (const c of surfaces) if (!c.isContextLost() && c.canvas.width > 200) { c.getExtension('WEBGL_lose_context').loseContext(); taken++; }
      errors.push(`-- surfaces taken away: ${taken}`); await wait(6000); await shot('04-insights-after-loss');
      await go(/^Care\b[^]*Tab/); await shot('05-care'); await scroll(560); await shot('06-care-lower'); await scroll(500); await shot('07-care-shelves');
      await go(/^Log$/); await wait(800); await shot('08-log'); await go(/^Close the log$/);
      await go(/^Today\b[^]*Tab/); await scroll(-900);
      await go(/^Partner$/); await shot('09-partner');
      await go(/^Together\./); await wait(2500); await shot('10-together'); await wait(12000); await shot('10-together-later');
      await scroll(500); await shot('11-together-lower');
      await go(/^Guess me/); await shot('12-guess'); await go(/^Back$/); await go(/^Back$/); await go(/^Back$/);
      await go(/^Settings$/); await shot('13-you'); await go(/Backup$/); await shot('14-backup'); await go(/^Back$/); await go(/^Back$/);
      await go(/^Ask the CycleCare assistant$/); await shot('15-assistant');
    } catch (e) { errors.push('walk: ' + e); }
    await tell('/done', { agent: navigator.userAgent, size: [innerWidth, innerHeight], errors: errors.slice(0, 60).concat(errors.slice(-60)), count: errors.length, kinds: kinds.slice(0, 40), missed });
  });
})();
