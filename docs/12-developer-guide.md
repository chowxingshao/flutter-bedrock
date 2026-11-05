# 12 · Developer Guide

Practical setup, workflows, and conventions for working in this repo.

## Prerequisites

- Flutter **3.44.6** (stable), Dart **3.12.2** — match these; the dependency
  pins below assume this SDK. The Flutter version lives in
  [`.flutter-version`](../.flutter-version) (read by CI and `tool/doctor.dart`);
  run `dart run tool/doctor.dart` to check your machine against it.
- **JDK 17** on `PATH` for Android builds (AGP 8.11 requires JDK 17+).
- A device/emulator (Android, iOS, or Windows desktop for quick checks).

## First-time setup

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter gen-l10n
cp .env.example .env.local   # optional: local secrets/overrides (git-ignored)
```

This template ships no backend. Set `API_BASE_URL` in `.env.dev` (and
staging/prod) to point at your own API once you have one — it defaults to
the placeholder `http://localhost:8080`.

## Running the app (flavors)

```bash
flutter run -t lib/main_dev.dart            # development
flutter run -t lib/main_staging.dart        # staging
flutter run -t lib/main_prod.dart --release # production
```

A plain `flutter run` uses `lib/main.dart`, which defaults to the **dev** flavor.
Each entry point calls `bootstrap(Flavor.x)`, which loads the matching `.env`.

### VS Code launch configs (optional)

Add a `.vscode/launch.json`:

```jsonc
{
  "configurations": [
    { "name": "dev",     "request": "launch", "type": "dart", "program": "lib/main_dev.dart" },
    { "name": "staging", "request": "launch", "type": "dart", "program": "lib/main_staging.dart" },
    { "name": "prod",    "request": "launch", "type": "dart", "program": "lib/main_prod.dart", "flutterMode": "release" }
  ]
}
```

## Code generation

Used by Freezed, json_serializable, riverpod_generator, and drift_dev. Generated
files (`*.g.dart`, `*.freezed.dart`) sit next to their sources.

```bash
dart run build_runner watch -d     # during development (recommended)
dart run build_runner build --delete-conflicting-outputs   # one-off
```

Run it after editing any `@freezed`, `@JsonSerializable`, `@riverpod`, or Drift
table. Localization is separate: `flutter gen-l10n` (also runs automatically on
build because `flutter: generate: true`).

## Testing

```bash
flutter analyze      # must be clean (very_good_analysis)
flutter test         # unit + widget suites
```

Test layout mirrors `lib/` under `test/`. We use `mocktail` for mocks and
`ProviderScope(overrides: [...])` to inject fakes. Current coverage: `Result`,
the error mapper, `BaseApi`, `SessionManager`, `LocaleController`, the shell's
`AppBottomNavigationBar`/branch container, `AppButton`, `AppPressable`,
`AppReveal`, `AppAnimatedNumber`, `AppContentTransition`, `AppSearchBar`,
`AppFilterChipsBar`, `LoadingOverlay`, the skeleton primitives, and l10n.

## Dev tools

Standalone `dart:io` scripts (no `analyzer` dep — keeps the pinned versions
safe) wired into CI/pre-commit. Report-only unless noted; exit 1 on a
violation.

```bash
dart run tool/check_material_icons.dart   # bans raw Icon/HugeIcon(s).* outside AppIcon — see docs/10
dart run tool/find_unused_dart.dart       # reports .dart files unreachable from the app's entry points
dart run tool/find_unused_dart.dart --strict  # same, but exits 1 if any are found (CI)
dart run tool/doctor.dart                 # is THIS machine set up? SDKs, JDK, codegen/l10n output
dart run tool/check_native_config.dart    # does the repo match tool/native_contract.json? (exits 1 on drift)
dart run tool/check_release_readiness.dart          # what a release build would actually produce
dart run tool/check_release_readiness.dart --strict  # exits 1 when not publishable (release workflow)
dart run tool/extract_changelog.dart v1.2.3  # CHANGELOG section -> GitHub Release notes
```

`doctor.dart` checks your **machine**; `check_native_config.dart` checks the
**repo**. The latter reads [`tool/native_contract.json`](../tool/native_contract.json),
the single source of truth for the Gradle/AGP/Kotlin/JDK/iOS matrix — on a
deliberate upgrade, edit that file and the native file it points at in the
same commit. Xcode and CocoaPods checks report `SKIP` off macOS rather than
failing. Full reference: [15 · CI/CD](15-ci-cd.md).

