# Starting a project

## 1. Create your repository

On GitHub, choose **Use this template → Create a new repository** from [Flutter Bedrock](https://github.com/chowxingshao/flutter-bedrock). Template creation starts independent history.

If you want to merge future template updates, instead clone with an upstream remote:

```sh
git clone -o upstream https://github.com/chowxingshao/flutter-bedrock.git my-app
cd my-app
git remote set-url --push upstream DISABLE
git remote add origin <your-new-empty-repository-url>
```

GitHub template repositories do not share history with the template; future changes must be reviewed and ported manually. History-preserving clones can merge upstream, but expect conflicts in files you customize. Never overwrite product changes blindly.

## 2. Verify the untouched baseline

Install the Flutter version in `.flutter-version`. Android needs its SDK, accepted licenses, a compatible JDK and an emulator/device. iOS needs macOS/Xcode and a simulator or device (plugins come in as Swift packages, so CocoaPods is not needed). See [native delivery](ci-cd.md).

```sh
flutter doctor -v
flutter pub get
dart fix --apply --code=directives_ordering
dart run build_runner build --delete-conflicting-outputs
flutter gen-l10n
flutter analyze
flutter test
flutter run
```

No backend or Firebase setup is required. Commit your starting point before customization.

## 3. Name the application

Preview the changes first (one line works in PowerShell and macOS shells):

```sh
dart run tool/setup_project.dart --name my_app --display-name "My App" --android-id com.yourcompany.myapp --ios-id com.yourcompany.myapp
```

Review the listed files, then repeat with `--apply`. The tool changes package imports, Android namespace/application/activity package, iOS bundle identifiers, and translated app titles. It refuses invalid identifiers, links, and conflicting native paths. Update app-specific preference namespaces and any backend registrations deliberately; changing package/bundle IDs does not migrate existing installed app data.

```sh
flutter pub get
dart fix --apply --code=directives_ordering
dart run build_runner build --delete-conflicting-outputs
flutter gen-l10n
flutter analyze
flutter test
```

Replace `assets/logo/app-logo.png` and the ribbon images, then run `dart run flutter_launcher_icons` (it regenerates every flavor). Review native permission descriptions, launch assets, signing/team settings, and README. Rename in its own commit if keeping upstream history.

## 4. Brand it once

Edit the project's `BrandConfig` at app composition (or introduce a project constant) and pass it to both `AppTheme.forBrightness` calls. Defaults use system fonts; bundled fonts are opt-in. Customize primary color, radius, border width and density, then review the catalog in light/dark and large text. See [customization](customization.md).

Settings demonstrates ThemeMode and locale persistence. Delete those controls if your product fixes appearance or locale; providers are not a requirement for every app.

## 5. Languages

Keep/remove/add ARB locales under `lib/l10n`, update `supportedLocales` in the locale controller and language options, then regenerate. Replace stale test expectations when removing a language. Format dates/numbers/currency with the current locale rather than hard-coded separators. See [localization](localization.md).

## 6. Connect your backend

Set `API_MODE=remote` and `API_BASE_URL=https://your-api.example` in the appropriate flavor file. `localhost` on a physical phone is that phone, not your laptop. Use a reachable development hostname/address and platform-appropriate transport policy.

Keep the existing Dio/error/logging boundary. Adjust your repository mappings and error envelope at the data boundary. Optional generated clients share that Dio; follow [API codegen](openapi-generation.md). Replace demo handlers/contracts with your own. Production rejects mock mode and an empty/insecure URL.

To enable real auth, implement AuthRepository, replace the demo provider/restoration path, and remove the explicit remote-auth setup guard in Env only after testing the real strategy. Do not reuse demo identities or store account passwords for biometric access. See [auth](authentication.md).

## 7. Build your first feature

```sh
dart run tool/generate.dart feature notes note
```

The generator creates the domain/repository/sample-data/controller/screen/test files, wires the route and adds the localized strings to every ARB file (then runs `flutter gen-l10n` and formats the new code). Follow its printed next steps: translate the Malay and Chinese strings, link to the screen, optionally add a navigation tab, and replace the sample repository with a real one. Generators never overwrite existing files. See [generators](generators.md).

## 8. Remove examples and optional capabilities

Generate your first feature before removing Items. Remove `lib/features/items`, `test/features/items`, its route/shell entry, Items demo handlers/fixtures and corresponding OpenAPI paths/models. Regenerate the client after changing the contract. Replace Items as the shell destination with your screen and localize its label; remove now-unused ARB keys from all locales. Tests that exercise generated Items operations need your generated operation equivalents.

Remove `lib/catalog`, `lib/main_catalog.dart`, catalog tests and `catalog*` ARB keys if you do not want to keep a developer catalog. Remove the optional splash screen if unused. Do not remove infrastructure tests simply because they use Items-like sample names.

For auth removal, delete the auth example/provider/tests and demo auth handlers, remove the login route and Settings actions, and remove bootstrap's demo-auth restoration branch. Keep or replace SessionManager/AuthInterceptor only if your app needs sessions. Keep auth capability false while removing references.

Each optional native integration has a dependency/permission/configuration checklist in [optional capabilities](optional-capabilities.md). Runtime flags prevent initialization; they do not remove plugin binaries. Remove plugins, native permissions, resources, registrations and unused tests together when slimming an app.

Regenerate, analyze, test, run architecture/native checks, and build after removals. Leave a working default route. Remove `docs/superpowers` from your new product; it describes the template's construction history.

## 9. Prepare native delivery

Replace example IDs and launcher assets. Configure Android signing and iOS bundle/team/provisioning via documented local/CI secret inputs. Keep keys/passwords out of git. Review permission messages, logging and remote URL. Verify on actual supported devices, including large text and offline/error states.

```sh
dart run tool/doctor.dart
dart run tool/check_release_readiness.dart
flutter build apk --debug --flavor dev
```

On macOS also compile/run iOS. Unsigned simulator checks do not validate distribution signing. Read the release guide before creating a release tag.

## 10. Template updates

With shared history, fetch upstream and review changes on a branch; resolve conflicts and run your full checks. With GitHub template history, read release notes and port selected changes. Keep template-only construction plans out of product merges. Neither method eliminates migration work.
