# Optional capabilities

Flags are parsed strictly in Env before bootstrap. Every optional capability defaults off. They prevent service initialization; compiled plugin dependencies remain until removed.

| Capability | Enable only after | To remove |
| --- | --- | --- |
| Auth | Supply strategy/restoration; mock demo is explicit | Auth feature/provider, login route, settings action, bootstrap adapter and related tests |
| Push | Firebase native files, permissions and your registration contract | Firebase/local-notification packages, core/notifications, bootstrap imports/registration, native receivers/services/permissions |
| Biometrics | Credential design and platform permission descriptions | local_auth, BiometricService/provider, native setup |
| Database | Decide which features keep data offline; add tables, DAOs and migrations ([guide](local-persistence.md#database-drift)) | drift, drift_flutter and drift_dev; `lib/app/database/`, `lib/app/composition/database_composition.dart` and its bootstrap call; feature `data/local/` folders and their cached repositories; `build.yaml`, `drift_schemas/`, `test/drift/`. Turning the database off later leaves the old `app_cache` file on devices: delete or wipe it in the release that turns it off |
| Crash reporting | Pick an SDK, add it pinned, return its transport from buildCrashTransports ([guide](error-handling-and-logging.md#crash-reporting)) | The SDK package, its native setup and the transport |
| Media | Product upload/storage contract and permission messages | picker/share/file packages and associated shared utilities/widgets/native permission declarations |

ENABLE_PUSH, ENABLE_BIOMETRICS and ENABLE_DATABASE guard actual registrations. ENABLE_MEDIA is a project intent flag: shared picker utilities are caller-triggered and do not auto-prompt. Screens must not expose media actions unless the project has configured them. Keep platform denial/cancellation behavior explicit.

When enabling push, initialization errors surface instead of silently disabling a broken configuration. Default app/catalog do not initialize Firebase or prompt for permissions. Do not add real keys/secrets to committed files.
