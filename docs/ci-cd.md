# CI/CD

How this template builds, verifies, and releases itself — and how to adopt
that pipeline in a project copied from it.

**The rule that shapes everything here:** the whole pipeline is green on a
fresh clone with **zero repository secrets configured**. Secrets only ever
*add* capability (a signed artifact, a store upload); their absence never
fails a job. That is what makes CI work on forks, and on day one of a new
project, before anyone has generated a keystore.

## Pipeline map

```
pull_request ─┬─ verify      codegen drift · format · analyze · test · coverage floor
              ├─ guards      icons · dead files · native contract · doctor · design tokens
              ├─ generators  generate a feature + component, then analyze & test them
              ├─ changelog   CHANGELOG.md must be touched
              ├─ commits     every commit is a Conventional Commit
              ├─ integration nine flows on an Android API 35 emulator
              ├─ android     dev debug APK + staging release APK
              ├─ ios         unsigned build + simulator tests (PR only)

push to main ─── the same minus ios, changelog and commits; android builds a release AAB + APK

tag v*       ─┬─ prepare     version from tag · release notes · STRICT readiness
              ├─ android     signed AAB + APK · debug-signature check
              ├─ ios         signed IPA
              ├─ publish     GitHub Release with artifacts attached
              └─ store       Play / TestFlight — inert unless opted in

label update-goldens / manual ── update-goldens: regenerate goldens on Linux, upload them
```

## The toolchain contract

Two files, and everything else reads them:

| File | Holds | Read by |
| --- | --- | --- |
| [`.flutter-version`](../.flutter-version) | The Flutter SDK version, alone on one line | CI (`setup-flutter/action.yml`), `tool/doctor.dart`, the docs |
| [`tool/native_contract.json`](../tool/native_contract.json) | Gradle, AGP, Kotlin, JDK, minSdk, Java target, desugar, iOS deployment target, Swift, per-flavor ids, names, icons and deep links | `tool/check_native_config.dart` |

The `.flutter-version` pin is enforced, not advisory: `setup-flutter/action.yml`
reads the file itself and passes the value to `subosito/flutter-action` via
its `flutter-version` input. (An earlier version used
`flutter-version-file`, but that input only parses a `pubspec.yaml`/YAML
`flutter:` key — pointed at a bare version-only file it silently falls back
to latest stable, so the pin was never actually taking effect.)

`check_native_config.dart` asserts every value in the contract against the
file that actually declares it — `gradle-wrapper.properties`,
`settings.gradle.kts`, `app/build.gradle.kts`, `project.pbxproj`. A mismatch fails with the file, the line, the expected
value, the actual value, and the fix.

**On a deliberate upgrade, edit the contract and the native file in the same
commit.** That is the whole workflow — the guard exists so the AGP / Kotlin /
Gradle / JDK matrix can never drift one value at a time.

## Jobs

### `verify` — analyze & test

Generated output is **committed** in this repo, which makes regenerate-then-
diff the strongest correctness gate available: CI runs `build_runner` and
`gen-l10n`, then `git diff --exit-code`. A non-empty diff means the checked-in
`*.g.dart` / `*.freezed.dart` / `lib/l10n/generated/` files no longer match
their sources.

Order matters — codegen, then l10n, then analyze, because the analyzer reads
the output of both. After that: `dart format --set-exit-if-changed lib test
tool` (scoped — formatting `.` walks `build/` and crashes on its deep
paths once a Gradle build has run),
`flutter analyze --fatal-infos --fatal-warnings`, `flutter test --coverage`,
then `dart run tool/check_coverage.dart --min 75`, which writes handwritten-code coverage to the job summary and fails below 75 %. A golden mismatch uploads a `golden-failures` artifact.

### `guards` — the golden rules

`CLAUDE.md` says these "fail the build". From here they actually do:

