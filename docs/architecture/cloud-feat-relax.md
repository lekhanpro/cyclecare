# Relax, short courses and fact or myth (branch `cloud/feat-relax`)

Built on `origin/cloud/ios-base` (9bebef3) following `docs/architecture/builder-brief.md`.
This report describes the Flutter and Android code on this branch. Screenshots
from `test/shots` show layout only; they do not prove that anything plays,
saves or works on a phone.

## What works

### Relax (`lib/features/relax/`, route `/relax`)

- Seven sounds, made by our own script (`tool/sounds/make_sounds.py`): rain,
  waves, forest wind, fireplace, brown noise, soft hum, night crickets. Each
  is a 24 second mono Ogg Vorbis loop at 32 kHz. All seven together are
  1,091,652 bytes (1066 KB), under the 3 MB limit.
- Choose up to three; a fourth is refused with a short note. Each chosen sound
  has its own volume slider. The mix and the timer are saved and come back.
- Sleep timer: off, 15, 30 or 60 minutes. The sound fades out over the last
  3 minutes (a quarter of the timer when that is shorter), then stops. The
  timer counts sound actually played, so a pause pauses it. Changing the timer
  while it plays starts it again from now. The screen shows when it will
  end as a clock time, so no ticker runs.
- Playback on Android runs in `RelaxService`, a foreground service of type
  `mediaPlayback`, so it keeps playing with the screen off and the app closed.
  It has a media notification (MediaStyle) with Pause or Play and Stop, a media
  session for the lock screen and headset buttons, and a partial wake lock
  held only while playing (capped at the timer plus a minute, or 8 hours).
- Audio focus: a call or another app's short sound pauses it, and it plays on
  when the call ends. When another app takes the sound for good it stays
  paused. Headphones coming out pause it. A brief "duck" request lowers it to
  30%. The screen says why it paused.
- No permission is asked for. Media session notifications are exempt from the
  Android 13 notification permission; `FOREGROUND_SERVICE`,
  `FOREGROUND_SERVICE_MEDIA_PLAYBACK` and `WAKE_LOCK` are install-time.
- Beside the sounds, rows open the existing Breathing page (`/self-care`) and
  Gentle movement (`MovementScreen.open`).
- Where there is no player (iOS, web) the screen says sounds play on Android
  and the play button is disabled; breathing and movement still work.

**Why a Kotlin service and not just_audio plus audio_session.** just_audio
plays one source per player and has no notification or foreground service of
its own; that needs `audio_service` or `just_audio_background`, which the task
did not allow, and `just_audio_background` supports a single player only.
Mixing three loops with smooth gains, a sample-accurate gapless loop and a fade
that keeps running with the screen off is simpler in one small engine. The
engine (`RelaxEngine.kt`) decodes each file once with `MediaExtractor` and
`MediaCodec`, plays its loop from memory round and round (no seek, so no gap),
mixes into one `AudioTrack`, and smooths every level change sample by sample
(80 ms for a layer, 250 ms for pause, resume and the fade), so nothing steps or
clicks. A soft limiter above 0.8 keeps three loud layers from clipping. No new
package was added.

### Short courses (`lib/features/courses/`, route `/courses`)

- Six courses, 34 days in all: Understand your cycle (6), Easier periods (6),
  Sleeping better before a period (5), Eating well and iron (5), Moods before a
  period (6), Getting ready to see a doctor about pain (6).
- A day is two or three pages to swipe (`SwipePages`) with a drawn picture on
  each (`PaperArt` scene or `AppSymbol`), then one small thing to do that can be
  ticked. A test keeps each day at 110 words or fewer (about two minutes).
- No streaks, dates or scores. Days open in any order. "Start", "Stop for now"
  (place and ticks kept), "Start again" (with Undo), and "Carry on with day N",
  which reopens the page last seen. Started courses show under "Carry on".
