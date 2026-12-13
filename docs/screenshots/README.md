# Flutter release UI review

Captured 13 December 2026 for v2.4.0 from actual Flutter screens, bundled
fonts and fictional local records. These are widget-test renders, not
installed-device captures or design-prototype exports.

The release matrix passed all 74 tests: 18 routes in light and dark at 390dp,
the same routes at 320dp with 200% text, the enlarged Home chart, and two
complete article readers. The `accessibility/` folder holds the 200% text
captures. No Flutter layout exceptions occurred.

Routes: Today, Calendar, Log, Insights, Companion, Settings, Birth control,
Pregnancy, Partner, Health, Learn, Cycle-health report, Reminders, Journal,
Self-care, Cycle review, Contraction timer and CSV export.

The test renderer cannot draw the Liquid Glass refraction shader, so glass
surfaces in these images show the frosted-blur fallback.

Regenerate with:

```sh
flutter test --no-pub --dart-define=SHOTS=true test/shots/release_screens_shots_test.dart
```

Output is written to `build/shots/`; `release-validation.json` lists the routes
and the copies kept here. `ai-chat.png` and `insights-charts.png` are older
captures outside this release matrix.

A PNG does not prove notification delivery, sharing, persistence, animation
performance or screen-reader behaviour. Those need installed-device checks.
