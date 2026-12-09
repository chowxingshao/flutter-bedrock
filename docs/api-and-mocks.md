# API and mocks

Development defaults to MockDioAdapter, injected by bootstrap into the single Dio client. It never opens a socket. MockBackend owns session-only fixtures and resets on restart. Core infrastructure never imports the demo layer.

Items fields: string ID, name, description, active/archived status, UTC created/updated timestamps. GET /items supports search, status, page (1-based), pageSize (20 default, 100 maximum). Response: items/total/page/pageSize. Name is trimmed, 1–120 characters; description is at most 2000. Duplicate names return 409; invalid fields 422; missing records 404. Delete returns 204. Error bodies carry code/message/details.fields.

Mock behavior is a sample backend contract. Do not make pagination envelopes or role names universal core assumptions. Repository boundaries translate network failures into Result. Presentation translates known error codes to localized messages rather than showing raw backend diagnostics.

Optional auth uses deterministic admin/viewer accounts; enabled auth allows public reads and enforces write permission. Anonymous reads stay public, but a GET carrying a dead (expired or revoked) bearer token gets 401 when auth is enabled, so the app refreshes the session. Production cannot use the mock transport. For latency/failure tests, inject a controlled transport/repository rather than special production query strings.

`GET /app/version-policy` is public and answers by `MockBackend.gateScenario` (`GateScenario`, default `normal`; `reset()` restores it). The debug drawer's Actions tab changes it in mock mode (Settings has no dev controls) ([app gates](app-gates.md#demo)). `normal` answers minimum 0.0.0 and recommended 0.0.0; `updateAvailable` 0.0.0 and 999.0.0; `forceUpdate` 999.0.0 and 999.0.0; `maintenance` 0.0.0 and 0.0.0 with `maintenance: true`. It sends no `storeUrl`.

The catalog API scenarios page owns an independent MockDioAdapter. Change its latency or normal/401/403/500 scenario, then retry. Cancellation is checked before delayed writes reach the backend; transport tests prove a canceled write leaves fixtures unchanged.
