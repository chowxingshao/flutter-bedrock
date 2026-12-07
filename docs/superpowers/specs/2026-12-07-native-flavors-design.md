# Native flavors — design

Sub-project 1 of the [production-readiness roadmap](../2026-12-07-production-readiness-roadmap.md). Approved with the owner on 2026-12-07.

## Goal

Testers can install dev, staging and prod side by side, each with its own app id, home-screen name, icon and deep links, on Android and iOS. One input selects the flavor: the native `--flavor`. A plain `flutter run` still works and runs dev.

This reverses the decision in `docs/deployment.md` ("Flavors") that flavor selection is Dart-only.

## Decisions

| Question | Decision |
| --- | --- |
| What selects the flavor | The native flavor (A). `lib/main.dart` reads Flutter's `appFlavor`; `main_dev.dart`, `main_staging.dart` and `main_prod.dart` are deleted. pubspec `default-flavor: dev` keeps a plain `flutter run` working. (Rejected: B, keeping the entry points and checking they match `--flavor`; C, entry point decides and `--flavor` only sets identity.) |
| Ids and names | dev `com.example.flutterbedrock.dev` "Bedrock Dev"; staging `com.example.flutterbedrock.stg` "Bedrock Stg"; prod `com.example.flutterbedrock` "Flutter Bedrock". Prod keeps the bare id. Short names because iOS truncates near 12 characters. |
| Flavor names | `dev`, `staging`, `prod` (the `Flavor` enum, `--flavor`, Android source sets, iOS schemes, `ios/config/` folders). Only ids and display names use `stg`. |
| Icons | Corner ribbon: `assets/logo/app-logo-dev.png` ("DEV") and `app-logo-stg.png` ("STG") committed next to the plain prod logo, generated once by a throwaway script (no new dependency). `flutter_launcher_icons` 0.14 flavor configs generate every icon set. |
| Deep links | Per flavor: dev `bedrockdev://` + `dev.links.example.com`; staging `bedrockstg://` + `stg.links.example.com`; prod `bedrock://` + `links.example.com`. Every link opens exactly one install. |
| Firebase | Slots prepared: Android `android/app/src/<flavor>/google-services.json` (picked up by the google-services plugin); iOS a Run Script phase copies `ios/config/<flavor>/GoogleService-Info.plist` when present and does nothing otherwise. No Firebase files are committed. |
| Catalog | Rides on dev: `--flavor dev -t lib/main_catalog.dart`. It replaces the dev install, as it replaces the app today. |
| Where native values live | Approach A: Android in the `productFlavors` block; iOS in nine small per-configuration xcconfig files that `project.pbxproj`, `Info.plist` and the entitlements reference by variable. (Rejected: B, literal values in nine `project.pbxproj` blocks.) |
| CI | Static checks of every flavor on every push; real builds where they pay off (see section 6). |
| Delivery | Branch `feat/native-flavors`, PR to `main` after the owner's go-ahead. |

Out of scope: a fourth flavor for the catalog; per-flavor iOS signing profiles (release builds prod only); FlutterFire-generated `firebase_options_<flavor>.dart`; per-flavor `.env` handling beyond today's (`Flavor.envFileName` already maps each flavor); building every flavor on iOS.

## 1. Runtime (Dart)

- `lib/core/config/flavor.dart` gains `static Flavor fromAppFlavor(String? name)`. It maps `dev`, `staging` and `prod`. A null or unknown name throws a `StateError` whose message names the expected command (`flutter run --flavor <dev|staging|prod>`). It never falls back to dev: a prod-id build running dev settings would ship mocks and dev endpoints to users.
- `lib/main.dart`: `void main() => bootstrap(Flavor.fromAppFlavor(appFlavor));` (`appFlavor` from `package:flutter/services.dart`). Its doc comment lists the three commands.
- Deleted: `lib/main_dev.dart`, `lib/main_staging.dart`, `lib/main_prod.dart`.
- `lib/main_catalog.dart` is unchanged; it reads no flavor and loads no `.env`.
- `pubspec.yaml` `flutter:` section: `default-flavor: dev`. Verified in the Flutter 3.44.6 tool source (`flutter_command.dart`: `cliFlavor ?? defaultFlavor`, then passed to Dart as `FLUTTER_APP_FLAVOR`), so `flutter run`, `flutter build` and `flutter test integration_test` without `--flavor` select dev.
- Tests and the integration test call `bootstrap`-level code with a `Flavor` directly and do not change.

Commands after this change:

| Purpose | Command |
| --- | --- |
| Run dev | `flutter run` or `flutter run --flavor dev` |
| Run staging | `flutter run --flavor staging` |
| Run prod | `flutter run --flavor prod --release` |
| Catalog | `flutter run --flavor dev -t lib/main_catalog.dart` |
| Integration flows | `flutter test integration_test --flavor dev` |

