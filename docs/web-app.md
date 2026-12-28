# The web app

CycleCare for iPhone people: a web page that becomes an app on the home screen. It is made for
https://cyclecare.lekhanhr.online/app/ on GitHub Pages, so there is no server code and no header of our own. It is the
same Flutter code as the Android app. This page is about everything around the records; how those are kept is described
with the storage.

32 MB in 334 files. A phone keeps 26 MB of that, loads 15 MB for it, and 6 MB before the first picture.

## Build it

```bash
python3 tool/web/build.py              # build/web-app/app/, ready to be served at /app/
node tool/web/serve.mjs                # http://localhost:8787/app/, served the way GitHub Pages does
PLAYWRIGHT_FROM=<folder>/package.json node tool/web/check/run.mjs webkit build/web-app shots
```

A plain `flutter build web` still works, but has no offline start and no list of files. For a partner server, set
`PARTNER_URL` and `PARTNER_KEY` in the environment.

`build.py` does this:

1. Builds with `--csp --no-web-resources-cdn`, without source maps and without Flutter's own service worker.
2. Takes out what no browser here loads: other drawing engines, symbol files, the Ogg sounds, icons only Android can
   switch to. The licence texts are packed and unpacked in the browser.
3. Writes the launch images into `index.html`, and a build number that is a hash of all files.
4. Writes `files.json`: every file with its size and SHA-256.
5. Prints the sizes. It fails if one is over the budget at the top of the script, if the page would load something from
   another website, or if this Flutter wants the Latin fallback font from somewhere else than `web/fonts`.

Before a release, say what is new in `tool/web/changes.json`. People read it before they agree.

After a Flutter upgrade: `python3 tool/web/fetch_fonts.py <flutter folder>`. When Apple sells a phone with a new screen
size: add it to `tool/web/make_launch.py` and run it.

## How it stays the same until somebody says yes

`web/sw.js` is the service worker. It is meant to stay the same from release to release. What belongs to a release is in
`files.json`.

- **First start.** The page loads from the website and draws. Then the worker loads the whole app, checks every file
  against the list and keeps it. In a tab on an iPhone it does not, because the home screen app keeps its own copy.
- **Every start after that** comes from the device, also without a connection.
- **A new version.** At the start, and when the app comes back after six hours, the worker reads `files.json`. If it is
  another build, it loads the files that changed into a second store and checks them. Only when all are there does the
  app say "A new version is ready" and what changed. "Use it" takes effect at the next start, when no other window still
  runs the old one. "Not now" is remembered; the version can still be taken in Settings, About.
- **When something breaks off**, the second store is not complete, so it is not used. The next try goes on where it
  stopped.
- **A version that never draws a first picture** three times in a row goes back to the one before.
- Only files on the list can be in a store. Records never pass through the worker.

### How far that protects against a changed website

It helps against accidents and careless tampering: an upload that is half done, or a file changed without its list. The
version in use does not notice any of it.

It does **not** protect against somebody who controls the website or the GitHub account and knows what they are doing:

- Browsers look for a changed `sw.js` by themselves and install it without asking. A web page cannot prevent that. A
  hostile worker can then hand out any program it likes.
- `files.json` comes from the same website as the files, so a matching list is no proof of who made it.
- The first start has to trust the website anyway.

An app from a store is signed, and the phone checks that. The web has nothing like it. The app says so once, before the
first record.

## Whom it can talk to

`index.html` has a Content-Security-Policy in a meta tag: scripts, pictures and fonts only from this website, no `eval`,
no frames, no forms. `wasm-unsafe-eval` is there for the drawing engine. `web/flutter_bootstrap.js` adds `connect-src`
before anything else runs: this website, the host of the person's own assistant if there is one, and the partner server
if the build has one. The assistant's host, and only its name, is in `localStorage` under `cc-web-hosts`. A policy
counts from the start of a page, so a new assistant needs one restart, and the app offers it.

What a policy in a meta tag cannot do:

- It does not stop the page from opening another address with something in it. Only a changed program would do that.
- It cannot forbid other websites to show the app in a frame. The first script refuses to start in one, and once the app
  is kept, the worker sends a real `frame-ancestors` header.
- The nonce for styles is the same in every copy of the page. It is there because Flutter writes style elements, and is
  worth no more than `unsafe-inline` for styles.

## Like an app

- **Edges.** Flutter writes its own viewport line without `viewport-fit=cover`; the first script puts it back.
  `WebFrame` (`lib/core/platform/web_frame.dart`) reads the safe areas and gives them to `MediaQuery`, with the wishes
  for less motion and more contrast, which Flutter does not read on the web.
- **Text size.** The size chosen in the settings of the iPhone is meant to count.
- **Back.** The address never changes, so the browser's history does not tell what somebody looked at. Back closes what
  is on top, as on Android (`web_history.dart`). Safari's own swipe is switched off at the edges where the app has one.
- **Keyboard.** The page does not slide up; the app moves the field.
- **No** vibration on an iPhone: the row in the settings is left out.

## Sounds

`lib/features/relax/application/relax_audio_web.dart`. Loops are decoded into memory and repeated by Web Audio, which
has no gap. The last 1024 samples are led over into the ones before the start, because packing changes both a little.

The files are MP3 (`web/sounds`, 1.2 MB for seven): Safari has Ogg Vorbis only since iOS 18.4. The Android app does not
carry them. Make them with `python3 -I tool/sounds/make_sounds.py --web`.

On an iPhone the sound goes through an audio element, with the audio session set to playback. That is meant to let it go
on when the phone is locked, show on the lock screen, and play with the ring switch off.

## Reminders

A closed web app can only be woken by a server that knows the dates. We will not have one. So:

- While the app is open, a reminder that is due shows as a card in it (`InAppNotices`).
- "Put my reminders in Calendar" makes a calendar file on the phone, with an alarm for each entry
  (`calendar_file.dart`). It says "Reminder" and nothing else unless the person chose full text or wrote the words. The
  name of the app is nowhere in it.
- Made again, entries keep their UID and count SEQUENCE up. What was switched off is sent once more as cancelled. The
  page says when the calendar is older than the plan.
- Times have no time zone, so nine in the morning stays nine on a journey.
- Rows for things a web app cannot do are left out: the test notice, "Hidden", exact alarms. Every "Remind me" says when
  it works.

`canNotifyWhenClosed`, `canHideFromLockScreen` and `isWebApp` in `platform_parts.dart` decide that.

## Publish it

Copy `build/web-app/app` to `docs/app`, set `webApp` in `docs/site/site.json`, run `docs/site/build.py` and `docs/site/check.py`.
The check compares every file with `files.json`. Best is the `web` artifact of the workflow "Web tryout": the very files that were tried.

## What was tried

`tool/web/tryout/list.json` has all 260 features with the steps and what must be true. 229 passed in Chromium and in WebKit, the
engine of Safari. 31 cannot exist on the web, each with its reason. A shorter walk runs in the real Safari on an iPhone simulator.
Not tried: a real iPhone, Face ID on a real device, VoiceOver itself.
