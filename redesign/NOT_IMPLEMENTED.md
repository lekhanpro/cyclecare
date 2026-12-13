# Logging catalogue and prototype status

**Status as of 2026-12-06.** Every logging field and choice in the catalogue is
now implemented in the Flutter app: `DailyLog` (schema 2, additive) persists
it, `DailyLogValidator` checks its ranges, lengths and (for schema-2 fields)
its options, backup export/restore carries it and the
Log screen offers it through `logging_catalog.dart`. Mood is multi-select
(up to 8 moods a day, stored in `moods` with the first repeated in `mood` for
older app versions). The [v2.2.0 implementation record](../docs/release-verification.md)
describes earlier behaviour and evidence. Items that are still **not
implemented** are the prototype interactions listed below (natural companion
motion, the interactive Home dial and hormone readouts, articulated companion
actions). Catalogue option flags record which choices existed before the
catalogue expansion; they are provenance, not availability.

The latest [natural pet motion](NATURAL_PET_MOTION.md)—MP4 playback, continuous-image mesh and live finger responses—is also **not implemented in Flutter**. The browser prototype includes these interactions and local assets; production needs platform playback/lifecycle, caching, touch/accessibility integration and real-device performance checks.

Visual parity between the Flutter screens and the redesigned browser controls
is tracked in [IMPLEMENTATION_PLAN.md](IMPLEMENTATION_PLAN.md). A field being
implemented here means its data model, persistence, validation, migration,
export/restore and Log screen control exist; it does not mean every other
screen (for example the calendar quick editor) offers every choice.

Current sources: `tracking_options.dart` (54 catalogue moods, 53 catalogue
symptoms in four groups, plus the original 10 moods and 16 symptoms kept for
older screens), `cycle_models.dart:DailyLog` (35 persisted keys including the
date and `moods`), `logging_catalog.dart` and the custom-tag controller. The
JSON catalogue keeps per-option provenance.