## 2. Android

`android/app/build.gradle.kts`:

```kotlin
flavorDimensions += "env"
productFlavors {
    create("dev") {
        dimension = "env"
        applicationIdSuffix = ".dev"
        resValue("string", "app_name", "Bedrock Dev")
        manifestPlaceholders["deepLinkScheme"] = "bedrockdev"
        manifestPlaceholders["linkHost"] = "dev.links.example.com"
    }
    create("staging") { /* ".stg", "Bedrock Stg", "bedrockstg", "stg.links.example.com" */ }
    create("prod") { /* no suffix, "Flutter Bedrock", "bedrock", "links.example.com" */ }
}
```

- `AndroidManifest.xml`: `android:label="@string/app_name"`, `<data android:scheme="${deepLinkScheme}" />`, `<data android:scheme="https" android:host="${linkHost}" />`.
- Icons are generated into `android/app/src/{dev,staging,prod}/res/mipmap-*` (and the adaptive-icon resources). The unflavored `android/app/src/main/res/mipmap-*` launcher icons are removed so no flavor silently falls back to them.
- `google-services.json` goes in `android/app/src/<flavor>/`; the existing comment in `build.gradle.kts` about enabling push is updated to say so.
- Signing config and the release build type are unchanged and apply to every flavor.
- `namespace` stays `com.example.flutterbedrock` (the Kotlin package does not follow the suffix).

## 3. iOS

### Build configurations and schemes

- The plain `Debug`, `Release` and `Profile` configurations are replaced by nine: `Debug-dev`, `Debug-staging`, `Debug-prod`, `Release-dev`, `Release-staging`, `Release-prod`, `Profile-dev`, `Profile-staging`, `Profile-prod`. They exist on the project and on both targets (`Runner`, `RunnerTests`), because Xcode needs the same configuration names across targets. No unflavored configuration remains.
- `Runner.xcscheme` is replaced by three shared schemes, `dev.xcscheme`, `staging.xcscheme` and `prod.xcscheme`, each using its flavor's configurations for run, test, profile, analyze and archive. Only `dev` keeps the `RunnerTests` test action.
- There is no Podfile (plugins use Swift Package Manager), so there is no Podfile configuration mapping.

### Per-flavor xcconfig files

Nine files, `ios/Flutter/<Config>-<flavor>.xcconfig`. Each includes the existing base file (`Debug.xcconfig`, `Release.xcconfig` or `Profile.xcconfig`, which already include `Generated.xcconfig` and the optional `Signing.xcconfig`) and sets:

```
#include "Release.xcconfig"
APP_FLAVOR = staging
APP_ID_SUFFIX = .stg
APP_DISPLAY_NAME = Bedrock Stg
APP_ICON = AppIcon-staging
DEEP_LINK_SCHEME = bedrockstg
LINK_HOST = stg.links.example.com
```

Each configuration's `baseConfigurationReference` points at its file.

### Project, Info.plist, entitlements

- `project.pbxproj`, Runner target, every configuration: `PRODUCT_BUNDLE_IDENTIFIER = com.example.flutterbedrock$(APP_ID_SUFFIX)`, `ASSETCATALOG_COMPILER_APPICON_NAME = $(APP_ICON)`. RunnerTests: `com.example.flutterbedrock$(APP_ID_SUFFIX).RunnerTests`.
- `Info.plist`: `CFBundleDisplayName` = `$(APP_DISPLAY_NAME)`; the URL scheme entry = `$(DEEP_LINK_SCHEME)`.
- Universal Links stay opt-in. The documented `Runner.entitlements` uses `applinks:$(LINK_HOST)`; Xcode substitutes build settings in entitlements, so one file serves every flavor.

### Firebase copy phase

A Run Script build phase on Runner, "Copy Firebase config", after Copy Bundle Resources:

```sh
src="${PROJECT_DIR}/config/${APP_FLAVOR}/GoogleService-Info.plist"
if [ -f "$src" ]; then
  cp "$src" "${BUILT_PRODUCTS_DIR}/${PRODUCT_NAME}.app/GoogleService-Info.plist"
else
  echo "note: no GoogleService-Info.plist for ${APP_FLAVOR}; push stays off for this build."
fi
```

`ios/config/dev/`, `ios/config/staging/` and `ios/config/prod/` are committed with a `.gitkeep`, plus `ios/config/README.md` explaining what goes there.

## 4. Icons

