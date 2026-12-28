// Serves the built app and the probe page, takes a picture of the simulator
// when the page asks for one, and writes down what the page reports.
//   node serve.mjs <build/web-app/app> <port> <simulator id> <folder> <pictures to compare...>
import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import http from 'node:http';
import path from 'node:path';
import { typical } from '../seeds.mjs';

const [, , root, port, phone, out, ...files] = process.argv;
fs.mkdirSync(out, { recursive: true });
const page = fs.readFileSync(new URL('pictures.html', import.meta.url), 'utf8').replace('FILES', JSON.stringify(files));
const types = { '.js': 'text/javascript', '.wasm': 'application/wasm', '.webp': 'image/webp', '.png': 'image/png', '.html': 'text/html', '.json': 'application/json', '.css': 'text/css', '.mp3': 'audio/mpeg' };
const stop = () => setTimeout(() => process.exit(0), 500);
http.createServer((q, a) => {
  const url = q.url.split('?')[0];
  if (q.method === 'POST') {
    let s = ''; q.on('data', (d) => (s += d)); q.on('end', () => {
      if (url === '/shot') { try { execFileSync('xcrun', ['simctl', 'io', phone, 'screenshot', path.join(out, `${JSON.parse(s).name}.png`)], { stdio: 'ignore' }); } catch (e) { console.log(String(e)); } return a.end('ok'); }
      console.log(url, s); fs.writeFileSync(path.join(out, url === '/done' ? 'walk.json' : 'pictures.json'), s); a.end('ok'); stop();
    }); return;
  }
  if (url === '/') { a.writeHead(200, { 'content-type': 'text/html' }); return a.end(page); }
  if (url === '/seed.json') { a.writeHead(200, { 'content-type': 'application/json' }); return a.end(JSON.stringify(typical())); }
  const f = url === '/app/driver.js' ? new URL('driver.js', import.meta.url).pathname : path.join(root, decodeURIComponent(url.replace(/^\/app\//, '')) || 'index.html');
  if (url === '/app/sw.js' || !fs.existsSync(f)) { a.writeHead(404); return a.end(); }
  a.writeHead(200, { 'content-type': types[path.extname(f)] ?? 'application/octet-stream' });
  if (f.endsWith('index.html')) return a.end(fs.readFileSync(f, 'utf8').replace(/<script/, '<script src="driver.js"></script><script'));
  fs.createReadStream(f).pipe(a);
}).listen(+port, '127.0.0.1');
setTimeout(() => { console.log('no answer'); process.exit(1); }, 600000);
