// Which jobs the workflow starts: all tries, a few to a job, in both engines.
// While working on something, name it in now.json: {"only": "ring|journal"}.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
let now = {};
try { now = JSON.parse(fs.readFileSync(path.join(here, 'now.json'), 'utf8')); } catch { /* everything */ }
const only = new RegExp(now.only ?? '.', 'i');
const plan = [];
for (const part of ['daily', 'health', 'stages', 'care', 'partner', 'system', 'looks']) {
  const tries = (await import(`./tries/${part}.mjs`)).default;
  const each = 2, shards = Math.ceil(tries.length / each);
  for (const browser of now.browsers ?? ['webkit', 'chromium']) {
    for (let i = 1; i <= shards; i++) {
      const mine = tries.filter((_, n) => n % shards === i - 1);
      if (!mine.some((t) => only.test(`${part} ${t.name} ${t.ids.join(' ')}`))) continue;
      plan.push({ browser, part, shard: `${i}/${shards}`, key: String(i), ...(now.only ? { only: now.only } : {}) });
    }
  }
}
process.stdout.write(JSON.stringify(plan));
