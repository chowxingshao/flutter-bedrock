# Flutter Bedrock validation — 2026-11-06

## Verified

- Full unit/widget suite: 118 tests passed after final source changes.
- Flutter analysis: no issues found. Formatting: 259 files, no changes required.
- Architecture, icon policy and all 11 native configuration values passed.
- OpenAPI drift check: generated output is current. Root code generation succeeded.
- Disposable downstream rehearsal: renamed package/native IDs, generated Notes, removed Items/auth/catalog/generated API examples, regenerated localization, then passed analysis and 89 tests. An additional actual app startup test passed after removal.
- Android debug APK packaging/installation succeeded. Native CRUD, invalid submission, edit/delete, dark mode and locale flow passed on a physical phone.
- Native auth testing exposed duplicate Hero tags in retained tabs. The shared scroll control was fixed; its route-transition regression failed before the fix and passed afterward.
- Final physical Android test run passed both native cases: CRUD/appearance/locale and viewer/admin authentication/navigation. The integration runner also passed its teardown check.
- Both main and catalog Android bundles compiled after final changes.
- Repository metadata confirmed `is_template=true`; origin points to `https://github.com/chowxingshao/flutter-bedrock.git`.

## Remaining platform verification

Both native cases are committed in `integration_test/bedrock_test.dart`. The phone was reconnected and the complete final suite passed.

iOS compilation, device behavior and signing remain unverified on Windows. CI retains a macOS iOS build job. CI has not run for this unpushed branch.

## Toolchain constraints

Local Flutter 3.41.6/Dart 3.11.4 differs from repository pins Flutter 3.44.6/Dart 3.12.2. Pins were preserved. Local Java is 21; the native contract expects 17.

The Windows Flutter batch launcher stalled during native builds. Validation invoked the installed Flutter tool snapshot directly, assembled Android bundles, then packaged with Gradle excluding the completed Flutter compile task. No global SDK files changed. Repeat normal commands with the pinned toolchain in CI before release.

## Deliberate adaptations

The native catalog replaces browser Storybook. Dio mocks replace browser service workers. No web app, nginx service or application Docker image is included. The optional generated client shares configured Dio; Items uses the existing hand-written BaseApi adapter, and both paths have transport tests. The component inventory identifies family coverage without claiming an individual story for every specialized widget.

All work remains on `codex/flutter-bedrock`; no push, merge or release was performed.
