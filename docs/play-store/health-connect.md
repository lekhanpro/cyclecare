# Health Connect on Google Play

New in 3.1. Checked against Google's pages on 26 December 2026
([declare access](https://developer.android.com/health-and-fitness/health-connect/publish),
[health permissions](https://support.google.com/googleplay/android-developer/answer/12991134),
[data safety](https://support.google.com/googleplay/android-developer/answer/10787469)).
Read the live wording again before you submit.

Until Google has approved the declaration, people who install from Play see
"can't access Health Connect" when they turn a switch on. Everything else in the
app works. Builds installed from GitHub are not affected.

## Health apps form

App content > Health apps. Tick:

- Period tracking
- Reproductive and sexual health
- Sleep management
- Activity and fitness
- Nutrition and weight management (for water and weight)

Not a medical device app, and no human-subjects research.

## Why each type is needed

One permission per switch, asked for only when that switch is turned on. No
background permission and no history permission is declared. Paste these.

### Read

| Permission | Explanation |
| --- | --- |
| `READ_MENSTRUATION` | CycleCare is a period tracker. When the person turns on "Periods and flow", period dates and flow recorded in another app fill in days they have not logged in CycleCare. They appear in the calendar and the daily log, marked with the app they came from, and are the basis for the estimate of the next period. Dates the person typed are never changed. |
| `READ_BASAL_BODY_TEMPERATURE` | The person can turn on "Basal temperature" so that a reading from a thermometer or wearable app appears in the day's log and in the temperature chart, where a lasting rise helps to date ovulation in the cycle that has passed. Without it the reading has to be copied by hand every morning. |
| `READ_CERVICAL_MUCUS` | The person can turn on "Cervical mucus" so that an observation made in another app is shown in the log and beside the temperature chart for the same day. It is a fertility sign that people read together with temperature. |
| `READ_OVULATION_TEST` | The person can turn on "Ovulation tests" so that a result recorded in another app is shown in the log. A positive result improves the date estimate for ovulation and the next period in that cycle. |
| `READ_SEXUAL_ACTIVITY` | For people who are trying to conceive or who keep a private record. When turned on, an entry from another app is shown on its day in the daily log. It is hidden with "Hide private", is not used in any estimate, and is never in a report or shared with a partner. |
| `READ_SLEEP` | The person can turn on "Sleep" so that hours asleep from a watch or phone fill in the day's log. Insights shows how sleep differs between parts of the cycle. |
| `READ_STEPS` | The person can turn on "Steps" to see today's total on the Today screen and a weekly average in Insights, beside their cycle. There is no goal and no ranking. |
| `READ_EXERCISE` | The person can turn on "Exercise" so that the kind and length of a workout fill in the movement part of the day's log. |
| `READ_HYDRATION` | The person can turn on "Water" so that drinks recorded in another app count towards the day's water in CycleCare, and need not be entered twice. |
| `READ_WEIGHT` | The person can turn on "Weight" so that a reading from a scale fills in the day's log. Insights shows it over time. |
| `READ_BODY_TEMPERATURE` | The person can turn on "Body temperature" to see a reading, for example a fever, on its day in the log. It is kept apart from basal temperature, because it must not influence the temperature chart or any estimate. |

### Write

| Permission | Explanation |
| --- | --- |
| `WRITE_MENSTRUATION` | A separate switch. The person can keep the periods and flow they recorded in CycleCare available to other apps they choose, for example a watch or a clinic's app. Only their own entries are written, never something that was read from Health Connect. |
| `WRITE_BASAL_BODY_TEMPERATURE` | A separate switch. The same for basal temperatures the person recorded in CycleCare. |
| `WRITE_HYDRATION` | A separate switch. The same for the water the person recorded in CycleCare. |

Google looks at reproductive data with extra care. The weakest cases are
`READ_BODY_TEMPERATURE` and `READ_SEXUAL_ACTIVITY`, because both are only shown.
If a reviewer objects, take the line out of the manifest and the value out of
`PhoneType`, and send the form again.

## Data safety form

| Question | Answer |
| --- | --- |
| Does reading count as collecting? | No. What is read is kept and used on the phone only. Google's form asks about data that leaves the device |
| Does writing count as sharing? | Handing data to another app on the phone can count as sharing. A transfer the person starts themselves, and expects, is exempt. Each write switch is off by default, says that other apps can read the data, and is followed by Android's own question, so "not shared" holds. If you prefer caution, declare Health info and Fitness info as shared, optional, for app functionality |
| Encrypted in transit | Unchanged. Nothing read is sent anywhere by this feature |
| Can data be deleted | Yes: "Forget what was read", "Take out what was written", and "Erase everything" |

Two older paths are worth knowing. Periods and flow that were read can reach a
partner, encrypted, if the person shares those categories. A backup, a CSV
export or a report contains what is in the log, and goes only where the person
sends it.

## Privacy policy

Changed in `docs/site/pages/privacy.html` for 3.1, and it must be live before the
form is sent:

- a section "Health Connect": what is read and written, that it is off by
  default, that it stays on the phone, how to stop and how to delete it;
- a row in the permissions table.

The policy link on the store page, in Settings > About, and in the explanation
Android shows beside the permissions must all be
https://cyclecare.lekhanhr.online/privacy/.

## Technical notes

- `androidx.health.connect:connect-client:1.1.0`, the newest stable version. It
  asks for Android 8; the app still installs on Android 7, see the note at
  `uses-sdk` in the manifest.
- The feature shows on Android 9 and later. Android 14 has Health Connect built
  in; older versions need Google's app, and the page says so.
- `HealthRationaleActivity` answers "why does this app want this?" on Android 13
  and older, and `HealthPermissionUsage` on Android 14 and later. It has fixed
  words and no records.

## Still to do on a phone

Everything above the bridge is tested with a pretend Health Connect. Nothing has
run against a real one yet.

- [ ] Android 14 or later, and Android 9 to 13 with Google's app: turn on each
      switch, allow it, refuse it.
- [ ] Write a period and water, look at them in Health Connect, change them, take
      them out.
- [ ] Delete and change a record in another app and open CycleCare again.
- [ ] Open the explanation from the permission screen on both versions, with the
      app lock on.
- [ ] A release build, because it is shrunk.
- [ ] Android 7 or 8: the app starts and "Your data" has no Health Connect row.
