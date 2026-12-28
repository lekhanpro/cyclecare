// Keeps the whole app on the device and never changes it behind anyone's back.
//
// This file is meant to stay the same from release to release: a browser
// installs a changed service worker by itself, and nobody is asked. What
// belongs to a release is in files.json, a list of files with their SHA-256,
// and that is only read here, checked, and used when the person agreed.
//
//   cyclecare-app-state    which release is in use, which one waits
//   cyclecare-app-<build>  the files of one release, each checked on its way in
//
// Only files on the list are ever stored. Records never pass through here.
'use strict';

const PREFIX = 'cyclecare-app-';
const STATE = PREFIX + 'state';
const ROOT = new URL('./', self.location).href;
const STATE_KEY = ROOT + 'state.json';
const LIST = 'files.json';

const empty = { now: null, ready: null, agreed: false, trial: null, bad: [], leaving: null, refused: null };
let state; // Read once per life of the worker. Only the worker writes it.
const lists = new Map();
let filling = null;

const cacheOf = (build) => caches.open(PREFIX + build);

async function read() {
  if (state) return state;
  const saved = await (await caches.open(STATE)).match(STATE_KEY);
  let value = saved ? await saved.json().catch(() => ({})) : {};
  // A release whose files are gone cannot be in use.
  if (value.now && !(await caches.has(PREFIX + value.now))) value = {};
  return (state = { ...empty, ...value });
}

async function write(change) {
  state = { ...(await read()), ...change };
  await (await caches.open(STATE)).put(STATE_KEY, new Response(JSON.stringify(state)));
  return state;
}

async function listOf(build) {
  if (!build) return null;
  if (!lists.has(build)) {
    const saved = await (await cacheOf(build)).match(ROOT + LIST);
    if (!saved) return null;
    lists.set(build, await saved.json());
  }
  return lists.get(build);
}

// The same question flutter.js asks to choose a drawing engine.
const engine = typeof Intl.v8BreakIterator !== 'undefined' && typeof ImageDecoder !== 'undefined' ? 'chromium' : 'full';
/// What this browser needs offline: not the engine of another browser, nor the
/// pictures a phone fetches once when the app is added.
const wanted = (list) => Object.entries(list.files).filter(([, f]) => !f.for || f.for === engine);

async function hashOf(bytes) {
  const digest = new Uint8Array(await crypto.subtle.digest('SHA-256', bytes));
  return Array.from(digest, (b) => b.toString(16).padStart(2, '0')).join('');
}

/// Loads one file and hands it out only if it is the one on the list.
async function fetchChecked(path, file) {
  // The second try goes past every cache on the way, in case one of them still
  // had the file of the release before.
  for (const cache of ['default', 'reload']) {
    const answer = await fetch(ROOT + path, { cache, credentials: 'omit', redirect: 'error' });
    if (!answer.ok) continue;
    const bytes = await answer.arrayBuffer();
    if (bytes.byteLength === file.size && (await hashOf(bytes)) === file.sha256) {
      return new Response(bytes, { headers: headersFor(path, answer.headers.get('content-type')) });
    }
  }
  throw new Error('not the listed file: ' + path);
}

function headersFor(path, type) {
  const headers = {
    'Content-Type': path.endsWith('.wasm') ? 'application/wasm' : type || 'application/octet-stream',
    'X-Content-Type-Options': 'nosniff',
  };
  if (path === 'index.html') {
    // GitHub Pages cannot send these. From the second start on, we can.
    headers['Content-Security-Policy'] = "frame-ancestors 'none'";
    headers['Referrer-Policy'] = 'no-referrer';
  }
  return headers;
}

/// Brings a release onto the device. Safe to stop at any point: what is there
/// stays, the next call goes on, and nothing uses it until all of it is there.
async function fill(list) {
  const cache = await cacheOf(list.build);
  const current = await read();
  const old = await listOf(current.now);
  const oldCache = old && (await cacheOf(current.now));
  const byHash = new Map(old ? Object.entries(old.files).map(([p, f]) => [f.sha256, p]) : []);
  const have = new Set((await cache.keys()).map((r) => r.url));
  const queue = wanted(list).filter(([path]) => !have.has(ROOT + path));
  let failed = null;
  await Promise.all(
    Array.from({ length: 6 }, async () => {
      while (queue.length && !failed) {
        const [path, file] = queue.shift();
        try {
          const same = byHash.get(file.sha256);
          // Files that did not change come from the release in use. index.html
          // always travels again: its headers are made here.
          const copy = same && path !== 'index.html' ? await oldCache.match(ROOT + same) : null;
          await cache.put(ROOT + path, copy || (await fetchChecked(path, file)));
        } catch (e) {
          failed = e;
        }
      }
    }),
  );
  if (failed) throw failed;
  // Last, so a cache with a list in it is a complete one.
  await cache.put(ROOT + LIST, new Response(JSON.stringify(list)));
  lists.set(list.build, list);
}

