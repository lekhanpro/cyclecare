// Draws the two sharing pictures, 1200 x 630.  node docs/site/social.mjs PLAYWRIGHT_PACKAGE_JSON CHROME
import { createRequire } from "module"; import fs from "fs"; import path from "path"; import { fileURLToPath } from "url";
const [pkg, chrome] = process.argv.slice(2), { chromium } = createRequire(pkg)("playwright-core");
const DOCS = path.resolve(path.dirname(fileURLToPath(import.meta.url)), ".."), TYPE = { webp: "image/webp", avif: "image/avif", woff2: "font/woff2" };
const uri = (f) => `data:${TYPE[f.split(".").pop()]};base64,${fs.readFileSync(path.join(DOCS, f)).toString("base64")}`, logo = fs.readFileSync(DOCS + "/assets/cyclecare-icon.svg", "utf8");
const css = `@font-face{font-family:L;src:url(${uri("assets/fonts/lit-disp-var.woff2")});font-weight:300 700}@font-face{font-family:G;src:url(${uri("assets/fonts/gflex-wght.woff2")});font-weight:400 700}
*{margin:0;box-sizing:border-box}body{width:1200px;height:630px;overflow:hidden;position:relative;font:600 27px/1.3 G;letter-spacing:-.02em;color:#2d2530;background:url(${uri("site/art/wall-plum-light.webp")}) 0 0/100% 100%}
h1{font:400 82px/.96 L;letter-spacing:-.045em;margin-top:52px}.a{position:absolute;inset:0;padding:50px 58px}.l{display:flex;gap:14px;align-items:center}.l svg{width:46px;height:46px}img{position:absolute}
.ph{position:absolute;width:270px;height:576px;border-radius:32px;background:#17121a;padding:9px;box-shadow:0 0 0 4px #d9b6c0,0 40px 60px -20px rgb(94 44 72/.5)}.ph img{position:static;width:100%;height:100%;border-radius:24px}`;
const browser = await chromium.launch({ executablePath: chrome }), page = await browser.newPage({ viewport: { width: 1200, height: 630 } });
const ph = (n, s) => `<div class="ph" style="${s}"><img src="${uri(`assets/shots/${n}-light-540.webp`)}"></div>`;
for (const [name, body] of [
  ["social", `<img src="${uri("site/art/poster-hero-light.webp")}" style="width:760px;left:500px;top:-66px"><div class="a"><p class="l">${logo}CycleCare</p><h1>The period<br>tracker that<br>minds its own<br>business.</h1></div>`],
  ["social-two", `${ph("partner-choose", "left:640px;top:70px;rotate:-5deg")}${ph("partner-room", "left:900px;top:40px;rotate:4deg")}<div class="a"><p class="l">${logo}CycleCare</p><h1 style="font-size:78px">Let someone<br>in, one switch<br>at a time.</h1></div>`]]) {
  await page.setContent(`<style>${css}</style>${body}`); await page.evaluate(() => document.fonts.ready); await page.waitForTimeout(400);
  await page.screenshot({ path: `${DOCS}/assets/${name}.png` });
}
await browser.close();
