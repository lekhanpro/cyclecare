// Serves the built web app the way GitHub Pages does: gzip, ten minutes of
// caching, no headers of our own.
//
//   node tool/web/serve.mjs [folder] [port]      http://localhost:8787/app/
//
// The checks drive it from the inside: another release, a file that breaks off,
// no connection at all.
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import { fileURLToPath } from 'node:url';

const TYPES = {
  html: 'text/html; charset=utf-8', js: 'application/javascript; charset=utf-8', mjs: 'application/javascript; charset=utf-8',
  json: 'application/json; charset=utf-8', wasm: 'application/wasm', png: 'image/png', webp: 'image/webp', svg: 'image/svg+xml',
  ttf: 'font/ttf', otf: 'font/otf', woff2: 'font/woff2', mp3: 'audio/mpeg', gz: 'application/gzip', ics: 'text/calendar; charset=utf-8',
};
const PACKED = /\.(html|js|mjs|json|wasm|svg|ttf|otf)$/;

export async function serve(folder, port = 0, { slow = 0 } = {}) {
  const packed = new Map();
  const site = {
    folder, down: false, slow,
    /// path -> 'cut' (the connection breaks half way) or 'changed' (other bytes) or a number (that status)
    broken: new Map(),
    log: [], posts: [],
  };
  const server = http.createServer((req, res) => {
    const url = new URL(req.url, 'http://x');
    const name = decodeURIComponent(url.pathname);
    site.log.push(name);
    if (site.answer?.(req, res, url)) return;
    if (site.down) return req.socket.destroy();
    if (req.method === 'POST') {
      const parts = [];
      req.on('data', (d) => parts.push(d)).on('end', () => {
        site.posts.push({ name, body: Buffer.concat(parts).toString() });
        site.onPost?.(name, Buffer.concat(parts));
        res.writeHead(204).end();
      });
      return;
    }
    let file = path.join(site.folder, path.normalize(name));
    if (fs.existsSync(file) && fs.statSync(file).isDirectory()) file = path.join(file, 'index.html');
    if (!fs.existsSync(file)) return res.writeHead(404, { 'content-type': 'text/html' }).end('404');
    const fault = [...site.broken].find(([p]) => name.endsWith(p))?.[1];
    if (typeof fault === 'number') return res.writeHead(fault).end();
    let body = fs.readFileSync(file);
    if (fault === 'changed') body = Buffer.concat([body, Buffer.from(' ')]);
    const headers = { 'content-type': TYPES[file.split('.').pop()] ?? 'application/octet-stream', 'cache-control': 'max-age=600', etag: `"${body.length}-${fs.statSync(file).mtimeMs}"` };
    if (PACKED.test(file) && /gzip/.test(req.headers['accept-encoding'] ?? '')) {
      const key = file + fs.statSync(file).mtimeMs + (fault ?? '');
      if (!packed.has(key)) packed.set(key, zlib.gzipSync(body, { level: 6 }));
      body = packed.get(key);
      headers['content-encoding'] = 'gzip';
    }
    headers['content-length'] = body.length;
    res.writeHead(200, headers);
    if (fault === 'cut') return res.write(body.subarray(0, body.length >> 1), () => setTimeout(() => req.socket.destroy(), 50));
    if (!site.slow) return res.end(body);
    // Bytes a second, for the numbers on a phone line.
    let at = 0;
    const step = Math.max(1024, site.slow / 20);
    const next = () => {
      if (at >= body.length) return res.end();
      res.write(body.subarray(at, (at += step)), () => setTimeout(next, 50));
    };
    setTimeout(next, 60);
  });
  await new Promise((ok) => server.listen(port, ok));
  site.port = server.address().port;
  site.url = `http://localhost:${site.port}/app/`;
  site.close = () => { server.closeAllConnections(); return new Promise((ok) => server.close(ok)); };
  return site;
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const site = await serve(process.argv[2] ?? 'build/web-app', Number(process.argv[3] ?? 8787));
  console.log(site.url);
}
