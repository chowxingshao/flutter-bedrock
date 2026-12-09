# Optional capabilities

Flags are parsed strictly in Env before bootstrap. Every optional capability defaults off, except app gates and the reachability check, which are core and default on. They prevent service initialization; compiled plugin dependencies remain until removed.

| Capability | Enable only after | To remove |
| --- | --- | --- |
| Auth | Supply strategy/restoration; mock demo is explicit | Auth feature/provider, login route, settings action, bootstrap adapter and related tests |
| Push | Firebase native files, permissions and your registration contract | Firebase/local-notification packages, core/notifications, bootstrap imports/registration, native receivers/services/permissions |
| Biometrics | Credential design and platform permission descriptions | local_auth, BiometricService/provider, native setup |
| Database | Decide which features keep data offline; add tables, DAOs and migrations ([guide](local-persistence.md#database-drift)) | drift, drift_flutter and drift_dev; `lib/app/database/`, `lib/app/composition/database_composition.dart` and its bootstrap call; feature `data/local/` folders and their cached repositories; `build.yaml`, `drift_schemas/`, `test/drift/`. Turning the database off later leaves the old `app_cache` file on devices: delete or wipe it in the release that turns it off |
| Crash reporting | Pick an SDK, add it pinned, return its transport from buildCrashTransports ([guide](error-handling-and-logging.md#crash-reporting)) | The SDK package, its native setup and the transport |
| Analytics | Pick a backend, add it pinned, return its sink from buildAnalyticsSinks; decide ANALYTICS_CONSENT_DEFAULT with your privacy policy ([guide](product-services.md#analytics)) | `lib/core/analytics/`, `ScreenViewTracker`, the Settings consent row, `analyticsProvider` call sites (Items), `ANALYTICS_*` keys |
| Remote config | Return a source from buildRemoteConfigSource for remote mode ([guide](product-services.md#remote-config)) | `lib/core/remote_config/`, `lib/demo/mock_remote_config_source.dart`, feature `config/` keys (Items) and their `watchConfig` calls, the debug drawer's remote-config switch |
| In-app review | Store links (`STORE_URL_*`) and the thresholds; test on the Play internal track or an iOS device ([guide](product-services.md#in-app-review)) | `in_app_review`, `lib/core/review/`, the Settings "Rate this app" row, the Items call |
| Privacy screen | Decide whether switcher-only protection is enough (screenshots stay allowed) ([guide](security.md#privacy-screen)) | `lib/core/security/privacy_screen/`, the `PrivacyOverlay` wrapper in `lib/app/app.dart`, `enablePrivacyScreen` in bootstrap and the integration launch, the channel code in `MainActivity.kt` and `AppDelegate.swift` |
| Certificate pinning | Real pins for every flavor's hosts, an offline backup key, a rotation plan and `CERT_PINS_EXPIRE` ([guide](security.md#certificate-pinning)) | `lib/core/security/pinning/`, `installCertificatePinning` in bootstrap, `CertificatePinningException` and its checks (error mapper, retry, reachability, session refresh), `CERT_PINS*` keys |
| App gates | On by default (core); turn off with ENABLE_APP_GATES=false when your backend has no version-policy route ([guide](app-gates.md)) | lib/features/app_gate, its AppGate wrapper in lib/app/app.dart, the Settings version line, the debug drawer's gate simulator, package_info_plus (if nothing else uses it) |
| Media | Product upload/storage contract and permission messages | picker/share/file packages and associated shared utilities/widgets/native permission declarations |

ENABLE_PUSH, ENABLE_BIOMETRICS and ENABLE_DATABASE guard actual registrations. ENABLE_MEDIA is a project intent flag: shared picker utilities are caller-triggered and do not auto-prompt. Screens must not expose media actions unless the project has configured them. Keep platform denial/cancellation behavior explicit.

When enabling push, a `Firebase.initializeApp()` failure in `lib/bootstrap.dart` stops startup, so a broken Firebase configuration surfaces instead of silently disabling push. Default app/catalog do not initialize Firebase or prompt for permissions. Do not add real keys/secrets to committed files.

With push on, `App` calls `PushNotificationService.init()` once after the first frame, so the notification permission prompt appears over the first screen; a failure there (permission request or notification handlers) is logged at error level, so it reaches the crash transports, and the app keeps running without push. To show an explanation screen before the prompt, move the `_startPush` call in `lib/app/app.dart` to where that screen finishes. Taps open the page in the payload's `deepLink` ([Deep links](deep-links.md#notification-taps)).
