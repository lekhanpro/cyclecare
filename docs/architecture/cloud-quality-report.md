# Cloud quality report (cloud/quality, from upgrade/2026-12 @ 857c780)

**Machine:** 4 cores, 15 GiB RAM, 60 GB free disk, no /dev/kvm. Internet via proxy: Flutter, Android, pub, Gradle and Maven hosts all reachable. Push to cloud/quality works. Flutter 3.41.6 (sha256 verified), JDK 17, platform 36, build-tools 36.0.0, NDK 28.2.13676358.

**1. Analyze and tests.** Analyze: 0 errors, 0 warnings, 212 infos (pre-existing). Suite before: 902 pass, 166 skipped, 1 fail. After: 999 pass, 166 skipped, 0 fail. The one failure came from foundation commit 6bcf760, which renamed the landing button to "I have a partner code"; only `partner_entry_test.dart` changed, nothing in `lib/`. The 166 skips are shot tests gated by `SHOTS=true`; `release_screens_shots_test.dart` run with that flag passes (74).

**2. Release build.** APK 76.5 MB (debug-signed), AAB 60.3 MB. `tool/ci/verify_apk.sh` passes on both: no AD_ID, gms.measurement or Firebase (manifest, files, dex). Permissions: ACCESS_NETWORK_STATE, INTERNET, POST_NOTIFICATIONS, RECEIVE_BOOT_COMPLETED, SCHEDULE_EXACT_ALARM, USE_BIOMETRIC, USE_FINGERPRINT, VIBRATE, WAKE_LOCK. 16 KB: `zipalign -P 16` passes and all 9 .so files align to at least 0x4000. Size: three ABIs are 62.5 MB (x86_64 22.4, arm64 21.0, armv7 19.0); pet films 4.1, pet PNGs 3.5, dex 1.5. Cuts (estimates): arm64-only sideload build is about 33 MB; pet PNGs to WebP saves about 2.5 MB; lower-bitrate films save 1–2 MB. The script runs in ci.yml (new `build-release-check` job) and build-release.yml; signing steps are untouched.

**3. Journeys** (`test/journeys/`, 99 tests, about 80 s; all finders in `robot.dart`). They cover first run, logging a period, logging a symptom, editing a past day, a late period, pregnancy on, and 10 years of data (3,650 logs): first Home 5.3 s including fonts, Calendar 1.3 s, Insights 0.4 s. All 20 routes pass at 320 px with 200% text (light and dark), in dark mode and with animations on, with no overflow; a 140 px control does fail, so detection works. Five main screens settle under reduced motion.

**4. CI.** Analyze, a 3-way test shard matrix and screens now run as separate jobs. The pub cache is keyed on pubspec.lock and Gradle is cached.

**Unverified:** the workflows have not run on GitHub (YAML parses, commands ran locally), and shard speed-up is unmeasured. Release signing was not exercised. The AAB's native libraries were not checked for alignment. The size cuts are estimates. Nothing ran on a device. Journeys use a mock store.
