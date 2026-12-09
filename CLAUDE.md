# Flutter Bedrock agent guide

Android/iOS only. Read README.md and docs/README.md before changes. The approved design and implementation plan live in docs/superpowers; execution evidence is in the plan ledger.

- Preserve feature-first boundaries: core cannot import features/demo/catalog; features cannot import another feature's data/domain. Run dart run tool/check_architecture.dart.
- Riverpod exposes state/services; GetIt stays at infrastructure/composition boundaries. Network access uses configured Dio behind BaseApi or generated client adapters. Domain repositories return Result.
- Localize user-facing strings in all shipped ARBs and run flutter gen-l10n. Exception: the dev/staging debug drawer in lib/debug/ is English-only (it never ships in prod).
- Use semantic tokens and AppIcons. App screens and catalog MUST use shared controls from lib/shared/widgets whenever an equivalent exists. Extend the shared component for missing behavior; do not bypass it with a raw Material control. Keep product-specific compositions in feature presentation, not the shared library.
- Every public widget in lib/shared/widgets needs a catalog story (docs/component-catalog.md); test/catalog/story_coverage_test.dart enforces it.
- The rulebook in docs/rules/ shows each rule with Incorrect/Correct code and the check that enforces it; keep it in sync when a check changes (test/tool/docs_rulebook_test.dart fails otherwise).
- Contributor workflow (hooks, commits, checks before a PR) is in docs/contributing.md; install hooks with dart run tool/install_hooks.dart.
- System fonts and system/light/dark appearance are defaults. Do not add runtime font downloads or disable OS text scaling.
- Optional services must not initialize while disabled. Development mocks are explicit; production rejects mocks. Never persist account passwords or log secrets.
- Keep version pins and native_contract.json coherent. Avoid unrelated dependency upgrades.
- Update CHANGELOG.md with Kuala Lumpur date/time. Run format, analyze, tests, architecture/native/icon/design-token checks (dart run tool/check_design_tokens.dart) and relevant generation drift checks. After changing tool/generate.dart or tool/templates, run dart run tool/verify_generators.dart.
- Never delete or rename the `// bedrock:anchor` markers in lib/app/router, lib/app/database/app_database.dart and lib/catalog/stories/story_registry.dart; the generator inserts code above them (docs/generators.md).
- Add meaningful behavior tests for changed contracts; inspect mobile layouts including large text, keyboard, safe areas and reduced motion.
- Codegen output is committed, never hand-edited. API generation requires Java; normal setup uses committed output.
- Do not push, publish, or release unless explicitly authorized. Report unavailable macOS/device/signing checks honestly.
