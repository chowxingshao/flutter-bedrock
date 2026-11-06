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

The initial refactor was subsequently pushed to main at the user’s explicit request. The shared-control follow-up below remains local on `codex/flutter-bedrock` pending a new push request.

## Shared-control correction — 2026-11-06

User clarified that shared/widgets must be reusable wrappers for Flutter controls, and application/catalog screens must consume them. Product-specific compositions were removed with explicit confirmation. Motor, flutter_animate and general motion/layout/loading/error helpers remain available. React Bedrock UI component and Item form source were inspected again before this correction.

- Full unit/widget suite: **126 passed**, including dropdown selection, disabled controls, table pagination, navigation, shared-field accessibility, ten narrow-phone catalog families and reduced motion.
- Strict analysis: **no issues**. Architecture boundaries, all 11 native settings, icon policy and formatting passed.
- Both physical Android native test cases passed using the shared forms: CRUD/appearance/locale and viewer/admin authentication/navigation.
- Independent review identified calendar value synchronization and two switch label issues. Both were fixed; the calendar regression failed before the fix and passed afterward.
- Corrected native catalog compiled, packaged, installed and launched; the root controls and Inputs page were visually inspected on the phone. The catalog now displays the real styled shared fields rather than plain Material substitutes.
- Main app bundle was compiled again after the catalog check. Platform and pinned-toolchain limitations documented above still apply; no iOS execution or remote CI result is claimed for this follow-up.

The [inventory](../component-inventory.md) records exact shared controls and removed compositions. This is not a promise to wrap every Flutter layout/rendering primitive.
