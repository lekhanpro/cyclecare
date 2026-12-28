# CycleCare on iPhone

State: 28 December 2026, branch `cc/iphone`. There was no Mac and no iPhone for this work. Everything below marked
"seen" was seen on an iPhone simulator on a GitHub macOS runner (`.github/workflows/ios.yml`). Everything marked "from
the code" was read, not run. **Nothing here was tried on a real iPhone.**

## In short

- **It builds and it runs on an iPhone simulator** (iOS 26.5, iPhone 17 Pro and iPhone 17e). All main pages open, nothing
  overflowed and no error was reported. The simulator runs a debug build; the release build was only compiled. An unsigned `.ipa` of 18 MB is made as well.
- Before this branch the build should have stopped at the packages: one of them needs iOS 14, the project said 13 (from
  their own files, the old state was not built).
- People in India can only get it in a lasting way through Apple: **US$99 a year**. Free sideloading exists but ends after
  7 days unless renewed.
- The web version also runs, but keeps records **unencrypted** today. Good for a demo, not for real records.

## What works

| Feature | On iPhone | How it is known |
|---|---|---|
| Start and first screen | Works. The rest of the first setup was not walked through | Seen |
| Today, Log, Calendar, Insights, Care, You | Works, with made-up records | Seen, light and dark |
| Encrypted records (AES-256, key in the Keychain) | Works | Seen, files checked |
| Older unencrypted records are moved into the encrypted store | Works | Seen |
| Records stay out of iCloud Backup | Added here. A new iPhone therefore starts empty: use the app's own backup | Seen: the folder carries Apple's "do not back up" mark |
| Glass shaders (Impeller on Metal) | Works, clear glass with the bend at the edge | Seen. Speed is unknown: a simulator says nothing about it |
| Swipe back from the edge | Works, both pages move with the finger | Seen with simulated touches. Not there with reduced motion, where pages crossfade; the back button is |
| 120 Hz | Allowed in `Info.plist` | From the code |
| Reminders | Asks for permission only when a person taps "Allow". The page is right. Without that permission iOS kept none of a test notice, so scheduling itself is unproven | Delivery was not seen: nobody can press "Allow" on the runner |
| "Taken" and "Snooze" on a reminder | Added here, iOS had no buttons at all | From the code and unit tests |
| Face ID, PIN | Text for Face ID is there | From the code |
| Hide in the app switcher | Added here: the app is covered while it is not in front | From the code |
| Backup file, CSV, PDF report, share sheet, import | Plugins support iPhone | From the code |
| Partner link | Same code as Android, no push needed | Page seen, link not tried |
| Block screenshots | Not possible. iOS has no switch for it, and the settings page now says so | |
| "Hidden" reminders on the lock screen | Not possible from the app, so the choice is left out | |
| Relax sounds | Missing. The player is an Android service and the files are Ogg Vorbis. The page shows breathing and movement instead of dead tiles | Seen |
| Home screen widgets, quick settings tile, quick log | Missing, rows left out. Needs a WidgetKit extension in Swift and an app group | |
| Secret icon and name | Missing, rows left out. iOS can change the icon (with a notice each time) but never the name | |
| Health Connect | Missing, rows left out. Apple Health would be a new part of its own. Import of an Apple Health export file is in the app | |

### What was fixed on this branch

- The Podfile asked for iOS 13 while the file picker needs 14, which stops `pod install`. Now iOS 14 everywhere.
- `Info.plist`: the scene entries current iOS versions ask for were missing, and it claimed push messages in the
  background, which the app does not use and App Review asks about.
- A repeating reminder on iOS starts at the next match, whatever first date was asked for. A pill already ticked off today
  would have been asked for again tonight, and break days of a pack would have been ignored. Such reminders are now set as
  single notices for 30 days, renewed at each start. Someone who does not open the app for a month stops being reminded.
- iOS drops everything above 64 waiting notices without a word. The app now keeps to 54, the soonest first.
- The frosted part of a card was drawn in visible squares. Smoothed on iPhone only; Android runs the same shader
  unchanged and probably shows the same squares faintly, which was not checked.
