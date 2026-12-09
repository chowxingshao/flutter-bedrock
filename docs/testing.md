# Testing

Run flutter analyze and flutter test. Unit tests cover Result/errors/configuration, session behavior and utilities. Integration-with-transport tests exercise generated and hand-written clients against MockDioAdapter. Widget tests cover shared behavior, Items search/empty state and catalog isolation. Tool tests exercise validation, dry run and overwrite protection.

Before release, test CRUD, failed submissions, permission failures, restoration/logout, offline/slow/error responses, platform back navigation, keyboard avoidance, safe areas, text scale 2, RTL, reduced motion and screen reader labels. Flutter accessibility guideline assertions and visual checks complement one another; golden images alone do not prove accessibility.

Native build checks need the real SDK/JDK/Xcode environment. Windows cannot validate iOS compilation/signing. Report skipped/unavailable checks explicitly. Never enable production mocks to make a release smoke test pass.

## Native smoke tests

With an Android device or iOS simulator connected, run:

```sh
flutter test integration_test/bedrock_test.dart --flavor dev -d <device-id>
```

The native tests cover Items creation, invalid submission, editing and deletion; dark mode and locale changes; and viewer/admin permission flows through the optional demo authentication. They preserve stored appearance preferences after the run. Use a disposable development installation because the test starts the demo application.

CI runs the same nine flows on every pull request and push to `main`, on an Android API 35 emulator with a Pixel 6 screen (the `integration` job, [CI/CD](ci-cd.md#integration--android-emulator)). Locally, clear a previous install first (`adb shell pm clear com.example.flutterbedrock.dev`): a leftover newer database fails the offline flow. Keep the emulator's screen on during the run.

## Debug drawer

Drawer behavior is covered by widget tests under `test/debug/` and by a "debug drawer" emulator flow (the ninth); the gate, offline-banner and remote-config flows drive the drawer's Actions tab. Exclusion from prod is checked on built binaries by `dart run tool/check_debug_exclusion.dart <file> --expect absent|present` (CI: [CI/CD](ci-cd.md#android), details: [debug drawer](debug-drawer.md#production-exclusion)).

## Goldens

Golden tests compare rendered pixels with committed PNGs. They run on **Linux only**, because wrapped text renders differently on Windows (the shared `AppEmptyState` images differ by about 1 %, with Flutter 3.41.6 and 3.44.6 alike). Elsewhere every golden test is reported as skipped with the reason "Goldens are compared on Linux CI only". Linux CI (the Flutter version in `.flutter-version`) is the reference.

- Golden tests live in files named `*_golden_test.dart`, carry `@Tags(['golden'])` and wrap their tests in `group(..., skip: goldenSkipReason)` (`test/goldens/golden_harness.dart`). `test/tool/golden_gate_test.dart` fails if one does not.
- They use flutter_test's FlutterTest font at DPR 1; `test/goldens/flutter_test_config.dart` allows 0.5 % of pixels to differ. Do not raise the tolerance to make a failure pass.
- `test/goldens/shared_widgets_golden_test.dart`: a few shared widgets, light and dark.
- `test/goldens/screens/screens_golden_test.dart`: whole screens through the real app, router and mock backend (`pumpScreenGolden`), on a 390 × 844 phone. Eight screens or states (login, Items list, empty and error, new item form, the form with validation errors, item detail, settings), each in `light`, `dark`, `text2x` (text scale 2, light), `ms` and `zh` (light): 40 images in `test/goldens/screens/goldens/`. The FlutterTest font draws every glyph as a box, so the locale variants catch length and overflow, not translations.
- `test/goldens/screens/screen_cases_test.dart` pumps the same 40 cases without comparing images, so overflow and errors are caught on every OS.

To add a screen, add a `ScreenCase` to `test/goldens/screens/screen_cases.dart`, then regenerate.

**Regenerating.** After an intended visual change, regenerate on Linux: add the `update-goldens` label to the pull request (or run the "Update goldens" workflow from the Actions tab). Download its `updated-goldens` artifact, unpack it into `test/goldens/`, and review the changes with `git status` and `git diff` (the artifact contains every golden, unchanged ones too). Then commit the changed images. To run the workflow again on the same pull request, remove the label and add it again. On Linux you can also run `flutter test --no-pub --update-goldens --tags golden`. On a CI mismatch, the `golden-failures` artifact holds the diff images; for a single platform-only difference you may commit its `*_testImage.png` as the new golden. Golden images alone do not prove accessibility.

## Story tests

Every state of every catalog story is tested ([component catalog](component-catalog.md)).

- `test/catalog/story_smoke_test.dart` pumps each state on a 390 x 844 phone in light, dark and light at text scale 2, on every OS, and fails on any exception such as an overflow.
- A state with `golden: true` also gets a Linux golden, light and dark, from `test/goldens/stories/story_states_golden_test.dart`. Five states opt in. The images live in `test/goldens/stories/goldens/` and are named `<widget>_<state>_<mode>.png`, for example `app_icon_button_disabled_dark.png`. They are regenerated with the `update-goldens` label like the other goldens.
- A state marked `golden: true` must settle (no endless animation such as a spinner or skeleton shimmer) and must not need Riverpod providers, because story goldens are pumped with `pumpGolden`, not the smoke test's frame.
- `test/catalog/story_registry_test.dart` fails when a PNG there matches no `golden: true` state, so delete the old image after you rename a state or turn `golden` off.

## TLS tests

TLS tests use the self-signed fixtures in `test/fixtures/tls` and `TlsTestServer` (`test/support/tls_fixtures.dart`), a real HTTPS server on 127.0.0.1; they run on every OS.

## Database tests

Host tests use an in-memory database (`NativeDatabase.memory()`). Windows uses the built-in `winsqlite3.dll`; Linux needs `libsqlite3.so`, which CI installs when missing. Migration tests live in `test/drift/` and are generated by `dart run drift_dev make-migrations`.

## Coverage

CI fails when line coverage of handwritten code (generated `*.g.dart`, `*.freezed.dart` and `lib/l10n/generated/` excluded) drops below 75 %. Locally:

    flutter test --no-pub --coverage
    dart run tool/check_coverage.dart --min 75
