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
