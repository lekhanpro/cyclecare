// Made-up people, as the app itself stores them. Dates move with the clock.
export const DAY = 86400000;
const two = (n) => String(n).padStart(2, '0');
export const today = () => { const n = new Date(); return new Date(n.getFullYear(), n.getMonth(), n.getDate()); };
export const add = (d, n) => new Date(d.getFullYear(), d.getMonth(), d.getDate() + n);
export const ago = (n) => add(today(), -n);
export const iso = (d) => `${d.getFullYear()}-${two(d.getMonth() + 1)}-${two(d.getDate())}T00:00:00.000`;
export const MONTHS = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
const WEEK = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
/** "Monday, December 28, 2026", as the calendar names a day. */
export const long = (d) => `${WEEK[d.getDay()]}, ${MONTHS[d.getMonth()]} ${d.getDate()}, ${d.getFullYear()}`;
export const short = (d) => `${MONTHS[d.getMonth()].slice(0, 3)} ${d.getDate()}`;
/** "28 Dec" */
export const dayMonth = (d) => `${d.getDate()} ${MONTHS[d.getMonth()].slice(0, 3)}`;

export function period(id, start, end, more = {}) {
  return {
    id, startDate: iso(start), endDate: end ? iso(end) : null, flow: 'medium', symptoms: [], notes: '',
    excludeFromPredictions: false, predictionExclusionReason: null, ...more,
  };
}

export function log(date, more = {}) {
  const moods = more.moods ?? (more.mood ? [more.mood] : []);
  return {
    schema: 2, date: iso(date), flow: null, mood: moods[0] ?? null, moods, symptoms: [], symptomLevels: {}, painLevel: null,
    painLocation: [], painInterference: null, discharge: null, cervicalMucus: null, cervicalPosition: null,
    cervicalFirmness: null, cervicalOpening: null, temperatureCelsius: null, temperatureContext: [], weightKg: null,
    heightCm: null, sleepHours: null, sleepQuality: null, energy: null, waterMl: null, exerciseType: [],
    exerciseMinutes: null, appetite: null, intimacy: null, protection: null, libido: null, pregnancyTest: null,
    ovulationTest: null, testNote: null, medicineTaken: null, medicineName: null, medicineDose: null, careActions: [],
    padCount: null, tamponCount: null, cupEmpties: null, cupMl: null, changeRate: null, largeClots: null, leaks: null,
    nightChanges: null, bleedingMissed: null, painContext: [], notes: '', ...more, mood: moods[0] ?? null, moods,
  };
}

export const PREFS = {
  averageCycleLength: 28, averagePeriodLength: 5, lutealPhaseLength: 13, lutealPhaseLengthChosen: false,
  remindersEnabled: true, periodReminderEnabled: true, ovulationReminderEnabled: false, dailyLogReminderEnabled: false,
  pillReminderEnabled: false, reminderHour: 9, reminderMinute: 0, profileName: 'Ava', profileBirthYear: 1996,
  goal: 'trackPeriods', onboardingCompleted: true,
};

export function encode({ periods = [], logs = [], prefs = {}, more = {}, companion = true }) {
  return {
    'cyclecare.periods.v1': JSON.stringify(periods),
    'cyclecare.daily_logs.v1': JSON.stringify(logs),
    'cyclecare.preferences.v1': JSON.stringify({ ...PREFS, ...prefs }),
    ...(companion ? {
      'cc.companion.v2': JSON.stringify({
        version: 2, type: 'bunny', name: 'Luna', visibility: 'show', motion: 'system', notesEnabled: true, since: null,
        importedMoments: 0, bonus: {}, found: [], placed: {}, pendingFind: null, noteHistory: {}, questDay: null,
        questShown: [], questHistory: {}, questDone: false, lastVisit: null, introSeen: true,
      }),
    } : {}),
    'cc.palette': 0,
    ...more,
  };
}

/** Starts of [lengths.length] + 1 periods, the last one [cycleDay] - 1 days ago. */
export function starts(cycleDay, lengths) {
  const out = [ago(cycleDay - 1)];
  for (const n of lengths) out.push(add(out[out.length - 1], -n));
  return out;
}

