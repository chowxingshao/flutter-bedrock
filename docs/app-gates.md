# App gates

The backend can steer the installed app: block old builds, nudge users to update, and announce planned maintenance. The code is in `lib/features/app_gate`; `AppGate` wraps the router in `lib/app/app.dart`.

## What it does

- **Force update.** An installed version below the minimum gets a full-screen "Update required" with an Update button.
- **Update available.** A version below the recommended one gets a one-time dialog with Update and Later.
- **Maintenance.** `maintenance: true` covers the whole app with "Under maintenance" and a Retry button.
- **503 mid-session.** A 503 from any other request stays on the screen that made it. `AppErrorView` shows localized maintenance text there.
- **Settings.** The last line shows `Version 0.1.0 (1)`, or "Version unavailable" if the version could not be read. It shows even when gates are off.

## The endpoint

`GET /app/version-policy?platform=android` (or `ios`). No auth: the app sends no token and never starts a session refresh for it.

```json
{
  "minimumVersion": "1.4.0",
  "recommendedVersion": "1.6.2",
  "maintenance": false,
  "storeUrl": "https://play.google.com/store/apps/details?id=com.example.app"
}
```

- `minimumVersion` and `recommendedVersion` are `major.minor.patch`. A suffix such as `-beta` or `+5` is stripped before parsing. Parts compare as numbers (`1.2.10` is newer than `1.2.9`).
- `maintenance` is a boolean and is required.
- `storeUrl` is optional. If present it must be an absolute URL.
- Any missing or malformed field fails the whole response. The app uses a policy whole or not at all.
- `recommendedVersion` below `minimumVersion` is treated as the minimum.

Backend duties:

- Keep the route public and up during planned maintenance. Answer it with `maintenance: true`.
- A 503 from this route counts as a failed check, not as maintenance.
- The route is hand-written through `BaseApi`. It is not in `openapi/openapi.yaml`.

## Decision order

`evaluateGate` decides in this order:

1. No policy: open.
2. `maintenance` is true: maintenance.
3. Installed version unknown: open.
4. Installed below minimum: force update.
5. Installed below recommended, and that recommended version was not dismissed: update available.
6. Otherwise: open.

## When it checks

- **Cold start.** The stored policy applies at once, so there is no wait for the network. A check runs in the background and replaces the state when it answers.
- **Resume.** While open or update-available, the app checks only if the last check was 5 minutes ago or more. While blocked, it always checks.
- **Retry.** The maintenance Retry button checks immediately. It shows loading while any check runs.
- No polling and no timers. A resume (and the startup check) joins a check already running. Retry (and the debug drawer's "Simulate app gate") starts a new check, whose answer supersedes the older one.

## Offline and failures

- A failed check keeps the last known policy. With none stored, the user gets in. A blocked build stays blocked offline.
- A failure logs a warning with the error type and status (for a server error) only. A source that throws counts as a failure. A policy that cannot be stored still applies for this run. Store URLs, messages and response bodies are never logged.
- A stored policy that does not parse is removed and treated as absent.
- An installed version that cannot be parsed never blocks on version. Maintenance still applies.
- The gate covers the login screen too. The router stays mounted under a blocking screen, so the user returns to the same route.

## Store links

The Update button opens, in order: `storeUrl` from the policy, then `STORE_URL_ANDROID` or `STORE_URL_IOS` from `.env.<flavor>`. Allowed schemes: `https`, `market`, `itms-apps`; anything else is dropped. With no link:

- the force-update screen hides its button and says to update from your app store;
- the update prompt shows Later only, with the same kind of sentence.

## Update prompt

- Shown at most once per process, on the router's navigator.
- Later stores the recommended version as dismissed. The prompt returns only when the backend raises `recommendedVersion`. The corner close and back count as Later.
- Update opens the store link and does not dismiss. The next cold start can show the prompt again.
- If a blocking state arrives while the prompt is open, the prompt closes without storing a dismissal. Only the prompt is removed, never a page above it.

## Turning it off

Set `ENABLE_APP_GATES=false`. The app then requests nothing, stores nothing and `AppGate` returns its child. The default is `true`. See [optional capabilities](optional-capabilities.md).

## Demo

With the mock backend and gates on, the debug drawer's Actions tab ([debug drawer](debug-drawer.md)) has "Simulate app gate". Picking a scenario sets what the mock answers and re-checks at once:

| Scenario | Minimum | Recommended | Maintenance |
| --- | --- | --- | --- |
| Normal | 0.0.0 | 0.0.0 | no |
| Update available | 0.0.0 | 999.0.0 | no |
| Force update | 999.0.0 | 999.0.0 | no |
| Maintenance | 0.0.0 | 0.0.0 | yes |

The mock sends no `storeUrl`, so the `.env` fallback is used. The blocking screens show "Dev: reset demo" (mock only), which sets the scenario back to normal, so the demo cannot lock itself. Production rejects the mock, so neither control exists there (the drawer is not compiled into prod). See [API and mocks](api-and-mocks.md).

## Replacing the source

Implement `VersionPolicyRepository` (`FutureResult<VersionPolicy> fetch()`), for example from remote config, and override `versionPolicyRepositoryProvider`. Everything else stays the same.
