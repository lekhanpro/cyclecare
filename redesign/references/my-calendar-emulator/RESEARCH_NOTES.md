# My Calendar — installed Android reference research

This directory contains **92 native PNG captures, 92 matching Android UI XML dumps, and 7 saved MP4 screen recordings**. These are captures from an installed application on an Android emulator, separate from the promotional store screenshots elsewhere in `references/`.

The 92 captures are screen states, not a claim of 64 distinct application pages. They include onboarding stages, dialogs, keyboard-visible/hidden states, vertical scroll positions, advertisements and return-navigation confirmations.

## Application and environment

- App: **My Calendar / My Period Calendar**, currently marketed as **Period Tracker and Calendar**, by SimpleInnovation.
- Package: `com.lbrc.PeriodCalendar`; installed version **13.4.1**.
- Official Android listing: https://play.google.com/store/apps/details?id=com.lbrc.PeriodCalendar&hl=en_US
- APK download source used for this isolated research install: **APKPure mirror**, not a Google Play download. The installation research verified the expected signing-certificate SHA-1 `77c28483f243b695b39a8bf90b55bada95c1f61c` and a Google source stamp. The mirror is a delivery source; it is not the publisher.
- Device: local emulator `emulator-5554`, Android 14 / API 34, **720 × 1600** captures.
- Fictional research profile: **Demo**. No personal account, payment account or real health history was used. Sample period dates and one sample symptom selection exist only in the isolated research app.
- Seven completed recording segments were saved. The final modes recording was not retrieved before the emulator became unavailable; it is not included or claimed as captured video.

## Visited and captured

| Captures | Content actually reached |
| --- | --- |
| `01`–`15` | Launch, privacy/consent controls, name, self/partner role, tracking goal, last-period calendar, symptom preference, insight introductions and reminder onboarding, notification prompt and transition into the app |
| `16`–`21` | Initial Home/calendar, statistics entry and Settings/reminder list |
| `22` | Cycle reminders: period, fertile-window and ovulation reminder switches |
| `23` | Medication reminder entry |
| `24`–`26` | Contraception tracking configuration and method picker: pills, patch, IUD, V-ring, injection and implant |
| `27`–`30` | Notification-disabled dialog, Android notification permission settings, enabled contraception reminder and native hour/minute/AM–PM time wheel |
| `31`–`38` | Reminder list; meditation, daily logging, weekly tracking, secret/discreet reminder appearance and possible-pregnancy notification pages; one interstitial-ad interruption |
| `39`–`40` | Monthly calendar and selected-day detail/logging page |
| `41`–`48` | Expanded symptom library, scrolled through **Head, Face, Body, Digestion, General, Emotions, Sexual activity, Cervix and Discharge**, including icon grids |
| `49` | Selecting the sample “Cervical firmness” symptom in the icon library; this is a selected-icon state, **not** a dedicated firmness-value picker |
| `50` | Home/calendar scrolled to cycle-day, luteal phase, pregnancy-chance and related feature cards |
| `51`–`53` | Selected-day continuation: symptom choices, mood choices, contraception check-ins, Notes, Medicine, Temperature, Weight and Manage sections |
| `54`–`55` | Notes editor with and without the keyboard |
| `56`–`57` | Temperature numeric-entry screen, Fahrenheit unit and numeric keypad |
| `58`–`59` | Medicine text editor with and without the keyboard |
| `60` | Return to selected-day logging page |
| `61` | Weight numeric-entry screen and pound unit |
| `62`–`64` | Statistics **Cycles**, **Logs** and **Timeline** tabs; premium-restricted and insufficient-data areas are visible |

The nine expanded symptom groups and the main daily-entry sections were actually navigated. Exact labels and observed bounds are preserved in their XML files; images preserve the original art and layout. The symptom library reaches its bottom around captures `45`–`48`; later attempts to scroll remain at that bound and are not additional categories.

## Native logging details that informed the redesign

