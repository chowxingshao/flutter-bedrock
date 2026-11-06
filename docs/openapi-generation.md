# OpenAPI generation

`openapi/openapi.yaml` is a committed sample contract, not a required backend design. `packages/bedrock_api` is generated output. `tool/api_codegen.dart` pins the official OpenAPI Generator JAR by version and SHA-256 and runs the Dart Dio generator. The first generation needs network access and Java; running the app from committed code does not.

```sh
dart run tool/api_codegen.dart
dart run tool/api_codegen.dart --check
```

Generation occurs in a temporary directory; serializers use the app-compatible pinned toolchain. Check mode reports drift without changing tracked output. Commit spec/config/client together. Do not hand-edit generated clients.

The generated provider passes the existing Dio and an empty interceptor list to BedrockApi. This matters: the generator otherwise installs its own authentication interceptors. App auth, error handling, logging and mock transport remain shared.

Items currently demonstrates the hand-written BaseApi repository path. Generated-client integration tests demonstrate the alternative against the same transport. A product can implement ItemRepository using either path without exposing generated models to presentation. Unknown wire enum values use the generated fallback; data mappers must still decide what the domain should display.

Replace the sample contract, regenerate, and adapt domain mappings. OpenAPI models are transport models, not business entities. 204 deletes have no JSON body. Handle field errors, missing records, unknown values and schema changes at the repository boundary.

Docker is unnecessary for mobile app development. If your team runs generation in a container, pin the official `openapitools/openapi-generator-cli` image to the same version and mount only the generation workspace; still run serializer generation and drift checks. Docker cannot build/sign iOS without the required macOS toolchain.

Primary references: [Dart Dio generator](https://openapi-generator.tech/docs/generators/dart-dio/) and [CLI installation](https://openapi-generator.tech/docs/installation/).
