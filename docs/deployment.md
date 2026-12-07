# Deployment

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

The app has three flavors, `dev`, `staging` and `prod`. Each is a native
flavor (Android `productFlavors`, an iOS scheme per flavor), so all three
install side by side with their own id, name, icon and deep links. The
native `--flavor` is the only input: [`lib/main.dart`](../lib/main.dart)
maps Flutter's `appFlavor` to the `Flavor` enum
([`lib/core/config/flavor.dart`](../lib/core/config/flavor.dart)) and refuses
a missing or unknown name rather than guessing.

| Purpose | Command |
| --- | --- |
| Run dev | `flutter run` (pubspec `default-flavor: dev`) or `flutter run --flavor dev` |
| Run staging | `flutter run --flavor staging` |
| Run prod | `flutter run --flavor prod --release` |
| Component catalog | `flutter run --flavor dev -t lib/main_catalog.dart` (replaces the dev install) |
| Integration flows | `flutter test integration_test --flavor dev` |

| Flavor | Android id / iOS bundle id | Name | Icon | Deep links |
| --- | --- | --- | --- | --- |
| dev | `com.example.flutterbedrock.dev` | Bedrock Dev | DEV ribbon | `bedrockdev://`, `dev.links.example.com` |
| staging | `com.example.flutterbedrock.stg` | Bedrock Stg | STG ribbon | `bedrockstg://`, `stg.links.example.com` |
| prod | `com.example.flutterbedrock` | Flutter Bedrock | plain logo | `bedrock://`, `links.example.com` |

Where the values live (`dart run tool/check_native_config.dart` fails, in CI
too, if any of them drifts from [`tool/native_contract.json`](../tool/native_contract.json)):

- **Android:** the `productFlavors` block in
  [`android/app/build.gradle.kts`](../android/app/build.gradle.kts)
  (`applicationIdSuffix`, `resValue` `app_name`, `manifestPlaceholders`). The
  manifest uses `@string/app_name`, `${deepLinkScheme}` and `${linkHost}`.