The installed app uses grouped icon grids rather than presenting every observation in a single undifferentiated list. Its symptom library provides head/face/body/digestion/general/emotional/sexual/cervical/discharge groups. The selected-day page separately exposes sexual activity, Symptoms, Moods, contraception, Notes, Medicine, Temperature and Weight.

Additional labels actually observed beyond the initial CycleCare redesign catalog include clear skin, weight gain, fever (reference label “Hectic fever”), body aches, breast sensitivity, itchiness, neck pain, skin rash, shoulder pain, ovulation pain, bleeding, breast texture changes, vaginal dryness, vaginal irritation, flatulence, hunger, stomach pain, reflux, low appetite, poor sleep, sickness, confusion, tension, difficulty focusing, discharge with blood, green discharge and kissing.

Observed mood-row labels additionally include Sleepy, Exhausted, Normal, Tense and Depressed. These are the competitor's labels, not diagnoses of the fictional research user. A follow-up pass captured the separate mood editor across captures 65–68 and mapped all 47 displayed labels into the redesigned catalogue. Some labels can map to existing CycleCare observations, but mappings must preserve their meaning and be documented rather than silently merged.

The redesign handoff should treat missing observations as **planned, unimplemented fields/options**, implement their local models and serialization first, then expose them in the shared redesigned UI. A reference icon is not evidence that a CycleCare feature already exists.

## Recordings

- `onboarding-01.mp4`
- `onboarding-02.mp4`
- `main-pages-01.mp4`
- `settings-and-reminders-02.mp4`
- `settings-and-reminders-03.mp4`
- `logging-and-stats-04.mp4`

These are real emulator recordings of the transitions encountered during research. They include time spent inspecting screens and occasional advertisements. They are **not** a claim that every animation, every loading state or every possible screen has been recorded.

## Limits and blocked states

- Premium cards and “Try for free” prompts appear in statistics and other features. **No trial, subscription or purchase was started; no paywall was bypassed.** Restricted content was left restricted and cannot be represented as visited.
- This pass did not enter a real account, partner link or cloud backup, and did not upload health data.
- Pregnancy and perimenopause mode branches were not exhaustively entered in this bounded capture pass. They remain designed from CycleCare's own existing feature context and should not be described as fully captured competitor branches.
- Personal Settings subsections such as a complete PIN setup, every theme, every backup/restore route and every regional preference were not all visited.
- All reminder **category landing pages** were visited. The contraception time editor and discreet-notification choices were captured. Every possible medication schedule, reminder recurrence permutation and disabled/enabled combination was not exhaustively visited.
- Native advertising causes some navigation delays and appears in screenshots. Ads were closed using their normal visible Close control. No advertiser link was intentionally opened.
- The emulator's date crossed midnight during this long session. The selected-day reference remains October 30; some Home cards therefore show the following cycle day. This is a real clock change, not inconsistent fabricated UI data.

## Audit trail

`capture-events.jsonl` records capture and control events. `capture-filename-corrections.json` records descriptive filename corrections where a navigation attempt landed on a different actual screen. Corresponding PNG and XML files were renamed together; the original event trail is preserved.

This material is reference research only. Competitor screenshots, icons and recordings must not be bundled into CycleCare as original product assets.


## Follow-up coverage and final archive audit

Captures 65–68 add the separate mood editor. Captures 69–77 add personal settings, PIN entry, theme, regional preferences, backup landing and the mode picker; no PIN was created and no backup was uploaded. Captures 78–90 record the pregnancy setup stages and reminder preferences reached in this session.

Capture `91-pregnancy-payment-error` is an unexpected **“Something went wrong / Your payment didn't go through”** app dialog after advancing pregnancy setup. It is not a pregnancy Home screenshot. No trial, purchase option or payment details were intentionally selected or supplied; billing was not retried. Capture 92 records the reachable state after the dialog. A completed pregnancy dashboard and perimenopause branch are not established by this archive.

`remaining-free-pages-05.mp4` is the seventh saved segment. The final `modes-06` device recording was not retrieved: the emulator was unavailable during archive finalization. Only nonempty local MP4s are indexed. The earlier bounded-pass limits above remain applicable where this follow-up does not explicitly extend coverage.