- The bundle id is now `com.lekhanpro.cyclecare`, as on Android. iPhone only, not iPad: an iPad runs it in a window.

## Ways to reach people

| Way | Cost | Effort | Who can install | Limits and risk |
|---|---|---|---|---|
| **App Store** | US$99 a year, paid in rupees. Forum posts show ₹8,700; Apple shows the real price only while enrolling [1][2] | Days, once enrolled | Everyone | Review. See below |
| **TestFlight** | Same membership | Same build, lighter first review | Up to 10,000 people by link, 100 of the team [3] | Each build ends after 90 days. No end date for the membership fee either |
| **Sideloading** (SideStore, AltStore Classic) | Free | Publish the unsigned `.ipa` | People with a computer for the first setup and some patience | With a free Apple account the app stops opening after 7 days unless renewed, at most 3 such apps, 10 app ids a week [4][5]. SideStore renews on the phone but needs a local VPN app. No help from Apple, and an unsigned file can be altered by whoever passes it on |
| **Other app marketplaces** | Membership, 5% of digital sales (there are none) | Notarization by Apple | EU, Japan (iOS 26.2), Brazil (iOS 26.5) [6][7][8] | **Not India.** The competition case there has no such order yet [9] |
| **Download from the website, signed** | Membership | High | EU only | Needs an organisation, plus one of: a million installs, an audit, a US$1,000,000 letter of credit, a fee waiver and others [10]. Out of reach |
| **Web version on the home screen** | Free (GitHub Pages) | About one to two weeks to do it honestly | Everyone | Weaker privacy, no reminders. See below |

### App Store: what review will look at

- **Who sends it in.** Rule 5.1.1(ix) wants apps in highly regulated fields such as healthcare to come from a legal entity,
  not a single person [11]. Period trackers are often treated as wellness, but health apps of single developers have been
  refused under this rule [12]. This is the biggest risk, and nobody can rule it out in advance.
- Rule 1.4.1: say how estimates are made and tell people to ask a doctor. `docs/how-estimates-work.md` and the in-app notes
  already do this. No contraception claims.
- Rule 5.1.3: no health data for advertising, and none in iCloud. Both hold.
- Rule 5.1.2: ask before anything goes to a third-party AI. The assistant is off until someone connects it; check the
  wording of that page once more.
- Rule 2.3.10: do not name other platforms in the app. The partner pages, the help texts and the pictures need one read.
- Privacy label: what stays on the phone does not count as collected [13]. Partner sharing sends chosen health data to a
  server, so "Health" probably has to be declared, not used for tracking.
- Age rating: health topics give 9+, occasional medical information 13+, frequent 16+ [14]. Sexual health content may
  raise it. The owner answers the questions.
- Since March 2026 health apps in the EU, UK and US must say whether they are a regulated medical device [15].
- Encryption: `Info.plist` answers "exempt". The app brings its own AES and X25519, so the owner has to go through Apple's
  questions once and confirm that answer [16].
- The enrolling person must be of age, and the store shows their legal name as the seller [1]. In India enrolment goes
  through the Apple Developer app, and several people there report payments that fail [2].
- An accredited college can enrol without the fee and would also be a legal entity [17]. It would then be the seller.

## The web version, tried

This is how it was before the work on `cc/web-store`. Records in the browser are encrypted since then, and records are not kept in
a tab on an iPhone: see [web-storage.md](web-storage.md).

`flutter build web --release` works without changes. It was opened in Safari on the simulator (first screen) and in Chromium with
made-up records (Today, Log, You): it looks right in both.