`find_unused_dart.dart` walks `import`/`export`/`part` edges outward from
`lib/main*.dart` + `lib/bootstrap.dart`; a `lib/` file never reached this way
is a *candidate*, not an automatic deletion — always grep `lib/` **and**
`test/` for the symbol before removing it, since a file can be a deliberately
unfinished feature (data/domain built ahead of its screen) rather than dead
code. Its allow-list (`_allowList`/`_allowDirPrefixes` in the script) is
where such intentional exceptions go — currently just the copy-to-scaffold
`lib/features/_template/`.

## Coding conventions

- **Lints:** `very_good_analysis` (see [`analysis_options.yaml`](../analysis_options.yaml)).
  A few noisy rules are disabled with documented reasons. Run `dart fix --apply`
  to auto-resolve most style lints; `dart format lib test tool` before
  committing (scope it rather than formatting `.`, which walks `build/`).
- **Quotes:** single quotes (`prefer_single_quotes`).
- **Imports:** `package:flutter_bedrock/…` (absolute), ordered alphabetically.
- **No thrown errors across layers** — return `Result<T>`.
- **No `getIt` in widgets/controllers** — use Riverpod providers.
- **Strings** are localized (add to the `.arb` files, never hard-code UI text).
- **Spacing/colors/radii** come from `shared/theme` tokens, not magic numbers.

## Localization

1. Add the key + English value to [`lib/l10n/app_en.arb`](../lib/l10n/app_en.arb)
   (the template), then the translations to `app_ms.arb` and `app_zh.arb`.
2. Run `flutter gen-l10n`.
3. Use it: `context.l10n.myNewKey` (via the `context_x` extension).

**Add a language:** drop a new `app_<code>.arb`, append the `Locale` to
`supportedLocales` in
[`locale_controller.dart`](../lib/core/localization/locale_controller.dart),
and regenerate. Config is in [`l10n.yaml`](../l10n.yaml).

## Dependency version constraints

Flutter 3.44.6 pins `meta 1.18.0`, which caps `analyzer` at 9.x. Several codegen
packages are therefore held one minor behind their latest so `pub get` resolves:

- `flutter_riverpod 3.2.1`, `riverpod_annotation 4.0.2`, `riverpod_generator 4.0.3`
- `drift 2.31.0`, `drift_dev 2.31.0`, `drift_flutter ^0.2.8`
- `json_annotation ^4.11.0`, `very_good_analysis 10.2.0`
- `custom_lint` / `riverpod_lint` are **omitted** (need analyzer 12 / freezed 2.x).

When the Flutter SDK advances `meta` past 1.17, bump these together and re-add
the lint plugins.

`share_plus` and `path_provider` are also pinned to exact versions (no `^`)
in [`pubspec.yaml`](../pubspec.yaml), alongside the `drift`/`drift_dev` pair
above — don't bump any of these individually without checking that
`pub get` still resolves cleanly.

### `file_picker` and `share_plus`

The shared `AppMediaPicker` (`lib/shared/widgets/forms/app_media_picker.dart`)
uses `image_picker` for images + video, and (when its `allowFiles` flag is set)
`file_picker` for documents. `file_picker` and `share_plus` (pulled in by
`talker_flutter`) have historically conflicted on Windows: older `file_picker`
releases bundled a Windows implementation targeting `win32 ^5.9` (compiled
even for the Android build) while `share_plus` requires `win32 ^6`, so the two
could not resolve together. The versions currently pinned in this template's
`pubspec.yaml` do resolve; if you bump either, **verify `pub get` still
resolves** (and that `file_picker`'s Windows code still compiles alongside
`share_plus`) before relying on it. If it regresses, the fallback options are
a `file_picker` release built against `win32 ^6`, bumping
`talker_flutter`/`share_plus`, or dropping `talker`'s `share_plus` usage.

## Troubleshooting

| Symptom                                              | Fix                                                                 |
| ---------------------------------------------------- | ------------------------------------------------------------------- |
| Missing `*.g.dart` / `*.freezed.dart` errors         | Run `dart run build_runner build --delete-conflicting-outputs`.     |
| `AppLocalizations` not found                         | Run `flutter gen-l10n`.                                             |
| `pub get` version-solving failure                    | Don't bump a single codegen dep alone — see constraints above.      |
| Red error screen at runtime                          | Check the Talker log viewer (bug icon on Home) — the global handler logs it. |
| Stale generated code after a rename                  | `dart run build_runner clean` then rebuild.                         |
| Push (FCM) silently does nothing                    | Expected with no Firebase config — `bootstrap.dart` swallows the init error so the app still runs. Add your own `google-services.json`/`GoogleService-Info.plist` to enable it. |

## Useful references

- Architecture: [02-architecture.md](02-architecture.md)
- Adding a feature: [07-features.md](07-features.md) + [`_template/README`](../lib/features/_template/README.md)
- The repo-root [`README.md`](../README.md) and the agent guide [`CLAUDE.md`](../CLAUDE.md).
