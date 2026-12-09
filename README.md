# Flutter Bedrock

A neutral Android/iOS starter: feature-first layers, Riverpod, GetIt, Dio, typed errors, localization, configurable Material styling, a native component catalog, and a working Items example. No server, credentials or Firebase project is needed for development.

## Quick start

Use Flutter **3.44.6** (the repository pin), with Android Studio/Android SDK or Xcode on macOS for iOS.

```sh
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter gen-l10n
flutter run
# or: flutter run --flavor staging | flutter run --flavor prod --release
```

The app opens Items. Create, search, edit, archive, and delete sample records. Development uses an in-process mock transport; restarting restores fixtures.

```sh
flutter run --flavor dev -t lib/main_catalog.dart
```

The catalog runs on a device/emulator. Try light/dark/system, English/Malay/Chinese, global radius/borders/density, large text, RTL, and reduced motion. The Motion page demonstrates the ready-to-use animation engines.

## Start your application

Follow [Starting a project](docs/starting-a-project.md) for GitHub template creation, renaming, icons, branding, languages, backend connection, removing examples, signing and future updates.

| Concern | Included |
| --- | --- |
| Architecture | Feature-first domain/data/presentation; Riverpod state, GetIt services |
| Networking | One configured Dio, BaseApi/Result, typed errors, redacted logging |
| Example | Items list/detail/create/edit/delete, search, status filters, pagination |
| Appearance | Semantic tokens, system fonts, paired light/dark themes, system preference |
| Components | Reusable wrappers for Flutter controls; native interactive catalog |
| Localization | gen-l10n: English, Malay, Chinese; intl formatting |
| API generation | Local OpenAPI spec, pinned/checksummed Dio generator, committed client |
| Development | Safe app rename, wired feature/component generators, architecture and design-token checks |
| Optional | Demo auth/permissions, push, biometrics, Drift and media integrations |
| Security | Opt-in privacy screen (app switcher) and certificate pinning, both off by default; see [security](docs/security.md) |
| Debug tools | Dev/staging-only in-app debug drawer (environment, logs, session, services, mock controls, API mode), compiled out of prod and checked in CI; see [debug drawer](docs/debug-drawer.md) |
| Delivery | Android/iOS diagnostics, GitHub CI and opt-in signing/release configuration |

## Everyday commands

```sh
flutter analyze
flutter test
dart run tool/check_architecture.dart
dart run tool/check_native_config.dart
dart run tool/check_material_icons.dart
dart run tool/check_design_tokens.dart
dart run tool/verify_generators.dart
dart run tool/generate.dart feature notes note
dart run tool/generate.dart component status_indicator
```

API generation is optional when using committed output; it requires Java. See [API codegen](docs/openapi-generation.md).

Production disables mocks and requires your HTTPS API URL. Bundled `.env` files are public application configuration, never secrets. Optional services are disabled until explicitly enabled and configured. No web/desktop target or Docker application service is included.

[Documentation](docs/README.md) · [React Bedrock parity](docs/react-bedrock-parity.md) · [Component inventory](docs/component-inventory.md)