- `assets/logo/app-logo.png` (prod, unchanged), `assets/logo/app-logo-dev.png`, `assets/logo/app-logo-stg.png`: the ribbon variants, generated once from the prod logo by a throwaway script outside the repo; only the PNGs are committed.
- `flutter_launcher_icons-dev.yaml`, `flutter_launcher_icons-staging.yaml`, `flutter_launcher_icons-prod.yaml` at the repo root, each carrying today's settings (`android: "ic_launcher"`, `ios: true`, `remove_alpha_ios`, background colours, `min_sdk_android: 24`, adaptive icon) with its own `image_path` and `adaptive_icon_foreground`. The `flutter_launcher_icons:` block leaves `pubspec.yaml`.
- `dart run flutter_launcher_icons` generates every flavor: Android `src/<flavor>/res`, iOS `AppIcon-dev`, `AppIcon-staging`, `AppIcon-prod` in `Assets.xcassets`. The old unflavored `AppIcon.appiconset` is removed.
- If the package's generated iOS set names differ from `AppIcon-<flavor>`, the xcconfig `APP_ICON` values and the contract follow the package's names; the contract stays the single source.

## 5. Tooling

### `tool/native_contract.json`

The top-level `deepLinks` block is replaced by:

```json
"flavors": {
  "dev":     { "idSuffix": ".dev", "displayName": "Bedrock Dev",     "appIcon": "AppIcon-dev",     "deepLinkScheme": "bedrockdev", "linkHost": "dev.links.example.com" },
  "staging": { "idSuffix": ".stg", "displayName": "Bedrock Stg",     "appIcon": "AppIcon-staging", "deepLinkScheme": "bedrockstg", "linkHost": "stg.links.example.com" },
  "prod":    { "idSuffix": "",     "displayName": "Flutter Bedrock", "appIcon": "AppIcon-prod",    "deepLinkScheme": "bedrock",    "linkHost": "links.example.com" }
}
```

### `tool/check_native_config.dart`

Already a pre-commit guard and a CI step. It keeps its existing toolchain checks and its failure format (file, expected, actual), drops the single-value deep-link checks, and adds, for every flavor in the contract:

- **Android:** a `create("<flavor>")` block in `build.gradle.kts` with the contract's `applicationIdSuffix` (absent for an empty suffix), `app_name`, `deepLinkScheme` and `linkHost`; the manifest uses `@string/app_name`, `${deepLinkScheme}` and `${linkHost}` and contains no literal label or link value.
- **iOS:** each of the three configuration lists contains exactly the nine `<Config>-<flavor>` names; each `ios/Flutter/<Config>-<flavor>.xcconfig` exists, includes the right base file and carries the contract's values; `dev.xcscheme`, `staging.xcscheme` and `prod.xcscheme` exist and reference only their flavor's configurations; `project.pbxproj` uses `$(APP_ID_SUFFIX)` and `$(APP_ICON)` and contains the "Copy Firebase config" phase; `Info.plist` uses `$(APP_DISPLAY_NAME)` and `$(DEEP_LINK_SCHEME)`; if `Runner.entitlements` exists and declares `applinks:`, it is `applinks:$(LINK_HOST)`.
- **Icons:** `flutter_launcher_icons-<flavor>.yaml` exists for each flavor.

`test/tool/native_config_test.dart` gains a passing and a failing fixture for each new check.

### `tool/setup_project.dart`

It already renames `com.example.flutterbedrock` everywhere, so the suffixes follow. New: it writes the display names `<Name>`, `<Name> Dev`, `<Name> Stg` and the schemes `<scheme>`, `<scheme>dev`, `<scheme>stg` into the Android flavor block, the nine xcconfig files and `native_contract.json`, so `check_native_config` passes after a rename. The link hosts stay placeholders, and its closing message says to set them per flavor. `test/tool/setup_project_test.dart` covers the new writes.

### Other references

- `tool/find_unused_dart.dart`: the three `main_*` entry points leave its entry-point list.
- `.github/ISSUE_TEMPLATE/bug_report.md`: asks for the flavor (`dev`, `staging`, `prod`) instead of the entry point.

## 6. CI and release

`.github/workflows/ci.yml`:

- **Build Android:** `flutter build apk --debug --flavor dev`; `flutter build apk --release --flavor staging` (new; uploaded as `android-staging-apk`); `flutter build appbundle --release --flavor prod` and `flutter build apk --release --flavor prod` (existing signing logic unchanged); `flutter build apk --debug --flavor dev -t lib/main_catalog.dart`. Artifact paths follow Flutter's flavored output names (for example `app-dev-debug.apk`, `app-prod-release.aab`).
- **Build iOS** (pull requests only, as today): `flutter build ios --release --no-codesign --flavor prod`; native tests with `xcodebuild test -scheme dev -configuration Debug-dev`. Together they compile one Release and one Debug flavor configuration. The signed IPA steps use `--flavor prod`.
- **Golden-rule guards:** `check_native_config` already runs here and now covers every flavor.