- **iOS:** nine build configurations, `<Debug|Release|Profile>-<flavor>`, each
  based on `ios/Flutter/<Config>-<flavor>.xcconfig` (`FLAVOR` (set to
  `$(APP_FLAVOR)` so Dart's flavor never depends on the last Flutter CLI run),
  `APP_FLAVOR`, `APP_ID_SUFFIX`, `APP_DISPLAY_NAME`, `DEEP_LINK_SCHEME`, `LINK_HOST`), and
  one shared scheme per flavor. `Info.plist` reads `$(APP_DISPLAY_NAME)` and
  `$(DEEP_LINK_SCHEME)`. The icon set name is set per configuration in
  `project.pbxproj`, because `flutter_launcher_icons` writes it there.

### Icons

`flutter_launcher_icons-dev.yaml`, `-staging.yaml` and `-prod.yaml` each name
a source image. `dart run flutter_launcher_icons` regenerates every flavor:
Android icons in `android/app/src/<flavor>/res`, iOS sets `AppIcon-<flavor>`.
The dev and staging images carry a corner ribbon; their `-foreground`
variants hold it inside the Android adaptive-icon safe zone. To brand the app,
replace `assets/logo/app-logo.png` and the four ribbon images, then run the
command. `flutter_launcher_icons` 0.14 can also rewrite a project-level Xcode
setting; `check_native_config` catches that
(`ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS` must stay `YES`).

### Firebase per flavor

Each flavor is its own Firebase app (its own id). Push stays opt-in:

- Android: `android/app/src/<flavor>/google-services.json`, picked up by the
  google-services plugin once you apply it (see "Push" below).
- iOS: `ios/config/<flavor>/GoogleService-Info.plist`. The Runner build phase
  "Copy Firebase config" copies the built flavor's file into the app and does
  nothing when it is absent ([`ios/config/README.md`](../ios/config/README.md)).

### Adding a fourth flavor

1. Add it to `flavors` in `tool/native_contract.json`.
2. Add a `create("<name>")` block to `productFlavors`, and add the flavor to
   `flavorIdentity` in `tool/setup_project.dart`, which hard-codes `dev`,
   `staging` and `prod`; otherwise `setup_project` never renames it.
3. Add three xcconfig files, three configurations to the project and to each
   target (in Xcode: Project → Info → Configurations, duplicate and rename),
   and a shared scheme named after the flavor.
4. Add `flutter_launcher_icons-<name>.yaml` and run `dart run flutter_launcher_icons`.
   For Firebase, add the `ios/config/<name>/` folder and the
   `android/app/src/<name>/google-services.json` slot.
5. Add the value to the `Flavor` enum and its `envFileName`, plus an
   `.env.<name>` asset.
6. Run `dart run tool/check_native_config.dart`.

### What a flavor selects at runtime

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
| Base application / bundle id | `com.example.flutterbedrock` | `android/app/build.gradle.kts` `defaultConfig.applicationId`; `PRODUCT_BUNDLE_IDENTIFIER` in `ios/Runner.xcodeproj` (`com.example.flutterbedrock$(APP_ID_SUFFIX)`) |
| Per-flavor suffix, name, links | see [Flavors](#flavors) | `productFlavors`, `ios/Flutter/<Config>-<flavor>.xcconfig`, `tool/native_contract.json` |
| Android package/namespace | `com.example.flutterbedrock` | `android/app/build.gradle.kts` `namespace`, and the Kotlin source path under `android/app/src/main/kotlin/` |

`dart run tool/setup_project.dart --name <package> --display-name "<Name>" --android-id <id> --ios-id <id>`
renames all of the above: the base ids (the suffixes follow), the names
`<Name>`, `<Name> Dev` and `<Name> Stg`, and the schemes. Set each flavor's
link host yourself (docs/deep-links.md), then run `flutter build` to confirm.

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
nothing is committed. See [CI/CD](ci-cd.md#android-signing).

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
flutter build appbundle --release --flavor prod

# APK (sideloading/internal testing)
flutter build apk --release --flavor prod
```

Output: `build/app/outputs/bundle/prodRelease/app-prod-release.aab` /
`build/app/outputs/flutter-apk/app-prod-release.apk`. Use `--flavor staging`
or `--flavor dev` for the other installs (`app-staging-release.apk`, and so on).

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
    //  1. Add each flavor's `google-services.json` under
    //     android/app/src/<dev|staging|prod>/ (one Firebase app per id).
    //  2. Add the `com.google.gms:google-services` classpath in the root
    //     build.gradle(.kts) and apply `id("com.google.gms.google-services")`
    //     here (after the Android/Flutter plugins).
}
```

Until you do that, `Firebase.initializeApp()` in
[`lib/bootstrap.dart`](../lib/bootstrap.dart) throws, is caught, and logged —
the app runs fine with zero Firebase config either way (see "Push" below).

## iOS — build & plugins

### Plugins are Swift packages

There is no `ios/Podfile`. On the pinned Flutter (3.44), every plugin this
template uses, Firebase included, ships as a Swift package, and `flutter build
ios` adds them to the Xcode project through Swift Package Manager. A leftover
Podfile made Flutter run `pod install` as well, and the two integrations
conflicted ("The sandbox is not in sync with the Podfile.lock"), so it was
removed.

If you add a plugin that only supports CocoaPods, Flutter generates a Podfile
on the next build. Commit it, and run `pod install` on a Mac.

### Bundle id and display name

Each flavor has its own scheme (`dev`, `staging`, `prod`) and configurations
(`Debug-dev` … `Profile-prod`); see [Flavors](#flavors). The bundle id is
`com.example.flutterbedrock$(APP_ID_SUFFIX)` and `CFBundleDisplayName` is
`$(APP_DISPLAY_NAME)`, both from the flavor's xcconfig (`CFBundleName` stays
`flutter_bedrock`). Signing applies to every configuration through
`ios/Flutter/Signing.xcconfig`; a release uses one provisioning profile, for
the prod bundle id.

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
[CI/CD](ci-cd.md#ios-signing).

### Deployment target

The Xcode project targets **iOS 15.0** in every configuration.
`tool/check_native_config.dart` asserts this on every CI run.

### Build commands

```bash
flutter build ipa --release --flavor prod --export-options-plist=ios/ExportOptions.plist
```

**macOS + Xcode required** — cannot build on Windows/Linux. Output:
`build/ios/ipa/*.ipa` and `build/ios/archive/Runner.xcarchive`. Submit either
by dragging the `.ipa` into **Transporter**, or via Xcode Organizer →
Distribute App, after `open build/ios/archive/Runner.xcarchive`.

### Push (Firebase Cloud Messaging) — opt-in

No `GoogleService-Info.plist` is committed. To enable push on iOS for a
flavor, put its file in `ios/config/<flavor>/` (the "Copy Firebase config"
build phase copies it into the app; see [Flavors](#firebase-per-flavor)), then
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
| `android/app/src/<flavor>/google-services.json` | Absent; git-ignored | Firebase console → project settings → the Android app with that flavor's id |
| `ios/config/<flavor>/GoogleService-Info.plist` | Absent; git-ignored | Firebase console → project settings → the iOS app with that flavor's bundle id |

None of these are required for a debug build or for `flutter run` in any
flavor — the app runs with zero config. They matter once you want a
Play/App-Store-signed release build (keystore) or working push (Firebase
config).

## Checklist before a real release

1. Bump `version:` in `pubspec.yaml` (or pass `--build-name`/`--build-number`).
2. Point `.env.<flavor>` at your real backend(s) — no more
   `http://localhost:8080`.
3. Rename with `tool/setup_project.dart` (ids, names and schemes of every flavor) and set each flavor's link host.
4. Supply the signing material — `android/key.properties` + keystore, and
   `ios/Flutter/Signing.xcconfig` + `ios/ExportOptions.plist`. Verify with
   `dart run tool/check_release_readiness.dart`, which tells you exactly what
   a release build would produce; never ship a debug-signed build.
5. Swap `assets/logo/app-logo.png` (and the ribbon images) for your own and re-run `dart run flutter_launcher_icons` (configs: `flutter_launcher_icons-<flavor>.yaml`).
6. If you need push, add each flavor's Firebase config for both platforms (see [Flavors](#firebase-per-flavor)) and a backend device-registration endpoint.
7. Build: `flutter build appbundle --release --flavor prod` (Android) and `flutter build ipa --release --flavor prod` (iOS, macOS only).
8. Or let CI do it: push a `v*` tag and the release workflow builds, verifies
   the artifact is not debug-signed, and publishes a GitHub Release with the
   changelog section as its notes — see [CI/CD](ci-cd.md).