- Every day lists its sources in code (`CourseDay.sources`) and on the page.
  Warning signs lead to help at once (111, 999, Samaritans 116 123).
- Offered by goal and life stage (`coursesFor`): all six while tracking
  periods, ordered by goal; "Understand your cycle" is left out in
  perimenopause; none in pregnancy, after a birth or after a loss (every course
  is about periods). Then the page says the courses are resting and offers
  Relax.
- Eating well and iron: no diets, weight loss or seed cycling. A test bans
  those words, em dashes and exclamation marks in all course copy.

### Fact or myth (inside courses)

- 40 cards (`kFactsOrMyths`), 23 facts and 17 myths, each with a short, kind
  explanation and its sources. Tap Fact or Myth; the right answer is marked and
  explained. Nothing is stored and nothing is scored.
- `FactOrMythCard` shows today's card (a new one each calendar day, through
  `todayProvider`), or a given card. "All 40 cards" opens a page that shows one
  card at a time; only the cards in sight are built.
- In pregnancy, after a birth or after a loss only the 10 cards not about the
  cycle are shown (sleep, iron in food, tea and coffee).

## Public API

```dart
// Relax
const String relaxPath = '/relax';                 // relax/feature_routes.dart
const String coursesPath = '/courses';
final List<RouteBase> relaxAndCourseRoutes;        // spread into app_router
class RelaxScreen extends ConsumerWidget;
enum RelaxSound { rain, waves, forestWind, fireplace, brownNoise, softHum, nightCrickets }
class RelaxMix { toggle, withVolume, withTimer, toJson, fromJson }
Duration sleepFadeFor(Duration timer);
double sleepFadeGain(Duration remaining, Duration fade);
abstract class RelaxAudio { available, events, current, play, update, pause, resume, stop }
final relaxAudioProvider;                          // override in tests
final relaxControllerProvider;                     // RelaxState: mix, playback, endsAt, interruption

// Courses
class CoursesScreen, CourseScreen(course), CourseDayScreen(course, day, page), FactsScreen;
class FactOrMythCard({FactOrMyth? card});          // today's card when card is null
const kCourses; Course courseOf(CourseId id);
List<Course> coursesFor(CourseAudience audience);
List<FactOrMyth> factsFor({required bool cyclic});
FactOrMyth? factOfTheDay(List<FactOrMyth> cards, int dayNumber);
final offeredCoursesProvider, factsProvider, factOfTheDayProvider, courseProgressProvider;
```

Platform channel `cyclecare/relax`: `available`, `state`, `play`, `update`,
`pause`, `resume`, `stop` from Dart; `state` (`playback`, `reason`,
`remainingMs`) from the service.

## Storage keys

| Key | Kind | Merge | Holds |
|---|---|---|---|
| `cc.relax.mix.v1` | backup, JSON | keep mine | Chosen sounds, volumes, sleep timer |
| `cc.courses.progress.v1` | backup, JSON, label "Courses" | map entries | Per course: day, page, ticked days, following |

Both are in `storage_registry.dart`, so they are in the full backup and are
removed by erase. Readers accept damaged or older values: unknown sounds and
courses are dropped, numbers are clamped. Fact or myth stores nothing. The
decoded sound files copied to the app support folder (`relax/*.ogg`) are a
cache of bundled assets, not records.

## Shared files touched

| File | Change |
|---|---|
| `pubspec.yaml` | 1 line: `- assets/sounds/` |
| `lib/core/router/app_router.dart` | 2 lines: import and `...relaxAndCourseRoutes` |
| `lib/core/storage/storage_registry.dart` | 3 lines: the two keys |
| `android/app/src/main/AndroidManifest.xml` | 3 permissions and the service element (9 lines with comments) |
| `android/app/src/main/kotlin/.../MainActivity.kt` | 1 line: `RelaxChannel.register(messenger, this)` |

