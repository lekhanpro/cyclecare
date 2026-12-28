// Serves the built app and the probe page, and prints what the page reports.
//   node serve.mjs <build/web-app/app> <port> <files...>
import fs from 'node:fs';
import http from 'node:http';
import path from 'node:path';

const [, , root, port, ...files] = process.argv;
const page = fs.readFileSync(new URL('pictures.html', import.meta.url), 'utf8').replace('FILES', JSON.stringify(files));
const types = { '.js': 'text/javascript', '.wasm': 'application/wasm', '.webp': 'image/webp', '.png': 'image/png' };
http.createServer((q, a) => {
  if (q.method === 'POST') { let s = ''; q.on('data', (d) => (s += d)); q.on('end', () => { console.log(s); a.end('ok'); fs.writeFileSync('safari-pictures.json', s); setTimeout(() => process.exit(0), 500); }); return; }
  if (q.url === '/') { a.writeHead(200, { 'content-type': 'text/html' }); return a.end(page); }
  const f = path.join(root, decodeURIComponent(q.url.replace(/^\/app\//, '').split('?')[0]));
  if (!fs.existsSync(f)) { a.writeHead(404); return a.end(); }
  a.writeHead(200, { 'content-type': types[path.extname(f)] ?? 'application/octet-stream' }); fs.createReadStream(f).pipe(a);
}).listen(+port, '127.0.0.1');
setTimeout(() => { console.log('no answer'); process.exit(1); }, 240000);