| Question | Answer |
|---|---|
| Size | 50 MB folder, but one phone loads about 5.6 MB (compressed) for the program and the engine, plus pictures as pages open |
| Are records encrypted? | **No.** The encrypted store is switched off on the web. Records lie in `localStorage` as readable text; seen in the browser |
| Could they be? | Partly. A key that scripts cannot read out can live in IndexedDB; this worked in Safari on the simulator. It protects against someone copying files, not against anyone who can change the website, or who holds the unlocked phone |
| Would they survive? | In a Safari tab, no: Safari deletes what a site stored after seven days of use without a visit [18]. On the home screen the app has a counter of its own that each use resets [18], and it can ask for lasting storage, which WebKit grants by its own judgement [19]. In a Safari tab on the simulator the answer was no; the home screen case could not be tried. Deleting the icon, or clearing website data, deletes the records |
| Offline? | No. Flutter's service worker now only removes itself. We would have to write one |
| Does it talk to others? | By default it fetches the drawing engine and a font from Google at each start. `--no-web-resources-cdn` stops the first; the font has to be bundled |
| Lost | Reminders (would need a push server that knows the dates), Face ID and PIN as real protection, widgets, sounds, secret icon, screenshot blocking, clear glass (blur only) |

**Does it keep the promise?** Not today. "What you log stays on this phone" would be true, but unencrypted, and the page
itself is loaded again from a server: whoever controls the site or the owner's GitHub account could change the code and
read the records. An installed app does not have that weakness. It should not be offered for real records as it is. As a
**demo with made-up records** it is harmless and useful.

## Recommendation

1. **Now, free:** keep the iPhone build green (this workflow, by hand before a release). Put the unsigned `.ipa` beside the
   APK as "for people who sideload", with the 7-day limit stated plainly, once one person has tried it on a real iPhone.
2. **When real people ask for it:** pay for the membership, start with TestFlight for a small group, and use those weeks to
   test reminders, Face ID and speed on real phones. Then send it to the App Store. Ask the college first: it would solve
   both the fee and the legal entity rule.
3. **Web:** a demo on the website, never as the tracker.

A real iPhone is needed before anyone is told that it works: borrowed for an afternoon is enough for a first look.

## Only the owner can do

- Decide on the fee, enrol with an ID, and accept the contract. Or ask the college.
- Find someone with an iPhone.
- Answer Apple's questions: privacy, age, encryption, medical device.
- Decide whether to publish an unsigned file.

## How to get the build and the pictures

GitHub, Actions, "iPhone", "Run workflow" (the button appears once the file is on `main`). About 40 minutes. The run keeps
`iphone-pictures` and `cyclecare-unsigned-ipa`.

## Sources, read on 28 December 2026

1. https://developer.apple.com/support/enrollment/
2. Forum posts, not official: https://developer.apple.com/forums/thread/835350, https://developer.apple.com/forums/thread/843186
3. https://developer.apple.com/help/app-store-connect/test-a-beta-version/testflight-overview
4. https://developer.apple.com/support/compare-memberships/
5. https://docs.sidestore.io/docs/faq, https://docs.sidestore.io/docs/installation/prerequisites
6. https://developer.apple.com/support/app-distribution-in-japan/
7. https://www.apple.com/newsroom/2026/06/apple-announces-changes-to-ios-in-brazil/
8. https://macrumors.com/2026/06/18/apple-announces-ios-app-store-changes-in-brazil
9. https://www.business-standard.com/amp/technology/tech-news/apple-vs-cci-india-s-probe-app-store-changes-126060400690_1.html (search summary only)
10. https://developer.apple.com/support/web-distribution-eu/
11. https://developer.apple.com/app-store/review/guidelines/
12. https://developer.apple.com/forums/thread/692954 (a COVID-19 app; search summary only)
13. https://developer.apple.com/app-store/app-privacy-details/
14. https://developer.apple.com/help/app-store-connect/reference/app-information/age-ratings-values-and-definitions
15. https://www.macrumors.com/2026/03/26/app-store-medical-device-status/
16. https://developer.apple.com/help/app-store-connect/manage-app-information/overview-of-export-compliance
17. https://developer.apple.com/help/account/membership/fee-waivers/ (does not say whether India is included)
18. https://webkit.org/blog/10218/full-third-party-cookie-blocking-and-more/
19. https://webkit.org/blog/14403/updates-to-storage-policy/