`.github/workflows/release.yml`: every build command gains `--flavor prod`, and artifact paths follow the flavored names. iOS signing keeps one profile, for the prod bundle id.

## 7. Docs

- `docs/deployment.md` "Flavors" is rewritten: the command table, the id, name, icon and link table, the icon workflow, the Firebase slots, Universal Links with `$(LINK_HOST)`, and how to add a fourth flavor (contract entry, Gradle block, three xcconfig files and three configurations per target, a scheme, an icon config).
- Commands updated in `README.md`, `docs/ci-cd.md`, `docs/component-catalog.md`, `docs/customization.md`, `docs/starting-a-project.md`, and `docs/deep-links.md` (per-flavor schemes and hosts, testing with `adb shell am start -d bedrockstg://…`).
- `CHANGELOG.md` entry with the Kuala Lumpur date and time.
- The roadmap's status log and a carry-forward entry, at the end.

## 8. Testing and verification

- **Unit:** `Flavor.fromAppFlavor` for `dev`, `staging`, `prod`, null and an unknown name (the error message names the command).
- **Tool:** `native_config_test.dart` and `setup_project_test.dart` as above.
- **Repo checks:** format, `flutter analyze --fatal-infos --fatal-warnings`, `flutter test`, `check_architecture`, `check_native_config`, `check_design_tokens`, `check_material_icons`, `find_unused_dart`. The two Windows `AppEmptyState` goldens fail by design.
- **Android emulator (Pixel_9):** install `dev`, `staging` and `prod` side by side; all three appear with distinct names and ribbon icons (screenshot); `adb shell am start -a android.intent.action.VIEW -d bedrockstg://app/items` opens only staging; the integration flows pass with `--flavor dev`.
- **CI on the PR:** Build Android (all four builds), Build iOS (unsigned prod build and native tests on `dev`), guards, Analyze & test, Generators.
- **Not runnable here, reported as such:** a signed iOS build, and any iOS simulator or device run (no macOS). The iOS configuration is covered by the static checks and the CI iOS job only.

## Amendments made while planning (2026-12-07)

Found while reading the code for the [plan](../plans/2026-12-07-native-flavors.md). They change details, not the decisions above.

1. **iOS icon names are literal per configuration.** `flutter_launcher_icons` 0.14 rewrites `ASSETCATALOG_COMPILER_APPICON_NAME` in every configuration whose base xcconfig name contains `-<flavor>` (`changeIosLauncherIcon`), so a `$(APP_ICON)` variable would be overwritten on every icon run. `project.pbxproj` therefore carries `AppIcon-dev`, `AppIcon-staging` or `AppIcon-prod` per Runner configuration, and the xcconfig files have no `APP_ICON`. `check_native_config` checks each configuration against the contract's `appIcon`.
2. **Project-level configurations come first.** The same tool function never resets its "current configuration" between blocks, so it also rewrites `ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS` in a project-level configuration that follows a Runner one. The new configuration ids are prefixed so project-level blocks sort before RunnerTests and Runner blocks, and `check_native_config` asserts that setting stays `YES`.
3. **RunnerTests keeps `com.example.flutterbedrock.RunnerTests`** and no base xcconfig. A test bundle is never installed next to another flavor, and leaving it alone keeps the known-good test configuration unchanged.
4. **Android adaptive icons get their own foreground images.** The repo has no adaptive icon today; the icon configs generate one, and its mask crops the corners, where the ribbon sits. `app-logo-dev-foreground.png` and `app-logo-stg-foreground.png` carry the ribbon inside the adaptive safe zone; prod keeps `app-logo.png`.
5. **`setup_project` display names are restricted** to letters and digits of any script, spaces, `.` and `-`, because the name is now written unescaped into Gradle `resValue`, the xcconfig files and the contract.
6. **`check_native_config` gains two check options**: `allowed` (every match must be one of a set) and `count` (exact number of matches), and an unmatched optional capture group reads as an empty string (used for prod's absent `applicationIdSuffix`).
7. **Release readiness** looks for Firebase files at the prod flavor's paths: `android/app/src/prod/google-services.json` and `ios/config/prod/GoogleService-Info.plist`.
8. **CI keeps its pull-request/push split**: pull requests build the dev debug APK and the staging release APK; pushes to `main` build the prod release AAB and APK; the catalog builds on both.

## Done when

`flutter analyze`, the tests and every guard pass; the three flavors install side by side on the Android emulator with distinct names, icons and deep links; the integration flows pass with `--flavor dev`; CI passes Build Android and Build iOS on the PR; `check_native_config` enforces every per-flavor value; `docs/deployment.md` describes the new commands.
