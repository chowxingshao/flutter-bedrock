# Testing

Run flutter analyze and flutter test. Unit tests cover Result/errors/configuration, session behavior and utilities. Integration-with-transport tests exercise generated and hand-written clients against MockDioAdapter. Widget tests cover shared behavior, Items search/empty state and catalog isolation. Tool tests exercise validation, dry run and overwrite protection.

Before release, test CRUD, failed submissions, permission failures, restoration/logout, offline/slow/error responses, platform back navigation, keyboard avoidance, safe areas, text scale 2, RTL, reduced motion and screen reader labels. Flutter accessibility guideline assertions and visual checks complement one another; golden images alone do not prove accessibility.

Native build checks need the real SDK/JDK/Xcode environment. Windows cannot validate iOS compilation/signing. Report skipped/unavailable checks explicitly. Never enable production mocks to make a release smoke test pass.

## Native smoke tests

With an Android device or iOS simulator connected, run:

```sh
flutter test integration_test/bedrock_test.dart -d <device-id>
```

The native tests cover Items creation, invalid submission, editing and deletion; dark mode and locale changes; and viewer/admin permission flows through the optional demo authentication. They preserve stored appearance preferences after the run. Use a disposable development installation because the test starts the demo application.

## Goldens

`test/goldens/` holds pixel goldens for a few shared widgets in light and dark. They use flutter_test's FlutterTest font, a fixed size and DPR 1, and `test/goldens/flutter_test_config.dart` allows 0.5 % of pixels to differ, so the same images pass on Windows, macOS and Linux. After an intended visual change, regenerate them on any OS:

    flutter test --no-pub --update-goldens test/goldens

On a CI mismatch, the job uploads a `golden-failures` artifact with the diff images. Do not raise the tolerance to make a failure pass. Golden images alone do not prove accessibility.

## Coverage

CI fails when line coverage of handwritten code (generated `*.g.dart`, `*.freezed.dart` and `lib/l10n/generated/` excluded) drops below 75 %. Locally:

    flutter test --no-pub --coverage
    dart run tool/check_coverage.dart --min 75
