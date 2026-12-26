# Google Play submission

Checked against Google's help pages on 25 December 2026. Re-read the live
wording before you submit.

## Listing

**Title** (30 max): `CycleCare: Private Period Log`

**Short description** (80 max):
`Period and cycle tracking that works offline, with no account and no ads.`

**Full description:**

> CycleCare helps you understand your cycle and keep it yours.
>
> TODAY AT A GLANCE
> See where you are in your cycle and when your next period is likely, as an
> honest range. Log flow, symptoms and mood in one tap.
>
> ESTIMATES THAT LEARN
> Every estimate is worked out on your phone from your own records. It allows
> for periods you forgot to log and keeps updating when a period is late.
>
> SHARE ON YOUR TERMS
> Send a short code. Your partner gets their own dashboard and sees only what
> you choose. Pause or stop at any time. *(Leave this out until the partner
> server is live.)*
>
> EVERY STAGE
> Track periods, try to conceive, follow a pregnancy, recover after a birth or
> a loss, or understand perimenopause.
>
> A LITTLE COMPANY
> Choose a companion who keeps a garden that grows with each day you record. No
> streaks and no nagging. Hide it any time.
>
> PRIVATE BY DESIGN
> No account, no ads, no analytics. Records are encrypted on your phone. Make a
> full backup, or erase everything.
>
> CycleCare is not a medical device and does not diagnose, treat, cure, or
> prevent any medical condition. Estimates can be wrong and must not be used as
> contraception. Talk to a healthcare professional about any concern.

Do not write "most accurate", "best", "#1", "clinically proven", "birth
control" or "safe days". They are untested or not allowed.

## Assets

| Asset | Size |
| --- | --- |
| Icon | 512 x 512 PNG |
| Feature graphic | 1024 x 500, no transparency |
| Phone screenshots | 2 to 8. Real ones: `docs/site/shots/` |

## Declarations

| Form | Answer |
| --- | --- |
| Privacy policy | https://cyclecare.lekhanhr.online/privacy/ (must be live first) |
| Health apps | Period tracking; Reproductive and sexual health. Review Medication and Stress management. Not a medical device app |
| Health Connect | A reason for each data type: [health-connect.md](health-connect.md) |
| Ads | None |
| Account creation | None. Partner data deletion: https://cyclecare.lekhanhr.online/delete-data/ |
| Target audience | 18 and over, unless you review the rules for younger people |
| Exact alarms | Used only for contraception and medicine reminders the person turns on |
| Data safety, build without a partner server | No data collected or shared. If you keep the bring-your-own-key assistant, consider declaring health info as optional |
| Data safety, build with a partner server | A random identifier: collected, optional, app functionality. Encrypted updates that only the partner can read are exempt |

## Order

1. Decide the account type. Google asks "health apps, such as medical apps" to
   register as an organisation; ask Play support whether a period tracker
   counts.
2. Personal accounts made after 13 November 2023 need 12 testers for 14 days in
   a closed test first.
3. Turn on Play App Signing and upload the signed `.aab` from the release.
4. Have a clinician read the pregnancy, loss, contraception and urgent-advice
   text.
5. Test on two or three real phones, including a low-cost one.
