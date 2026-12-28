// An iPhone simulator with a hand (Finger.swift) and, in our own pages, an ear:
// a small script the test server adds to the page, which runs what it is given
// and reports back. That works on the home screen too, where no driver reaches.
import { execFileSync, spawn } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const ORDERS = '/tmp/cyclecare-finger';
export const sleep = (ms) => new Promise((ok) => setTimeout(ok, ms));
export const simctl = (...a) => execFileSync('xcrun', ['simctl', ...a], { encoding: 'utf8', maxBuffer: 1 << 28 });

export const PROBE = '<script src="/probe/probe.js"></script>';
const PROBE_JS = `(function () {
  var page = Math.random().toString(36).slice(2), n = 0;
  var send = function (what) { return fetch('/probe/out', { method: 'POST', body: JSON.stringify(Object.assign({ page: page, standalone: navigator.standalone === true }, what)) }).catch(function () {}); };
  window.__report = function (n, value, error) { send({ n: n, value: value, error: error }); };
  var Plain = window.AudioContext, make = document.createElement.bind(document);
  window.__sound = {};
  if (Plain) window.AudioContext = function (o) { var c = new Plain(o); window.__sound.context = c; return c; };
  document.createElement = function (n) { var e = make.apply(null, arguments); if (String(n).toLowerCase() === 'audio') window.__sound.element = e; return e; };
  addEventListener('error', function (e) { send({ problem: String(e.message || (e.target && e.target.src)) }); }, true);
  addEventListener('unhandledrejection', function (e) { send({ problem: 'rejection ' + e.reason }); });
  document.addEventListener('securitypolicyviolation', function (e) { send({ problem: 'policy ' + e.effectiveDirective + ' ' + e.blockedURI }); });
  addEventListener('flutter-first-frame', function () { requestAnimationFrame(function () { send({ drawn: Math.round(performance.now()), controlled: !!navigator.serviceWorker.controller }); }); });
  send({ hello: Math.round(performance.now()) });
  // Not before the page has loaded, or Safari would see one that never ends.
  addEventListener('load', function () { setTimeout(next, 300); });
  function next() {
    var s = document.createElement('script');
    s.src = '/probe/next.js?page=' + page + '&n=' + n++;
    s.onload = function () { s.remove(); next(); };
    s.onerror = function () { s.remove(); setTimeout(next, 500); };
    document.head.appendChild(s);
  }
})();`;

/// Gives [site] (tool/web/serve.mjs) the other end of the probe.
export function listen(site) {
  const ear = { page: null, hellos: [], drawn: [], problems: [], waiting: new Map(), queue: [], held: null, n: 0 };
  const flush = () => {
    if (!ear.held || !ear.queue.length || ear.held.page !== ear.page) return;
    const { res } = ear.held; ear.held = null;
    res.writeHead(200, { 'content-type': 'application/javascript', 'cache-control': 'no-store' }).end(ear.queue.shift());
  };
  site.answer = (req, res, url) => {
    if (!url.pathname.startsWith('/probe/')) return false;
    if (url.pathname === '/probe/probe.js') {
      res.writeHead(200, { 'content-type': 'application/javascript', 'cache-control': 'no-store' }).end(PROBE_JS);
    } else if (url.pathname === '/probe/next.js') {
      ear.held = { res, page: url.searchParams.get('page') };
      flush();
      setTimeout(() => { if (ear.held?.res === res) { ear.held = null; res.writeHead(200, { 'content-type': 'application/javascript', 'cache-control': 'no-store' }).end('0'); } }, 4000);
    } else {
      const parts = [];
      req.on('data', (d) => parts.push(d)).on('end', () => {
        res.writeHead(204).end();
        const what = JSON.parse(Buffer.concat(parts));
        if (what.hello !== undefined) { ear.page = what.page; ear.hellos.push({ at: Date.now(), ...what }); ear.queue.length = 0; }
        if (what.drawn !== undefined) ear.drawn.push({ at: Date.now(), ...what });
        if (what.problem) { ear.problems.push(what.problem); console.log('      page:', what.problem.slice(0, 200)); }
        if (what.n !== undefined) ear.waiting.get(what.n)?.(what);
      });
    }
    return true;
  };
  /// Runs a function in the page that spoke last.
  ear.run = async (work, ...given) => {
    const n = ear.n++;
    const answer = new Promise((ok, no) => {
      ear.waiting.set(n, (what) => (what.error ? no(new Error('in the page: ' + what.error)) : ok(what.value)));
      setTimeout(() => no(new Error('the page did not answer')), 30000);
    });
    ear.queue.push(`(async () => (${work})(${given.map((g) => JSON.stringify(g)).join(',')}))().then((v) => __report(${n}, v === undefined ? null : v), (e) => __report(${n}, null, String(e)));`);
    flush();
    return answer.finally(() => ear.waiting.delete(n));
  };
  return ear;
}

