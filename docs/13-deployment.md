# 13 · Deployment

This template ships **no backend** and a placeholder application identity —
`com.example.flutterbedrock` / "Flutter Bedrock" / `http://localhost:8080`. Nothing
here is a real release target; it's the plumbing (flavors, signing hooks,
push scaffolding) wired up so you can drop your own values in and ship.

Before shipping anything for real, at minimum:

- Rename the application id (Android) / bundle id (iOS) away from
  `com.example.flutterbedrock`.
- Point each `.env.<flavor>` at your real backend(s).
- Add your own signing config (Android keystore) and, if you want push, your
  own Firebase config.

## Flavors

The app has three flavors — `dev`, `staging`, `prod` — defined as an enum in
[`lib/core/config/flavor.dart`](../lib/core/config/flavor.dart):

```dart
enum Flavor {
  dev, staging, prod;

  String get envFileName => switch (this) {
    Flavor.dev => '.env.dev',
    Flavor.staging => '.env.staging',
    Flavor.prod => '.env.prod',
  };

  bool get isProd => this == Flavor.prod;
}
```

Each flavor has its own entry point, which just calls the shared `bootstrap`
with the matching enum value:

| Entry point                                     | Flavor    | Run with                              |
| ------------------------------------------------ | --------- | -------------------------------------- |
| [`lib/main_dev.dart`](../lib/main_dev.dart)       | `dev`     | `flutter run -t lib/main_dev.dart`      |
| [`lib/main_staging.dart`](../lib/main_staging.dart) | `staging` | `flutter run -t lib/main_staging.dart`  |
| [`lib/main_prod.dart`](../lib/main_prod.dart)     | `prod`    | `flutter run -t lib/main_prod.dart --release` |
| `lib/main.dart`                                   | `dev`     | plain `flutter run` (defaults to dev)   |

**There are no Android Gradle product flavors and no iOS xcconfig-per-flavor
scheme** — flavor selection is entirely a Dart-level concern, driven by which
`main_*.dart` you pass to `-t`. `-t lib/main_prod.dart` alone selects prod for
both platforms; you don't (and can't) also pass `--flavor prod`. If you later
want OS-level flavor separation (e.g. distinct app icons or bundle-id suffixes
per environment installed side-by-side), that's an Android
`flavorDimensions`/iOS-scheme addition on top of this — not present today.

`bootstrap(flavor)` ([`lib/bootstrap.dart`](../lib/bootstrap.dart)) then:

1. `Env.load(flavor)` — loads `flavor.envFileName` via `flutter_dotenv` and
   parses it into a typed `Env` singleton.
2. `configureDependencies(env)` — builds the GetIt graph
   ([`lib/core/di/injector.dart`](../lib/core/di/injector.dart)).
3. Installs global Flutter/platform error handlers, restores the session, and
   calls `runApp`.

`Env` ([`lib/core/config/env.dart`](../lib/core/config/env.dart)) exposes
`apiBaseUrl`, `connectTimeout`, `receiveTimeout`, `enableLogging` — read
through `Env.instance` after `load()` has run, never by touching `dotenv`
directly.

## Application identity

| | Value | Where |
| --- | --- | --- |
| Android application id | `com.example.flutterbedrock` | [`android/app/build.gradle.kts`](../android/app/build.gradle.kts) `defaultConfig.applicationId` (has a `// TODO: Specify your own unique Application ID` comment) |
| Android display label | `Flutter Bedrock` | [`android/app/src/main/AndroidManifest.xml`](../android/app/src/main/AndroidManifest.xml) `android:label` |
| iOS bundle id | `$(PRODUCT_BUNDLE_IDENTIFIER)` (Xcode build setting, not hard-coded) | `ios/Runner.xcodeproj` build settings |
| iOS display name | `Flutter Bedrock` | [`ios/Runner/Info.plist`](../ios/Runner/Info.plist) `CFBundleDisplayName` (`CFBundleName` is `flutter_bedrock`) |
| Android package/namespace | `com.example.flutterbedrock` | `android/app/build.gradle.kts` `namespace`, and the Kotlin source path `android/app/src/main/kotlin/com/example/flutter_bedrock/MainActivity.kt` |

Renaming the application id touches all of the above plus the Kotlin package
directory and the iOS bundle identifier build setting — there's no single
`flutter pub run rename`-style command wired into this template; do it by
hand or with a community renaming tool, then verify `flutter build` still
resolves after the rename.

## `.env` files

Four files at the repo root, loaded via `flutter_dotenv` (declared as
`assets:` in [`pubspec.yaml`](../pubspec.yaml) so they're bundled into the
binary, per flavor):

