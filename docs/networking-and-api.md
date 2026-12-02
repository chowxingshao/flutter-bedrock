# Networking and API

Use the single configured Dio behind BaseApi or an injected generated client. Auth/error/logging policy and mock transport are shared. Do not create an unrelated client in each feature.

BaseApi exposes typed JSON GET/POST/PUT/DELETE, multipart helpers, binary downloads and optional SSE helpers. Return Result and map transport models to domain entities inside repositories. Empty 204 responses are supported by void parsers. Treat malformed payloads as typed failures, not UI casts.

The template's sample contract, pagination and demo transport are documented in [API and mocks](api-and-mocks.md). Generated clients and deterministic regeneration are documented in [OpenAPI generation](openapi-generation.md). For real auth/refresh behavior see [auth](authentication.md).

Retries and offline: a Dio `RetryInterceptor` retries GET/HEAD (and calls that opt in with `retry: true`) on connection errors, timeouts and 502/503/504, at most twice with capped backoff, and `AppScaffold` shows an offline banner. See [Error handling and logging](error-handling-and-logging.md#retries).

Native networking needs a reachable endpoint, platform transport policy, sensible timeouts and backend authorization. A localhost URL on a physical phone refers to the phone. Bundled environment values are public; server secrets never belong in a mobile application.