Reused without changes: `SourceLinks` and `openExternal` from
`features/pregnancy/presentation/care_widgets.dart`, `ArticleSource` from
`features/education/article_sources.dart`, `afterLossProvider`,
`estimatePolicyProvider`, `MovementScreen.open`.

New files: `lib/features/relax/**`, `lib/features/courses/**`,
`android/.../relax/{RelaxEngine,RelaxService,RelaxChannel}.kt`,
`assets/sounds/*.ogg`, `tool/sounds/{make_sounds.py,check_sounds.py,sounds.json}`,
`test/features/relax/**`, `test/features/courses/**`,
`test/shots/relax_courses_shots_test.dart`.

## Test results

Run on Linux with Flutter 3.41.6 stable. `lib/core/theme/app_symbols.g.dart`
and `log_symbols.g.dart` are ignored by git; they were generated locally with
`tool/symbols/build_symbols.py` before running tests.

- `flutter analyze`: no errors and no warnings; 169 infos, none in the new
  files (`flutter analyze lib/features/relax lib/features/courses test/features
  test/shots/relax_courses_shots_test.dart`: "No issues found!").
- New tests, all passing:
  - `test/features/relax/relax_rules_test.dart`: 14 passed
  - `test/features/relax/relax_screen_test.dart`: 3 passed
  - `test/features/courses/course_rules_test.dart`: 18 passed
  - `test/features/courses/courses_screen_test.dart`: 5 passed
  - `test/shots/relax_courses_shots_test.dart --dart-define=SHOTS=true`: 15 passed
- Whole suite (`flutter test --timeout 180s`): it stalls at
  `test/widget/first_run_test.dart` ("someone already set up goes straight to
  Home"), which also hangs on the untouched base 9bebef3 (killed after 400 s on
  both). Up to the stall: 1989 passed, 420 skipped (shots), 1 failed. The
  failure is `test/widget/tracking_disclosure_test.dart` "Insights answers
  every question on one page" (no "Cycle review" text), which fails the same
  way on the base. The 73 files the stalled run had not reached were then run
  one by one: all passed or were skipped (shots without `SHOTS=true`),
  including `storage_registry_test`, `full_backup_test`, `erase_service_test`,
  `no_folds_guard_test` and `glass_cost_guard_test`
  (`icon_family_guard_test` passed in the main run).
- Kotlin: compiled with kotlinc 2.0.21 (`-jvm-target 17 -Werror`) against
  Android API 36 `android.jar` and the Flutter embedding jar of this engine:
  exit 0, no warnings. A full `flutter build apk --debug` could not be run:
  Maven Central answered 429 Too Many Requests on every attempt for the Kotlin
  Gradle plugin, so Gradle and AAPT, and the manifest merge, are unchecked here.
- Sounds: `python3 -I tool/sounds/check_sounds.py`:

```
octaves (dB share):     31     63    125    250    500   1000   2000   4000   8000
rain            24.0 s  rms  -22.0  peak  -8.1  join step rank  91.4%  join hf 0.53  continuation  -17.5 dB  ok
waves           24.0 s  rms  -22.1  peak  -6.5  join step rank  29.4%  join hf 0.02  continuation  -23.2 dB  ok
forest_wind     24.0 s  rms  -23.1  peak  -8.0  join step rank  90.5%  join hf 0.01  continuation  -17.6 dB  ok
fireplace       24.0 s  rms  -23.1  peak  -9.2  join step rank  11.3%  join hf 0.04  continuation  -45.9 dB  ok
brown_noise     24.0 s  rms  -22.1  peak  -9.5  join step rank  35.8%  join hf 0.57  continuation -150.0 dB  ok
soft_hum        24.0 s  rms  -25.0  peak -14.5  join step rank  78.6%  join hf 0.55  continuation -150.0 dB  ok
night_crickets  24.0 s  rms  -28.1  peak -12.0  join step rank  88.3%  join hf 0.91  continuation  -16.7 dB  ok
together 1066 KB of 3072 KB allowed
```

  The join step rank is where the step from the last sample to the first falls
  among all steps of the loop (fail above 99.9%). "join hf" is the energy above
  6 kHz around the join against the loop's 99.9th percentile (fail above 1).
  The continuation compares the loop's first frames with the frames the encoder
  wrote after its end; it is codec noise, not a step. No sound has energy below
  20 Hz or above 12 kHz worth mentioning, and none clips. The first version of
  the hum failed the join test because the encoder smeared its first block; the
  loops are now encoded with 4096 frames of themselves on either side, and the
  player takes the middle.

