# Cloud quality report (branch cloud/quality, from upgrade/2026-12 @ 857c780)

## Machine
4 cores, 15 GiB RAM, 252 GB disk (60 GB free), no /dev/kvm (no emulator, nothing run on a device). Internet through a proxy: storage.googleapis.com, dl.google.com, pub.dev, Gradle, Google Maven and Maven Central all reachable; nothing blocked. Push to cloud/quality works. Flutter 3.41.6 (sha256 verified), JDK 17 (the image shipped 21), Android platform 36, build-tools 36.0.0, NDK 28.2.13676358 installed.

## 1. Analyze and tests
- `flutter analyze lib test`: 0 errors, 0 warnings, 212 infos (deprecations, style), all pre-existing.
- Full suite before changes: 902 passed, 166 skipped, 1 failed. After: 999 passed, 166 skipped, 0 failed (2 m 20 s).
- The one failure came from foundation commit 6bcf760: it relabelled the landing button "I’m here as a partner" to "I have a partner code". Only `test/widget/partner_entry_test.dart` was updated; no `lib/` change.
- The 166 skips are shot tests gated by `--dart-define=SHOTS=true`. `release_screens_shots_test.dart` run with that flag: 74 passed.

## 2. Release build
Release APK 76.5 MB (debug-signed), AAB 60.3 MB. `tool/ci/verify_apk.sh` passes on both.
- Manifest: no AD_ID, no gms.measurement, no Firebase. No Firebase or measurement files or dex classes.
- Permissions: ACCESS_NETWORK_STATE, INTERNET, POST_NOTIFICATIONS, RECEIVE_BOOT_COMPLETED, SCHEDULE_EXACT_ALARM, USE_BIOMETRIC, USE_FINGERPRINT, VIBRATE, WAKE_LOCK (plus the app's own DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION).
- 16 KB: `zipalign -P 16` passes; all 9 .so files have LOAD alignment of at least 0x4000.
- Size: native libs for three ABIs are 62.5 MB of the APK (x86_64 22.4, arm64 21.0, armv7 19.0). Then pet PNGs 3.5 MB, pet mp4 4.1 MB, dex 1.5 MB, shaders 0.2 MB, fonts 0.2 MB.
- Cuts, estimates not built: sideload arm64-only (`--target-platform android-arm64`) is about 33 MB; Play already splits the AAB per ABI. Pet PNGs to WebP would save about 2.5 MB. Pet films could be re-encoded at a lower bitrate for about 1–2 MB.
- Wired into ci.yml (new `build-release-check` job) and build-release.yml (after the signature step; signing steps untouched).

## 3. Journeys (`test/journeys/`, 99 tests, about 80 s)
All finders are in `robot.dart`. They cover first run, logging a period today, logging a symptom, editing a past day, a late period, pregnancy on, and 10 years of data (3,650 logs, 130 periods).
- 10-year timing: first Home 5.3 s (includes font loading), then Calendar 1.3 s, Insights 0.4 s, Log 0.4 s. The test fails above 15 s and 8 s.
- 20 routes at 320 px with 200% text (light and dark), plus dark at normal size and animations on. Landing and onboarding are also covered at 320 px / 200%. No overflow anywhere. A negative control at 140 px does fail, so the check detects overflow.
- Reduced motion: Home, Calendar, Log, Insights and Settings settle with no endless animation.

## 4. CI
Analyze and database checks, a 3-way `flutter test --shard-index` matrix, and the screens job are separate jobs. The pub cache is keyed on pubspec.lock and Gradle is cached.

## Unverified
- The workflows have not run on GitHub; the YAML parses and the commands ran locally. Shard timing gains are unmeasured.
- Release signing was not exercised. The AAB's native libraries were not checked for 16 KB alignment (only its manifest). The size cuts are estimates.
- Nothing ran on a device or emulator. Journeys use test fonts and a mock store, not real Android storage.
- AI and partner network paths were not exercised (no live backends contacted).
