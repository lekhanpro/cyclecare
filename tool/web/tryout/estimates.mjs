// People for whom the browser's estimate is held against the Dart rules run
// on the Dart virtual machine (estimates_test.dart). `node estimates.mjs file`.
import fs from 'node:fs';
import { ago, add, encode, log, period, starts, today, typical, year } from './seeds.mjs';

const from = (cycleDay, lengths, more = {}) => encode({
  periods: starts(cycleDay, lengths).map((d, i) => period(`p${i}`, d, i === 0 && cycleDay <= 5 ? null : add(d, 4))), ...more,
});
export const people = {
  steady: () => typical(),
  oneStart: () => from(9, []),
  irregular: () => from(12, [24, 38, 27, 33, 25, 41, 29]),
  short: () => from(6, [22, 23, 21, 22, 23]),
  late: () => typical({ cycleDay: 36 }),
  due: () => typical({ cycleDay: 29 }),
  pmos: () => from(20, [35, 52, 41, 60, 38], { more: { 'cyclecare.health_conditions.v1': ['pcos'] } }),
  perimenopause: () => from(18, [25, 38, 29, 61, 27], { prefs: { goal: 'perimenopause', profileBirthYear: 1978 } }),
  trying: () => typical({ cycleDay: 9, prefs: { goal: 'tryingToConceive' } }),
  positiveTest: () => typical({ cycleDay: 18, extra: (logs) => { logs.push(log(ago(5), { ovulationTest: 'Negative' })); const l = logs.find((x) => x.date === log(ago(3)).date); if (l) l.ovulationTest = 'Positive'; else logs.push(log(ago(3), { ovulationTest: 'Positive' })); } }),
  temperatures: () => year({ cycleDay: 21 }),
  stoppedPill: () => from(15, [28, 28, 28, 28, 28], { more: { 'cc.life.hormones_from': iso(ago(200)), 'cc.life.hormones_until': iso(ago(16)) } }),
};
function iso(d) { return log(d).date; }
if (process.argv[1]?.endsWith('estimates.mjs') && process.argv[2]) fs.writeFileSync(process.argv[2], JSON.stringify({ today: iso(today()), people: Object.fromEntries(Object.entries(people).map(([k, f]) => [k, f()])) }));