- `.env.example` — the template to copy from; documents every key.
- `.env.dev`, `.env.staging`, `.env.prod` — one per flavor, all currently
  identical placeholders (only `ENABLE_LOGGING` differs: `true` for
  dev/staging, `false` for prod).

```
API_BASE_URL=http://localhost:8080
CONNECT_TIMEOUT_MS=20000
RECEIVE_TIMEOUT_MS=20000
ENABLE_LOGGING=true
```

`API_BASE_URL=http://localhost:8080` is a **placeholder in all three files**
— this template ships no backend, so there's nothing real to point at yet.
Before you have distinct dev/staging/prod backends, replace each file's
`API_BASE_URL` (and any other value that should differ per environment) with
your own; until then, all three flavors behave identically except for the
logging toggle. These files hold **non-secret configuration only** — never
put real tokens/secrets in an `.env` file bundled this way, since it ships
inside the app binary and is trivially extractable.

## Android — build & signing

### minSdk and desugaring

```kotlin
defaultConfig {
    applicationId = "com.example.flutterbedrock"
    minSdk = maxOf(24, flutter.minSdkVersion)
    targetSdk = flutter.targetSdkVersion
    // ...
}

compileOptions {
    sourceCompatibility = JavaVersion.VERSION_17
    targetCompatibility = JavaVersion.VERSION_17
    isCoreLibraryDesugaringEnabled = true
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
```

`minSdk` is `maxOf(24, flutter.minSdkVersion)` — 24 is a floor kept
deliberately above Flutter's own default, safe for `firebase_core` (which
wants ≥23) and plugins in general. Core-library desugaring is on because
`flutter_local_notifications` needs `java.time` APIs unavailable below API 26
otherwise.

### Signing: it is wired — supply a keystore

`android/app/build.gradle.kts` reads `android/key.properties` and signs the
release build with your upload key when that file exists. When it does not, it
falls back to the **debug** keystore and says so loudly:

```
WARNING: android/key.properties not found — signing the RELEASE build with the
DEBUG keystore. The artifact is NOT publishable.
```

The fallback is deliberate: a fresh clone builds with zero setup. The danger it
creates — a debug-signed AAB that Play rejects hours after you tagged a release
— is handled by four safeguards: the Gradle warning above,
`dart run tool/check_release_readiness.dart`, the CI artifact name
(`android-release-debug-signed-UNRELEASABLE`), and the strict readiness gate
that blocks the release workflow outright.

To produce a publishable artifact:

1. Generate an upload keystore (never commit it — `android/.gitignore` already
   ignores `key.properties`, `**/*.jks` and `**/*.keystore`):
   ```bash
   keytool -genkey -v -keystore android/app/upload-keystore.jks      -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```
2. Copy the committed example and fill it in:
   ```bash
   cp android/key.properties.example android/key.properties
   ```
   `storeFile` is resolved relative to `android/app/`.
3. Confirm the result:
   ```bash
   dart run tool/check_release_readiness.dart --platform=android
   ```

Back the keystore and its passwords up somewhere safe **outside** the repo —
losing them permanently blocks all future updates to a published app.

