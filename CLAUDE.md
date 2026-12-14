# CLAUDE.md

## Project Overview

CycleCare is a privacy-first menstrual cycle tracking app.

- `app/`: primary Android app written in Kotlin with Jetpack Compose
- `cyclecare_flutter/`: Flutter migration workspace, only touch when the task explicitly targets Flutter
- `landing-page/`: static marketing site deployed with GitHub Pages

## Working Rules

- Prefer targeted fixes over broad refactors.
- Preserve the app's privacy-first, offline-first behavior.
- Do not add analytics, tracking, or cloud sync unless explicitly requested.
- Keep UI changes aligned with the existing Material 3 and Compose patterns.
- When a task affects multiple surfaces, keep Android, Flutter, and landing-page changes clearly separated.

## Build And Validation

- Android build: `./gradlew assembleDebug`
- Android tests: `./gradlew test`
- Flutter checks: run inside `cyclecare_flutter/` only when working on Flutter-specific tasks
- Keep existing GitHub Actions workflows passing unless the task explicitly changes CI

## Code Guidelines

- Prefer Kotlin changes in `app/` over introducing new frameworks in the Android app.
- Keep business logic out of composables when practical.
- Follow the existing package split under `data`, `domain`, `presentation`, and `di`.
- Add or update tests when changing non-trivial domain or data logic.
