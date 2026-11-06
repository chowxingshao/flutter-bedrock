# Developer guide

Use the Flutter version in .flutter-version. Native versions live in tool/native_contract.json. Keep those pins coherent with CI; do not independently upgrade one code generator when analyzer constraints are shared.

```sh
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter gen-l10n
flutter analyze
flutter test
dart run tool/check_architecture.dart
dart run tool/check_native_config.dart
dart run tool/check_material_icons.dart
```

The OpenAPI package is generated separately with dart run tool/api_codegen.dart; add --check to verify drift without editing files. That optional command needs Java and verifies a pinned generator checksum. Ordinary consumers can use committed generated output.

Use dart run tool/generate.dart feature notes note for feature scaffolding, or component status_indicator for a shared composition. Register routes/navigation and localized labels, replace the sample repository, format the new files and run their tests. Generators reject reserved/unsafe names and refuse overwrites.

See [starting a project](starting-a-project.md), [customization](customization.md), [API generation](openapi-generation.md), [testing](testing.md) and [native CI/release](ci-cd.md). Windows cannot replace macOS for iOS validation.