## Sources

NHS: Periods; Periods and fertility in the menstrual cycle; Period pain; Heavy
periods; PMS (premenstrual syndrome); Iron deficiency anaemia; Vitamins and
minerals: iron; Vitamins and minerals: vitamin C; The Eatwell Guide;
Endometriosis; Insomnia; Toxic shock syndrome; Where to get urgent help for
mental health. NHS Every Mind Matters: Sleep problems. Papers: The Menstrual
Cycle and Sleep (Sleep Medicine Clinics, 2023); Exercise for dysmenorrhoea
(Cochrane, 2019); Nonsteroidal anti-inflammatory drugs for dysmenorrhoea
(Cochrane, 2015); Efficacy of seed cycling ... a systematic review (Cureus,
2025), cited only to say seed cycling is not proven. Addresses are in
`lib/features/courses/domain/course_sources.dart`. Every address answered 200 on
26 December 2026, and the NHS pages, the sleep paper and the seed cycling
abstract were read before writing. The words are our own.

## Licence of every asset

| Asset | Made by | Licence |
|---|---|---|
| `assets/sounds/rain.ogg` | `tool/sounds/make_sounds.py` (seeded numpy noise and sines, encoded with ffmpeg libvorbis) | Same as this repository; no third-party audio |
| `assets/sounds/waves.ogg` | same script | same |
| `assets/sounds/forest_wind.ogg` | same script | same |
| `assets/sounds/fireplace.ogg` | same script | same |
| `assets/sounds/brown_noise.ogg` | same script | same |
| `assets/sounds/soft_hum.ogg` | same script | same |
| `assets/sounds/night_crickets.ogg` | same script | same |

No recordings, samples or sound libraries were used. Pictures are the app's own
`PaperArt` scenes and `AppSymbol` drawings; no new art was added. The script is
deterministic: running it again makes the same files with the same ffmpeg.

## What is unsure

- **Not heard by a person.** The loops were checked by numbers and
  spectrograms only, not by ear. The forest wind and crickets are the most
  synthetic and may want a listen and a tweak of their mix in
  `make_sounds.py`.
- **Not run on a phone.** The service, the notification, audio focus during a
  real call, screen-off playback with Doze, the lock screen controls and the
  background start rules of Android 12 to 15 are untested on a device or
  emulator. Starting playback again from the notification after a long pause
  relies on the notification exemption for foreground starts; if a phone
  refuses, the service posts the notification and plays while the process
  lives, but may be stopped.
- **No APK built here** (Maven 429), so the manifest merge and resource
  linking are unchecked. The Kotlin compiles on its own.
- The shared `SegmentedTabs` reports 40 point high segments inside its 48
  point box; the sleep timer uses it as other screens do. The new controls are
  measured at 48 points or more in `relax_screen_test.dart`.
- There is no entry point to `/relax` or `/courses` from Home, Care or
  Settings yet; adding one touches screens others are changing. The routes and
  `FactOrMythCard` are ready to place.
- Course copy is UK-centred (111, 999, Samaritans 116 123) like the NHS
  sources. The app's own region setting (`cc.health.help_region`) is not used
  yet for the help numbers.
- The Vorbis files rely on Android's built-in decoder; MediaCodec output was
  not checked on a device for an off-by-a-few-frames start, which the padding
  is designed to absorb.