function readable(list) {
  return (
    list && list.format === 1 && /^[0-9a-f]{16}$/.test(list.build) && list.files && list.files['index.html'] &&
    Object.entries(list.files).every(
      ([path, f]) => !/^\/|\.\.|:|\\/.test(path) && /^[0-9a-f]{64}$/.test(f.sha256) && Number.isInteger(f.size),
    )
  );
}

/// Looks at the website for a release, and loads it if it is another one.
function look() {
  return (filling ??= (async () => {
    const answer = await fetch(ROOT + LIST, { cache: 'no-store', credentials: 'omit' });
    if (!answer.ok) throw new Error('no list');
    const list = await answer.json();
    if (!readable(list)) throw new Error('unreadable list');
    let s = await read();
    if (list.build === s.now) {
      if (s.ready) await write({ ready: null, agreed: false });
    } else if (!s.now) {
      await fill(list);
      await write({ now: list.build });
    } else if (list.build !== s.ready && !s.bad.includes(list.build)) {
      await fill(list);
      await write({ ready: list.build, agreed: false });
    }
    await tidy();
    return report();
  })().finally(() => (filling = null)));
}

async function tidy() {
  const s = await read();
  const keep = new Set([STATE, PREFIX + s.now, PREFIX + s.ready, PREFIX + (s.trial && s.trial.from)]);
  for (const name of await caches.keys()) {
    if (name.startsWith(PREFIX) && !keep.has(name)) await caches.delete(name);
  }
}

const about = (list) =>
  list && { build: list.build, version: list.version, date: list.date, changes: list.changes, size: list.size };

async function report() {
  const s = await read();
  return { now: about(await listOf(s.now)), ready: about(await listOf(s.ready)), agreed: s.agreed, refused: !!s.ready && s.refused === s.ready };
}

/// The one place where a release takes over: at the start of a page, when the
/// person agreed, all files are there and no other window still runs the old.
async function onStart(event) {
  let s = await read();
  if (s.trial) {
    // It never drew a first picture. Three tries, then the old one returns.
    if (s.trial.starts >= 3 && (await caches.has(PREFIX + s.trial.from))) {
      s = await write({ now: s.trial.from, trial: null, bad: [...s.bad, s.now].slice(-8) });
      await tidy();
    } else {
      s = await write({ trial: { ...s.trial, starts: s.trial.starts + 1 } });
    }
  } else if (s.ready && s.agreed) {
    const pages = await self.clients.matchAll({ type: 'window', includeUncontrolled: true });
    const others = pages.filter(
      (c) => c.url.startsWith(ROOT) && ![event.clientId, event.replacesClientId, event.resultingClientId, s.leaving].includes(c.id),
    );
    const list = await listOf(s.ready);
    if (list && !others.length) {
      s = await write({ now: s.ready, ready: null, agreed: false, leaving: null, trial: { from: s.now, starts: 1 } });
    }
  }
  return s;
}

async function serve(event, path) {
  const start = event.request.mode === 'navigate';
  const s = start ? await onStart(event) : await read();
  if (!s.now) return fetch(event.request);
  if (start) path = 'index.html';
  const saved = await (await cacheOf(s.now)).match(ROOT + path);
  if (saved) return saved;
  const file = (await listOf(s.now))?.files[path];
  if (!file) return new Response('Not part of CycleCare', { status: 404 });
  return fetchChecked(path, file).catch(() => new Response('Not available', { status: 504 }));
}

self.addEventListener('fetch', (event) => {
  const { request } = event;
  if (request.method !== 'GET' || !request.url.startsWith(ROOT)) return;
  const path = decodeURIComponent(new URL(request.url).pathname).slice(new URL(ROOT).pathname.length);
  if (path === 'sw.js' || path === LIST) return;
  event.respondWith(serve(event, path));
});

self.addEventListener('activate', (event) => event.waitUntil(read()));

const orders = {
  report,
  look,
  /// [leaving]: the page starts again at once. While it does, it still counts
  /// as an open window, so it says goodbye first.
  async agree({ build, leaving }, client) {
    if ((await read()).ready === build) await write({ agreed: true, leaving: leaving && client ? client.id : null });
    return report();
  },
  /// Keeps the version in use. The other one stays ready in the settings, but
  /// the app does not ask about it again.
  async refuse({ build }) {
    if ((await read()).ready === build) await write({ agreed: false, refused: build });
    return report();
  },
  /// The page drew its first picture, so this release works.
  async started({ build }, client) {
    const s = await read();
    if (s.trial && s.now === build) await write({ trial: null });
    await tidy();
    // Take over the page that brought us here, but only if it is the same
    // release; otherwise from its next start on.
    if (s.now === build && client && !filling) await self.clients.claim();
    return report();
  },
};

self.addEventListener('message', (event) => {
  const { order, ...rest } = event.data || {};
  const port = event.ports[0];
  if (!port || !Object.hasOwn(orders, order)) return;
  event.waitUntil(
    orders[order](rest, event.source).then(
      (answer) => port.postMessage({ answer }),
      (error) => port.postMessage({ error: String(error && error.message) }),
    ),
  );
});
