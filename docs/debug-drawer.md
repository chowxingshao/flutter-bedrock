# Debug drawer

## What it is

An in-app drawer of developer tools for **dev and staging builds only**. It shows the running configuration, the app log, the session, the state of the optional services, and the mock controls that used to live in Settings. It is compiled out of prod by a const flag, and CI proves the code is absent from the prod binaries ([production exclusion](#production-exclusion)). All of it lives in `lib/debug/`.

## Opening it

- A floating bug button (tooltip "Debug tools") opens the drawer. By default it sits on the start edge at 70 % of the safe height.
- Drag it anywhere. On release it snaps to the nearer side edge. The position is stored in preferences under `flutter_bedrock.debug.button_position`.
- "Hide bug button until restart" (Actions tab) removes the button for the current run; it comes back on the next launch.
- Android back closes the drawer; if the drawer is showing an inner screen (for example the full log), back pops that screen first.
- The drawer sits above the app gate and inside the privacy cover, so it works on the blocking gate screens and is hidden in the app switcher like the rest of the app.

## Tabs

**Environment.** A fixed list of `Env` fields and every `ENABLE_*` flag with its value. When an API-mode override is stored, a banner says so ([API mode](#api-mode)).

**Logs.** Talker's own screen over the app log. Dio logs include request URLs with their query strings (see [secrets](#secrets)).

**Session.** Status, user id, name and email, and the expiry of the access and refresh token. Expiry comes from the JWT `exp` claim or the demo token format; any other token shows "unknown (opaque token)". Token values are never shown.

**Services.** The app gate state; connectivity, including the reachability snapshot; remote config values; the last 50 analytics events; review state and eligibility; the privacy-screen mode; and certificate-pinning hosts with their pin counts and the last 10 mismatches.

**Actions.** The controls moved out of Settings: Expire access token, Expire whole session, Simulate app gate, Simulate unreachable backend, Remote config hides New item, Reset demo. Plus:

- Deep link and Open: runs the notification-tap path for an app-relative link. It works with push off.
- API mode: Mock or Remote ([below](#api-mode)).
- Reset review state.
- Clear app data.
- Hide bug button until restart.

Settings no longer has any "Dev:" control. "Dev: reset demo" stays on the blocking gate screens so the demo cannot lock itself ([app gates](app-gates.md#demo)).

## API mode

The Actions tab switches the app between the mock backend and a real one without a new build.

- `REMOTE_API_BASE_URL` names the remote backend. It is empty by default in `.env.dev`, `.env.staging` and `.env.example`, and never present in `.env.prod`.
- The URL is validated with the same rules as at startup. Remote is refused while `ENABLE_AUTH=true` with the template's demo auth, because the demo auth cannot sign in against a real backend.
- Switching signs the user out and clears preferences, secure storage and the database.
- The choice applies on the next launch. The drawer says "Close and reopen the app".
- Self-healing: an override that no longer validates at launch (for example the URL was removed from `.env`) is deleted and the deletion is logged.

## Production exclusion

Three layers keep the drawer out of prod:

1. `const debugToolsAvailable = appFlavor != 'prod'` (`lib/debug/debug_tools.dart`). Every reference is guarded by it, so the compiler tree-shakes the drawer from a prod build.
2. A runtime refusal: `App` mounts the drawer only for a loaded, non-prod `Env`.
3. `dart run tool/check_debug_exclusion.dart <file> --expect absent|present` reads the raw bytes of a build output and looks for the marker string defined in `lib/debug/debug_tools.dart`. The marker lives in the drawer host, so this check proves the host (and everything only it reaches) is compiled out. The debug recorders and the API-mode loader are kept out of prod by the const guards and the architecture rule, not by the marker check.

`tool/check_architecture.dart` also enforces a boundary: only `lib/app/app.dart`, `lib/bootstrap.dart` and `lib/app/composition/` may import `lib/debug/`.

CI ([CI/CD](ci-cd.md#android)):

- Pull requests: the Android job builds an arm64 prod release APK and checks the staging APK `present` (a positive control: it proves the check can see the marker) and the prod APK `absent`.
- Pushes to `main`: the prod APK is checked `absent`.
- The iOS job checks `App.framework/App` of the prod build `absent`.

A spike confirmed that `libapp.so` is stored uncompressed in the APK, so a byte scan of the APK is a valid test. To check locally:

    flutter build apk --release --flavor prod --target-platform android-arm64
    dart run tool/check_debug_exclusion.dart build/app/outputs/flutter-apk/app-prod-release.apk --expect absent

## Secrets

- Token values are never displayed, only their expiry.
- The Environment tab shows a fixed list of fields, never the whole `Env`, so a new secret-bearing field is not shown until someone adds it on purpose.
- The Logs tab shows what Talker holds. Dio logs include full URLs with query strings, so keep secrets out of URLs ([security](security.md#logging-never-carries-secrets)).

## Language

The drawer is English-only. `lib/debug/` is exempt from the localization rule because it never ships in prod ([localization rule](rules/localization.md#the-debug-drawer-is-english-only)).

## Extending it

1. Add a widget under `lib/debug/panels/`.
2. Add a tab for it in `lib/debug/debug_drawer.dart`.
3. Read providers only; do not add app behavior that depends on the drawer.
4. Guard any new reference from outside `lib/debug/` (for example in `lib/app/composition/`) with `debugToolsAvailable`, or the code will not be compiled out of prod and the exclusion check will fail.

## Local build gotcha

After an emulator `integration_test` run, `flutter build ... --no-pub` fails on `GeneratedPluginRegistrant` (it references `integration_test`). Build without `--no-pub` and the registrant is regenerated.
