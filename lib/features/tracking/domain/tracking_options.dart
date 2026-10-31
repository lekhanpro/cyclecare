const symptomOptions = [
  'Cramps',
  'Headache',
  'Acne',
  'Bloating',
  'Fatigue',
  'Nausea',
  'Back pain',
  'Cravings',
  'Tender breasts',
  'Dizziness',
  'Digestive changes',
  'Sleep changes',
  'Hot flashes',
  'Night sweats',
  'Pelvic discomfort',
  'Insomnia',
];

const moodOptions = [
  'Happy',
  'Sad',
  'Anxious',
  'Irritable',
  'Calm',
  'Energetic',
  'Emotional',
  'Focused',
  'Stressed',
  'Sensitive',
];

const cervicalMucusOptions = [
  'Dry',
  'Sticky',
  'Creamy',
  'Watery',
  'Egg-white',
];

const cervicalPositionOptions = ['Low', 'Medium', 'High'];
const cervicalFirmnessOptions = ['Firm', 'Medium', 'Soft'];
const cervicalOpeningOptions = ['Closed', 'Partially open', 'Open'];

const dischargeOptions = [
  'None',
  'Light',
  'Creamy',
  'Watery',
  'Sticky',
  'Unusual',
];

// ── Planned catalogue fields (DailyLog schema 2) ────────────────────────────
// Stored values are these labels, in catalogue order.

/// `painLocation` (multi select).
const painLocationOptions = [
  'Lower belly',
  'Lower back',
  'Head',
  'Breasts',
  'Joints',
  'Other',
];

/// `sleepQuality` (single select).
const sleepQualityOptions = [
  'Restful',
  'Light sleep',
  'Restless',
  'Interrupted',
];

/// `energy` (single select).
const energyOptions = ['Low', 'Steady', 'High'];

/// `exerciseType` (multi select).
const exerciseTypeOptions = [
  'Walking',
  'Running',
  'Yoga',
  'Swimming',
  'Cycling',
  'Strength',
  'Pilates',
  'Dancing',
  'HIIT',
  'Other',
];

/// `appetite` (single select).
const appetiteOptions = [
  'Less than usual',
  'As usual',
  'More than usual',
  'Cravings',
];

/// `intimacy` (single select, private). 'None' is an explicit observation;
/// 'Prefer not to say' is a recorded non-answer.
const intimacyOptions = [
  'None',
  'Partnered',
  'Solo',
  'Prefer not to say',
  'Kissing',
];

/// `protection` (single select, private). 'Not sure' is unknown, not none.
const protectionOptions = [
  'Condom',
  'Regular method',
  'Other',
  'None',
  'Not sure',
];

/// `libido` (single select, private).
const libidoOptions = ['Low', 'Usual', 'High', 'Not sure'];

/// `pregnancyTest` and `ovulationTest` (single select, private). Recorded as
/// shown on the test and never interpreted. 'Not taken' means no test was
/// taken, which is different from not logged.
const testResultOptions = ['Positive', 'Negative', 'Unclear', 'Not taken'];

/// `careActions` (multi select).
const careActionOptions = [
  'Heat pad',
  'Rest',
  'Stretching',
  'Breathing',
  'A little walk',
  'Other',
];
