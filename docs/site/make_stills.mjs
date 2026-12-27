// Draws the wall for the first paint with the page's own engine, so that the canvas later takes over without a visible change.
//   node docs/site/make_stills.mjs PLAYWRIGHT_PACKAGE_JSON CHROME OUTDIR
// Needs a built page (build.py). Writes OUTDIR/{desk,tall}/{hero_day,hero_night,room_dusk}.png; import_art.py --stills encodes them.
import { createRequire } from "module"; import http from "http"; import fs from "fs"; import path from "path"; import { fileURLToPath } from "url";
const [pkg, chrome, out] = process.argv.slice(2), { chromium } = createRequire(pkg)("playwright-core");
const DOCS = path.resolve(path.dirname(fileURLToPath(import.meta.url)), ".."), T = { html: "text/html", css: "text/css", js: "text/javascript", avif: "image/avif", webp: "image/webp", svg: "image/svg+xml", png: "image/png", woff2: "font/woff2" };
const server = http.createServer((q, a) => { let f = DOCS + q.url.split("?")[0]; if (f.endsWith("/")) f += "index.html"; try { const b = fs.readFileSync(f); a.setHeader("content-type", T[f.split(".").pop()] || "text/plain"); a.end(b); } catch { a.statusCode = 404; a.end(); } }).listen(0);
await new Promise((r) => server.on("listening", r));
const browser = await chromium.launch({ executablePath: chrome, args: ["--headless=new", "--use-angle=gl-egl", "--ignore-gpu-blocklist"] });
for (const [shape, W, H, ppu, x, z] of [["desk", 1680, 1050, 175, 6.4, 3], ["tall", 900, 1627, 900 / 5.2, 2.6, 6.3]]) {
  const page = await browser.newPage({ viewport: { width: W, height: H } });
  await page.goto(`http://localhost:${server.address().port}/?force3d`); await page.waitForFunction(() => window.ccStage, null, { timeout: 20000 });
  fs.mkdirSync(path.join(out, shape), { recursive: true });
  for (const [name, hour] of [["hero_day", 0], ["hero_night", 3], ["room_dusk", 2]]) {
    const url = await page.evaluate(async ([hour, ppu, x, z]) => {
      const { room, light } = ccStage, need = room.set([0, 1, 2, 3]); room.ask(need);
      while (!room.got(need)) { ccStage.wake(); await new Promise((r) => setTimeout(r, 60)); }
      room.dpr = 1; room.canvas.width = innerWidth; room.canvas.height = innerHeight;
      room.draw({ ...light(hour), cam: [0, -9, 1.3], F: 9 * ppu, X0: x * ppu, Y0: (z - 1.3) * ppu, air: 0, bead: 23, soft: 0 }, 0);
      return room.canvas.toDataURL("image/png");
    }, [hour, ppu, x, z]);
    fs.writeFileSync(path.join(out, shape, name + ".png"), Buffer.from(url.split(",")[1], "base64"));
  }
  await page.close();
}
await browser.close(); server.close();