In CI these four values come from the `ANDROID_KEYSTORE_*` repository secrets;
nothing is committed. See [15 · CI/CD](15-ci-cd.md#android-signing).

### R8 / ProGuard

Minification is **off** (`isMinifyEnabled = false`, `isShrinkResources =
false`). This template ships no backend, so there is little app code to shrink,
and minification obscures stack traces for anyone evaluating the template.

`android/app/proguard-rules.pro` is committed and already carries keep rules
for the Flutter embedding, Drift/SQLite, Firebase Messaging,
`flutter_local_notifications` (Gson `TypeToken` reflection), `local_auth`, and
Kotlin coroutines. Flip `isMinifyEnabled` to `true` when you have app code
worth shrinking — the rules are there so that one line is the whole change.

### Build commands

```bash
# App Bundle (Play Store)
flutter build appbundle --release -t lib/main_prod.dart

# APK (sideloading/internal testing)
flutter build apk --release -t lib/main_prod.dart
```

Output: `build/app/outputs/bundle/release/app-release.aab` /
`build/app/outputs/flutter-apk/app-release.apk`. Swap `-t lib/main_prod.dart`
for `lib/main_staging.dart`/`lib/main_dev.dart` to build another flavor —
there's no `--flavor` flag to pass since flavors aren't Gradle-level here.

Bump the version before a release build: edit `version:` in
[`pubspec.yaml`](../pubspec.yaml) (`buildName+buildNumber`, e.g. `0.1.1+2`) or
override at build time with `--build-name=0.1.1 --build-number=2`. The build
number must increase on every store upload.

### Push (Firebase Cloud Messaging) — opt-in

Adding `com.google.gms:google-services` is **not wired up by default** —
there's no committed `google-services.json` and no `id("com.google.gms.google-services")`
plugin application. `android/app/build.gradle.kts`'s plugin block documents
the two steps to add it:

```kotlin
plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
    // Push (Firebase Cloud Messaging) is opt-in — this template ships no
    // `google-services.json`. To enable push:
    //  1. Add your own `google-services.json` under android/app/.
    //  2. Add the `com.google.gms:google-services` classpath in the root
    //     build.gradle(.kts) and apply `id("com.google.gms.google-services")`
    //     here (after the Android/Flutter plugins).
}
```

Until you do that, `Firebase.initializeApp()` in
[`lib/bootstrap.dart`](../lib/bootstrap.dart) throws, is caught, and logged —
the app runs fine with zero Firebase config either way (see "Push" below).

## iOS — build & Podfile

### Pod linkage

[`ios/Podfile`](../ios/Podfile) sets:

```ruby
platform :ios, '15.0'
# ...
target 'Runner' do
  use_frameworks! :linkage => :static
  # ...
end
```

`use_frameworks! :linkage => :static` is kept even before you've added any
Firebase config, because dynamic linkage is known to cause Firebase/nanopb
duplicate-symbol link errors at release-archive time once you do add push —
setting it up front means enabling push later doesn't also require touching
the Podfile. After any Podfile change: `cd ios && pod install && cd ..`.

### Bundle id and display name

There are no iOS build flavors/schemes — `-t` alone selects the entry point,
same as Android. `Info.plist` reads the bundle id from the Xcode build
setting `$(PRODUCT_BUNDLE_IDENTIFIER)` (set it in the Runner target's build
settings / signing & capabilities, not by hand-editing the plist) and shows
`CFBundleDisplayName` = `Flutter Bedrock` (`CFBundleName` = `flutter_bedrock`).
Rename both when you rename the app.

### Signing and export

Signing lives in **`ios/Flutter/Signing.xcconfig`** (git-ignored), not in
`project.pbxproj`. That keeps team IDs out of version control, lets every
contributor use their own team, and lets CI write the file from a secret. All
three xcconfigs (`Debug`, `Release`, `Profile`) pull it in with `#include?` —
an *optional* include, so its absence is not an error and an unsigned
simulator or `--no-codesign` build still works on a fresh clone.

```bash
cp ios/Flutter/Signing.example.xcconfig ios/Flutter/Signing.xcconfig
cp ios/ExportOptions.plist.example ios/ExportOptions.plist
# then set DEVELOPMENT_TEAM and teamID to your 10-character Apple team ID
```

The project-level `CODE_SIGN_IDENTITY[sdk=iphoneos*] = "iPhone Developer"` was
removed: it no longer names a valid identity and forced manual-signing
semantics onto every build.

Confirm before archiving:

```bash
dart run tool/check_release_readiness.dart --platform=ios
```

In CI these come from the `IOS_*` repository secrets, are imported into a
throwaway keychain, and are deleted in an `always()` step. See
[15 · CI/CD](15-ci-cd.md#ios-signing).

### Deployment target and Podfile.lock

The Xcode project and `ios/Podfile` both target **iOS 15.0**; the two must stay
equal or the pods build against a different floor than the app.
`tool/check_native_config.dart` asserts this on every CI run.

**Commit `ios/Podfile.lock`.** Run `cd ios && pod install` on a Mac and commit
the result. Without it every CI run re-resolves pods, and an upstream pod
release can break a build that passed an hour earlier. `dart run
tool/doctor.dart` warns about this on macOS.

### Build commands

```bash
flutter build ipa --release -t lib/main_prod.dart   --export-options-plist=ios/ExportOptions.plist
```

**macOS + Xcode required** — cannot build on Windows/Linux. Output:
`build/ios/ipa/*.ipa` and `build/ios/archive/Runner.xcarchive`. Submit either
by dragging the `.ipa` into **Transporter**, or via Xcode Organizer →
Distribute App, after `open build/ios/archive/Runner.xcarchive`.

### Push (Firebase Cloud Messaging) — opt-in

No `GoogleService-Info.plist` is committed, and none is referenced by the
Xcode project by default. To enable push on iOS: add your own
`GoogleService-Info.plist` to `ios/Runner/` via Xcode (drag it into the
Runner target so it's added to the build phase's copy-resources step), then
follow the `firebase_messaging`/APNs setup (push capability + provisioning
profile in Apple Developer, upload the APNs key/cert to Firebase). Neither
`upload-keystore.jks`, `google-services.json`, nor
`GoogleService-Info.plist` exist in this repo — add your own for a real
release/push-enabled build. Note that only the Android keystore
(`**/*.jks`) and `key.properties` are currently listed in
`android/.gitignore`; if you add `google-services.json` or
`GoogleService-Info.plist`, double-check whether you want them committed
(most teams do commit these — they're not secret, just app-specific) or
ignored, and update `.gitignore` accordingly.

## Push (Firebase Cloud Messaging) end to end

Push is **opt-in and guarded** everywhere in this template:

- `Firebase.initializeApp()` is wrapped in `try`/`catch` in
  [`lib/bootstrap.dart`](../lib/bootstrap.dart) — with no Firebase config at
  all, it throws, is caught, logged (`debugPrint('Push disabled (no Firebase
  config): $e')`), and the app continues to boot normally.
- The Android Gradle plugin and iOS `GoogleService-Info.plist` wiring are
  both left as documented, opt-in steps (see above) rather than applied by
  default.
- [`lib/core/notifications/push_notification_service.dart`](../lib/core/notifications/push_notification_service.dart)
  is registered in `injector.dart` regardless, so the rest of the app can
  depend on it uniformly whether or not push actually ends up initialized.

To actually enable push:

1. Add `google-services.json` (Android) and/or `GoogleService-Info.plist`
   (iOS) from your Firebase project, and wire the Gradle plugin as described
   above.
2. This template has **no backend and no device-registration endpoint** — add
   one (e.g. `POST /devices` with the FCM token) and call it once you have a
   signed-in user, so your backend can actually target a device.
3. Review `flutter_local_notifications` foreground-presentation config and
   the background message handler in `bootstrap.dart` once real pushes start
   arriving — the current wiring is the minimum needed to not crash with zero
   config, not a complete notification-handling pipeline.

## What's not committed (and where to add it)

| File | Status | Add your own |
| --- | --- | --- |
| `android/app/upload-keystore.jks` | Absent; `**/*.jks` git-ignored | Generate per "Signing: it is wired" above |
| `android/key.properties` | Absent; git-ignored | `cp android/key.properties.example android/key.properties` |
| `ios/Flutter/Signing.xcconfig` | Absent; git-ignored | `cp ios/Flutter/Signing.example.xcconfig ios/Flutter/Signing.xcconfig` |
| `ios/ExportOptions.plist` | Absent; git-ignored | `cp ios/ExportOptions.plist.example ios/ExportOptions.plist` |
| `ios/Podfile.lock` | Absent | `cd ios && pod install` on a Mac, then commit it |
| `android/app/google-services.json` | Absent; git-ignored | Firebase console → project settings → your Android app |
| `ios/Runner/GoogleService-Info.plist` | Absent; git-ignored | Firebase console → project settings → your iOS app |

None of these are required for a debug build or for `flutter run` in any
flavor — the app runs with zero config. They matter once you want a
Play/App-Store-signed release build (keystore) or working push (Firebase
config).

## Checklist before a real release

1. Bump `version:` in `pubspec.yaml` (or pass `--build-name`/`--build-number`).
2. Point `.env.<flavor>` at your real backend(s) — no more
   `http://localhost:8080`.
3. Rename the application id / bundle id away from `com.example.flutterbedrock`,
   and the display name away from "Flutter Bedrock" (`AndroidManifest.xml`
   `android:label`, `Info.plist` `CFBundleDisplayName`).
4. Supply the signing material — `android/key.properties` + keystore, and
   `ios/Flutter/Signing.xcconfig` + `ios/ExportOptions.plist`. Verify with
   `dart run tool/check_release_readiness.dart`, which tells you exactly what
   a release build would produce; never ship a debug-signed build.
5. Swap `assets/logo/app-logo.png` for your own icon and re-run
   `dart run flutter_launcher_icons` (config lives in `pubspec.yaml`'s
   `flutter_launcher_icons:` block).
6. If you need push, add Firebase config for both platforms and a backend
   device-registration endpoint.
7. Build: `flutter build appbundle --release -t lib/main_prod.dart` (Android)
   and `flutter build ipa --release -t lib/main_prod.dart` (iOS, macOS only).
8. Or let CI do it: push a `v*` tag and the release workflow builds, verifies
   the artifact is not debug-signed, and publishes a GitHub Release with the
   changelog section as its notes — see [15 · CI/CD](15-ci-cd.md).