/** Ava: a steady cycle, notes on two days out of three for two months. */
export function typical({ cycleDay = 23, lengths = [28, 27, 29, 28, 28, 28], prefs, more, days = 60, extra } = {}) {
  const s = starts(cycleDay, lengths);
  const periods = s.map((d, i) => period(`made-up-${i}`, d, i === 0 && cycleDay <= 5 ? null : add(d, 4)));
  const moods = ['Calm', 'Happy', 'Sensitive', 'Energetic', 'Calm', 'Focused'];
  const symptoms = [['Cramps'], [], ['Bloating'], ['Headache', 'Fatigue'], [], ['Tender breasts']];
  const logs = [log(today(), { flow: 'none', mood: 'Calm', symptoms: ['Bloating'] })];
  for (let n = 1; n <= days; n++) {
    if (n % 3 === 1 && n > 6) continue;
    const date = ago(n);
    const day = Math.round((date - s[0]) / DAY);
    const bleeding = day >= 0 && day < 5;
    logs.push(log(date, {
      flow: bleeding ? (day < 2 ? 'heavy' : 'light') : null, mood: moods[n % 6], symptoms: symptoms[n % 6],
      painLevel: bleeding ? 4 : 0, temperatureCelsius: +(36.3 + (n % 7) * 0.05).toFixed(2),
      sleepHours: +(6.5 + (n % 5) * 0.4).toFixed(1), waterMl: 1200 + (n % 4) * 300,
    }));
  }
  if (extra) extra(logs, s, periods);
  return encode({ periods, logs, prefs, more });
}

export const empty = (o = {}) => encode({ prefs: { profileBirthYear: null }, ...o });

/** A made-up year with a clear rhythm, for everything that needs many days. */
export function year({ prefs, more, cycleDay = 23 } = {}) {
  const lengths = [28, 27, 29, 28, 30, 27, 28, 29, 28, 27, 28];
  const s = starts(cycleDay, lengths);
  const periods = s.map((d, i) => period(`year-${i}`, d, add(d, i % 3 === 0 ? 5 : 4)));
  const logs = [];
  const first = s[s.length - 1];
  for (let d = first; d <= today(); d = add(d, 1)) {
    const at = s.findIndex((x) => x <= d);
    const day = Math.round((d - s[at]) / DAY);
    const length = at === 0 ? 28 : lengths[at - 1];
    const left = length - day;
    const n = Math.round((d - first) / DAY);
    const bleeding = day < 5;
    const before = left <= 4;
    const ovulated = day >= length - 13;
    // Some days are missing, but not around ovulation: a rise needs nine in a row.
    if (n % 11 === 7 && (day < length - 22 || day > length - 7)) continue;
    logs.push(log(d, {
      flow: bleeding ? ['medium', 'heavy', 'medium', 'light', 'spotting'][day] : null,
      moods: before ? ['Irritable'] : bleeding ? ['Tired'] : [n % 2 ? 'Calm' : 'Happy'],
      symptoms: [...(before ? ['Bloating', 'Tender breasts'] : []), ...(day < 2 ? ['Cramps'] : []), ...(n % 9 === 0 ? ['Headache'] : [])],
      painLevel: day < 2 ? 6 - day : 0,
      temperatureCelsius: +((ovulated ? 36.68 : 36.35) + (n % 3) * 0.02).toFixed(2), temperatureContext: ['Usual conditions'],
      sleepHours: before ? 6 : 7.5 + (n % 3) * 0.3, energy: before || bleeding ? 'Low' : ovulated ? 'Steady' : 'High',
      waterMl: 1500 + (n % 4) * 200, weightKg: n % 14 === 0 ? 61 + (n % 5) * 0.2 : null,
      ovulationTest: day === length - 14 ? 'Positive' : day === length - 16 ? 'Negative' : null,
      cervicalMucus: day === length - 15 ? 'Egg-white' : null,
      notes: n % 30 === 3 ? 'Walk by the lake' : '',
    }));
  }
  return encode({ periods, logs: logs.reverse(), prefs, more });
}