| Check | Script |
| --- | --- |
| Icons go through `AppIcon` | `tool/check_material_icons.dart` |
| No unreachable `.dart` files | `tool/find_unused_dart.dart` (report-only — see below) |
| Native toolchain matches the contract | `tool/check_native_config.dart` |
| Environment is sane | `tool/doctor.dart` |
| Design tokens | `tool/check_design_tokens.dart` ([UI conventions](ui-conventions.md#design-tokens-enforced)) |
| What a release build would produce | `tool/check_release_readiness.dart` (report-only here) |

`find_unused_dart` runs **without** `--strict`. This template ships a
shared-widget catalog (`lib/shared/widgets`, `lib/shared/utils`) that the demo
app deliberately does not import — around 45 files are unreachable on a clean
checkout, so `--strict` would fail on day one and train everyone to ignore the
job. Once your app actually uses the catalog, add `--strict` to that step.

### `generators` — generated code passes every check

Runs `dart run tool/verify_generators.dart`: copies the checkout, generates a feature and a component, then runs format, analyze, the architecture and design-token checks and the full test suite on the copy. See [Generators](generators.md).

### `changelog`

Fails a PR whose diff does not touch `CHANGELOG.md`. Hard-fail on purpose: the
changelog is the first golden rule, and a rule that only sometimes applies
stops being one.

### `commits` — Conventional Commits

Pull requests only. `dart run tool/check_commits.dart <base> <head>` checks every non-merge commit with the same rules as the `commit-msg` hook, plus one: `fixup!`, `squash!` and `amend!` commits fail, because the merge commit carries them onto `main`. Failing commits are listed in the log and the job summary.

### `integration` — Android emulator

Runs `flutter test integration_test/bedrock_test.dart --flavor dev -d emulator-5554` on an API 35 `google_apis` x86_64 emulator (`reactivecircus/android-emulator-runner`) with the `pixel_6` hardware profile, on every pull request and push to `main`. The AVD snapshot is cached before the app is installed, so each run is a fresh install. On failure, the `integration-logcat` artifact holds the device log. To change the API level or the profile, edit `API_LEVEL` or `AVD_PROFILE` in the job (`AVD_PROFILE` sets the screen size); the cache key follows both.

### `update-goldens` (separate workflow)

`.github/workflows/update-goldens.yml` regenerates every golden on Linux and uploads them as `updated-goldens`. It runs when a pull request gets the `update-goldens` label, or from the Actions tab. It has read-only permissions and never commits ([testing](testing.md#goldens)).

### `android`

PRs build the dev debug APK (artifact `android-dev-debug-apk`) and the staging release APK (artifact `android-staging-apk-…`, the one QA installs next to the others); `main` builds the prod release AAB + APK. Every build passes `--flavor` (docs/deployment.md#flavors). The component catalog builds on the dev flavor.

Debug drawer exclusion ([debug drawer](debug-drawer.md#production-exclusion)): on PRs the job also builds an arm64 prod release APK and runs `tool/check_debug_exclusion.dart` on the staging APK (`--expect present`, the positive control) and the prod APK (`--expect absent`); on `main` it checks the prod APK `--expect absent`.

When `ANDROID_KEYSTORE_BASE64` is absent the job still runs, and the artifact
is uploaded under a name that says so:
`android-release-debug-signed-UNRELEASABLE` (the staging APK is
`android-staging-apk-debug-signed`). The Gradle build prints a matching
warning. You cannot download that artifact months later and mistake it for
something publishable.

### `ios`

After the unsigned prod build the job checks `App.framework/App` with `tool/check_debug_exclusion.dart --expect absent` ([debug drawer](debug-drawer.md#production-exclusion)).

`flutter build ios --release --no-codesign` runs on **every pull request**,
including from forks, because it needs no secrets. It is the Swift / Xcode /
Swift Package Manager compile safeguard: it proves the Swift target, the
bridging header, every plugin's Swift package, and the deployment-target floor
all still compile. There is no CocoaPods step: on Flutter 3.44 every plugin
this template uses ships as a Swift package, and `flutter build` wires them in
itself.

The job is gated to `pull_request` (`if: github.event_name == 'pull_request'`)
and does not re-run on the push to `main` that follows a merge — macOS
runners bill at 10x the Linux rate, and the PR run already verified the exact
commit that lands on `main`. `release.yml`'s tag-triggered iOS build is a
separate job and is unaffected.

Xcode is pinned by `xcode-select` (currently `Xcode_26.3`, matching the
`macos-15` runner image). **This pin is time-sensitive** — Apple periodically
raises the minimum SDK required for App Store Connect / TestFlight uploads,
and the exact Xcode versions preinstalled on a given runner image change too.
Expect to bump this (and possibly `runs-on`) every so often; check the
[runner image release notes](https://github.com/actions/runner-images) if a
build starts failing to find the selected Xcode.

`xcodebuild test` then runs the `RunnerTests` target on a simulator through the
`dev` scheme with the `Debug-dev` configuration — an independent check that the Xcode project itself is
coherent.

The signed `flutter build ipa` path runs **only** when the iOS signing secrets
exist. Without them it is *skipped*, not failed. The certificate is imported
into a throwaway keychain that an `always()` step deletes, so credentials never
reach the runner's login keychain and never survive a failed build.

## Releasing

```bash
# 1. Bump `version:` in pubspec.yaml and add a dated CHANGELOG.md entry.
# 2. Tag and push.
git tag v1.2.3
git push origin v1.2.3
```

The `prepare` job derives `--build-name` from the tag (`v1.2.3` → `1.2.3`) and
`--build-number` from `github.run_number` (plus the optional
`VERSION_CODE_OFFSET` repository variable, described below), which is
monotonic per repository — Play and App Store Connect both reject a build
number they have already seen.

`VERSION_CODE_OFFSET` is an optional repository **variable**, defaulting to
`0` — a fresh project never needs it. Set it from the GitHub UI (Settings →
Secrets and variables → Actions → Variables), not by editing the workflow,
if you migrate this pipeline onto a project that already has store history:
the run-number-derived build number would otherwise collide with a version
code the store has already seen. Set it once to a value above the highest
version code already published; `build-number` becomes
`run_number + VERSION_CODE_OFFSET` from then on.

`tool/extract_changelog.dart` pulls the newest `## YYYY-MM-DD` section out of
`CHANGELOG.md`, and that becomes the GitHub Release body. A tag with a suffix
(`v1.2.3-rc1`) is published as a pre-release.

**`check_release_readiness.dart --strict` runs before any build.** This is the
gate that stops a tag from shipping a debug-signed AAB. On an Android-only
project, narrow it to `--platform=android`.

Run it yourself any time — it reports exactly what a release build will do,
given what is and isn't present on your machine:

```bash
dart run tool/check_release_readiness.dart
```

### Store uploads

`play-upload` and `testflight-upload` exist but are **inert**: they run only
when the repository variable `ENABLE_STORE_UPLOAD` is set to `true`. Until
then a tag produces a GitHub Release and nothing is sent anywhere. The Play
step deliberately stops short of an actual upload — choosing an action and a
release track is a per-project decision.

## Secrets

Every one of these is **optional**. The table says what happens without it.
For step-by-step "how do I actually get this value" instructions, see
[`docs/ci-secrets/`](ci-secrets/README.md) — a generic, committed runbook per
secret. (If you keep a local copy of your own project's filled-in values for
reference, put it somewhere **git-ignored** — never commit real secret
values, even here.)

### Android signing

| Secret | Without it |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | Release builds are debug-signed and the artifact is labelled `UNRELEASABLE`. The release workflow fails at the readiness gate. |
| `ANDROID_KEYSTORE_PASSWORD` | Same — all four are needed together. |
| `ANDROID_KEY_PASSWORD` | Same. |
| `ANDROID_KEY_ALIAS` | Same. |
| `VERSION_CODE_OFFSET` (variable, not a secret) | Defaults to `0`. Only needed when adopting this pipeline for a project with existing store history — see "Releasing" above. |

```bash
# Generate the keystore. Back it up somewhere safe OUTSIDE the repo —
# losing it permanently blocks updates to a published app.
keytool -genkey -v -keystore android/app/upload-keystore.jks \
  -keyalg RSA -keysize 2048 -validity 10000 -alias upload

# Encode it for the secret.
base64 -w0 android/app/upload-keystore.jks    # macOS: base64 -i <file>
```

CI writes `android/key.properties` and the keystore from those secrets, masks
every value with `::add-mask::`, and deletes both files in an `always()` step.

### iOS signing

| Secret | Without it |
| --- | --- |
| `IOS_CERTIFICATE_BASE64` | The IPA step is skipped. The unsigned build and the simulator tests still run. |
| `IOS_CERTIFICATE_PASSWORD` | Same. |
| `IOS_PROVISIONING_PROFILE_BASE64` | Same. |
| `IOS_TEAM_ID` | Same. |
| `IOS_EXPORT_METHOD` | Defaults to `app-store-connect`. |

### Store uploads (opt-in)

| Secret / variable | Notes |
| --- | --- |
| `ENABLE_STORE_UPLOAD` | A repository **variable**, not a secret. Unset or not `true` → both upload jobs are skipped entirely. |
| `PLAY_SERVICE_ACCOUNT_JSON` | Required once Play upload is enabled. |
| `APP_STORE_CONNECT_KEY_ID` | Required once TestFlight upload is enabled. |
| `APP_STORE_CONNECT_ISSUER_ID` | Same. |
| `APP_STORE_CONNECT_PRIVATE_KEY` | Base64-encoded `.p8`. |

## Local signing setup

Nothing in CI is magic — the same three files make a local release build
publishable. All are git-ignored; their `.example` twins are committed.

| Real file (ignored) | Copy from | Holds |
| --- | --- | --- |
| `android/key.properties` | `android/key.properties.example` | Keystore path + passwords |
| `ios/Flutter/Signing.xcconfig` | `ios/Flutter/Signing.example.xcconfig` | `DEVELOPMENT_TEAM`, `CODE_SIGN_STYLE` |
| `ios/ExportOptions.plist` | `ios/ExportOptions.plist.example` | Export method, team ID |

Signing deliberately lives in an xcconfig rather than in `project.pbxproj`:
team IDs stay out of version control, every contributor can use their own team,
and CI can write the file from a secret. The `Debug`, `Release` and `Profile`
xcconfigs all use `#include?` (an *optional* include), so its absence is not an
error.

## Running every CI check locally

```bash
dart run tool/doctor.dart                    # is this machine set up?
dart run tool/install_hooks.dart             # once: pre-commit, commit-msg and pre-push hooks
dart run tool/check_native_config.dart       # does the repo match the contract?
dart run tool/check_material_icons.dart
dart run tool/check_design_tokens.dart
dart run tool/check_rulebook.dart
dart run tool/verify_generators.dart        # ~2 min: copies the repo, runs the full suite
dart run tool/find_unused_dart.dart --strict
dart run tool/check_release_readiness.dart

dart run build_runner build --delete-conflicting-outputs
flutter gen-l10n
git diff --exit-code                         # codegen drift — what CI checks
dart format --output=none --set-exit-if-changed lib test tool
flutter analyze --fatal-infos --fatal-warnings
flutter test --coverage
dart run tool/check_coverage.dart --min 75
dart run tool/check_commits.dart origin/main HEAD   # what the commits job checks
flutter test integration_test/bedrock_test.dart --flavor dev -d <device-id>   # the integration job
```

`doctor` checks your *machine* (SDK versions, JDK, whether codegen has run);
`check_native_config` checks the *repo*. On Windows and Linux, doctor's
Xcode check reports `SKIP` rather than failing.

## Adopting this in your own project

1. **Rename things.** `applicationId` in `android/app/build.gradle.kts`,
   `PRODUCT_BUNDLE_IDENTIFIER` in the Xcode project, `name:` in
   `pubspec.yaml`, and `_packageName` in `tool/find_unused_dart.dart`.
2. **Fill in `.github/CODEOWNERS`.** Every line is commented out, and an empty
   CODEOWNERS requests review from nobody.
3. **Generate a keystore** and add the four `ANDROID_*` secrets. Until you do,
   `main` builds are labelled `UNRELEASABLE` and tags fail the readiness gate.
4. **Add the iOS secrets** once you have an Apple Developer account. Until
   then the unsigned iOS job still guards the Xcode toolchain on every PR.
5. **Decide about R8.** It is off (`isMinifyEnabled = false`). Flip that one
   line in `android/app/build.gradle.kts` once you have app code worth
   shrinking; `proguard-rules.pro` already carries the keep rules the bundled
   plugins need.
6. **Leave `.github/dependabot.yml` scoped to `github-actions`.** Adding `pub`
   would open a PR per package and fight the version pins every week — see
   [Developer Guide](developer-guide.md).

## Why some things are the way they are

**Actions are pinned by commit SHA, not tag.** A tag is mutable; a SHA is not.
Dependabot keeps the pins fresh, monthly, in one grouped PR.

**Dependabot is not pointed at `pub`.** The Dart pins are load-bearing.

**`.gitattributes` forces LF in the index.** Without it, a contributor whose
Git has `core.autocrlf=false` commits CRLF, and `dart format
--set-exit-if-changed` then disagrees between a Windows laptop and a Linux
runner. It also marks `project.pbxproj` as `-merge`, so Git refuses to
auto-merge a conflicted Xcode project rather than producing a corrupt one.

**Gradle heap is 4G in the repo, 3G in CI.** `android/gradle.properties` suits
a developer machine; the workflow narrows it via `GRADLE_OPTS` because a
hosted runner has ~7 GB and also hosts the Kotlin daemon.

**The debug-signing fallback stays.** It is what lets a fresh clone build. The
safeguards around it are that it is *loud* (a Gradle warning), *visible*
(`check_release_readiness`), *labelled* (the artifact name), and *blocked at
the gate* (`--strict` on a tag).