The interactive Home cycle dial, direct graph scrubbing, hormone focus/readouts, phase zoom, chart expansion and separate companion Play/Pause controls are also browser prototype designs awaiting the Flutter port. The hormone graph requires source-reviewed educational content and accessible interaction; its synthetic curves must never become stored health records, measured levels or personal hormone predictions. These UI additions do not add logging fields or change the catalogue counts. See [the Home implementation requirements](IMPLEMENTATION_PLAN.md#interactive-home-circle-and-hormone-education).


The articulated companion browser actions are also pending the Flutter port. Breathing guidance, held-prop feedback and helpful navigation are demonstrated in the prototype. Automatic reminders, saved hydration, real XP and production event triggers must be wired to their actual local domain behavior. The supplied native Rive assets have four verified states, fewer than the browser's complete action set; complete the remaining states and runtime integration before claiming parity. See [PET_ANIMATION.md](PET_ANIMATION.md).

## Foundations (done for logging)

- Done: every old record and custom symptom tag is preserved on read; missing fields are never turned into observations.
- Done: not logged/null, explicit none/zero and unknown/not sure are distinct. Legacy default values in pain, water and medication are read as not logged.
- Done: storage and validation for body/height, pain location and interference, sleep quality/energy, exercise/nourishment, intimacy/protection/libido, reproductive tests, temperature context and structured medication/care.
- Done: expanded options are append-only with aliases preserved; exports and restores stay backward compatible.
- Ongoing: sensitive fields (intimacy, protection, libido, tests) stay local, are never sent to AI and are never shared with a partner; mood and symptoms are shared only when the person turns that switch on.
- Ongoing: carry the same accordion, selection summary, icon, date, save/error and reduced-motion patterns across every screen that edits a log.

## Field status

"Original / added choices" counts the choices the app offered before the
catalogue expansion and the ones the expansion added. All of them are now
offered on the Log screen.

| Group | Field | Status | Original / added choices |
| --- | --- | --- | --- |
| Flow | Flow (`flow`) | implemented | 5 / 1 |
| How are you feeling? | Mood (`mood`) | implemented, multi-select (up to 8 a day) | 10 / 44 |
| Symptoms & little signals | Aches & body signals (`symptomsBody`) | implemented | 6 / 15 |
| Symptoms & little signals | Digestion & appetite (`symptomsDigestion`) | implemented | 4 / 7 |
| Symptoms & little signals | Skin & changes (`symptomsSkin`) | implemented | 1 / 8 |
| Symptoms & little signals | Rest, energy & temperature (`symptomsRest`) | implemented | 5 / 7 |
| Pain & comfort | Pain level (`painLevel`) | implemented | 11 / 0 |
| Pain & comfort | Where you feel it (`painLocation`) | implemented | 0 / 6 |
| Pain & comfort | Effect on daily activities (`painInterference`) | implemented | 4 / 0 |
| Discharge & fertility signs | Discharge (`discharge`) | implemented | 6 / 3 |
| Discharge & fertility signs | Cervical mucus (`cervicalMucus`) | implemented | 5 / 0 |
| Discharge & fertility signs | Cervical position (`cervicalPosition`) | implemented | 3 / 0 |
| Discharge & fertility signs | Cervical firmness (`cervicalFirmness`) | implemented | 3 / 0 |
| Discharge & fertility signs | Cervical opening (`cervicalOpening`) | implemented | 3 / 0 |
| Body measurements | Basal body temperature (`temperatureCelsius`) | implemented | 0 / 0 |
| Body measurements | Temperature measurement context (`temperatureContext`) | implemented | 6 / 0 |
| Body measurements | Weight (`weightKg`) | implemented | 0 / 0 |
| Body measurements | Height (`heightCm`) | implemented | 0 / 0 |
| Sleep, water & energy | Sleep (`sleepHours`) | implemented | 0 / 0 |
| Sleep, water & energy | Water (`waterMl`) | implemented | 0 / 0 |
| Sleep, water & energy | Sleep quality (`sleepQuality`) | implemented | 0 / 4 |
| Sleep, water & energy | Your energy (`energy`) | implemented | 0 / 3 |
| Movement & nourishment | Movement (`exerciseType`) | implemented | 0 / 10 |
| Movement & nourishment | Time moving (`exerciseMinutes`) | implemented | 0 / 0 |
| Movement & nourishment | Appetite (`appetite`) | implemented | 0 / 4 |
| Intimacy & protection | Intimacy (`intimacy`) | implemented | 0 / 5 |
| Intimacy & protection | Protection used (`protection`) | implemented | 0 / 5 |
| Intimacy & protection | Sex drive (`libido`) | implemented | 0 / 4 |
| Tests & observations | Pregnancy test (`pregnancyTest`) | implemented | 0 / 4 |
| Tests & observations | Ovulation test (`ovulationTest`) | implemented | 0 / 4 |
| Tests & observations | Test note (`testNote`) | implemented | 0 / 0 |
| Medication & care | Medication today (`medicineTaken`) | implemented | 2 / 0 |
| Medication & care | Medication name (`medicineName`) | implemented | 0 / 0 |
| Medication & care | Dose as prescribed (`medicineDose`) | implemented | 0 / 0 |
| Medication & care | Comfort & care (`careActions`) | implemented | 0 / 6 |
| Your words & custom tags | A little note (`notes`) | implemented | 0 / 0 |
| Your words & custom tags | Your own symptoms (`customTags`) | implemented | 0 / 0 |

## Every option added by the catalogue expansion

All of these are now implemented (stored, validated, exported and offered on the Log screen). The list is kept as a record of what the expansion added.

### Flow

- **Flow:** Very heavy.

### How are you feeling?

- **Mood:** Tired, Mood swings, Confident, Confusion, Tension, Sleepy, Exhausted, Normal, Depressed, Surprised, Worried, Stunned, Accomplished, Smug, Indifferent, Sexy, Assertive, Impatient, Pensive, Weird, Excited, Hopeful, Horny, In love, Peaceful, Playful, Proud, Relaxed, Satisfied, Silly, Hyped, Jealous, Frustrated, Angry, Grumpy, Cranky, Disappointed, Tormented, Insecure, Bored, Lonely, Panicky, Ashamed, Ill.

### Symptoms & little signals

- **Aches & body signals:** Migraine, Joint pain, Muscle pain, Lower back tension, Pelvic pressure, Weight gain, Body aches, Breast sensitivity, Neck pain, Shoulder pain, Ovulation pain, Bleeding, Breast texture changes, Vaginal dryness, Vaginal irritation.
- **Digestion & appetite:** Constipation, Diarrhea, Appetite changes, Heartburn, Flatulence, Hunger, Stomach pain.
- **Skin & changes:** Spotting, Oily skin, Dry skin, Skin sensitivity, Hair changes, Clear skin, Itchiness, Skin rash.
- **Rest, energy & temperature:** Low energy, Brain fog, Chills, Feeling warm, Fever, Poor sleep, Sickness.

### Pain & comfort

- **Where you feel it:** Lower belly, Lower back, Head, Breasts, Joints, Other.

### Discharge & fertility signs

- **Discharge:** Egg-white, With blood, Green.

### Sleep, water & energy

- **Sleep quality:** Restful, Light sleep, Restless, Interrupted.
- **Your energy:** Low, Steady, High.

### Movement & nourishment

- **Movement:** Walking, Running, Yoga, Swimming, Cycling, Strength, Pilates, Dancing, HIIT, Other.
- **Appetite:** Less than usual, As usual, More than usual, Cravings.

### Intimacy & protection

- **Intimacy:** None, Partnered, Solo, Prefer not to say, Kissing.
- **Protection used:** Condom, Regular method, Other, None, Not sure.
- **Sex drive:** Low, Usual, High, Not sure.

### Tests & observations

- **Pregnancy test:** Positive, Negative, Unclear, Not taken.
- **Ovulation test:** Positive, Negative, Unclear, Not taken.

### Medication & care

- **Comfort & care:** Heat pad, Rest, Stretching, Breathing, A little walk, Other.

## Design and implementation are separate

The screenshot collection covers all 60 named screen designs and both appearances. It is not a completed Flutter port. Follow [IMPLEMENTATION_PLAN.md](IMPLEMENTATION_PLAN.md), preserve all existing app elements, and update this status as real implementation evidence changes.
