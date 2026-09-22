# Changelog

All notable changes to this template are documented here. Dates are in
`YYYY-MM-DD` format; entries are newest first.

## 2026-09-22

### Added

- **CI/CD pipeline** (`.github/workflows/ci.yml`, `release.yml`). Every push
  and pull request now runs: codegen/l10n drift detection (regenerate, then
  `git diff --exit-code`), `dart format`, `flutter analyze --fatal-infos
  --fatal-warnings`, `flutter test --coverage`, all four golden-rule guards, a
  CHANGELOG-entry check, an Android build, an unsigned iOS build plus
  simulator tests, and a web compile check. Pushing a `v*` tag builds signed
  artifacts and publishes a GitHub Release with the matching changelog section
  as its notes. **The whole pipeline is green with zero repository secrets
  configured** — secrets only ever add capability.
- `.flutter-version` — the single source of truth for the Flutter SDK
  version, read by CI and `tool/doctor.dart`.
- `tool/native_contract.json` — one file pinning Gradle, AGP, Kotlin, JDK,
  minSdk, Java target, desugar, the iOS deployment target, Swift version, and
  the CocoaPods platform.
- `tool/check_native_config.dart` — asserts every value in that contract
  against the file that declares it, failing with `file:line`, expected,
  actual, and the fix. The AGP/Kotlin/Gradle/JDK matrix can no longer drift
  one value at a time.
- `tool/doctor.dart` — checks the *machine*: SDK versions against
  `.flutter-version`, JDK major, whether `pub get`/codegen/`gen-l10n` have run,
  and (macOS only) Xcode, CocoaPods and `Podfile.lock`. Off macOS the Apple
  checks report `SKIP` rather than failing.
- `tool/check_release_readiness.dart` — reports exactly what a release
  build will produce given what is and isn't present. `--strict` (used by the
  release workflow) makes a missing keystore a hard failure, so a tag can no
  longer silently ship a debug-signed artifact.
- `tool/extract_changelog.dart` — turns the newest dated CHANGELOG section
  into GitHub Release notes.
- Android release signing, wired: `android/app/build.gradle.kts` now reads
  `android/key.properties` (with a committed `key.properties.example`) and
  signs with your upload key. The debug-keystore fallback stays so a fresh
  clone still builds, but it is now loud — it logs a warning naming the
  artifact as unpublishable.
- `android/app/proguard-rules.pro` with keep rules for the Flutter embedding,
  Drift/SQLite, Firebase Messaging, `flutter_local_notifications` (Gson
  `TypeToken` reflection), `local_auth` and Kotlin coroutines. R8 stays off;
  enabling it is now a one-line change.
- iOS signing kept out of the Xcode project: `ios/Flutter/Signing.xcconfig`
  and `ios/ExportOptions.plist` (both git-ignored, both with committed
  `.example` twins), pulled in by `#include?` so their absence is not an error.
- `ios/Runner/Info.plist` usage descriptions for camera, photo library (read
  and add), microphone and Face ID. Their absence was a runtime crash for
  `image_picker`/`file_picker`/`local_auth` and a guaranteed App Store
  rejection.
- `ios/Flutter/Profile.xcconfig`, so the Profile configuration stops borrowing
  `Release.xcconfig`.
- `.gitattributes` normalizing the index to LF, and marking `project.pbxproj`
  as `-merge` so Git refuses to auto-merge a conflicted Xcode project instead
  of producing a corrupt one.
- `.github/` supporting files: a `setup-flutter` composite action, Dependabot
  scoped to `github-actions` only (deliberately not `pub` — the Dart pins are
  load-bearing), a PR template carrying the golden-rules checklist, two issue
  templates, and a commented `CODEOWNERS`.
- [docs/15-ci-cd.md](docs/15-ci-cd.md) — pipeline map, job reference, the
  secrets table with each job's behaviour when a secret is absent, how to run
  every CI check locally, and an adoption checklist.

### Changed

- Documented SDK versions corrected from Flutter 3.41.6 / Dart 3.11.4 to
  **3.44.6 / 3.12.2** across `CLAUDE.md`, `README.md`, `docs/01`, and
  `docs/12`, all now pointing at `.flutter-version`.
- `android/gradle.properties`: JVM heap dropped from `-Xmx8G` (too large for a
  7 GB hosted runner) to `-Xmx4G`, metaspace 4G to 1G; added
  `org.gradle.parallel`, `org.gradle.caching` and `android.nonTransitiveRClass`.
- `docs/13-deployment.md`: the "wire signing yourself" section replaced with
  "it is wired, here is how to supply the keystore", plus new iOS signing and
  deployment-target sections.
- Every third-party GitHub Action is pinned by commit SHA with a version
  comment.

### Fixed

- **iOS deployment-target mismatch.** `project.pbxproj` declared
  `IPHONEOS_DEPLOYMENT_TARGET = 13.0` in all three configurations while
  `ios/Podfile` declared `platform :ios, '15.0'`. Both are now 15.0, and
  `check_native_config.dart` asserts they stay equal.
- **`INTERNET` permission missing from the main Android manifest.** It existed
  only in the `debug`/`profile` manifests, so release builds depended on a
  plugin's manifest merge to grant it.
- Removed the project-level `CODE_SIGN_IDENTITY[sdk=iphoneos*] = "iPhone
  Developer"`, which no longer names a valid identity.
- **`CupertinoPageTransitionsBuilder` no longer compiled.** Flutter 3.44 stopped
  re-exporting it from `material.dart`;
  `lib/shared/theme/theme_data/app_page_transitions_theme.dart` now imports
  `package:flutter/cupertino.dart`. Without this `flutter analyze` reported
  five errors on the pinned SDK.
- Repository reformatted with the pinned SDK's formatter. Dart 3.12's "tall
  style" differs from the 3.11 formatter the code was originally written with,
  so `dart format --set-exit-if-changed` would otherwise have failed on eight
  pre-existing files.
- `pubspec.lock` refreshed for Flutter 3.44.6 (four transitive packages — `meta`
  1.17.0 → 1.18.0 and three others). No direct dependency changed; the
  documented pins stand.

## 2026-09-09

### Added

- Template initialized: `lib/core/`, `lib/app/`, `lib/shared/` design system,
  UI-only `lib/features/auth/`, the runnable `lib/features/_template/`
  example slice, l10n (en/ms/zh), the screen-test harness, tooling
  (`check_material_icons`, `find_unused_dart`), assets, and `docs/` all
  ported and genericized from a production Flutter app into a
  backend-agnostic starter template — package `app_template`, application id
  `com.example.app_template`.
