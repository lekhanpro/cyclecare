// Turns the results of a run into list.json and a report people can read.
//   node report.mjs <folder with results-*.json, anywhere below> [--write]
// list.json: every feature, the steps that try it and what must be true
// afterwards, or why it cannot exist on the web. --write also updates it.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const features = JSON.parse(fs.readFileSync(path.join(here, 'features.json'), 'utf8'));
const results = [];
const walk = (d) => { for (const f of fs.readdirSync(d, { withFileTypes: true })) { const p = path.join(d, f.name); if (f.isDirectory()) walk(p); else if (/^results-.*\.json$/.test(f.name)) results.push(...JSON.parse(fs.readFileSync(p, 'utf8'))); } };
walk(process.argv[2]);

const of = {};
for (const r of results) for (const l of r.log) {
  const o = (of[l.id] ??= { steps: new Set(), checks: new Map(), bad: [], browsers: new Set(), pictures: 0 });
  // What a try found out on its way is not a step.
  if (l.step && !/colours before|^looked at twice|^typed:|^level buttons:|^stored:/.test(l.step)) o.steps.add(l.step.replace(/\s+/g, ' ').slice(0, 160));
  if (l.picture) o.pictures++;
  if (l.check) { o.browsers.add(r.browser); o.checks.set(l.check, (o.checks.get(l.check) ?? true) && l.ok); if (!l.ok) o.bad.push(`${r.browser}, ${r.name}: ${l.check}`); }
}
const list = features.map((f) => {
  const o = of[f.id];
  return {
    id: f.id, name: f.name, where: f.where, ...(f.web ? {} : { web: false }), ...(f.reason ? { reason: f.reason } : {}),
    tries: [...new Set(results.filter((r) => r.log.some((l) => l.id === f.id && l.check)).map((r) => r.name))],
    steps: o ? [...o.steps] : [], mustBeTrue: o ? [...o.checks.keys()].filter((c) => c !== 'nothing went wrong in the console' && c !== 'nothing was asked of another website') : [],
  };
});
const says = (f) => { const o = of[f.id]; return !f.web ? 'cannot be on the web' : !o || !o.checks.size ? 'NOT TRIED' : o.bad.length ? 'FAILS' : 'passed'; };
const count = {};
for (const f of features) (count[says(f)] ??= []).push(f.id);
const lines = ['# Tried out', '', `${features.length} features, ${results.length} tries, ${results.reduce((n, r) => n + r.log.filter((l) => l.check).length, 0)} checks, browsers: ${[...new Set(results.map((r) => r.browser))].join(', ')}`, '',
  ...Object.entries(count).map(([k, v]) => `- ${k}: ${v.length}`), ''];
for (const f of features) { const o = of[f.id]; lines.push(`## ${f.id} ${f.name}: ${says(f)}`); if (f.reason) lines.push(f.reason); if (o) for (const [c, ok] of o.checks) lines.push(`- ${ok ? 'yes' : 'NO'}: ${c}`); if (o?.bad.length) lines.push(...o.bad.map((b) => `- wrong in ${b}`)); lines.push(''); }
fs.writeFileSync(path.join(process.argv[2], 'report.md'), lines.join('\n'));
if (process.argv.includes('--write')) fs.writeFileSync(path.join(here, 'list.json'), JSON.stringify(list, null, 1) + '\n');
console.log(lines.slice(0, 12).join('\n')); console.log('not tried:', (count['NOT TRIED'] ?? []).join(' ')); console.log('fails:', (count.FAILS ?? []).join(' '));