export class Phone {
  constructor(id) { this.id = id; this.n = 0; }

  static build() {
    execFileSync('xcodegen', ['generate'], { cwd: HERE, stdio: 'inherit' });
  }

  async wake({ dark = false } = {}) {
    try { simctl('boot', this.id); } catch { /* It is on already. */ }
    simctl('bootstatus', this.id, '-b');
    simctl('ui', this.id, 'appearance', dark ? 'dark' : 'light');
    simctl('status_bar', this.id, 'override', '--time', '9:41', '--batteryLevel', '100', '--batteryState', 'charged', '--cellularBars', '4', '--wifiBars', '3');
    await this.reach();
  }

  /// Starts the hand, or another one if it died.
  async reach() {
    fs.rmSync(ORDERS, { recursive: true, force: true });
    fs.mkdirSync(ORDERS, { recursive: true });
    this.n = 0;
    const log = fs.openSync(`${ORDERS}.log`, 'a');
    this.hand = spawn('xcodebuild', ['test', '-project', path.join(HERE, 'Finger.xcodeproj'), '-scheme', 'Finger', '-destination', `id=${this.id}`, '-derivedDataPath', '/tmp/finger-build', 'CODE_SIGNING_ALLOWED=NO'], { stdio: ['ignore', log, log] });
    await this.do({ do: 'state' }, 600000);
  }

  async do(order, ms = 90000) {
    if (this.hand?.exitCode != null) await this.reach();
    const n = this.n++;
    fs.writeFileSync(`${ORDERS}/${n}.part`, JSON.stringify(order));
    fs.renameSync(`${ORDERS}/${n}.part`, `${ORDERS}/${n}.json`);
    for (const end = Date.now() + ms; Date.now() < end; await sleep(30)) {
      if (this.hand?.exitCode != null) throw new Error('the hand is gone: ' + fs.readFileSync(`${ORDERS}.log`, 'utf8').slice(-1500));
      if (!fs.existsSync(`${ORDERS}/${n}.out.json`)) continue;
      const answer = JSON.parse(fs.readFileSync(`${ORDERS}/${n}.out.json`));
      if (answer.error) throw new Error(answer.error);
      return answer;
    }
    throw new Error('no answer to ' + JSON.stringify(order));
  }

  tap(x, y) { return this.do({ do: 'tap', x, y }); }
  swipe(x1, y1, x2, y2, more = {}) { return this.do({ do: 'swipe', x1, y1, x2, y2, ...more }); }
  async find(label, more = {}) { return (await this.do({ do: 'find', label, ...more })).found.filter((f) => f.w > 0 && f.h > 0); }
  /// Presses something of the system or of Safari, by its words.
  async press(label, more = {}) {
    const found = await this.find(label, { wait: 8, ...more });
    if (!found.length) throw new Error(`not on the screen: ${label}`);
    const e = found.sort((a, b) => a.w * a.h - b.w * b.h)[more.nth ?? 0];
    await this.tap(e.x + e.w / 2, e.y + e.h / 2);
    return e;
  }
  picture(file) { return this.do({ do: 'picture', file: path.resolve(file) }); }
  async tree(app) { return (await this.do({ do: 'tree', app })).tree; }
  async quit() { try { await this.do({ do: 'quit' }, 20000); } catch { this.hand?.kill(); } }
}
