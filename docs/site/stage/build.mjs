// Bundles the stage with three.js (MIT) into docs/site/js/stage.js. The result is committed, so the site
// builds and checks with Python alone.
//   NODE_PATH=<folder with esbuild and three 0.188> node docs/site/stage/build.mjs
import { createRequire } from "module"; import fs from "fs"; import path from "path"; import crypto from "crypto"; import { fileURLToPath } from "url";
const here = path.dirname(fileURLToPath(import.meta.url)), mods = process.env.NODE_PATH, { build } = createRequire(path.join(mods, "x.js"))("esbuild");
const files = fs.readdirSync(here).filter((f) => f.endsWith(".js")).sort(), sum = crypto.createHash("sha256"); for (const f of files) sum.update(fs.readFileSync(path.join(here, f)));
await build({ entryPoints: [path.join(here, "main.js")], bundle: true, minify: true, format: "esm", target: "es2022", outfile: path.join(here, "../js/stage.js"), legalComments: "none", nodePaths: [mods],
  banner: { js: `// three.js 0.188, copyright 2010-2026 three.js authors, MIT licence. Sources: ${sum.digest("hex").slice(0, 16)}` } });
