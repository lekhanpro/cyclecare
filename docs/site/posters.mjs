// Draws the stills of the stage: node docs/site/posters.mjs PLAYWRIGHT_PACKAGE_JSON CHROME FOLDER
// Then: python3 docs/site/posters.py FOLDER. The site must be built first.
import { createRequire } from "module"; import http from "http"; import fs from "fs"; import path from "path"; import { fileURLToPath } from "url";
const [pkg, chrome, out] = process.argv.slice(2), { chromium } = createRequire(pkg)("playwright-core"), DOCS = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const T = { ".html": "text/html", ".css": "text/css", ".js": "text/javascript", ".svg": "image/svg+xml", ".avif": "image/avif", ".webp": "image/webp", ".woff2": "font/woff2" };
const srv = http.createServer((q, r) => { let p = path.join(DOCS, decodeURIComponent(q.url.split("?")[0])); if (fs.existsSync(p) && fs.statSync(p).isDirectory()) p += "/index.html"; if (!fs.existsSync(p)) { r.writeHead(404); return r.end(); } r.writeHead(200, { "content-type": T[path.extname(p)] || "application/octet-stream" }); fs.createReadStream(p).pipe(r); }).listen(0);
await new Promise((r) => srv.on("listening", r)); const b = await chromium.launch({ executablePath: chrome, args: ["--no-sandbox", "--use-angle=gl-egl", "--ignore-gpu-blocklist", "--enable-gpu"] });
try {
  for (const mode of ["light", "dark"]) {
    const p = await b.newPage({ viewport: { width: 2200, height: 1000 }, colorScheme: mode }); await p.goto(`http://127.0.0.1:${srv.address().port}/?shot=1`); await p.waitForFunction(() => window.__cc?.ready, null, { timeout: 60000 });
    for (const [name, a] of [["hero", [0, -3, -3]], ["bloom", [1.04, -3, -3]], ["garden", [9, 9, 1.05]], ["flower", [9, 9, -9]]]) {
      const [url, cx, side] = await p.evaluate(async ([a, n]) => { const c = window.__cc; const fl = document.querySelector(".breathe .p-flower"), r = fl.getBoundingClientRect(); scrollTo({ top: n === "flower" ? r.top + scrollY + r.height / 2 - innerHeight / 2 : n === "garden" ? document.querySelector("#start").offsetTop : 0, behavior: "instant" }); c.renderer.setPixelRatio(1); await c.at(a[0], a[1], a[2]); const q = fl.getBoundingClientRect(); return [c.renderer.domElement.toDataURL("image/png"), q.left + q.width / 2, q.height]; }, [a, name]);
      fs.writeFileSync(path.join(out, `${name}-${mode}.png`), Buffer.from(url.split(",")[1], "base64")); if (name === "flower") fs.writeFileSync(path.join(out, "flower.txt"), `${cx} ${side}`);
    }
    await p.close();
  }
} finally { await b.close(); srv.close(); }
