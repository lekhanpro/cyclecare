// Draws the two sharing pictures, 1200 x 630.  node docs/site/social.mjs PLAYWRIGHT_PACKAGE_JSON CHROME
import { createRequire } from "module"; import fs from "fs"; import path from "path"; import { fileURLToPath } from "url";
const [pkg, chrome] = process.argv.slice(2), { chromium } = createRequire(pkg)("playwright-core");
const DOCS = path.resolve(path.dirname(fileURLToPath(import.meta.url)), ".."), files = JSON.parse(fs.readFileSync(DOCS + "/site/art.json")).files;
const uri = (f, t) => `data:${t};base64,${fs.readFileSync(f).toString("base64")}`, art = (k) => uri(`${DOCS}/assets/art/${files[k]}`, k.endsWith("webp") ? "image/webp" : "image/avif");
const last = Object.keys(files).filter((k) => /^sill\/desk\/f\d+/.test(k)).sort().pop(), logo = fs.readFileSync(DOCS + "/assets/cyclecare-icon.svg", "utf8");
const css = `@font-face{font-family:L;src:url(${uri(DOCS + "/assets/fonts/lit-disp-var.woff2", "font/woff2")});font-weight:300 700}@font-face{font-family:G;src:url(${uri(DOCS + "/assets/fonts/gflex-wght.woff2", "font/woff2")});font-weight:400 700}
*{margin:0;box-sizing:border-box}body{width:1200px;height:630px;overflow:hidden;position:relative;font:600 27px/1.3 G;letter-spacing:-.02em}h1{font:400 78px/.98 L;letter-spacing:-.04em}.a,.b{position:absolute;inset:0;padding:52px 56px;display:flex;flex-direction:column}.b{color:#fdf2ea}.l{display:flex;gap:14px;align-items:center}.l svg{width:44px;height:44px}img{position:absolute}`;
const browser = await chromium.launch({ executablePath: chrome }), page = await browser.newPage({ viewport: { width: 1200, height: 630 } });
const ph = uri(`${DOCS}/assets/shots/today-light-540.webp`, "image/webp");
for (const [name, body] of [
  ["social", `<img src="${art("desk/hero_day.webp")}" style="width:1290px;left:-90px;top:-96px"><div style="position:absolute;left:567px;top:316px;width:118px;height:252px;border-radius:15px;background:#17121a;padding:4px;box-shadow:0 0 0 1.5px #5b4a54"><img src="${ph}" style="position:static;width:100%;height:100%;border-radius:11px"></div><div class="a" style="color:#332d31"><p class="l">${logo}CycleCare</p><h1 style="margin-top:44px;font-size:71px">The period<br>tracker that<br>minds its own<br>business.</h1></div>`],
  ["social-two", `<img src="${art(last)}" style="width:1200px;top:-60px"><div class="b"><p class="l">${logo}CycleCare</p><h1 style="margin-top:52px;font-size:72px">Let someone in,<br>one switch<br>at a time.</h1></div>`]]) {
  await page.setContent(`<style>${css}</style>${body}`); await page.evaluate(() => document.fonts.ready); await page.waitForTimeout(300);
  await page.screenshot({ path: `${DOCS}/assets/${name}.png` });
}
await browser.close();
