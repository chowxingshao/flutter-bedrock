# Baseline — 2026-11-05

- Starting commit: 6d5334a; isolated branch codex/flutter-bedrock.
- Installed Flutter 3.41.6 / Dart 3.11.4; repository pins Flutter 3.44.6 / Dart 3.12.2. Pins retained.
- Existing tests: 83 passed.
- Existing analysis: one unnecessary Cupertino import in app_page_transitions_theme.dart.
- Android SDK present, physical Android device detected; some licenses unaccepted. Configured JDK 21 differs from native contract JDK 17.
- iOS native validation requires macOS and remains unrun on this Windows host.
- Local pub get adjusts four SDK-dependent lock entries; final lock must preserve the repository contract.
