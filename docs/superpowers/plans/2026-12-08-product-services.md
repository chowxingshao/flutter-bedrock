# Opt-in Product Services Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Analytics, remote config and in-app review ship in the template, each off by default behind its own `AppCapabilities` flag, with a factory slot for a real backend, Settings controls, and Items as the worked example.

**Architecture:** Three core units (`lib/core/analytics`, `lib/core/remote_config`, `lib/core/review`), each an interface with a do-nothing disabled implementation and a real one. `lib/app/composition/product_services.dart` builds and registers the real ones in GetIt only for flags that are on (called from `bootstrap.dart` and the integration `launch`); Riverpod providers in `lib/core/di/providers.dart` return the registered service or the disabled one. `App` starts the screen-view tracker, the analytics user binding and the remote-config fetch after the first frame, and refreshes remote config on resume.

**Tech Stack:** Flutter 3.44.6, Riverpod 3.2.1 (manual providers), go_router 17, GetIt, shared_preferences (`KeyValueStore`), `fake_async` 1.3.3 and `mocktail` (tests). One new dependency: `in_app_review: 2.0.12`.

**Spec:** `docs/superpowers/specs/2026-12-08-product-services-design.md`

## Global Constraints

- Android/iOS only. `lib/core` must not import `features/`, `demo/`, `catalog/` or `app/` (`dart run tool/check_architecture.dart`). Demo wiring lives in `lib/demo` and `lib/app`.
- One dependency change only: `in_app_review: 2.0.12` (exact pin). No other upgrades; commit `pubspec.lock`.
- Every user-facing string goes in `lib/l10n/app_en.arb`, `app_ms.arb` and `app_zh.arb`, then `flutter gen-l10n`. Unused ARB keys fail `test/l10n_test.dart`.
- App UI uses shared widgets (`AppSwitch`, `AppListTile`, `AppButton`), semantic tokens and `AppSpacing`.
- Flags `ENABLE_ANALYTICS`, `ENABLE_REMOTE_CONFIG`, `ENABLE_IN_APP_REVIEW` default `false` in `Env.fromMap`; the `AppCapabilities` constructor defaults are `false` too. `.env.dev` turns all three on (and `ANALYTICS_CONSENT_DEFAULT=true`); `.env.example`, `.env.staging` and `.env.prod` leave them off.
- Tuning keys and defaults: `ANALYTICS_CONSENT_DEFAULT=false`, `REMOTE_CONFIG_REFRESH_MINUTES=720` (≥ 1), `REVIEW_MIN_DAYS=3` (≥ 0), `REVIEW_MIN_EVENTS=3` (≥ 1), `REVIEW_COOLDOWN_DAYS=90` (≥ 1). Invalid values throw `FormatException`.
- Analytics names and param keys match `^[a-z][a-z0-9_]{0,39}$` and do not start with `firebase_`, `google_` or `ga_`; at most 25 params; values `String`, `num` or `bool`; strings capped at 100 characters.
- Remote config fetch timeout 10 seconds. Review never calls `requestReview()` from a button.
- Off means off: with a flag off, its factory is never called, nothing is registered, no `KeyValueStore` entry of that service is read or written, no plugin is called, and `App` starts nothing for it.
- Never log tokens, user ids, emails or analytics param values in warnings (log key names only).
- Commits: Conventional Commits, through the hooks with `git -c core.hooksPath=.githooks commit ...`, ending with `Co-Authored-By: Claude <your model name> <noreply@anthropic.com>` (name the model that wrote the commit).
- Never delete or rename `// bedrock:anchor` markers. Do not push.
- `lib/l10n/generated/*.dart` may get CRLF-only changes from Flutter builds on Windows; restore them with `git checkout -- lib/l10n/generated` if `git diff` shows only line-ending changes.
- Pixel goldens skip on Windows; Linux CI compares them. Settings goldens are expected not to change (the golden harness registers no product service). If CI shows a diff, the controller regenerates through the `update-goldens` label.
- Work in the worktree `.superpowers/worktrees/product-services` on branch `feat/product-services` (the spec is committed there as `a595696`).
- Run tests with `flutter test --no-pub <path>`; the whole suite before each commit that touches shared wiring (Tasks 7-10).

## Deviations from the spec (decided while planning)

1. `ConfigKey` has no constructor assert (a `const` constructor cannot run a `RegExp`); `ConfigKey.isValidName` exists and a test checks every key the template declares.
2. Typed reads go through `ConfigKey<T>.cast(raw)`, which uses the key's own runtime type, so a read through a `ConfigKey<Object>`-typed family argument still type-checks correctly.
3. `WatchConfig` is an extension on `WidgetRef` only (no `Ref` variant: nothing needs it yet).
4. Each service interface has `bool get isEnabled` (`false` on the disabled one). `App` and Settings use it instead of type checks.
5. `start()` fetches regardless of the refresh interval (one fetch per cold start); `onResume()` applies the interval rule.
6. Screen views are de-duplicated by path without the query, so typing in the Items search box (which rewrites `?q=`) does not report new views.
7. `AnalyticsUserBinding` keeps the last id while the session is authenticated but the user is not yet loaded (offline restore), instead of clearing it.
8. The settings store-link provider is `appStoreUrlProvider` in `lib/core/store/store_launcher.dart`; the app gates' `fallbackStoreUrlProvider` now delegates to it (its tests still override `fallbackStoreUrlProvider`).
9. The integration `launch` clears the six product-service preference keys before registering the services, so flows do not inherit each other's consent, cached config or review counts.

---

### Task 1: Config — flags, tuning keys and integer preferences

**Files:**
- Modify: `lib/core/config/app_capabilities.dart`
- Modify: `lib/core/config/env.dart`
- Modify: `lib/core/storage/key_value_store.dart`
- Modify: `.env.example`, `.env.dev`, `.env.staging`, `.env.prod`
- Test: `test/core/config/env_test.dart`, `test/core/storage/key_value_store_test.dart` (create if missing)

**Interfaces:**
- Produces: `AppCapabilities.analytics`, `.remoteConfig`, `.inAppReview` (`bool`, constructor default `false`); `Env.analyticsConsentDefault` (`bool`), `Env.remoteConfigRefreshInterval` (`Duration`), `Env.reviewMinDays`, `Env.reviewMinEvents`, `Env.reviewCooldownDays` (`int`); `KeyValueStore.getInt(String) → int?`, `KeyValueStore.setInt(String, int) → Future<void>`; `PrefKeys.analyticsConsent`, `.remoteConfigValues`, `.remoteConfigFetchedAt`, `.reviewFirstSeen`, `.reviewSignificantEvents`, `.reviewLastRequested`.

- [ ] **Step 1: Write the failing tests** — append inside `main()` of `test/core/config/env_test.dart`:

```dart
  group('product services', () {
    test('are off by default with documented tuning defaults', () {
      final env = Env.fromMap(Flavor.dev, const {});
      expect(env.capabilities.analytics, isFalse);
      expect(env.capabilities.remoteConfig, isFalse);
      expect(env.capabilities.inAppReview, isFalse);
      expect(env.analyticsConsentDefault, isFalse);
      expect(env.remoteConfigRefreshInterval, const Duration(minutes: 720));
      expect(env.reviewMinDays, 3);
      expect(env.reviewMinEvents, 3);
      expect(env.reviewCooldownDays, 90);
    });

    test('flags and tuning keys are read', () {
      final env = Env.fromMap(Flavor.dev, const {
        'ENABLE_ANALYTICS': 'true',
        'ENABLE_REMOTE_CONFIG': 'true',
        'ENABLE_IN_APP_REVIEW': 'true',
        'ANALYTICS_CONSENT_DEFAULT': 'true',
        'REMOTE_CONFIG_REFRESH_MINUTES': '30',
        'REVIEW_MIN_DAYS': '0',
        'REVIEW_MIN_EVENTS': '1',
        'REVIEW_COOLDOWN_DAYS': '7',
      });
      expect(env.capabilities.analytics, isTrue);
      expect(env.capabilities.remoteConfig, isTrue);
      expect(env.capabilities.inAppReview, isTrue);
      expect(env.analyticsConsentDefault, isTrue);
      expect(env.remoteConfigRefreshInterval, const Duration(minutes: 30));
      expect(env.reviewMinDays, 0);
      expect(env.reviewMinEvents, 1);
      expect(env.reviewCooldownDays, 7);
    });

    for (final (key, value) in [
      ('ENABLE_ANALYTICS', 'yes'),
      ('ANALYTICS_CONSENT_DEFAULT', 'maybe'),
      ('REMOTE_CONFIG_REFRESH_MINUTES', '0'),
      ('REMOTE_CONFIG_REFRESH_MINUTES', 'soon'),
      ('REVIEW_MIN_DAYS', '-1'),
      ('REVIEW_MIN_EVENTS', '0'),
      ('REVIEW_COOLDOWN_DAYS', '0'),
      ('REVIEW_COOLDOWN_DAYS', '1.5'),
    ]) {
      test('$key=$value is rejected', () {
        expect(
          () => Env.fromMap(Flavor.dev, {key: value}),
          throwsFormatException,
        );
      });
    }

    test('a blank tuning value means the default', () {
      final env = Env.fromMap(Flavor.dev, const {'REVIEW_MIN_DAYS': ' '});
      expect(env.reviewMinDays, 3);
    });
  });
```

Create `test/core/storage/key_value_store_test.dart` (if it already exists, add only the `test(...)` block inside its `main()`):

```dart
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('ints round-trip and a missing int is null', () async {
    SharedPreferences.setMockInitialValues({});
    final store = await KeyValueStore.create();
    expect(store.getInt('count'), isNull);
    await store.setInt('count', 4);
    expect(store.getInt('count'), 4);
  });
}
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `flutter test --no-pub test/core/config/env_test.dart test/core/storage/key_value_store_test.dart`
Expected: compile errors (`analytics`, `getInt` and the other new members are not defined).

- [ ] **Step 3: Add the flags** — in `lib/core/config/app_capabilities.dart`, add the constructor parameters after `this.reachabilityCheck = false,`:

```dart
    this.analytics = false,
    this.remoteConfig = false,
    this.inAppReview = false,
```

and the fields after `final bool reachabilityCheck;`:

```dart

  /// `AnalyticsService` (lib/core/analytics, docs/product-services.md).
  /// Off: no sink factory runs, no screen-view tracker or consent read.
  final bool analytics;

  /// `RemoteConfig` (lib/core/remote_config). Off: every key reads its
  /// default; no cache read, no fetch.
  final bool remoteConfig;

  /// `ReviewPrompter` (lib/core/review). Off: no review plugin call, no
  /// stored counts, and Settings hides "Rate this app".
  final bool inAppReview;
```

- [ ] **Step 4: Parse the keys** — in `lib/core/config/env.dart`:

Add to the `Env._({...})` parameter list, after `this.storeUrlIos,`:

```dart
    this.analyticsConsentDefault = false,
    this.remoteConfigRefreshInterval = const Duration(minutes: 720),
    this.reviewMinDays = 3,
    this.reviewMinEvents = 3,
    this.reviewCooldownDays = 90,
```

Add a helper inside `Env.fromMap`, after `healthCheckPath()`:

```dart
    int count(String key, {required int fallback, required int min}) {
      final raw = values[key]?.trim() ?? '';
      if (raw.isEmpty) return fallback;
      final value = int.tryParse(raw);
      if (value == null || value < min) {
        throw FormatException('$key must be a whole number, at least $min');
      }
      return value;
    }
```

Pass the new values in the `Env._(` call, after `healthCheckPath: healthCheckPath(),`:

```dart
      analyticsConsentDefault: flag(
        'ANALYTICS_CONSENT_DEFAULT',
        fallback: false,
      ),
      remoteConfigRefreshInterval: Duration(
        minutes: count('REMOTE_CONFIG_REFRESH_MINUTES', fallback: 720, min: 1),
      ),
      reviewMinDays: count('REVIEW_MIN_DAYS', fallback: 3, min: 0),
      reviewMinEvents: count('REVIEW_MIN_EVENTS', fallback: 3, min: 1),
      reviewCooldownDays: count('REVIEW_COOLDOWN_DAYS', fallback: 90, min: 1),
```

and inside `AppCapabilities(` after `reachabilityCheck: ...`:

```dart
        analytics: flag('ENABLE_ANALYTICS', fallback: false),
        remoteConfig: flag('ENABLE_REMOTE_CONFIG', fallback: false),
        inAppReview: flag('ENABLE_IN_APP_REVIEW', fallback: false),
```

Add the fields after `final String healthCheckPath;`:

```dart

  /// Whether analytics may send before the user has chosen in Settings
  /// (`ANALYTICS_CONSENT_DEFAULT`, default `false`).
  final bool analyticsConsentDefault;

  /// Minimum time between remote-config fetches on resume
  /// (`REMOTE_CONFIG_REFRESH_MINUTES`, default 720).
  final Duration remoteConfigRefreshInterval;

  /// In-app review policy (`REVIEW_MIN_DAYS`, `REVIEW_MIN_EVENTS`,
  /// `REVIEW_COOLDOWN_DAYS`; docs/product-services.md).
  final int reviewMinDays;
  final int reviewMinEvents;
  final int reviewCooldownDays;
```

- [ ] **Step 5: Integer preferences and keys** — in `lib/core/storage/key_value_store.dart`, add to `PrefKeys` after `databaseWipePending`:

```dart

  /// The user's analytics consent from Settings ("Share usage data").
  static const analyticsConsent = 'flutter_bedrock.analytics_consent';

  /// The last fetched remote-config values (JSON object) and when they were
  /// fetched (ISO-8601 UTC).
  static const remoteConfigValues = 'flutter_bedrock.remote_config_values';
  static const remoteConfigFetchedAt =
      'flutter_bedrock.remote_config_fetched_at';

  /// In-app review policy state (docs/product-services.md): first launch
  /// with review on, significant events since the last ask, last ask.
  static const reviewFirstSeen = 'flutter_bedrock.review_first_seen';
  static const reviewSignificantEvents =
      'flutter_bedrock.review_significant_events';
  static const reviewLastRequested = 'flutter_bedrock.review_last_requested';
```

and to `KeyValueStore` after `setBool`:

```dart

  int? getInt(String key) => _prefs.getInt(key);

  Future<void> setInt(String key, int value) => _prefs.setInt(key, value);
```

- [ ] **Step 6: Env files** — in each of `.env.example`, `.env.staging` and `.env.prod`, insert this block directly above the `ENABLE_LOGGING=` line:

```
# Opt-in product services (docs/product-services.md).
ENABLE_ANALYTICS=false
ANALYTICS_CONSENT_DEFAULT=false
ENABLE_REMOTE_CONFIG=false
REMOTE_CONFIG_REFRESH_MINUTES=720
ENABLE_IN_APP_REVIEW=false
REVIEW_MIN_DAYS=3
REVIEW_MIN_EVENTS=3
REVIEW_COOLDOWN_DAYS=90
```

In `.env.dev`, insert the same block with all three services on, so the demo shows them:

```
# Opt-in product services (docs/product-services.md).
ENABLE_ANALYTICS=true
ANALYTICS_CONSENT_DEFAULT=true
ENABLE_REMOTE_CONFIG=true
REMOTE_CONFIG_REFRESH_MINUTES=720
ENABLE_IN_APP_REVIEW=true
REVIEW_MIN_DAYS=3
REVIEW_MIN_EVENTS=3
REVIEW_COOLDOWN_DAYS=90
```

Nothing registers these services yet, so turning them on in `.env.dev` changes no behavior until Task 7.

- [ ] **Step 7: Run the tests to verify they pass**

Run: `flutter test --no-pub test/core/config test/core/storage`
Expected: all pass.

- [ ] **Step 8: Commit**

```bash
git add lib/core/config/app_capabilities.dart lib/core/config/env.dart lib/core/storage/key_value_store.dart .env.example .env.dev .env.staging .env.prod test/core/config/env_test.dart test/core/storage/key_value_store_test.dart
git -c core.hooksPath=.githooks commit -m "feat: add product-service flags and tuning keys" -m "Co-Authored-By: Claude <model> <noreply@anthropic.com>"
```

---

### Task 2: Analytics core — events, privacy pass, service, debug sink

**Files:**
- Create: `lib/core/analytics/analytics_event.dart`
- Create: `lib/core/analytics/analytics_sink.dart`
- Create: `lib/core/analytics/analytics_scrubber.dart`
- Create: `lib/core/analytics/analytics_service.dart`
- Create: `lib/core/analytics/debug_analytics_sink.dart`
- Create: `test/support/analytics_fakes.dart`
- Test: `test/core/analytics/analytics_scrubber_test.dart`, `test/core/analytics/analytics_service_test.dart`, `test/core/analytics/debug_analytics_sink_test.dart`

**Interfaces:**
- Consumes: `KeyValueStore.getBool/setBool`, `PrefKeys.analyticsConsent` (Task 1); `AppLogger`; `Redactor`.
- Produces:
  - `class AnalyticsEvent { const AnalyticsEvent(String name, [Map<String, Object> params = const {}]); final String name; final Map<String, Object> params; }`
  - `abstract interface class AnalyticsSink { Future<void> logEvent(String name, Map<String, Object> params); Future<void> logScreenView(String screenName); Future<void> setUserId(String? id); Future<void> setCollectionEnabled({required bool enabled}); }`
  - `abstract final class AnalyticsScrubber { static ScrubResult scrub(AnalyticsEvent event); static bool isValidName(String name); }`; `ScrubResult` has `AnalyticsEvent? event`, `String? rejected`, `List<String> changedKeys`.
  - `abstract interface class AnalyticsService { bool get isEnabled; bool get consented; void log(AnalyticsEvent event); void screenView(String pattern); void setUserId(String? id); Future<void> setConsent({required bool value}); }`
  - `class DisabledAnalyticsService implements AnalyticsService { const DisabledAnalyticsService(); }`
  - `class SinkAnalyticsService implements AnalyticsService { SinkAnalyticsService({required List<AnalyticsSink> sinks, required KeyValueStore store, required AppLogger logger, required bool consentDefault}); }`
  - `class DebugAnalyticsSink implements AnalyticsSink { const DebugAnalyticsSink(AppLogger logger); }`
  - Test support (`test/support/analytics_fakes.dart`): `quietLogger()`, `logText(AppLogger)`, `RecordingAnalyticsSink` (`calls`: `List<String>`), `ThrowingAnalyticsSink` (`calls`: `int`), `RecordingAnalyticsService` (implements `AnalyticsService`; `events`, `screens`, `userIds`; settable `consented`; `isEnabled` true).

- [ ] **Step 1: Write the test support** — create `test/support/analytics_fakes.dart`:

```dart
import 'package:flutter_bedrock/core/analytics/analytics_event.dart';
import 'package:flutter_bedrock/core/analytics/analytics_service.dart';
import 'package:flutter_bedrock/core/analytics/analytics_sink.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:talker_flutter/talker_flutter.dart';

/// A logger that keeps its history in memory and prints nothing.
AppLogger quietLogger() =>
    AppLogger(talker: Talker(settings: TalkerSettings(useConsoleLogs: false)));

/// Everything [logger] has logged, as one string.
String logText(AppLogger logger) =>
    logger.talker.history.map((e) => e.generateTextMessage()).join('\n');

/// Records every sink call as a readable string.
class RecordingAnalyticsSink implements AnalyticsSink {
  final calls = <String>[];

  @override
  Future<void> logEvent(String name, Map<String, Object> params) async =>
      calls.add('event $name $params');

  @override
  Future<void> logScreenView(String screenName) async =>
      calls.add('screen $screenName');

  @override
  Future<void> setUserId(String? id) async => calls.add('user $id');

  @override
  Future<void> setCollectionEnabled({required bool enabled}) async =>
      calls.add('collection $enabled');
}

/// A sink whose every call throws.
class ThrowingAnalyticsSink implements AnalyticsSink {
  int calls = 0;

  Never _fail() {
    calls++;
    throw StateError('sink down');
  }

  @override
  Future<void> logEvent(String name, Map<String, Object> params) async =>
      _fail();

  @override
  Future<void> logScreenView(String screenName) async => _fail();

  @override
  Future<void> setUserId(String? id) async => _fail();

  @override
  Future<void> setCollectionEnabled({required bool enabled}) async => _fail();
}

/// An enabled [AnalyticsService] that records what reaches it.
class RecordingAnalyticsService implements AnalyticsService {
  final events = <AnalyticsEvent>[];
  final screens = <String>[];
  final userIds = <String?>[];

  @override
  bool consented = true;

  @override
  bool get isEnabled => true;

  @override
  void log(AnalyticsEvent event) => events.add(event);

  @override
  void screenView(String pattern) => screens.add(pattern);

  @override
  void setUserId(String? id) => userIds.add(id);

  @override
  Future<void> setConsent({required bool value}) async => consented = value;
}
```

- [ ] **Step 2: Write the failing scrubber tests** — create `test/core/analytics/analytics_scrubber_test.dart`:

```dart
import 'package:flutter_bedrock/core/analytics/analytics_event.dart';
import 'package:flutter_bedrock/core/analytics/analytics_scrubber.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('names', () {
    for (final name in ['item_created', 'a', 'x${'1' * 39}']) {
      test('"$name" is valid', () {
        expect(AnalyticsScrubber.isValidName(name), isTrue);
      });
    }
    for (final name in [
      '',
      'Item_created',
      '1st',
      '_x',
      'item-created',
      'x${'1' * 40}',
      'firebase_x',
      'google_x',
      'ga_x',
    ]) {
      test('"$name" is invalid', () {
        expect(AnalyticsScrubber.isValidName(name), isFalse);
      });
    }
  });

  group('rejection', () {
    test('a bad event name rejects the event', () {
      final result = AnalyticsScrubber.scrub(const AnalyticsEvent('Bad'));
      expect(result.event, isNull);
      expect(result.rejected, contains('Bad'));
    });

    test('a bad param key rejects the event', () {
      final result = AnalyticsScrubber.scrub(
        const AnalyticsEvent('ok', {'Bad-Key': 1}),
      );
      expect(result.event, isNull);
      expect(result.rejected, contains('Bad-Key'));
    });

    test('more than 25 params rejects the event', () {
      final result = AnalyticsScrubber.scrub(
        AnalyticsEvent('ok', {for (var i = 0; i < 26; i++) 'p$i': i}),
      );
      expect(result.event, isNull);
    });

    test('a non-primitive value rejects the event', () {
      final result = AnalyticsScrubber.scrub(
        const AnalyticsEvent('ok', {'tags': <String>['a']}),
      );
      expect(result.event, isNull);
      expect(result.rejected, contains('tags'));
    });
  });

  group('personal data', () {
    test('personal-looking keys are dropped; others survive', () {
      final result = AnalyticsScrubber.scrub(
        const AnalyticsEvent('ok', {
          'email': 'x',
          'user_email': 'x',
          'phone_number': 'x',
          'mobile': 'x',
          'display_name': 'x',
          'home_address': 'x',
          'birth_year': 1990,
          'dob': 'x',
          'nric': 'x',
          'ic': 'x',
          'passport': 'x',
          'ssn': 'x',
          'postcode': 'x',
          'icon': 'star',
          'topic': 'news',
          'count': 2,
        }),
      );
      expect(result.event!.params, {
        'icon': 'star',
        'topic': 'news',
        'count': 2,
      });
      expect(result.changedKeys, hasLength(13));
    });

    test('email- and phone-looking values are replaced', () {
      final result = AnalyticsScrubber.scrub(
        const AnalyticsEvent('ok', {
          'contact': 'write to a.b@example.com please',
          'caller': '+60 12-345 6789',
          'day': '2026-12-08',
          'code': 'ABC-123',
        }),
      );
      expect(result.event!.params['contact'], '[REDACTED]');
      expect(result.event!.params['caller'], '[REDACTED]');
      expect(result.event!.params['day'], '2026-12-08');
      expect(result.event!.params['code'], 'ABC-123');
      expect(result.changedKeys, unorderedEquals(['contact', 'caller']));
    });

    test('secrets are redacted with Redactor', () {
      final result = AnalyticsScrubber.scrub(
        const AnalyticsEvent('ok', {'detail': 'Bearer abc.def.ghi'}),
      );
      expect(result.event!.params['detail'], isNot(contains('abc.def.ghi')));
      expect(result.changedKeys, ['detail']);
    });

    test('strings are capped at 100 characters', () {
      final result = AnalyticsScrubber.scrub(
        AnalyticsEvent('ok', {'text': 'a' * 150}),
      );
      expect(result.event!.params['text'], 'a' * 100);
      expect(result.changedKeys, isEmpty);
    });

    test('numbers and bools pass unchanged', () {
      final result = AnalyticsScrubber.scrub(
        const AnalyticsEvent('ok', {'n': 123456789012, 'b': true}),
      );
      expect(result.event!.params, {'n': 123456789012, 'b': true});
    });
  });
}
```

- [ ] **Step 3: Run the scrubber tests to verify they fail**

Run: `flutter test --no-pub test/core/analytics/analytics_scrubber_test.dart`
Expected: compile errors (the files do not exist).

- [ ] **Step 4: Write the event, sink and scrubber**

`lib/core/analytics/analytics_event.dart`:

```dart
import 'package:flutter/foundation.dart';

/// One analytics event: a snake_case [name] and primitive [params]
/// (`String`, `num` or `bool`).
///
/// Features declare their events as named constructors in their own folder,
/// so one file shows what a feature tracks:
///
/// ```dart
/// abstract final class ItemsEvents {
///   static AnalyticsEvent created({required String status}) =>
///       AnalyticsEvent('item_created', {'status': status});
/// }
/// ```
@immutable
class AnalyticsEvent {
  const AnalyticsEvent(this.name, [this.params = const {}]);

  final String name;
  final Map<String, Object> params;

  @override
  bool operator ==(Object other) =>
      other is AnalyticsEvent &&
      other.name == name &&
      mapEquals(other.params, params);

  @override
  int get hashCode => Object.hash(
    name,
    Object.hashAllUnordered(
      params.entries.map((e) => Object.hash(e.key, e.value)),
    ),
  );

  @override
  String toString() => 'AnalyticsEvent($name, $params)';
}
```

`lib/core/analytics/analytics_sink.dart`:

```dart
/// A destination for analytics (Firebase Analytics, your own endpoint, ...).
///
/// Return yours from `buildAnalyticsSinks` in
/// `lib/app/composition/product_services.dart`. Events reach a sink already
/// validated and scrubbed, and only while the user has consented. A sink may
/// throw: the service logs the first failure and keeps going.
abstract interface class AnalyticsSink {
  Future<void> logEvent(String name, Map<String, Object> params);

  /// [screenName] is a route pattern such as `/items/:id`.
  Future<void> logScreenView(String screenName);

  /// An opaque backend id, or `null` after sign-out. Never an email or name.
  Future<void> setUserId(String? id);

  /// Mirrors the user's consent; also sent once at startup when it is off.
  Future<void> setCollectionEnabled({required bool enabled});
}
```

`lib/core/analytics/analytics_scrubber.dart`:

```dart
import 'package:flutter_bedrock/core/analytics/analytics_event.dart';
import 'package:flutter_bedrock/core/logging/redactor.dart';

/// The outcome of [AnalyticsScrubber.scrub].
class ScrubResult {
  const ScrubResult.accepted(AnalyticsEvent this.event, this.changedKeys)
    : rejected = null;

  const ScrubResult.rejected(String this.rejected)
    : event = null,
      changedKeys = const [];

  /// The event to send, or `null` when it was rejected.
  final AnalyticsEvent? event;

  /// Why the event was rejected.
  final String? rejected;

  /// Param keys that were dropped or whose value was replaced.
  final List<String> changedKeys;
}

/// Validates an event and removes personal data before any sink sees it
/// (docs/product-services.md, "Personal data").
abstract final class AnalyticsScrubber {
  static const int maxParams = 25;
  static const int maxStringLength = 100;

  static final RegExp _name = RegExp(r'^[a-z][a-z0-9_]{0,39}$');
  static const List<String> _reservedPrefixes = ['firebase_', 'google_', 'ga_'];

  /// A key is personal when, with underscores removed, it contains one of
  /// these, or equals one of [_personalExact].
  static const List<String> _personalWords = [
    'email',
    'phone',
    'mobile',
    'name',
    'address',
    'birth',
    'dob',
    'nric',
    'passport',
    'ssn',
    'postcode',
  ];
  static const List<String> _personalExact = ['ic'];

  static final RegExp _email = RegExp(r'\S+@\S+\.\S+');
  static final RegExp _phoneShape = RegExp(r'^[\d\s+\-().]+$');
  static final RegExp _digit = RegExp(r'\d');
  static const Redactor _redactor = Redactor();

  /// Whether [name] is a valid event or param name.
  static bool isValidName(String name) =>
      _name.hasMatch(name) && !_reservedPrefixes.any(name.startsWith);

  static ScrubResult scrub(AnalyticsEvent event) {
    final name = event.name;
    if (!isValidName(name)) {
      return ScrubResult.rejected('invalid event name "$name"');
    }
    if (event.params.length > maxParams) {
      return ScrubResult.rejected(
        '$name has ${event.params.length} params; at most $maxParams',
      );
    }
    for (final MapEntry(:key, :value) in event.params.entries) {
      if (!isValidName(key)) {
        return ScrubResult.rejected('$name has an invalid param name "$key"');
      }
      if (value is! String && value is! num && value is! bool) {
        return ScrubResult.rejected(
          '$name.$key is a ${value.runtimeType}; use String, num or bool',
        );
      }
    }

    final changed = <String>[];
    final params = <String, Object>{};
    for (final MapEntry(:key, :value) in event.params.entries) {
      if (_isPersonalKey(key)) {
        changed.add(key);
        continue;
      }
      if (value is String) {
        final cleaned = _looksPersonal(value)
            ? Redactor.redacted
            : _redactor.redactText(value);
        if (cleaned != value) changed.add(key);
        params[key] = cleaned.length > maxStringLength
            ? cleaned.substring(0, maxStringLength)
            : cleaned;
      } else {
        params[key] = value;
      }
    }
    return ScrubResult.accepted(
      AnalyticsEvent(name, Map.unmodifiable(params)),
      List.unmodifiable(changed),
    );
  }

  static bool _isPersonalKey(String key) {
    final normalised = key.replaceAll('_', '');
    return _personalExact.contains(normalised) ||
        _personalWords.any(normalised.contains);
  }

  static bool _looksPersonal(String value) {
    if (_email.hasMatch(value)) return true;
    final trimmed = value.trim();
    return _phoneShape.hasMatch(trimmed) &&
        _digit.allMatches(trimmed).length >= 9;
  }
}
```

- [ ] **Step 5: Run the scrubber tests to verify they pass**

Run: `flutter test --no-pub test/core/analytics/analytics_scrubber_test.dart`
Expected: all pass. If the Redactor test fails because `redactText` keeps the value, read `Redactor`'s Bearer rule in `lib/core/logging/redactor.dart` and use a value it does redact (for example `Bearer abcdefghijklmnop`); do not weaken the assertion that the secret is gone.

- [ ] **Step 6: Write the failing service and debug-sink tests**

`test/core/analytics/analytics_service_test.dart`:

```dart
import 'package:flutter_bedrock/core/analytics/analytics_event.dart';
import 'package:flutter_bedrock/core/analytics/analytics_service.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/analytics_fakes.dart';

Future<void> _flush() => Future<void>.delayed(Duration.zero);

void main() {
  late KeyValueStore store;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = await KeyValueStore.create();
  });

  SinkAnalyticsService service(
    List<RecordingAnalyticsSink> sinks, {
    bool consentDefault = true,
  }) => SinkAnalyticsService(
    sinks: sinks,
    store: store,
    logger: quietLogger(),
    consentDefault: consentDefault,
  );

  test('the disabled service is off and does nothing', () async {
    const disabled = DisabledAnalyticsService();
    expect(disabled.isEnabled, isFalse);
    expect(disabled.consented, isFalse);
    disabled
      ..log(const AnalyticsEvent('x'))
      ..screenView('/home')
      ..setUserId('1');
    await disabled.setConsent(value: true);
    expect(disabled.consented, isFalse);
  });

  test('with consent, a valid event reaches every sink scrubbed', () async {
    final a = RecordingAnalyticsSink();
    final b = RecordingAnalyticsSink();
    service([a, b]).log(
      const AnalyticsEvent('item_created', {'status': 'active', 'email': 'x'}),
    );
    await _flush();
    expect(a.calls, ['event item_created {status: active}']);
    expect(b.calls, a.calls);
  });

  test('a rejected event reaches no sink and is logged', () async {
    final sink = RecordingAnalyticsSink();
    final logger = quietLogger();
    SinkAnalyticsService(
      sinks: [sink],
      store: store,
      logger: logger,
      consentDefault: true,
    ).log(const AnalyticsEvent('Bad Name'));
    await _flush();
    expect(sink.calls, isEmpty);
    expect(logText(logger), contains('Analytics event dropped'));
  });

  test('a scrubbed key is named in a warning without its value', () async {
    final logger = quietLogger();
    SinkAnalyticsService(
      sinks: [RecordingAnalyticsSink()],
      store: store,
      logger: logger,
      consentDefault: true,
    ).log(const AnalyticsEvent('ok', {'email': 'a.b@example.com'}));
    await _flush();
    final text = logText(logger);
    expect(text, contains('email'));
    expect(text, isNot(contains('a.b@example.com')));
  });

  test('consent defaults from env and tells sinks once when off', () async {
    final sink = RecordingAnalyticsSink();
    final analytics = service([sink], consentDefault: false);
    await _flush();
    expect(analytics.consented, isFalse);
    expect(sink.calls, ['collection false']);
    analytics
      ..log(const AnalyticsEvent('x'))
      ..screenView('/home');
    await _flush();
    expect(sink.calls, ['collection false']);
  });

  test('stored consent wins over the env default', () async {
    await store.setBool(PrefKeys.analyticsConsent, value: false);
    expect(service([RecordingAnalyticsSink()]).consented, isFalse);
  });

  test('setConsent persists and tells sinks only on a change', () async {
    final sink = RecordingAnalyticsSink();
    final analytics = service([sink]);
    await analytics.setConsent(value: true);
    await _flush();
    expect(sink.calls, isEmpty);
    expect(store.getBool(PrefKeys.analyticsConsent), isTrue);

    await analytics.setConsent(value: false);
    await _flush();
    expect(sink.calls, ['collection false']);
    expect(store.getBool(PrefKeys.analyticsConsent), isFalse);
  });

  test('the user id is forwarded only with consent', () async {
    final sink = RecordingAnalyticsSink();
    final analytics = service([sink], consentDefault: false);
    await _flush();
    sink.calls.clear();

    analytics.setUserId('u1');
    await _flush();
    expect(sink.calls, isEmpty);

    await analytics.setConsent(value: true);
    await _flush();
    expect(sink.calls, ['collection true', 'user u1']);

    analytics
      ..setUserId('u1')
      ..setUserId(null);
    await _flush();
    expect(sink.calls, ['collection true', 'user u1', 'user null']);
  });

  test('screen views pass the pattern; empty patterns are ignored', () async {
    final sink = RecordingAnalyticsSink();
    service([sink])
      ..screenView('/items/:id')
      ..screenView('');
    await _flush();
    expect(sink.calls, ['screen /items/:id']);
  });

  test('a throwing sink is logged once and does not stop others', () async {
    final good = RecordingAnalyticsSink();
    final bad = ThrowingAnalyticsSink();
    final logger = quietLogger();
    SinkAnalyticsService(
        sinks: [bad, good],
        store: store,
        logger: logger,
        consentDefault: true,
      )
      ..log(const AnalyticsEvent('a'))
      ..log(const AnalyticsEvent('b'));
    await _flush();
    expect(bad.calls, 2);
    expect(good.calls, ['event a {}', 'event b {}']);
    expect(
      RegExp('Analytics sink').allMatches(logText(logger)),
      hasLength(1),
    );
  });
}
```

`test/core/analytics/debug_analytics_sink_test.dart`:

```dart
import 'package:flutter_bedrock/core/analytics/debug_analytics_sink.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/analytics_fakes.dart';

void main() {
  test('logs events and screen views, never the user id', () async {
    final logger = quietLogger();
    final sink = DebugAnalyticsSink(logger);
    await sink.logEvent('item_created', {'status': 'active'});
    await sink.logScreenView('/items/:id');
    await sink.setUserId('secret-user-42');
    await sink.setCollectionEnabled(enabled: false);
    final text = logText(logger);
    expect(text, contains('analytics: item_created'));
    expect(text, contains('status'));
    expect(text, contains('analytics: screen_view /items/:id'));
    expect(text, contains('analytics: user id set'));
    expect(text, contains('analytics: collection off'));
    expect(text, isNot(contains('secret-user-42')));
  });
}
```

- [ ] **Step 7: Run them to verify they fail**

Run: `flutter test --no-pub test/core/analytics`
Expected: compile errors for `analytics_service.dart` and `debug_analytics_sink.dart`.

- [ ] **Step 8: Write the service and the debug sink**

`lib/core/analytics/analytics_service.dart`:

```dart
import 'dart:async';

import 'package:flutter_bedrock/core/analytics/analytics_event.dart';
import 'package:flutter_bedrock/core/analytics/analytics_scrubber.dart';
import 'package:flutter_bedrock/core/analytics/analytics_sink.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';

/// What features call to report usage (docs/product-services.md).
///
/// [log] and [screenView] return at once and never throw: validation,
/// scrubbing and delivery happen behind them. Read it through
/// `analyticsProvider`.
abstract interface class AnalyticsService {
  /// `false` for [DisabledAnalyticsService] (`ENABLE_ANALYTICS=false`).
  bool get isEnabled;

  /// Whether the user allows sending (Settings, "Share usage data").
  bool get consented;

  void log(AnalyticsEvent event);

  /// [pattern] is a route pattern such as `/items/:id`, never a filled-in
  /// path.
  void screenView(String pattern);

  /// An opaque backend id, or `null` after sign-out.
  void setUserId(String? id);

  Future<void> setConsent({required bool value});
}

/// `ENABLE_ANALYTICS=false`: does nothing and holds nothing.
class DisabledAnalyticsService implements AnalyticsService {
  const DisabledAnalyticsService();

  @override
  bool get isEnabled => false;

  @override
  bool get consented => false;

  @override
  void log(AnalyticsEvent event) {}

  @override
  void screenView(String pattern) {}

  @override
  void setUserId(String? id) {}

  @override
  Future<void> setConsent({required bool value}) async {}
}

/// Validates and scrubs each event, then hands it to every sink while the
/// user has consented. Each sink call is isolated: a failing sink is logged
/// once and the others still receive the event.
class SinkAnalyticsService implements AnalyticsService {
  SinkAnalyticsService({
    required List<AnalyticsSink> sinks,
    required KeyValueStore store,
    required AppLogger logger,
    required bool consentDefault,
  }) : _sinks = List.unmodifiable(sinks),
       _store = store,
       _logger = logger,
       _consented = store.getBool(PrefKeys.analyticsConsent) ?? consentDefault {
    if (!_consented) {
      _each((sink) => sink.setCollectionEnabled(enabled: false));
    }
  }

  final List<AnalyticsSink> _sinks;
  final KeyValueStore _store;
  final AppLogger _logger;
  final Set<AnalyticsSink> _failed = Set.identity();
  bool _consented;
  String? _userId;

  @override
  bool get isEnabled => true;

  @override
  bool get consented => _consented;

  @override
  void log(AnalyticsEvent event) {
    if (!_consented) return;
    final result = AnalyticsScrubber.scrub(event);
    final scrubbed = result.event;
    if (scrubbed == null) {
      _logger.warning('Analytics event dropped: ${result.rejected}');
      return;
    }
    if (result.changedKeys.isNotEmpty) {
      _logger.warning(
        'Analytics removed personal data from ${scrubbed.name}: '
        '${result.changedKeys.join(', ')}',
      );
    }
    _each((sink) => sink.logEvent(scrubbed.name, scrubbed.params));
  }

  @override
  void screenView(String pattern) {
    if (!_consented || pattern.isEmpty) return;
    _each((sink) => sink.logScreenView(pattern));
  }

  @override
  void setUserId(String? id) {
    if (id == _userId) return;
    _userId = id;
    if (_consented) _each((sink) => sink.setUserId(id));
  }

  @override
  Future<void> setConsent({required bool value}) async {
    await _store.setBool(PrefKeys.analyticsConsent, value: value);
    if (value == _consented) return;
    _consented = value;
    _each((sink) => sink.setCollectionEnabled(enabled: value));
    final id = _userId;
    if (value && id != null) _each((sink) => sink.setUserId(id));
  }

  void _each(Future<void> Function(AnalyticsSink sink) call) {
    for (final sink in _sinks) {
      unawaited(_guard(sink, call));
    }
  }

  Future<void> _guard(
    AnalyticsSink sink,
    Future<void> Function(AnalyticsSink sink) call,
  ) async {
    try {
      await call(sink);
    } on Object catch (error, stack) {
      if (_failed.add(sink)) {
        _logger.handle(
          error,
          stack,
          message: 'Analytics sink ${sink.runtimeType} failed',
        );
      }
    }
  }
}
```

`lib/core/analytics/debug_analytics_sink.dart`:

```dart
import 'package:flutter_bedrock/core/analytics/analytics_sink.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';

/// Writes analytics to the app log at debug level, so dev and staging
/// builds show what would be sent. Never added in prod. The user id itself
/// is never written.
class DebugAnalyticsSink implements AnalyticsSink {
  const DebugAnalyticsSink(this._logger);

  final AppLogger _logger;

  @override
  Future<void> logEvent(String name, Map<String, Object> params) async =>
      _logger.debug(
        'analytics: $name',
        context: params.isEmpty ? null : params,
      );

  @override
  Future<void> logScreenView(String screenName) async =>
      _logger.debug('analytics: screen_view $screenName');

  @override
  Future<void> setUserId(String? id) async =>
      _logger.debug('analytics: user id ${id == null ? 'cleared' : 'set'}');

  @override
  Future<void> setCollectionEnabled({required bool enabled}) async =>
      _logger.debug('analytics: collection ${enabled ? 'on' : 'off'}');
}
```

- [ ] **Step 9: Run the tests to verify they pass**

Run: `flutter test --no-pub test/core/analytics`
Expected: all pass.

- [ ] **Step 10: Analyze and commit**

Run: `flutter analyze --fatal-infos --fatal-warnings lib/core/analytics test/core/analytics test/support/analytics_fakes.dart`
Expected: No issues found.

```bash
git add lib/core/analytics test/core/analytics test/support/analytics_fakes.dart
git -c core.hooksPath=.githooks commit -m "feat: add the analytics service, privacy pass and debug sink" -m "Co-Authored-By: Claude <model> <noreply@anthropic.com>"
```

---

### Task 3: Screen views and the analytics user id

**Files:**
- Create: `lib/core/analytics/analytics_user_binding.dart`
- Create: `lib/app/router/screen_view_tracker.dart`
- Test: `test/core/analytics/analytics_user_binding_test.dart`, `test/app/router/screen_view_tracker_test.dart`

**Interfaces:**
- Consumes: `AnalyticsService` (Task 2), `RecordingAnalyticsService` (test support, Task 2), `SessionManager`, `GoRouter`, `pumpRouter` (`test/support/pump_router.dart`).
- Produces:
  - `class AnalyticsUserBinding { AnalyticsUserBinding({required SessionManager session, required AnalyticsService analytics}); void start(); void dispose(); }`
  - `class ScreenViewTracker { ScreenViewTracker({required GoRouter router, required AnalyticsService analytics}); void start(); void dispose(); }`

- [ ] **Step 1: Write the failing tests**

`test/core/analytics/analytics_user_binding_test.dart`:

```dart
import 'package:flutter_bedrock/core/analytics/analytics_user_binding.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/analytics_fakes.dart';
import '../../support/fakes.dart';

class _MemoryStorage extends SecureStorage {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
}

void main() {
  test('sets the opaque id on sign-in and clears it on sign-out', () async {
    final session = SessionManager(_MemoryStorage());
    final analytics = RecordingAnalyticsService();
    final binding = AnalyticsUserBinding(
      session: session,
      analytics: analytics,
    )..start();
    addTearDown(binding.dispose);
    expect(analytics.userIds, [null]);

    await session.markAuthenticated(sessionToken: 'a', user: fakeUser);
    expect(analytics.userIds, [null, 'u1']);

    await session.signOut();
    expect(analytics.userIds, [null, 'u1', null]);
    expect(analytics.userIds, isNot(contains(fakeUser.email)));
    expect(analytics.userIds, isNot(contains(fakeUser.displayName)));
  });

  test('keeps the last id while signed in without a loaded user', () async {
    final session = SessionManager(_MemoryStorage());
    final analytics = RecordingAnalyticsService();
    final binding = AnalyticsUserBinding(
      session: session,
      analytics: analytics,
    )..start();
    addTearDown(binding.dispose);
    await session.markAuthenticated(sessionToken: 'a', user: fakeUser);
    await session.markAuthenticated(sessionToken: 'b');
    expect(analytics.userIds, [null, 'u1']);
  });

  test('stops listening after dispose', () async {
    final session = SessionManager(_MemoryStorage());
    final analytics = RecordingAnalyticsService();
    AnalyticsUserBinding(session: session, analytics: analytics)
      ..start()
      ..dispose();
    await session.markAuthenticated(sessionToken: 'a', user: fakeUser);
    expect(analytics.userIds, [null]);
  });
}
```

`test/app/router/screen_view_tracker_test.dart`:

```dart
import 'dart:async';

import 'package:flutter_bedrock/app/router/routes.dart';
import 'package:flutter_bedrock/app/router/screen_view_tracker.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/analytics_fakes.dart';
import '../../support/pump_router.dart';

void main() {
  testWidgets('reports route patterns, never filled-in paths or queries', (
    tester,
  ) async {
    final router = await pumpRouter(tester, Routes.home);
    final analytics = RecordingAnalyticsService();
    final tracker = ScreenViewTracker(router: router, analytics: analytics)
      ..start();
    addTearDown(tracker.dispose);
    expect(analytics.screens, ['/home']);

    unawaited(router.push(Routes.itemPath('1')));
    await tester.pumpAndSettle();
    router.go(Routes.itemPath('2'));
    await tester.pumpAndSettle();
    router.go('${Routes.home}?q=lamp');
    await tester.pumpAndSettle();
    router.go('${Routes.home}?q=desk');
    await tester.pumpAndSettle();
    router.go(Routes.settings);
    await tester.pumpAndSettle();

    expect(analytics.screens, [
      '/home',
      '/items/:id',
      '/items/:id',
      '/home',
      '/settings',
    ]);
    expect(analytics.screens.join(), isNot(contains('lamp')));
  });

  testWidgets('reports nothing after dispose', (tester) async {
    final router = await pumpRouter(tester, Routes.home);
    final analytics = RecordingAnalyticsService();
    ScreenViewTracker(router: router, analytics: analytics)
      ..start()
      ..dispose();
    router.go(Routes.settings);
    await tester.pumpAndSettle();
    expect(analytics.screens, ['/home']);
  });

  testWidgets('the not-found page is not reported', (tester) async {
    final router = await pumpRouter(tester, Routes.home);
    final analytics = RecordingAnalyticsService();
    final tracker = ScreenViewTracker(router: router, analytics: analytics)
      ..start();
    addTearDown(tracker.dispose);
    router.go('/no-such-page');
    await tester.pumpAndSettle();
    expect(analytics.screens, ['/home']);
  });
}
```

- [ ] **Step 2: Run them to verify they fail**

Run: `flutter test --no-pub test/core/analytics/analytics_user_binding_test.dart test/app/router/screen_view_tracker_test.dart`
Expected: compile errors (the classes do not exist).

- [ ] **Step 3: Write the binding** — `lib/core/analytics/analytics_user_binding.dart`:

```dart
import 'package:flutter_bedrock/core/analytics/analytics_service.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';

/// Keeps the analytics user id in step with the session: the opaque
/// `CurrentUser.id` after sign-in, `null` after sign-out. Never the email or
/// display name. `App` starts it when analytics and auth are both on.
class AnalyticsUserBinding {
  AnalyticsUserBinding({
    required SessionManager session,
    required AnalyticsService analytics,
  }) : _session = session,
       _analytics = analytics;

  final SessionManager _session;
  final AnalyticsService _analytics;
  bool _synced = false;
  String? _last;

  void start() {
    _session.addListener(_sync);
    _sync();
  }

  void dispose() => _session.removeListener(_sync);

  void _sync() {
    final user = _session.currentUser;
    // Signed in but the user is not loaded yet (an offline restore): keep
    // the id already sent rather than clearing it.
    if (user == null && _session.isAuthenticated && _synced) return;
    final id = user?.id;
    if (_synced && id == _last) return;
    _synced = true;
    _last = id;
    _analytics.setUserId(id);
  }
}
```

- [ ] **Step 4: Write the tracker** — `lib/app/router/screen_view_tracker.dart`:

```dart
import 'package:flutter_bedrock/core/analytics/analytics_service.dart';
import 'package:go_router/go_router.dart';

/// Reports a screen view for every new page, with the route pattern
/// (`/items/:id`), never the filled-in path or its query.
///
/// Listens to the router delegate rather than a `NavigatorObserver`, so
/// shell tab switches are reported too. A change of query alone (the Items
/// search box rewrites `?q=`) is not a new view. `App` starts it after the
/// first frame when analytics is on.
class ScreenViewTracker {
  ScreenViewTracker({
    required GoRouter router,
    required AnalyticsService analytics,
  }) : _router = router,
       _analytics = analytics;

  final GoRouter _router;
  final AnalyticsService _analytics;
  String? _lastPath;

  void start() {
    _router.routerDelegate.addListener(_onChange);
    _onChange();
  }

  void dispose() => _router.routerDelegate.removeListener(_onChange);

  void _onChange() {
    final GoRouterState state;
    try {
      state = _router.state;
    } on Object {
      // The not-found page has no matched route.
      return;
    }
    final pattern = state.fullPath;
    final path = state.uri.path;
    if (pattern == null || pattern.isEmpty || path == _lastPath) return;
    _lastPath = path;
    _analytics.screenView(pattern);
  }
}
```

- [ ] **Step 5: Run the tests to verify they pass**

Run: `flutter test --no-pub test/core/analytics/analytics_user_binding_test.dart test/app/router/screen_view_tracker_test.dart`
Expected: all pass.

If the not-found test reports a pattern (some go_router versions give the error page a state with an empty `fullPath`), the empty-pattern check already skips it; if it reports the previous pattern instead, also skip when `state.error != null`. Do not change the expected list.

If the push of `/items/1` over the shell reports `/home` instead of `/items/:id`, `GoRouter.state` is not returning the top route: use `router.routerDelegate.state` (the top-most route's state in go_router 17) and keep the test.

- [ ] **Step 6: Analyze and commit**

Run: `flutter analyze --fatal-infos --fatal-warnings lib test`
Expected: No issues found.

```bash
git add lib/core/analytics/analytics_user_binding.dart lib/app/router/screen_view_tracker.dart test/core/analytics/analytics_user_binding_test.dart test/app/router/screen_view_tracker_test.dart
git -c core.hooksPath=.githooks commit -m "feat: track screen views and the analytics user id" -m "Co-Authored-By: Claude <model> <noreply@anthropic.com>"
```

---

### Task 4: Remote config core — keys, cache, fetch and the value provider

**Files:**
- Create: `lib/core/remote_config/config_key.dart`
- Create: `lib/core/remote_config/remote_config_source.dart`
- Create: `lib/core/remote_config/remote_config.dart`
- Create: `lib/core/remote_config/config_value_provider.dart`
- Modify: `lib/core/di/providers.dart` (add `remoteConfigProvider`)
- Create: `test/support/remote_config_fakes.dart`
- Test: `test/core/remote_config/config_key_test.dart`, `test/core/remote_config/cached_remote_config_test.dart`, `test/core/remote_config/config_value_provider_test.dart`

**Interfaces:**
- Consumes: `KeyValueStore`, `PrefKeys.remoteConfigValues`, `PrefKeys.remoteConfigFetchedAt` (Task 1); `quietLogger()`, `logText()` (`test/support/analytics_fakes.dart`, Task 2).
- Produces:
  - `class ConfigKey<T extends Object> { const ConfigKey(String name, T defaultValue); final String name; final T defaultValue; T? cast(Object? raw); static bool isValidName(String name); }` — equality by `name`.
  - `abstract interface class RemoteConfigSource { Future<Map<String, Object?>> fetch(); }`
  - `abstract interface class RemoteConfig { bool get isEnabled; T value<T extends Object>(ConfigKey<T> key); Stream<Set<String>> get changes; Future<void> start(); Future<void> onResume(); Future<void> refresh({bool force = false}); }`
  - `class DefaultsRemoteConfig implements RemoteConfig { const DefaultsRemoteConfig(); }`
  - `class CachedRemoteConfig implements RemoteConfig { CachedRemoteConfig({required KeyValueStore store, required AppLogger logger, RemoteConfigSource? source, Duration refreshInterval = const Duration(minutes: 720), Duration timeout = const Duration(seconds: 10), DateTime Function() now = DateTime.now}); Future<void> dispose(); }`
  - `final remoteConfigProvider = Provider<RemoteConfig>(...)` in `lib/core/di/providers.dart`.
  - `final configValueProvider = Provider.family<Object, ConfigKey<Object>>(...)`; `extension WatchConfig on WidgetRef { T watchConfig<T extends Object>(ConfigKey<T> key); }`
  - Test support (`test/support/remote_config_fakes.dart`): `FakeConfigSource` (`next`, `error`, `calls`), `HangingConfigSource`, `QueuedConfigSource` (`completers`, `complete(int i, Map<String, Object?> values)`), `Future<KeyValueStore> storeWithConfig([Map<String, Object>? cached])`.

- [ ] **Step 1: Write the test support** — `test/support/remote_config_fakes.dart`:

```dart
import 'dart:async';
import 'dart:convert';

import 'package:flutter_bedrock/core/remote_config/remote_config_source.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Answers each fetch with [next], or throws [error] when set.
class FakeConfigSource implements RemoteConfigSource {
  Map<String, Object?> next = const {};
  Object? error;
  int calls = 0;

  @override
  Future<Map<String, Object?>> fetch() async {
    calls++;
    final failure = error;
    if (failure != null) throw failure;
    return next;
  }
}

/// Never answers.
class HangingConfigSource implements RemoteConfigSource {
  @override
  Future<Map<String, Object?>> fetch() =>
      Completer<Map<String, Object?>>().future;
}

/// Each fetch waits until the test completes it by index.
class QueuedConfigSource implements RemoteConfigSource {
  final completers = <Completer<Map<String, Object?>>>[];

  @override
  Future<Map<String, Object?>> fetch() {
    final completer = Completer<Map<String, Object?>>();
    completers.add(completer);
    return completer.future;
  }

  void complete(int index, Map<String, Object?> values) =>
      completers[index].complete(values);
}

/// A fresh store, optionally holding [cached] as the last fetched values.
Future<KeyValueStore> storeWithConfig([Map<String, Object>? cached]) async {
  SharedPreferences.setMockInitialValues({
    if (cached != null) PrefKeys.remoteConfigValues: jsonEncode(cached),
  });
  return KeyValueStore.create();
}
```

- [ ] **Step 2: Write the failing tests**

`test/core/remote_config/config_key_test.dart`:

```dart
import 'package:flutter_bedrock/core/remote_config/config_key.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('keys are equal by name', () {
    expect(
      const ConfigKey<bool>('a', true),
      const ConfigKey<bool>('a', false),
    );
    expect(
      const ConfigKey<bool>('a', true).hashCode,
      const ConfigKey<bool>('a', false).hashCode,
    );
    expect(
      const ConfigKey<bool>('a', true),
      isNot(const ConfigKey<bool>('b', true)),
    );
  });

  test('cast accepts its own type and ints for doubles only', () {
    const flag = ConfigKey<bool>('flag', false);
    const ratio = ConfigKey<double>('ratio', 0.5);
    const size = ConfigKey<int>('size', 10);
    const label = ConfigKey<String>('label', '');
    expect(flag.cast(true), isTrue);
    expect(flag.cast('true'), isNull);
    expect(ratio.cast(2), 2.0);
    expect(ratio.cast(0.25), 0.25);
    expect(size.cast(2.0), isNull);
    expect(label.cast(3), isNull);
    expect(label.cast(null), isNull);
  });

  test('cast uses the runtime type even through ConfigKey<Object>', () {
    const ConfigKey<Object> erased = ConfigKey<bool>('flag', false);
    expect(erased.cast('yes'), isNull);
    expect(erased.cast(true), isTrue);
  });

  test('names follow the snake_case rule', () {
    expect(ConfigKey.isValidName('items_create_enabled'), isTrue);
    expect(ConfigKey.isValidName('Items'), isFalse);
    expect(ConfigKey.isValidName('items-create'), isFalse);
    expect(ConfigKey.isValidName('x${'1' * 64}'), isFalse);
  });
}
```

`test/core/remote_config/cached_remote_config_test.dart`:

```dart
import 'dart:async';
import 'dart:convert';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_bedrock/core/remote_config/config_key.dart';
import 'package:flutter_bedrock/core/remote_config/remote_config.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/analytics_fakes.dart';
import '../../support/remote_config_fakes.dart';

const _flag = ConfigKey<bool>('flag', false);
const _label = ConfigKey<String>('label', 'default');
const _ratio = ConfigKey<double>('ratio', 0.5);

void main() {
  test('the defaults config is off and returns defaults', () async {
    const config = DefaultsRemoteConfig();
    expect(config.isEnabled, isFalse);
    expect(config.value(_flag), isFalse);
    await config.start();
    await config.onResume();
    await config.refresh(force: true);
    expect(await config.changes.isEmpty, isTrue);
  });

  test('cached values apply before any fetch', () async {
    final store = await storeWithConfig({'flag': true, 'label': 'cached'});
    final source = FakeConfigSource();
    final config = CachedRemoteConfig(
      store: store,
      logger: quietLogger(),
      source: source,
    );
    addTearDown(config.dispose);
    expect(config.value(_flag), isTrue);
    expect(config.value(_label), 'cached');
    expect(source.calls, 0);
  });

  test('a fetch replaces the cache whole and announces changed names', () async {
    final store = await storeWithConfig({'flag': true, 'label': 'cached'});
    final source = FakeConfigSource()..next = {'flag': true, 'ratio': 2};
    final config = CachedRemoteConfig(
      store: store,
      logger: quietLogger(),
      source: source,
      now: () => DateTime.utc(2026, 12, 8),
    );
    addTearDown(config.dispose);
    final changes = <Set<String>>[];
    config.changes.listen(changes.add);

    await config.start();
    await Future<void>.delayed(Duration.zero);

    expect(config.value(_flag), isTrue);
    expect(config.value(_label), 'default');
    expect(config.value(_ratio), 2.0);
    expect(changes, [
      {'label', 'ratio'},
    ]);
    expect(
      jsonDecode(store.getString(PrefKeys.remoteConfigValues)!),
      {'flag': true, 'ratio': 2},
    );
    expect(
      store.getString(PrefKeys.remoteConfigFetchedAt),
      '2026-12-08T00:00:00.000Z',
    );
  });

  test('values that are not String, num or bool are not kept', () async {
    final store = await storeWithConfig();
    final source = FakeConfigSource()
      ..next = {
        'label': ['a'],
        'flag': true,
      };
    final config = CachedRemoteConfig(
      store: store,
      logger: quietLogger(),
      source: source,
    );
    addTearDown(config.dispose);
    await config.start();
    expect(config.value(_label), 'default');
    expect(config.value(_flag), isTrue);
  });

  test('a wrong type reads the default and warns once per fetch', () async {
    final store = await storeWithConfig({'flag': 'yes'});
    final logger = quietLogger();
    final config = CachedRemoteConfig(store: store, logger: logger);
    addTearDown(config.dispose);
    expect(config.value(_flag), isFalse);
    expect(config.value(_flag), isFalse);
    expect(
      RegExp('Remote config flag').allMatches(logText(logger)),
      hasLength(1),
    );
  });

  test('a failed fetch keeps the cache and retries on the next resume', () async {
    var now = DateTime.utc(2026, 12, 8, 9);
    final store = await storeWithConfig({'flag': true});
    final logger = quietLogger();
    final source = FakeConfigSource()..error = StateError('down');
    final config = CachedRemoteConfig(
      store: store,
      logger: logger,
      source: source,
      now: () => now,
    );
    addTearDown(config.dispose);
    await config.start();
    expect(config.value(_flag), isTrue);
    expect(logText(logger), contains('Remote config fetch failed'));
    expect(logText(logger), isNot(contains('down')));

    source.error = null;
    now = now.add(const Duration(minutes: 1));
    await config.onResume();
    expect(source.calls, 2);
  });

  test('resume fetches only after the refresh interval; force always', () async {
    var now = DateTime.utc(2026, 12, 8, 9);
    final source = FakeConfigSource();
    final config = CachedRemoteConfig(
      store: await storeWithConfig(),
      logger: quietLogger(),
      source: source,
      refreshInterval: const Duration(hours: 12),
      now: () => now,
    );
    addTearDown(config.dispose);
    await config.start();
    expect(source.calls, 1);

    now = now.add(const Duration(hours: 11));
    await config.onResume();
    expect(source.calls, 1);

    now = now.add(const Duration(hours: 1));
    await config.onResume();
    expect(source.calls, 2);

    await config.refresh(force: true);
    expect(source.calls, 3);
  });

  test('start always fetches, even within the interval', () async {
    final store = await storeWithConfig();
    await store.setString(
      PrefKeys.remoteConfigFetchedAt,
      DateTime.now().toUtc().toIso8601String(),
    );
    final source = FakeConfigSource();
    final config = CachedRemoteConfig(
      store: store,
      logger: quietLogger(),
      source: source,
    );
    addTearDown(config.dispose);
    await config.start();
    expect(source.calls, 1);
  });

  test('a result from an older fetch is dropped', () async {
    final source = QueuedConfigSource();
    final config = CachedRemoteConfig(
      store: await storeWithConfig(),
      logger: quietLogger(),
      source: source,
    );
    addTearDown(config.dispose);
    final first = config.refresh(force: true);
    final second = config.refresh(force: true);
    source.complete(1, {'label': 'new'});
    await second;
    source.complete(0, {'label': 'old'});
    await first;
    expect(config.value(_label), 'new');
  });

  test('without a source nothing is fetched', () async {
    final store = await storeWithConfig({'label': 'cached'});
    final config = CachedRemoteConfig(store: store, logger: quietLogger());
    addTearDown(config.dispose);
    await config.start();
    await config.refresh(force: true);
    expect(config.value(_label), 'cached');
    expect(store.getString(PrefKeys.remoteConfigFetchedAt), isNull);
  });

  test('an unreadable cache is ignored with a warning', () async {
    final store = await storeWithConfig();
    await store.setString(PrefKeys.remoteConfigValues, '{not json');
    final logger = quietLogger();
    final config = CachedRemoteConfig(store: store, logger: logger);
    addTearDown(config.dispose);
    expect(config.value(_label), 'default');
    expect(logText(logger), contains('unreadable remote config cache'));
  });

  test('a fetch that never answers times out after 10 seconds', () async {
    final store = await storeWithConfig({'flag': true});
    final logger = quietLogger();
    fakeAsync((async) {
      final config = CachedRemoteConfig(
        store: store,
        logger: logger,
        source: HangingConfigSource(),
      );
      var done = false;
      unawaited(config.start().then((_) => done = true));
      async.elapse(const Duration(seconds: 9));
      expect(done, isFalse);
      async.elapse(const Duration(seconds: 1));
      expect(done, isTrue);
      expect(config.value(_flag), isTrue);
      expect(logText(logger), contains('Remote config fetch failed'));
      unawaited(config.dispose());
      async.flushMicrotasks();
    });
  });
}
```

`test/core/remote_config/config_value_provider_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/remote_config/config_key.dart';
import 'package:flutter_bedrock/core/remote_config/config_value_provider.dart';
import 'package:flutter_bedrock/core/remote_config/remote_config.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/analytics_fakes.dart';
import '../../support/remote_config_fakes.dart';

const _shown = ConfigKey<bool>('shown', true);

void main() {
  testWidgets('a widget rebuilds when its key changes, not for another', (
    tester,
  ) async {
    final source = FakeConfigSource();
    final config = CachedRemoteConfig(
      store: await storeWithConfig(),
      logger: quietLogger(),
      source: source,
    );
    addTearDown(config.dispose);
    var builds = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [remoteConfigProvider.overrideWithValue(config)],
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, _) {
              builds++;
              return Text('${ref.watchConfig(_shown)}');
            },
          ),
        ),
      ),
    );
    expect(find.text('true'), findsOneWidget);
    expect(builds, 1);

    source.next = {'other': 'x'};
    await config.refresh(force: true);
    await tester.pump();
    expect(builds, 1);

    source.next = {'other': 'x', 'shown': false};
    await config.refresh(force: true);
    await tester.pump();
    expect(find.text('false'), findsOneWidget);
    expect(builds, 2);
  });

  testWidgets('with remote config off, keys read their defaults', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, _) => Text('${ref.watchConfig(_shown)}'),
          ),
        ),
      ),
    );
    expect(find.text('true'), findsOneWidget);
    expect(
      ProviderScope.containerOf(
        tester.element(find.text('true')),
      ).read(remoteConfigProvider),
      isA<DefaultsRemoteConfig>(),
    );
  });
}
```

- [ ] **Step 3: Run them to verify they fail**

Run: `flutter test --no-pub test/core/remote_config`
Expected: compile errors (the files do not exist).

- [ ] **Step 4: Write the key and the source**

`lib/core/remote_config/config_key.dart`:

```dart
import 'package:flutter/foundation.dart';

/// A typed remote-config value with its local default. [T] is `bool`, `int`,
/// `double` or `String`.
///
/// Each feature declares its keys in its own folder:
///
/// ```dart
/// abstract final class ItemsConfig {
///   static const createEnabled = ConfigKey<bool>('items_create_enabled', true);
/// }
/// ```
///
/// Read one in a widget with `ref.watchConfig(ItemsConfig.createEnabled)`.
/// Names follow [isValidName]; a test should check the keys a feature
/// declares.
@immutable
class ConfigKey<T extends Object> {
  const ConfigKey(this.name, this.defaultValue);

  final String name;
  final T defaultValue;

  static final RegExp _name = RegExp(r'^[a-z][a-z0-9_]{0,63}$');

  /// Whether [name] is a valid key name (snake_case, at most 64 characters).
  static bool isValidName(String name) => _name.hasMatch(name);

  /// [raw] as a [T], or `null` when it is not one. An `int` is accepted for a
  /// `double` key. Uses this key's own [T], so it type-checks correctly even
  /// when the key is held as a `ConfigKey<Object>`.
  T? cast(Object? raw) {
    if (raw is T) return raw;
    if (raw is int && defaultValue is double) return raw.toDouble() as T;
    return null;
  }

  @override
  bool operator ==(Object other) => other is ConfigKey && other.name == name;

  @override
  int get hashCode => name.hashCode;

  @override
  String toString() => 'ConfigKey($name)';
}
```

`lib/core/remote_config/remote_config_source.dart`:

```dart
/// Where remote-config values come from (Firebase Remote Config, your own
/// endpoint, ...). Return yours from `buildRemoteConfigSource` in
/// `lib/app/composition/product_services.dart`.
///
/// [fetch] returns every current value by key; values that are not
/// `String`, `num` or `bool` are ignored. Throw on failure: the cached
/// values stay in use.
abstract interface class RemoteConfigSource {
  Future<Map<String, Object?>> fetch();
}
```

- [ ] **Step 5: Write the config** — `lib/core/remote_config/remote_config.dart`:

```dart
import 'dart:async';
import 'dart:convert';

import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/remote_config/config_key.dart';
import 'package:flutter_bedrock/core/remote_config/remote_config_source.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';

/// Typed values that can change without a release
/// (docs/product-services.md). Read them in widgets with
/// `ref.watchConfig(key)`; read the service through `remoteConfigProvider`.
abstract interface class RemoteConfig {
  /// `false` for [DefaultsRemoteConfig] (`ENABLE_REMOTE_CONFIG=false`).
  bool get isEnabled;

  /// The current value of [key], or its default.
  T value<T extends Object>(ConfigKey<T> key);

  /// The names whose value changed, after each successful fetch.
  Stream<Set<String>> get changes;

  /// Called once after the first frame: fetches in the background.
  Future<void> start();

  /// Called on resume: fetches when the refresh interval has passed or the
  /// last fetch failed.
  Future<void> onResume();

  /// Fetches now when [force] is set or a fetch is due.
  Future<void> refresh({bool force = false});
}

/// `ENABLE_REMOTE_CONFIG=false`: every key reads its default.
class DefaultsRemoteConfig implements RemoteConfig {
  const DefaultsRemoteConfig();

  @override
  bool get isEnabled => false;

  @override
  T value<T extends Object>(ConfigKey<T> key) => key.defaultValue;

  @override
  Stream<Set<String>> get changes => const Stream.empty();

  @override
  Future<void> start() async {}

  @override
  Future<void> onResume() async {}

  @override
  Future<void> refresh({bool force = false}) async {}
}

/// Serves the last fetched values (read synchronously at construction, so
/// the first frame already sees them) and replaces them after each
/// successful fetch. With no source, it serves cached values and defaults.
class CachedRemoteConfig implements RemoteConfig {
  CachedRemoteConfig({
    required KeyValueStore store,
    required AppLogger logger,
    RemoteConfigSource? source,
    Duration refreshInterval = const Duration(minutes: 720),
    Duration timeout = const Duration(seconds: 10),
    DateTime Function() now = DateTime.now,
  }) : _store = store,
       _logger = logger,
       _source = source,
       _refreshInterval = refreshInterval,
       _timeout = timeout,
       _now = now {
    _values = _readCache();
  }

  final KeyValueStore _store;
  final AppLogger _logger;
  final RemoteConfigSource? _source;
  final Duration _refreshInterval;
  final Duration _timeout;
  final DateTime Function() _now;
  final StreamController<Set<String>> _changes =
      StreamController<Set<String>>.broadcast();

  /// Keys already warned about since the last applied fetch.
  final Set<String> _warned = {};
  late Map<String, Object?> _values;

  /// Incremented by every fetch; a result whose epoch is stale is dropped.
  int _epoch = 0;
  bool _lastFailed = false;

  @override
  bool get isEnabled => true;

  @override
  Stream<Set<String>> get changes => _changes.stream;

  @override
  T value<T extends Object>(ConfigKey<T> key) {
    final raw = _values[key.name];
    if (raw == null) return key.defaultValue;
    final typed = key.cast(raw);
    if (typed != null) return typed;
    if (_warned.add(key.name)) {
      _logger.warning(
        'Remote config ${key.name} is not a '
        '${key.defaultValue.runtimeType}; using its default',
      );
    }
    return key.defaultValue;
  }

  @override
  Future<void> start() => refresh(force: true);

  @override
  Future<void> onResume() => refresh();

  @override
  Future<void> refresh({bool force = false}) async {
    final source = _source;
    if (source == null) return;
    if (!force && !_due) return;
    final epoch = ++_epoch;
    final Map<String, Object?> fetched;
    try {
      fetched = await source.fetch().timeout(_timeout);
    } on Object catch (error) {
      if (epoch != _epoch) return;
      _lastFailed = true;
      _logger.info(
        'Remote config fetch failed; keeping cached values',
        context: {'error': error.runtimeType.toString()},
      );
      return;
    }
    if (epoch != _epoch) return;
    _lastFailed = false;
    final clean = <String, Object>{
      for (final MapEntry(:key, :value) in fetched.entries)
        if (value is String || value is num || value is bool)
          key: value as Object,
    };
    _apply(clean);
    await _store.setString(PrefKeys.remoteConfigValues, jsonEncode(clean));
    await _store.setString(
      PrefKeys.remoteConfigFetchedAt,
      _now().toUtc().toIso8601String(),
    );
  }

  /// Closes [changes]. Called by `disposeDependencies`.
  Future<void> dispose() => _changes.close();

  bool get _due {
    if (_lastFailed) return true;
    final at = DateTime.tryParse(
      _store.getString(PrefKeys.remoteConfigFetchedAt) ?? '',
    );
    return at == null || !_now().isBefore(at.add(_refreshInterval));
  }

  void _apply(Map<String, Object> next) {
    final changed = {
      ..._values.keys,
      ...next.keys,
    }.where((name) => _values[name] != next[name]).toSet();
    _values = next;
    _warned.clear();
    if (changed.isNotEmpty && !_changes.isClosed) _changes.add(changed);
  }

  Map<String, Object?> _readCache() {
    final raw = _store.getString(PrefKeys.remoteConfigValues);
    if (raw == null) return const {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
    } on FormatException {
      // Falls through to the warning below.
    }
    _logger.warning('Ignored an unreadable remote config cache');
    return const {};
  }
}
```

- [ ] **Step 6: Write the providers**

In `lib/core/di/providers.dart`, add the import `package:flutter_bedrock/core/remote_config/remote_config.dart` and, after `appInfoProvider`:

```dart

/// Remote config when `ENABLE_REMOTE_CONFIG` is on (registered by
/// `registerProductServices`); otherwise every key reads its default.
final remoteConfigProvider = Provider<RemoteConfig>(
  (ref) => getIt.isRegistered<RemoteConfig>()
      ? getIt<RemoteConfig>()
      : const DefaultsRemoteConfig(),
);
```

`lib/core/remote_config/config_value_provider.dart`:

```dart
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/remote_config/config_key.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The current value of one key. Rebuilds its watchers only when a fetch
/// changes that key. Prefer `ref.watchConfig(key)`, which keeps the type.
final configValueProvider = Provider.family<Object, ConfigKey<Object>>((
  ref,
  key,
) {
  final config = ref.watch(remoteConfigProvider);
  final subscription = config.changes.listen((names) {
    if (names.contains(key.name)) ref.invalidateSelf();
  });
  ref.onDispose(subscription.cancel);
  return config.value(key);
});

extension WatchConfig on WidgetRef {
  /// The current value of [key]; rebuilds when it changes.
  T watchConfig<T extends Object>(ConfigKey<T> key) =>
      watch(configValueProvider(key)) as T;
}
```

- [ ] **Step 7: Run the tests to verify they pass**

Run: `flutter test --no-pub test/core/remote_config`
Expected: all pass.

- [ ] **Step 8: Analyze and commit**

Run: `flutter analyze --fatal-infos --fatal-warnings lib test`
Expected: No issues found.

```bash
git add lib/core/remote_config lib/core/di/providers.dart test/core/remote_config test/support/remote_config_fakes.dart
git -c core.hooksPath=.githooks commit -m "feat: add remote config with a cache, refresh and typed keys" -m "Co-Authored-By: Claude <model> <noreply@anthropic.com>"
```

---

### Task 5: In-app review — policy, platform wrapper and prompter

**Files:**
- Modify: `pubspec.yaml`, `pubspec.lock` (add `in_app_review: 2.0.12`)
- Create: `lib/core/review/review_policy.dart`
- Create: `lib/core/review/review_platform.dart`
- Create: `lib/core/review/review_prompter.dart`
- Create: `test/support/review_fakes.dart`
- Test: `test/core/review/review_policy_test.dart`, `test/core/review/review_prompter_test.dart`

**Interfaces:**
- Consumes: `KeyValueStore.getInt/setInt/getString/setString`, `PrefKeys.reviewFirstSeen`, `.reviewSignificantEvents`, `.reviewLastRequested` (Task 1); `quietLogger()`, `logText()` (Task 2).
- Produces:
  - `class ReviewState { const ReviewState({required DateTime firstSeen, required int significantEvents, DateTime? lastRequested}); }`
  - `class ReviewPolicy { const ReviewPolicy({required int minDaysInstalled, required int minSignificantEvents, required int cooldownDays}); bool isEligible(ReviewState state, DateTime now); }`
  - `abstract interface class ReviewPlatform { Future<bool> isAvailable(); Future<void> requestReview(); }`, `class InAppReviewPlatform implements ReviewPlatform { const InAppReviewPlatform(); }`
  - `abstract interface class ReviewPrompter { bool get isEnabled; Future<void> recordSignificantEvent(); Future<void> maybeRequestReview(); }`
  - `class DisabledReviewPrompter implements ReviewPrompter { const DisabledReviewPrompter(); }`
  - `class PolicyReviewPrompter implements ReviewPrompter { PolicyReviewPrompter({required ReviewPolicy policy, required ReviewPlatform platform, required KeyValueStore store, required AppLogger logger, DateTime Function() now = DateTime.now, bool Function()? isForeground}); }`
  - Test support (`test/support/review_fakes.dart`): `FakeReviewPlatform` (`available`, `error`, `availabilityChecks`, `requests`), `RecordingReviewPrompter` (implements `ReviewPrompter`; `calls`: `List<String>` of `record` / `maybe`).

- [ ] **Step 1: Add the dependency** — in `pubspec.yaml`, after the `package_info_plus` line:

```yaml
  # Opt-in in-app review (ENABLE_IN_APP_REVIEW; lib/core/review,
  # docs/product-services.md). Never called while the flag is off.
  in_app_review: 2.0.12
```

Run: `flutter pub get`
Expected: resolves; `pubspec.lock` gains `in_app_review` 2.0.12 (and its platform-interface package). No other package changes version: check with `git diff pubspec.lock` and, if anything else moved, stop and report it.

- [ ] **Step 2: Write the test support** — `test/support/review_fakes.dart`:

```dart
import 'package:flutter_bedrock/core/review/review_platform.dart';
import 'package:flutter_bedrock/core/review/review_prompter.dart';

class FakeReviewPlatform implements ReviewPlatform {
  bool available = true;
  Object? error;
  int availabilityChecks = 0;
  int requests = 0;

  @override
  Future<bool> isAvailable() async {
    availabilityChecks++;
    return available;
  }

  @override
  Future<void> requestReview() async {
    final failure = error;
    if (failure != null) throw failure;
    requests++;
  }
}

/// An enabled [ReviewPrompter] that records the order of calls.
class RecordingReviewPrompter implements ReviewPrompter {
  final calls = <String>[];

  @override
  bool get isEnabled => true;

  @override
  Future<void> recordSignificantEvent() async => calls.add('record');

  @override
  Future<void> maybeRequestReview() async => calls.add('maybe');
}
```

- [ ] **Step 3: Write the failing tests**

`test/core/review/review_policy_test.dart`:

```dart
import 'package:flutter_bedrock/core/review/review_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const policy = ReviewPolicy(
    minDaysInstalled: 3,
    minSignificantEvents: 3,
    cooldownDays: 90,
  );
  final installed = DateTime.utc(2026, 1, 1);
  const day = Duration(days: 1);
  const second = Duration(seconds: 1);

  ReviewState state({int events = 3, DateTime? last}) => ReviewState(
    firstSeen: installed,
    significantEvents: events,
    lastRequested: last,
  );

  final cases = <(String, ReviewState, DateTime, bool)>[
    ('one second short of the install age', state(), installed.add(day * 3 - second), false),
    ('exactly the install age', state(), installed.add(day * 3), true),
    ('one event short', state(events: 2), installed.add(day * 10), false),
    ('more events than needed', state(events: 9), installed.add(day * 10), true),
    (
      'one second inside the cooldown',
      state(last: installed.add(day * 10)),
      installed.add(day * 100 - second),
      false,
    ),
    (
      'exactly the cooldown',
      state(last: installed.add(day * 10)),
      installed.add(day * 100),
      true,
    ),
  ];
  for (final (name, s, now, expected) in cases) {
    test(name, () => expect(policy.isEligible(s, now), expected));
  }

  test('zero install days allows the first day', () {
    const eager = ReviewPolicy(
      minDaysInstalled: 0,
      minSignificantEvents: 1,
      cooldownDays: 1,
    );
    expect(
      eager.isEligible(
        ReviewState(firstSeen: installed, significantEvents: 1),
        installed,
      ),
      isTrue,
    );
  });
}
```

`test/core/review/review_prompter_test.dart`:

```dart
import 'package:flutter_bedrock/core/review/review_policy.dart';
import 'package:flutter_bedrock/core/review/review_prompter.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/analytics_fakes.dart';
import '../../support/review_fakes.dart';

void main() {
  const policy = ReviewPolicy(
    minDaysInstalled: 3,
    minSignificantEvents: 2,
    cooldownDays: 90,
  );
  final installed = DateTime.utc(2026, 1, 1);
  late KeyValueStore store;
  late FakeReviewPlatform platform;
  late DateTime now;
  late bool foreground;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = await KeyValueStore.create();
    platform = FakeReviewPlatform();
    now = installed;
    foreground = true;
  });

  PolicyReviewPrompter prompter() => PolicyReviewPrompter(
        policy: policy,
        platform: platform,
        store: store,
        logger: quietLogger(),
        now: () => now,
        isForeground: () => foreground,
      );

  Future<PolicyReviewPrompter> eligible() async {
    final p = prompter();
    await p.recordSignificantEvent();
    await p.recordSignificantEvent();
    now = installed.add(const Duration(days: 3));
    return p;
  }

  test('the disabled prompter is off and does nothing', () async {
    const disabled = DisabledReviewPrompter();
    expect(disabled.isEnabled, isFalse);
    await disabled.recordSignificantEvent();
    await disabled.maybeRequestReview();
  });

  test('records first launch once and counts events', () async {
    prompter();
    expect(
      store.getString(PrefKeys.reviewFirstSeen),
      '2026-01-01T00:00:00.000Z',
    );
    now = installed.add(const Duration(days: 5));
    final p = prompter();
    expect(
      store.getString(PrefKeys.reviewFirstSeen),
      '2026-01-01T00:00:00.000Z',
    );
    await p.recordSignificantEvent();
    await p.recordSignificantEvent();
    expect(store.getInt(PrefKeys.reviewSignificantEvents), 2);
  });

  test('not eligible: the platform is never asked', () async {
    final p = prompter();
    await p.recordSignificantEvent();
    now = installed.add(const Duration(days: 30));
    await p.maybeRequestReview();
    expect(platform.availabilityChecks, 0);
    expect(platform.requests, 0);
  });

  test('eligible: asks once, records the ask and resets the count', () async {
    final p = await eligible();
    await p.maybeRequestReview();
    expect(platform.requests, 1);
    expect(
      store.getString(PrefKeys.reviewLastRequested),
      '2026-01-04T00:00:00.000Z',
    );
    expect(store.getInt(PrefKeys.reviewSignificantEvents), 0);
  });

  test('asks at most once per session', () async {
    final p = await eligible();
    await p.maybeRequestReview();
    await p.recordSignificantEvent();
    await p.recordSignificantEvent();
    now = now.add(const Duration(days: 200));
    await p.maybeRequestReview();
    expect(platform.requests, 1);
  });

  test('never asks in the background', () async {
    final p = await eligible();
    foreground = false;
    await p.maybeRequestReview();
    expect(platform.availabilityChecks, 0);
    expect(platform.requests, 0);
  });

  test('an unavailable platform: no ask and no state change', () async {
    final p = await eligible();
    platform.available = false;
    await p.maybeRequestReview();
    expect(platform.requests, 0);
    expect(store.getString(PrefKeys.reviewLastRequested), isNull);
    expect(store.getInt(PrefKeys.reviewSignificantEvents), 2);
  });

  test('a platform error is logged and swallowed', () async {
    final logger = quietLogger();
    final p = PolicyReviewPrompter(
      policy: policy,
      platform: platform..error = StateError('play store down'),
      store: store,
      logger: logger,
      now: () => now,
      isForeground: () => true,
    );
    await p.recordSignificantEvent();
    await p.recordSignificantEvent();
    now = installed.add(const Duration(days: 3));
    await p.maybeRequestReview();
    expect(logText(logger), contains('In-app review failed'));
    expect(store.getString(PrefKeys.reviewLastRequested), isNull);
  });
}
```

`dart format` will re-indent the `prompter()` helper; that is expected.

- [ ] **Step 4: Run them to verify they fail**

Run: `flutter test --no-pub test/core/review`
Expected: compile errors (the files do not exist).

- [ ] **Step 5: Write the policy, platform and prompter**

`lib/core/review/review_policy.dart`:

```dart
import 'package:flutter/foundation.dart';

/// What the review policy knows about this install.
@immutable
class ReviewState {
  const ReviewState({
    required this.firstSeen,
    required this.significantEvents,
    this.lastRequested,
  });

  /// The first launch with in-app review on.
  final DateTime firstSeen;

  /// Significant events since the last ask.
  final int significantEvents;

  /// The last time the app asked, if ever.
  final DateTime? lastRequested;
}

/// When the app may ask for a review (docs/product-services.md). The OS
/// applies its own quota on top: an eligible ask may show nothing.
@immutable
class ReviewPolicy {
  const ReviewPolicy({
    required this.minDaysInstalled,
    required this.minSignificantEvents,
    required this.cooldownDays,
  });

  final int minDaysInstalled;
  final int minSignificantEvents;
  final int cooldownDays;

  bool isEligible(ReviewState state, DateTime now) {
    if (now.difference(state.firstSeen) < Duration(days: minDaysInstalled)) {
      return false;
    }
    if (state.significantEvents < minSignificantEvents) return false;
    final last = state.lastRequested;
    return last == null ||
        now.difference(last) >= Duration(days: cooldownDays);
  }
}
```

`lib/core/review/review_platform.dart`:

```dart
import 'package:in_app_review/in_app_review.dart';

/// The OS review prompt, behind an interface so tests never touch the
/// plugin.
abstract interface class ReviewPlatform {
  Future<bool> isAvailable();
  Future<void> requestReview();
}

/// `in_app_review`. Android needs the Play Store; iOS shows nothing through
/// TestFlight (docs/product-services.md, "Testing the prompt").
class InAppReviewPlatform implements ReviewPlatform {
  const InAppReviewPlatform();

  @override
  Future<bool> isAvailable() => InAppReview.instance.isAvailable();

  @override
  Future<void> requestReview() => InAppReview.instance.requestReview();
}
```

`lib/core/review/review_prompter.dart`:

```dart
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/review/review_platform.dart';
import 'package:flutter_bedrock/core/review/review_policy.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';

/// Asks for an app-store review at a good moment
/// (docs/product-services.md). Call [recordSignificantEvent] when the user
/// completes something worthwhile, then [maybeRequestReview] at a happy
/// point. Never call [maybeRequestReview] from a button: use the store
/// listing ("Rate this app") for that.
abstract interface class ReviewPrompter {
  /// `false` for [DisabledReviewPrompter] (`ENABLE_IN_APP_REVIEW=false`).
  bool get isEnabled;

  Future<void> recordSignificantEvent();

  Future<void> maybeRequestReview();
}

/// `ENABLE_IN_APP_REVIEW=false`: does nothing and stores nothing.
class DisabledReviewPrompter implements ReviewPrompter {
  const DisabledReviewPrompter();

  @override
  bool get isEnabled => false;

  @override
  Future<void> recordSignificantEvent() async {}

  @override
  Future<void> maybeRequestReview() async {}
}

/// Asks only when [ReviewPolicy] allows it, at most once per session, in
/// the foreground, and when the platform says review is available. The OS
/// never says whether the prompt showed, so the cooldown counts attempts.
class PolicyReviewPrompter implements ReviewPrompter {
  PolicyReviewPrompter({
    required ReviewPolicy policy,
    required ReviewPlatform platform,
    required KeyValueStore store,
    required AppLogger logger,
    DateTime Function() now = DateTime.now,
    bool Function()? isForeground,
  }) : _policy = policy,
       _platform = platform,
       _store = store,
       _logger = logger,
       _now = now,
       _isForeground = isForeground ?? _appIsForeground {
    if (_store.getString(PrefKeys.reviewFirstSeen) == null) {
      unawaited(
        _store.setString(PrefKeys.reviewFirstSeen, _timestamp(_now())),
      );
    }
  }

  final ReviewPolicy _policy;
  final ReviewPlatform _platform;
  final KeyValueStore _store;
  final AppLogger _logger;
  final DateTime Function() _now;
  final bool Function() _isForeground;
  bool _askedThisSession = false;

  static bool _appIsForeground() {
    final state = WidgetsBinding.instance.lifecycleState;
    return state == null || state == AppLifecycleState.resumed;
  }

  static String _timestamp(DateTime time) => time.toUtc().toIso8601String();

  @override
  bool get isEnabled => true;

  @override
  Future<void> recordSignificantEvent() async {
    final count = _store.getInt(PrefKeys.reviewSignificantEvents) ?? 0;
    await _store.setInt(PrefKeys.reviewSignificantEvents, count + 1);
  }

  @override
  Future<void> maybeRequestReview() async {
    if (_askedThisSession || !_isForeground()) return;
    final now = _now();
    if (!_policy.isEligible(_state(now), now)) return;
    _askedThisSession = true;
    try {
      if (!await _platform.isAvailable()) return;
      await _platform.requestReview();
    } on Object catch (error) {
      _logger.warning(
        'In-app review failed',
        context: {'error': error.runtimeType.toString()},
      );
      return;
    }
    await _store.setString(PrefKeys.reviewLastRequested, _timestamp(now));
    await _store.setInt(PrefKeys.reviewSignificantEvents, 0);
  }

  ReviewState _state(DateTime now) => ReviewState(
    firstSeen:
        DateTime.tryParse(_store.getString(PrefKeys.reviewFirstSeen) ?? '') ??
        now,
    significantEvents: _store.getInt(PrefKeys.reviewSignificantEvents) ?? 0,
    lastRequested: DateTime.tryParse(
      _store.getString(PrefKeys.reviewLastRequested) ?? '',
    ),
  );
}
```

- [ ] **Step 6: Run the tests to verify they pass**

Run: `flutter test --no-pub test/core/review`
Expected: all pass.

- [ ] **Step 7: Native and analysis checks**

Run: `dart run tool/check_native_config.dart`
Expected: passes (the plugin changes no pinned native value). If it fails, report the setting it names; do not edit `tool/native_contract.json` without understanding why.

Run: `flutter analyze --fatal-infos --fatal-warnings lib test`
Expected: No issues found.

- [ ] **Step 8: Commit**

```bash
git add pubspec.yaml pubspec.lock lib/core/review test/core/review test/support/review_fakes.dart
git -c core.hooksPath=.githooks commit -m "feat: add the in-app review policy and prompter" -m "Co-Authored-By: Claude <model> <noreply@anthropic.com>"
```

---

### Task 6: Store link moves to core

**Files:**
- Create: `lib/core/store/store_launcher.dart` (content moved from `lib/features/app_gate/presentation/store_launcher.dart`, plus `storeUrlFor` and `appStoreUrlProvider`)
- Delete: `lib/features/app_gate/presentation/store_launcher.dart` (use `git mv` so history follows)
- Modify: `lib/features/app_gate/presentation/app_gate.dart`, `lib/features/app_gate/presentation/screens/force_update_screen.dart`, `lib/features/app_gate/data/app_gate_providers.dart`, `test/features/app_gate/presentation/app_gate_test.dart` (imports)
- Test: `test/core/store/store_launcher_test.dart`

**Interfaces:**
- Consumes: `Env.storeUrlAndroid`, `Env.storeUrlIos`.
- Produces: `storeLauncherProvider` (unchanged type `Provider<Future<void> Function(Uri)>`, new path `package:flutter_bedrock/core/store/store_launcher.dart`); `Uri? storeUrlFor(Env env, TargetPlatform platform)`; `final appStoreUrlProvider = Provider<Uri?>(...)`.

- [ ] **Step 1: Write the failing test** — `test/core/store/store_launcher_test.dart`:

```dart
import 'package:flutter/foundation.dart';
import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/config/flavor.dart';
import 'package:flutter_bedrock/core/store/store_launcher.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final env = Env.fromMap(Flavor.dev, const {
    'STORE_URL_ANDROID': 'https://play.google.com/store/apps/details?id=x',
    'STORE_URL_IOS': 'https://apps.apple.com/app/id1',
  });

  test('picks the store link for the platform', () {
    expect(
      storeUrlFor(env, TargetPlatform.android).toString(),
      'https://play.google.com/store/apps/details?id=x',
    );
    expect(
      storeUrlFor(env, TargetPlatform.iOS).toString(),
      'https://apps.apple.com/app/id1',
    );
  });

  test('null when the platform has no link', () {
    expect(
      storeUrlFor(Env.fromMap(Flavor.dev, const {}), TargetPlatform.android),
      isNull,
    );
  });
}
```

- [ ] **Step 2: Run it to verify it fails**

Run: `flutter test --no-pub test/core/store/store_launcher_test.dart`
Expected: compile error (the file does not exist).

- [ ] **Step 3: Move the file**

```bash
mkdir -p lib/core/store
git mv lib/features/app_gate/presentation/store_launcher.dart lib/core/store/store_launcher.dart
```

Replace the content of `lib/core/store/store_launcher.dart` with:

```dart
import 'package:flutter/foundation.dart';
import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens a store link in the store app or browser; replaced in tests. Used
/// by the app gates' Update buttons and Settings' "Rate this app".
final storeLauncherProvider = Provider<Future<void> Function(Uri)>((ref) {
  final logger = ref.watch(loggerProvider);
  return (uri) async {
    try {
      final opened = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      // Never the URL itself.
      if (!opened) logger.warning('No app could open the store link');
    } on Object catch (error) {
      logger.warning(
        'Could not open the store link',
        context: {'error': error.runtimeType.toString()},
      );
    }
  };
});

/// `STORE_URL_IOS` on iOS, `STORE_URL_ANDROID` otherwise; `null` when unset.
Uri? storeUrlFor(Env env, TargetPlatform platform) =>
    platform == TargetPlatform.iOS ? env.storeUrlIos : env.storeUrlAndroid;

/// This platform's store link from `Env`; `null` when `Env` is not loaded
/// (tests, catalog) or the link is unset.
final appStoreUrlProvider = Provider<Uri?>((ref) {
  final env = Env.maybeInstance;
  return env == null ? null : storeUrlFor(env, defaultTargetPlatform);
});
```

- [ ] **Step 4: Update the importers**

In `lib/features/app_gate/presentation/app_gate.dart`, `lib/features/app_gate/presentation/screens/force_update_screen.dart` and `test/features/app_gate/presentation/app_gate_test.dart`, replace

```dart
import 'package:flutter_bedrock/features/app_gate/presentation/store_launcher.dart';
```

with

```dart
import 'package:flutter_bedrock/core/store/store_launcher.dart';
```

and re-sort the import block alphabetically (the analyzer's `directives_ordering` lint requires it).

In `lib/features/app_gate/data/app_gate_providers.dart`, add the import `package:flutter_bedrock/core/store/store_launcher.dart` and replace the body of `fallbackStoreUrlProvider` so it delegates:

```dart
/// `STORE_URL_IOS` or `STORE_URL_ANDROID` for this platform, if set.
final fallbackStoreUrlProvider = Provider<Uri?>(
  (ref) => ref.watch(appStoreUrlProvider),
);
```

Keep `_isIos` (it still picks the `platform` query for `versionPolicyRepositoryProvider`). Remove the `Env` import only if nothing else in the file uses it (`appGatesEnabledProvider` does, so it stays).

- [ ] **Step 5: Run the tests to verify they pass**

Run: `flutter test --no-pub test/core/store test/features/app_gate`
Expected: all pass (the app-gate tests are unchanged apart from the import).

- [ ] **Step 6: Architecture check, analyze and commit**

Run: `dart run tool/check_architecture.dart`
Expected: passes (core imports no feature; app gates import core).

Run: `flutter analyze --fatal-infos --fatal-warnings lib test`
Expected: No issues found.

```bash
git add lib/core/store lib/features/app_gate test/core/store test/features/app_gate
git -c core.hooksPath=.githooks commit -m "refactor: move the store launcher to core" -m "Co-Authored-By: Claude <model> <noreply@anthropic.com>"
```

---

### Task 7: Composition, providers and the demo config endpoint

**Files:**
- Create: `lib/app/composition/product_services.dart`
- Create: `lib/demo/mock_remote_config_source.dart`
- Modify: `lib/demo/mock_backend.dart` (`remoteConfig`, `defaultRemoteConfig`, `resetRemoteConfig()`, `GET /app/config`)
- Modify: `lib/core/di/providers.dart` (`analyticsProvider`, `reviewPrompterProvider`)
- Modify: `lib/core/di/injector.dart` (`disposeDependencies` closes remote config)
- Modify: `lib/bootstrap.dart`
- Modify: `integration_test/bedrock_test.dart` (`launch` clears the product-service keys and registers the services)
- Test: `test/app/composition/product_services_test.dart`, `test/demo/mock_remote_config_source_test.dart`, `test/demo/mock_backend_test.dart` (add a test)

**Interfaces:**
- Consumes: everything from Tasks 1, 2, 4 and 5; `BaseApi`, `MockBackend`, `MockDioAdapter`, `MockScenario`, `getIt`.
- Produces:
  - `Future<List<AnalyticsSink>> buildAnalyticsSinks(Env env)` (returns `[]`)
  - `RemoteConfigSource? buildRemoteConfigSource(Env env, BaseApi api)` (`MockRemoteConfigSource` in mock mode, else `null`)
  - `Future<void> registerProductServices({required Env env, required AppLogger logger, required KeyValueStore store, required BaseApi api, Future<List<AnalyticsSink>> Function(Env env) sinkFactory = buildAnalyticsSinks, RemoteConfigSource? Function(Env env, BaseApi api) sourceFactory = buildRemoteConfigSource, ReviewPlatform reviewPlatform = const InAppReviewPlatform()})`
  - `class MockRemoteConfigSource implements RemoteConfigSource { MockRemoteConfigSource(BaseApi api); static const path = '/app/config'; }`
  - `MockBackend.defaultRemoteConfig` (`static const Map<String, Object>`: `{'items_create_enabled': true}`), `MockBackend.remoteConfig` (`Map<String, Object>`, mutable), `MockBackend.resetRemoteConfig()`
  - `final analyticsProvider = Provider<AnalyticsService>(...)`, `final reviewPrompterProvider = Provider<ReviewPrompter>(...)` in `lib/core/di/providers.dart`

- [ ] **Step 1: Write the failing tests**

`test/app/composition/product_services_test.dart`:

```dart
import 'package:dio/dio.dart';
import 'package:flutter_bedrock/app/composition/product_services.dart';
import 'package:flutter_bedrock/core/analytics/analytics_event.dart';
import 'package:flutter_bedrock/core/analytics/analytics_service.dart';
import 'package:flutter_bedrock/core/analytics/analytics_sink.dart';
import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/config/flavor.dart';
import 'package:flutter_bedrock/core/di/injector.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/core/remote_config/config_key.dart';
import 'package:flutter_bedrock/core/remote_config/remote_config.dart';
import 'package:flutter_bedrock/core/remote_config/remote_config_source.dart';
import 'package:flutter_bedrock/core/review/review_prompter.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/demo/mock_remote_config_source.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/analytics_fakes.dart';
import '../../support/remote_config_fakes.dart';
import '../../support/review_fakes.dart';

const _allOn = {
  'ENABLE_ANALYTICS': 'true',
  'ANALYTICS_CONSENT_DEFAULT': 'true',
  'ENABLE_REMOTE_CONFIG': 'true',
  'ENABLE_IN_APP_REVIEW': 'true',
};

void main() {
  late KeyValueStore store;
  late AppLogger logger;
  late BaseApi api;
  late int sinkCalls;
  late int sourceCalls;
  late FakeReviewPlatform platform;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = await KeyValueStore.create();
    logger = quietLogger();
    api = BaseApi(Dio());
    sinkCalls = 0;
    sourceCalls = 0;
    platform = FakeReviewPlatform();
  });

  tearDown(() => getIt.reset());

  Future<void> register(
    Env env, {
    Future<List<AnalyticsSink>> Function(Env env)? sinks,
    RemoteConfigSource? Function(Env env, BaseApi api)? source,
  }) => registerProductServices(
    env: env,
    logger: logger,
    store: store,
    api: api,
    sinkFactory:
        sinks ??
        (_) async {
          sinkCalls++;
          return const [];
        },
    sourceFactory:
        source ??
        (_, _) {
          sourceCalls++;
          return null;
        },
    reviewPlatform: platform,
  );

  test('all off: no factory runs, nothing is registered or stored', () async {
    await register(Env.fromMap(Flavor.dev, const {}));
    expect(sinkCalls, 0);
    expect(sourceCalls, 0);
    expect(getIt.isRegistered<AnalyticsService>(), isFalse);
    expect(getIt.isRegistered<RemoteConfig>(), isFalse);
    expect(getIt.isRegistered<ReviewPrompter>(), isFalse);
    expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
    expect(platform.availabilityChecks, 0);
  });

  test('analytics on: factory sinks plus the debug sink outside prod', () async {
    final sink = RecordingAnalyticsSink();
    await register(
      Env.fromMap(Flavor.dev, _allOn),
      sinks: (_) async => [sink],
    );
    getIt<AnalyticsService>().log(const AnalyticsEvent('demo_event'));
    await Future<void>.delayed(Duration.zero);
    expect(sink.calls, ['event demo_event {}']);
    expect(logText(logger), contains('analytics: demo_event'));
  });

  test('analytics in prod: no debug sink, and a notice without sinks', () async {
    await register(
      Env.fromMap(Flavor.prod, const {
        'API_BASE_URL': 'https://api.example.com',
        ..._allOn,
      }),
    );
    getIt<AnalyticsService>().log(const AnalyticsEvent('demo_event'));
    await Future<void>.delayed(Duration.zero);
    final text = logText(logger);
    expect(text, isNot(contains('analytics: demo_event')));
    expect(text, contains('no AnalyticsSink is registered'));
  });

  test('a throwing sink factory leaves analytics off and logs', () async {
    await register(
      Env.fromMap(Flavor.dev, _allOn),
      sinks: (_) async => throw StateError('sdk broken'),
    );
    expect(getIt.isRegistered<AnalyticsService>(), isFalse);
    expect(logText(logger), contains('Analytics setup failed'));
  });

  test('remote config on: serves the factory source through the cache', () async {
    final source = FakeConfigSource()..next = {'flag': true};
    await register(Env.fromMap(Flavor.dev, _allOn), source: (_, _) => source);
    final config = getIt<RemoteConfig>();
    expect(config, isA<CachedRemoteConfig>());
    await config.start();
    expect(config.value(const ConfigKey<bool>('flag', false)), isTrue);
  });

  test('a throwing source factory leaves remote config off and logs', () async {
    await register(
      Env.fromMap(Flavor.dev, _allOn),
      source: (_, _) => throw StateError('sdk broken'),
    );
    expect(getIt.isRegistered<RemoteConfig>(), isFalse);
    expect(logText(logger), contains('Remote config setup failed'));
  });

  test('the default source is the demo one in mock mode only', () {
    expect(
      buildRemoteConfigSource(Env.fromMap(Flavor.dev, const {}), api),
      isA<MockRemoteConfigSource>(),
    );
    expect(
      buildRemoteConfigSource(
        Env.fromMap(Flavor.dev, const {
          'API_MODE': 'remote',
          'API_BASE_URL': 'https://api.example.com',
        }),
        api,
      ),
      isNull,
    );
  });

  test('review on: a policy prompter that records first launch', () async {
    await register(Env.fromMap(Flavor.dev, _allOn));
    expect(getIt<ReviewPrompter>(), isA<PolicyReviewPrompter>());
    expect(store.getString(PrefKeys.reviewFirstSeen), isNotNull);
  });
}
```

`test/demo/mock_remote_config_source_test.dart`:

```dart
import 'package:dio/dio.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_bedrock/demo/mock_dio_adapter.dart';
import 'package:flutter_bedrock/demo/mock_remote_config_source.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late MockBackend backend;
  late MockDioAdapter adapter;
  late MockRemoteConfigSource source;

  setUp(() {
    backend = MockBackend();
    adapter = MockDioAdapter(backend);
    source = MockRemoteConfigSource(
      BaseApi(
        Dio(BaseOptions(baseUrl: 'https://mock.bedrock.invalid'))
          ..httpClientAdapter = adapter,
      ),
    );
  });

  test('reads the demo backend values', () async {
    expect(await source.fetch(), {'items_create_enabled': true});
    backend.remoteConfig['items_create_enabled'] = false;
    expect(await source.fetch(), {'items_create_enabled': false});
  });

  test('an unreachable backend throws', () async {
    adapter.scenario = MockScenario.offline;
    await expectLater(source.fetch(), throwsA(isA<AppException>()));
  });
}
```

Add to `test/demo/mock_backend_test.dart` inside `main()`:

```dart
  test('serves remote config publicly and resets it', () async {
    final backend = MockBackend(requireAuth: true);
    final response = await backend.handle(method: 'GET', path: '/app/config');
    expect(response.statusCode, 200);
    expect(response.body, MockBackend.defaultRemoteConfig);

    backend.remoteConfig['items_create_enabled'] = false;
    backend.reset();
    expect(backend.remoteConfig, MockBackend.defaultRemoteConfig);
  });
```

If `AppException` lives at a different import path, find it with `grep -rn "class AppException" lib` and use that path.

- [ ] **Step 2: Run them to verify they fail**

Run: `flutter test --no-pub test/app/composition/product_services_test.dart test/demo`
Expected: compile errors (the new files and members do not exist).

- [ ] **Step 3: The demo endpoint** — in `lib/demo/mock_backend.dart`:

Add to `MockBackend`, after `GateScenario gateScenario = GateScenario.normal;`:

```dart

  /// What `GET /app/config` answers before any change (the remote-config
  /// demo, docs/product-services.md).
  static const Map<String, Object> defaultRemoteConfig = {
    'items_create_enabled': true,
  };

  /// What `GET /app/config` answers; Settings' "Dev: remote config hides
  /// New item" switch edits it.
  final Map<String, Object> remoteConfig = {...defaultRemoteConfig};

  void resetRemoteConfig() => remoteConfig
    ..clear()
    ..addAll(defaultRemoteConfig);
```

In `reset()`, after `gateScenario = GateScenario.normal;`, add `resetRemoteConfig();`.

In `handle`, directly after the `/app/version-policy` block (still before the auth check):

```dart
    if (path == '/app/config' && method == 'GET') {
      return MockResponse(200, Map<String, Object>.of(remoteConfig));
    }
```

`lib/demo/mock_remote_config_source.dart`:

```dart
import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/core/remote_config/remote_config_source.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/utils/typedefs.dart';

/// Mock mode only: reads `GET /app/config` from the demo backend, so the
/// remote-config fetch path runs without a real service. Public: it sends no
/// access token and never triggers a session refresh.
class MockRemoteConfigSource implements RemoteConfigSource {
  MockRemoteConfigSource(this._api);

  static const path = '/app/config';

  final BaseApi _api;

  @override
  Future<Map<String, Object?>> fetch() async {
    final result = await _api.get<Json>(
      path,
      headers: {...BaseApi.skipAuth, ...BaseApi.skipRefresh},
      parser: (json) => json,
    );
    return switch (result) {
      Success(:final value) => value,
      Failure(:final error) => throw error,
    };
  }
}
```

If `throw error` fails to analyze because `AppException` does not implement `Exception`/`Error`, wrap it: `throw StateError(error.runtimeType.toString())` and change the test to `throwsA(isA<StateError>())`.

- [ ] **Step 4: Providers** — in `lib/core/di/providers.dart`, add imports for `core/analytics/analytics_service.dart` and `core/review/review_prompter.dart`, and after `remoteConfigProvider`:

```dart

/// Analytics when `ENABLE_ANALYTICS` is on (registered by
/// `registerProductServices`); otherwise a service that does nothing.
final analyticsProvider = Provider<AnalyticsService>(
  (ref) => getIt.isRegistered<AnalyticsService>()
      ? getIt<AnalyticsService>()
      : const DisabledAnalyticsService(),
);

/// In-app review when `ENABLE_IN_APP_REVIEW` is on; otherwise a prompter
/// that never asks.
final reviewPrompterProvider = Provider<ReviewPrompter>(
  (ref) => getIt.isRegistered<ReviewPrompter>()
      ? getIt<ReviewPrompter>()
      : const DisabledReviewPrompter(),
);
```

- [ ] **Step 5: Composition** — `lib/app/composition/product_services.dart`:

```dart
import 'package:flutter_bedrock/core/analytics/analytics_service.dart';
import 'package:flutter_bedrock/core/analytics/analytics_sink.dart';
import 'package:flutter_bedrock/core/analytics/debug_analytics_sink.dart';
import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/di/injector.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/core/remote_config/remote_config.dart';
import 'package:flutter_bedrock/core/remote_config/remote_config_source.dart';
import 'package:flutter_bedrock/core/review/review_platform.dart';
import 'package:flutter_bedrock/core/review/review_policy.dart';
import 'package:flutter_bedrock/core/review/review_prompter.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/demo/mock_remote_config_source.dart';

/// Builds the analytics sinks. Called only when `ENABLE_ANALYTICS=true`.
///
/// The template ships none. To add Firebase Analytics or another backend,
/// initialise its SDK here and return its sink — a copy-paste example is in
/// docs/product-services.md. Initialising inside this function keeps the
/// SDK off while the flag is off. Dev and staging also log every event
/// (`DebugAnalyticsSink`).
Future<List<AnalyticsSink>> buildAnalyticsSinks(Env env) async => const [];

/// Where remote config values come from. Called only when
/// `ENABLE_REMOTE_CONFIG=true`. `null` means cached values and defaults
/// only. Mock mode reads the demo backend; replace the remote branch with
/// your source (docs/product-services.md).
RemoteConfigSource? buildRemoteConfigSource(Env env, BaseApi api) =>
    env.apiMode == ApiMode.mock ? MockRemoteConfigSource(api) : null;

/// Registers analytics, remote config and in-app review in [getIt] for the
/// flags that are on. A factory that throws is logged and leaves its service
/// off; startup continues. Off services are never constructed, so they read
/// and write nothing.
Future<void> registerProductServices({
  required Env env,
  required AppLogger logger,
  required KeyValueStore store,
  required BaseApi api,
  Future<List<AnalyticsSink>> Function(Env env) sinkFactory =
      buildAnalyticsSinks,
  RemoteConfigSource? Function(Env env, BaseApi api) sourceFactory =
      buildRemoteConfigSource,
  ReviewPlatform reviewPlatform = const InAppReviewPlatform(),
}) async {
  final capabilities = env.capabilities;

  if (capabilities.analytics) {
    try {
      final sinks = await sinkFactory(env);
      if (sinks.isEmpty && env.flavor.isProd) {
        logger.info(
          'ENABLE_ANALYTICS is on but no AnalyticsSink is registered '
          '(lib/app/composition/product_services.dart).',
        );
      }
      getIt.registerSingleton<AnalyticsService>(
        SinkAnalyticsService(
          sinks: [
            ...sinks,
            if (!env.flavor.isProd) DebugAnalyticsSink(logger),
          ],
          store: store,
          logger: logger,
          consentDefault: env.analyticsConsentDefault,
        ),
      );
    } on Object catch (error, stack) {
      logger.handle(
        error,
        stack,
        message: 'Analytics setup failed; continuing without it',
      );
    }
  }

  if (capabilities.remoteConfig) {
    try {
      getIt.registerSingleton<RemoteConfig>(
        CachedRemoteConfig(
          store: store,
          logger: logger,
          source: sourceFactory(env, api),
          refreshInterval: env.remoteConfigRefreshInterval,
        ),
      );
    } on Object catch (error, stack) {
      logger.handle(
        error,
        stack,
        message: 'Remote config setup failed; continuing with defaults',
      );
    }
  }

  if (capabilities.inAppReview) {
    getIt.registerSingleton<ReviewPrompter>(
      PolicyReviewPrompter(
        policy: ReviewPolicy(
          minDaysInstalled: env.reviewMinDays,
          minSignificantEvents: env.reviewMinEvents,
          cooldownDays: env.reviewCooldownDays,
        ),
        platform: reviewPlatform,
        store: store,
        logger: logger,
      ),
    );
  }
}
```

Note: `lib/app/composition` may import `lib/demo` (as `app.dart` already does); `lib/core` must not.

- [ ] **Step 6: Dispose** — in `lib/core/di/injector.dart`, import `core/remote_config/remote_config.dart` and add to `disposeDependencies()` before `await getIt.reset();`:

```dart
  if (getIt.isRegistered<RemoteConfig>()) {
    final config = getIt<RemoteConfig>();
    if (config is CachedRemoteConfig) await config.dispose();
  }
```

- [ ] **Step 7: Bootstrap** — in `lib/bootstrap.dart`, import `app/composition/product_services.dart` and, directly after `await registerCrashTransports(logger, env);`:

```dart
      // Analytics, remote config and in-app review (docs/product-services.md).
      // Each factory runs only when its flag is on.
      await registerProductServices(
        env: env,
        logger: logger,
        store: getIt<KeyValueStore>(),
        api: getIt<BaseApi>(),
      );
```

Add a line to the numbered list in the `bootstrap` doc comment, after item 3: `/// 3b. Register the opt-in product services (only those whose flag is on).`

- [ ] **Step 8: Integration launch** — in `integration_test/bedrock_test.dart`, import `package:flutter_bedrock/app/composition/product_services.dart`. In `launch`, after the two `store.remove(PrefKeys.appGate...)` lines:

```dart
    // Product services start every flow clean too: no consent choice,
    // cached config or review counts from an earlier flow.
    for (final key in [
      PrefKeys.analyticsConsent,
      PrefKeys.remoteConfigValues,
      PrefKeys.remoteConfigFetchedAt,
      PrefKeys.reviewFirstSeen,
      PrefKeys.reviewSignificantEvents,
      PrefKeys.reviewLastRequested,
    ]) {
      await store.remove(key);
    }
    await registerProductServices(
      env: env,
      logger: getIt<AppLogger>(),
      store: store,
      api: getIt<BaseApi>(),
    );
```

- [ ] **Step 9: Run the tests to verify they pass**

Run: `flutter test --no-pub test/app/composition test/demo test/core`
Expected: all pass.

Run: `dart run tool/check_architecture.dart`
Expected: passes.

- [ ] **Step 10: Full suite, analyze and commit**

Run: `flutter test --no-pub`
Expected: 0 failures (the services are registered only by bootstrap and the integration `launch`, so widget tests are unaffected).

Run: `flutter analyze --fatal-infos --fatal-warnings`
Expected: No issues found.

```bash
git add lib/app/composition/product_services.dart lib/demo lib/core/di lib/bootstrap.dart integration_test/bedrock_test.dart test/app/composition/product_services_test.dart test/demo
git -c core.hooksPath=.githooks commit -m "feat: register product services and serve demo remote config" -m "Co-Authored-By: Claude <model> <noreply@anthropic.com>"
```

---

### Task 8: App lifecycle wiring

**Files:**
- Modify: `lib/app/app.dart`
- Test: `test/app/product_services_lifecycle_test.dart`, `test/features/app_gate/presentation/app_gate_test.dart` (extend the Reset demo test)

**Interfaces:**
- Consumes: `analyticsProvider`, `remoteConfigProvider` (Tasks 4, 7); `ScreenViewTracker` (Task 3); `AnalyticsUserBinding` (Task 3); `MockBackend.resetRemoteConfig()`, `MockBackend.defaultRemoteConfig` (Task 7); `RecordingAnalyticsService` (Task 2); `pumpRouter`.
- Produces: `App` starts the tracker (analytics on), the user binding (analytics and auth on) and `remoteConfig.start()` (remote config on) after the first frame; calls `remoteConfig.onResume()` on resume; Reset demo also resets the demo config and forces a refresh.

- [ ] **Step 1: Write the failing tests** — `test/app/product_services_lifecycle_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/app/app.dart';
import 'package:flutter_bedrock/app/router/app_router.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/remote_config/config_key.dart';
import 'package:flutter_bedrock/core/remote_config/remote_config.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_scaffold/app_scaffold.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/analytics_fakes.dart';
import '../support/fakes.dart';
import '../support/pump_router.dart';

class _RecordingRemoteConfig implements RemoteConfig {
  final calls = <String>[];

  @override
  bool get isEnabled => true;

  @override
  T value<T extends Object>(ConfigKey<T> key) => key.defaultValue;

  @override
  Stream<Set<String>> get changes => const Stream.empty();

  @override
  Future<void> start() async => calls.add('start');

  @override
  Future<void> onResume() async => calls.add('resume');

  @override
  Future<void> refresh({bool force = false}) async => calls.add('refresh');
}

class _MemoryStorage extends SecureStorage {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
}

void main() {
  testWidgets('analytics on: App reports screen views', (tester) async {
    final analytics = RecordingAnalyticsService();
    final router = await pumpRouter(
      tester,
      null,
      overrides: [analyticsProvider.overrideWithValue(analytics)],
    );
    expect(analytics.screens, ['/home']);
    router.go('/settings');
    await tester.pumpAndSettle();
    expect(analytics.screens, ['/home', '/settings']);
  });

  testWidgets('analytics and auth on: App keeps the user id in step', (
    tester,
  ) async {
    final analytics = RecordingAnalyticsService();
    final session = SessionManager(_MemoryStorage());
    await pumpRouter(
      tester,
      null,
      authEnabled: true,
      session: session,
      overrides: [analyticsProvider.overrideWithValue(analytics)],
    );
    await session.markAuthenticated(sessionToken: 'a', user: fakeUser);
    await tester.pumpAndSettle();
    expect(analytics.userIds.last, 'u1');
  });

  testWidgets('auth off: no user id is ever set', (tester) async {
    final analytics = RecordingAnalyticsService();
    await pumpRouter(
      tester,
      null,
      overrides: [analyticsProvider.overrideWithValue(analytics)],
    );
    expect(analytics.userIds, isEmpty);
  });

  testWidgets('remote config on: App starts it and refreshes on resume', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final store = await KeyValueStore.create();
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) =>
              const AppScaffold(title: 'Probe', body: Text('probe')),
        ),
      ],
    );
    addTearDown(router.dispose);
    final config = _RecordingRemoteConfig();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          keyValueStoreProvider.overrideWithValue(store),
          goRouterProvider.overrideWithValue(router),
          remoteConfigProvider.overrideWithValue(config),
        ],
        child: const App(),
      ),
    );
    await tester.pump();
    expect(config.calls, ['start']);

    [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ].forEach(tester.binding.handleAppLifecycleStateChanged);
    await tester.pump();
    expect(config.calls, ['start', 'resume']);
  });
}
```

In `test/features/app_gate/presentation/app_gate_test.dart`, in `'Reset demo sets the scenario back to normal and re-checks'`, change the first line to

```dart
    final backend = MockBackend()
      ..gateScenario = GateScenario.maintenance
      ..remoteConfig['items_create_enabled'] = false;
```

and add after `expect(backend.gateScenario, GateScenario.normal);`:

```dart
    expect(backend.remoteConfig, MockBackend.defaultRemoteConfig);
```

- [ ] **Step 2: Run them to verify they fail**

Run: `flutter test --no-pub test/app/product_services_lifecycle_test.dart test/features/app_gate/presentation/app_gate_test.dart`
Expected: the lifecycle tests fail (no screens, no `start`), and the Reset demo test fails on `remoteConfig`.

- [ ] **Step 3: Wire `App`** — in `lib/app/app.dart`:

Add imports (sorted into the block):

```dart
import 'package:flutter_bedrock/app/router/screen_view_tracker.dart';
import 'package:flutter_bedrock/core/analytics/analytics_user_binding.dart';
```

Add fields to `_AppState` after `PushTapRouter? _pushTaps;`:

```dart
  ScreenViewTracker? _screenViews;
  AnalyticsUserBinding? _analyticsUser;
```

In the lifecycle listener's `onResume`, add as the last statement:

```dart
        unawaited(ref.read(remoteConfigProvider).onResume());
```

Replace the post-frame line

```dart
    WidgetsBinding.instance.addPostFrameCallback((_) => _startPush());
```

with

```dart
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startPush();
      _startProductServices();
    });
```

Add the method after `_initPush`:

```dart
  /// Analytics and remote config start after the first frame, like push, so
  /// the router has its first location and startup never waits on a fetch.
  /// Off services (the disabled implementations) start nothing.
  void _startProductServices() {
    if (!mounted) return;
    final analytics = ref.read(analyticsProvider);
    if (analytics.isEnabled) {
      _screenViews = ScreenViewTracker(
        router: ref.read(goRouterProvider),
        analytics: analytics,
      )..start();
      if (ref.read(authEnabledProvider)) {
        _analyticsUser = AnalyticsUserBinding(
          session: ref.read(sessionManagerProvider),
          analytics: analytics,
        )..start();
      }
    }
    final config = ref.read(remoteConfigProvider);
    if (config.isEnabled) unawaited(config.start());
  }
```

In `dispose()`, before `_pushTaps?.dispose();`:

```dart
    _screenViews?.dispose();
    _analyticsUser?.dispose();
```

In `build`, extend `resetDemo`'s body after `backend.gateScenario = GateScenario.normal;`:

```dart
            backend.resetRemoteConfig();
            unawaited(ref.read(remoteConfigProvider).refresh(force: true));
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `flutter test --no-pub test/app test/features/app_gate`
Expected: all pass, including `test/app/reachability_lifecycle_test.dart` (unchanged: with no override, `remoteConfigProvider` is `DefaultsRemoteConfig`, whose `onResume` does nothing).

- [ ] **Step 5: Full suite, analyze and commit**

Run: `flutter test --no-pub`
Expected: 0 failures.

Run: `flutter analyze --fatal-infos --fatal-warnings`
Expected: No issues found.

```bash
git add lib/app/app.dart test/app/product_services_lifecycle_test.dart test/features/app_gate/presentation/app_gate_test.dart
git -c core.hooksPath=.githooks commit -m "feat: start analytics and remote config with the app" -m "Co-Authored-By: Claude <model> <noreply@anthropic.com>"
```

---

### Task 9: Items as the worked example

**Files:**
- Create: `lib/features/items/analytics/items_events.dart`
- Create: `lib/features/items/config/items_config.dart`
- Modify: `lib/features/items/presentation/screens/items_screen.dart`
- Modify: `lib/features/items/presentation/screens/item_form_screen.dart`
- Test: `test/features/items/items_product_services_test.dart`

**Interfaces:**
- Consumes: `AnalyticsEvent`, `AnalyticsScrubber.isValidName` (Task 2); `ConfigKey`, `WatchConfig`, `CachedRemoteConfig` (Task 4); `analyticsProvider`, `reviewPrompterProvider`, `remoteConfigProvider` (Tasks 4, 7); `MockBackend.defaultRemoteConfig` (Task 7); `RecordingAnalyticsService`, `RecordingReviewPrompter`, `FakeConfigSource`, `storeWithConfig`, `quietLogger` (test support); `pumpRouter`.
- Produces: `abstract final class ItemsEvents { static AnalyticsEvent created({required String status}); }` (`item_created`, param `status`); `abstract final class ItemsConfig { static const ConfigKey<bool> createEnabled; }` (`items_create_enabled`, default `true`).

- [ ] **Step 1: Write the failing tests** — `test/features/items/items_product_services_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/app/router/routes.dart';
import 'package:flutter_bedrock/core/analytics/analytics_scrubber.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/remote_config/config_key.dart';
import 'package:flutter_bedrock/core/remote_config/remote_config.dart';
import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_bedrock/features/items/analytics/items_events.dart';
import 'package:flutter_bedrock/features/items/config/items_config.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/analytics_fakes.dart';
import '../../support/pump_router.dart';
import '../../support/remote_config_fakes.dart';
import '../../support/review_fakes.dart';

void main() {
  test('the declared event and key follow the naming rules', () {
    final event = ItemsEvents.created(status: 'active');
    expect(AnalyticsScrubber.isValidName(event.name), isTrue);
    expect(event.params.keys.every(AnalyticsScrubber.isValidName), isTrue);
    expect(ConfigKey.isValidName(ItemsConfig.createEnabled.name), isTrue);
  });

  test('the demo backend serves the key with its default', () {
    expect(
      MockBackend.defaultRemoteConfig[ItemsConfig.createEnabled.name],
      ItemsConfig.createEnabled.defaultValue,
    );
  });

  testWidgets('remote config can hide New item, and bring it back live', (
    tester,
  ) async {
    final source = FakeConfigSource()
      ..next = {ItemsConfig.createEnabled.name: false};
    final config = CachedRemoteConfig(
      store: await storeWithConfig(),
      logger: quietLogger(),
      source: source,
    );
    addTearDown(config.dispose);
    await pumpRouter(
      tester,
      Routes.home,
      overrides: [remoteConfigProvider.overrideWithValue(config)],
    );
    // App fetched after the first frame.
    expect(source.calls, 1);
    expect(find.text('New item'), findsNothing);

    source.next = {ItemsConfig.createEnabled.name: true};
    await config.refresh(force: true);
    await tester.pumpAndSettle();
    expect(find.text('New item'), findsOneWidget);
  });

  testWidgets('saving a new item logs it and may ask for a review', (
    tester,
  ) async {
    final analytics = RecordingAnalyticsService();
    final review = RecordingReviewPrompter();
    await pumpRouter(
      tester,
      Routes.itemNew,
      overrides: [
        analyticsProvider.overrideWithValue(analytics),
        reviewPrompterProvider.overrideWithValue(review),
      ],
    );
    await tester.enterText(find.byType(TextFormField).first, 'Lamp shade');
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(analytics.events, [ItemsEvents.created(status: 'active')]);
    expect(review.calls, ['record', 'maybe']);
  });

  testWidgets('editing an item neither logs nor asks', (tester) async {
    final analytics = RecordingAnalyticsService();
    final review = RecordingReviewPrompter();
    await pumpRouter(
      tester,
      Routes.itemEditPath('1'),
      overrides: [
        analyticsProvider.overrideWithValue(analytics),
        reviewPrompterProvider.overrideWithValue(review),
      ],
    );
    await tester.enterText(find.byType(TextFormField).first, 'Desk lamp 2');
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(analytics.events, isEmpty);
    expect(review.calls, isEmpty);
  });
}
```

The `analytics` override also makes `App` start its screen-view tracker; that is harmless here (only `events` is asserted).

- [ ] **Step 2: Run them to verify they fail**

Run: `flutter test --no-pub test/features/items/items_product_services_test.dart`
Expected: compile errors (`items_events.dart`, `items_config.dart` do not exist).

- [ ] **Step 3: Declare the event and the key**

`lib/features/items/analytics/items_events.dart`:

```dart
import 'package:flutter_bedrock/core/analytics/analytics_event.dart';

/// Everything the Items feature reports to analytics
/// (docs/product-services.md). Add a named constructor per event; keep
/// params free of personal data.
abstract final class ItemsEvents {
  /// A new item was saved. [status] is `active` or `archived`.
  static AnalyticsEvent created({required String status}) =>
      AnalyticsEvent('item_created', {'status': status});
}
```

`lib/features/items/config/items_config.dart`:

```dart
import 'package:flutter_bedrock/core/remote_config/config_key.dart';

/// The Items feature's remote-config keys (docs/product-services.md).
abstract final class ItemsConfig {
  /// Shows the Items list's "New item" button. The demo flips it with
  /// Settings' "Dev: remote config hides New item".
  static const createEnabled = ConfigKey<bool>('items_create_enabled', true);
}
```

- [ ] **Step 4: Use them**

In `lib/features/items/presentation/screens/items_screen.dart`, import `core/remote_config/config_value_provider.dart` and `features/items/config/items_config.dart`, and replace

```dart
            AppButton(
              label: l.itemsNew,
              onPressed: () => context.pushNamed(Routes.itemNewName),
            ),
            const SizedBox(height: AppSpacing.md),
```

with

```dart
            if (ref.watchConfig(ItemsConfig.createEnabled)) ...[
              AppButton(
                label: l.itemsNew,
                onPressed: () => context.pushNamed(Routes.itemNewName),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
```

In `lib/features/items/presentation/screens/item_form_screen.dart`, import `dart:async`, `core/di/providers.dart` and `features/items/analytics/items_events.dart`, and change the `Success()` branch of `_save` to:

```dart
      case Success():
        if (widget.item == null) {
          ref.read(analyticsProvider).log(ItemsEvents.created(status: _status));
          final review = ref.read(reviewPrompterProvider);
          unawaited(
            review.recordSignificantEvent().then(
              (_) => review.maybeRequestReview(),
            ),
          );
        }
        ref.invalidate(itemsListProvider);
        final item = widget.item;
        if (item != null) ref.invalidate(itemProvider(item.id));
        context.popOrGoHome(true);
```

- [ ] **Step 5: Run the tests to verify they pass**

Run: `flutter test --no-pub test/features/items`
Expected: all pass (existing Items tests are unchanged: with no override, `items_create_enabled` reads its default `true`).

- [ ] **Step 6: Architecture check, full suite, analyze, commit**

Run: `dart run tool/check_architecture.dart`
Expected: passes (Items imports core only).

Run: `flutter test --no-pub`
Expected: 0 failures. Screen goldens of the Items list are unchanged (the button still shows by default).

Run: `flutter analyze --fatal-infos --fatal-warnings`
Expected: No issues found.

```bash
git add lib/features/items test/features/items/items_product_services_test.dart
git -c core.hooksPath=.githooks commit -m "feat: use analytics, remote config and review in Items" -m "Co-Authored-By: Claude <model> <noreply@anthropic.com>"
```

---

### Task 10: Settings controls and strings

**Files:**
- Modify: `lib/app/screens/settings_screen.dart`
- Modify: `lib/l10n/app_en.arb`, `lib/l10n/app_ms.arb`, `lib/l10n/app_zh.arb`; regenerate `lib/l10n/generated/`
- Test: `test/app/screens/settings_screen_test.dart`

**Interfaces:**
- Consumes: `analyticsProvider`, `reviewPrompterProvider`, `remoteConfigProvider` (Tasks 4, 7); `appStoreUrlProvider`, `storeLauncherProvider` (Task 6); `ItemsConfig.createEnabled` (Task 9); `MockBackend.remoteConfig` (Task 7); `RecordingAnalyticsService`, `RecordingReviewPrompter`, `quietLogger`, `storeWithConfig` (test support); `pumpRouter`.
- Produces: ARB keys `settingsShareUsage`, `settingsShareUsageHint`, `settingsRateApp`, `settingsDevRemoteConfig`; Settings rows "Share usage data", "Rate this app", "Dev: remote config hides New item".

- [ ] **Step 1: Write the failing tests** — add to `test/app/screens/settings_screen_test.dart`.

New imports (sorted into the existing block):

```dart
import 'package:flutter_bedrock/app/router/routes.dart';
import 'package:flutter_bedrock/core/remote_config/config_key.dart';
import 'package:flutter_bedrock/core/remote_config/remote_config.dart';
import 'package:flutter_bedrock/core/remote_config/remote_config_source.dart';
import 'package:flutter_bedrock/core/store/store_launcher.dart';
import 'package:flutter_bedrock/features/items/config/items_config.dart';

import '../../support/analytics_fakes.dart';
import '../../support/pump_router.dart';
import '../../support/remote_config_fakes.dart';
import '../../support/review_fakes.dart';
```

New top-level helpers (above `void main()`):

```dart
class _RecordingRemoteConfig implements RemoteConfig {
  final calls = <String>[];

  @override
  bool get isEnabled => true;

  @override
  T value<T extends Object>(ConfigKey<T> key) => key.defaultValue;

  @override
  Stream<Set<String>> get changes => const Stream.empty();

  @override
  Future<void> start() async {}

  @override
  Future<void> onResume() async {}

  @override
  Future<void> refresh({bool force = false}) async =>
      calls.add('refresh force=$force');
}

/// Reads the demo backend directly, as the mock source does over HTTP.
class _BackendSource implements RemoteConfigSource {
  _BackendSource(this.backend);

  final MockBackend backend;

  @override
  Future<Map<String, Object?>> fetch() async => Map.of(backend.remoteConfig);
}

Finder _switchLabelled(String label) => find.descendant(
  of: find.widgetWithText(AppSwitch, label),
  matching: find.byType(Switch),
);
```

New tests inside `main()`:

```dart
  testWidgets('Share usage data shows only with analytics on', (tester) async {
    await pump(tester);
    expect(find.text('Share usage data'), findsNothing);
  });

  testWidgets('Share usage data turns consent off and on', (tester) async {
    final analytics = RecordingAnalyticsService();
    await pump(
      tester,
      extra: [analyticsProvider.overrideWithValue(analytics)],
    );
    expect(find.text('Share usage data'), findsOneWidget);
    expect(
      find.text('Anonymous usage statistics help improve the app.'),
      findsOneWidget,
    );
    final toggle = _switchLabelled('Share usage data');
    expect(tester.widget<Switch>(toggle).value, isTrue);

    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(analytics.consented, isFalse);
    expect(tester.widget<Switch>(toggle).value, isFalse);
  });

  testWidgets('Rate this app opens the store link, never the prompt', (
    tester,
  ) async {
    final review = RecordingReviewPrompter();
    final launched = <Uri>[];
    final url = Uri.parse('https://play.google.com/store/apps/details?id=x');
    await pump(
      tester,
      extra: [
        reviewPrompterProvider.overrideWithValue(review),
        appStoreUrlProvider.overrideWithValue(url),
        storeLauncherProvider.overrideWithValue(
          (uri) async => launched.add(uri),
        ),
      ],
    );
    await tester.ensureVisible(find.text('Rate this app'));
    await tester.tap(find.text('Rate this app'));
    await tester.pump();
    expect(launched, [url]);
    expect(review.calls, isEmpty);
  });

  testWidgets('Rate this app needs review on and a store link', (
    tester,
  ) async {
    await pump(
      tester,
      extra: [
        reviewPrompterProvider.overrideWithValue(RecordingReviewPrompter()),
      ],
    );
    expect(find.text('Rate this app'), findsNothing);
  });

  testWidgets('Rate this app is hidden with review off', (tester) async {
    await pump(
      tester,
      extra: [
        appStoreUrlProvider.overrideWithValue(Uri.parse('https://x.test/a')),
      ],
    );
    expect(find.text('Rate this app'), findsNothing);
  });

  testWidgets('the remote-config dev switch edits the demo and refreshes', (
    tester,
  ) async {
    final backend = MockBackend();
    final config = _RecordingRemoteConfig();
    await pump(
      tester,
      backend: backend,
      extra: [remoteConfigProvider.overrideWithValue(config)],
    );
    const label = 'Dev: remote config hides New item';
    final toggle = _switchLabelled(label);
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pump();
    expect(backend.remoteConfig[ItemsConfig.createEnabled.name], isFalse);
    expect(config.calls, ['refresh force=true']);

    await tester.tap(toggle);
    await tester.pump();
    expect(backend.remoteConfig[ItemsConfig.createEnabled.name], isTrue);
  });

  testWidgets('no remote-config dev switch without remote config', (
    tester,
  ) async {
    await pump(tester, backend: MockBackend());
    expect(find.text('Dev: remote config hides New item'), findsNothing);
  });

  testWidgets('the dev switch hides New item without a restart', (
    tester,
  ) async {
    final backend = MockBackend();
    final config = CachedRemoteConfig(
      store: await storeWithConfig(),
      logger: quietLogger(),
      source: _BackendSource(backend),
    );
    addTearDown(config.dispose);
    final router = await pumpRouter(
      tester,
      Routes.settings,
      overrides: [
        mockBackendProvider.overrideWithValue(backend),
        remoteConfigProvider.overrideWithValue(config),
      ],
    );
    final toggle = _switchLabelled('Dev: remote config hides New item');
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();

    router.go(Routes.home);
    await tester.pumpAndSettle();
    expect(find.text('New item'), findsNothing);
  });
```

`pump(...)` is the helper already at the top of `main()`; it takes `backend` and `extra`.

- [ ] **Step 2: Run them to verify they fail**

Run: `flutter test --no-pub test/app/screens/settings_screen_test.dart`
Expected: the new tests fail (no rows; the strings do not exist yet).

- [ ] **Step 3: Add the strings**

`lib/l10n/app_en.arb` — after the `@settingsDevUnreachable` entry (mind the comma on the previous closing brace):

```json
  "settingsShareUsage": "Share usage data",
  "@settingsShareUsage": {
    "description": "Settings switch for analytics consent. Shown only when analytics is enabled."
  },
  "settingsShareUsageHint": "Anonymous usage statistics help improve the app.",
  "@settingsShareUsageHint": {
    "description": "Explanation under the Share usage data switch."
  },
  "settingsRateApp": "Rate this app",
  "@settingsRateApp": {
    "description": "Settings row that opens the app's store listing so the user can leave a rating."
  },
  "settingsDevRemoteConfig": "Dev: remote config hides New item",
  "@settingsDevRemoteConfig": {
    "description": "Mock-only Settings switch that makes the demo remote config hide the Items list's New item button."
  }
```

`lib/l10n/app_ms.arb` — after `settingsDevUnreachable`:

```json
  "settingsShareUsage": "Kongsi data penggunaan",
  "settingsShareUsageHint": "Statistik penggunaan tanpa nama membantu menambah baik aplikasi.",
  "settingsRateApp": "Nilai aplikasi ini",
  "settingsDevRemoteConfig": "Dev: konfigurasi jauh sembunyikan Item baharu"
```

`lib/l10n/app_zh.arb` — after `settingsDevUnreachable`:

```json
  "settingsShareUsage": "共享使用数据",
  "settingsShareUsageHint": "匿名使用统计有助于改进应用。",
  "settingsRateApp": "为此应用评分",
  "settingsDevRemoteConfig": "开发:远程配置隐藏新建物品"
```

Run: `flutter gen-l10n`
Expected: `lib/l10n/generated/` gains the four getters. If `git diff --stat lib/l10n/generated` shows CRLF-only churn in untouched files, restore those with `git checkout -- <file>`.

- [ ] **Step 4: Build the rows** — in `lib/app/screens/settings_screen.dart`:

Add imports (sorted into the block):

```dart
import 'package:flutter_bedrock/core/analytics/analytics_service.dart';
import 'package:flutter_bedrock/core/store/store_launcher.dart';
import 'package:flutter_bedrock/features/items/config/items_config.dart';
import 'package:flutter_bedrock/shared/widgets/app_list_tile/app_list_tile.dart';
```

In `SettingsScreen.build`, after `final locale = ref.watch(localeControllerProvider);`:

```dart
    final analytics = ref.watch(analyticsProvider);
    final review = ref.watch(reviewPrompterProvider);
    final storeUrl = ref.watch(appStoreUrlProvider);
    final remoteConfig = ref.watch(remoteConfigProvider);
```

After the language `AppDropdownField<String>(...)` (before `if (authEnabled) ...[`):

```dart
          if (analytics.isEnabled) ...[
            const SizedBox(height: AppSpacing.lg),
            _UsageConsent(analytics: analytics),
          ],
          if (review.isEnabled && storeUrl != null) ...[
            const SizedBox(height: AppSpacing.sm),
            AppListTile(
              title: l.settingsRateApp,
              onTap: () => ref.read(storeLauncherProvider)(storeUrl),
            ),
          ],
```

After the `_ReachabilitySimulator` block:

```dart
          if (backend != null && remoteConfig.isEnabled) ...[
            const SizedBox(height: AppSpacing.lg),
            _RemoteConfigSimulator(backend: backend),
          ],
```

Add the two widgets at the end of the file:

```dart
/// Analytics consent. The service persists the choice; this rebuilds to
/// show it.
class _UsageConsent extends StatefulWidget {
  const _UsageConsent({required this.analytics});

  final AnalyticsService analytics;

  @override
  State<_UsageConsent> createState() => _UsageConsentState();
}

class _UsageConsentState extends State<_UsageConsent> {
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSwitch(
          label: l.settingsShareUsage,
          value: widget.analytics.consented,
          onChanged: (value) async {
            await widget.analytics.setConsent(value: value);
            if (mounted) setState(() {});
          },
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          l.settingsShareUsageHint,
          style: context.appText.bodySmall.copyWith(
            color: context.appColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

/// Mock backend only: flips the demo remote config so the Items list's New
/// item button disappears (and comes back) without a restart.
class _RemoteConfigSimulator extends ConsumerStatefulWidget {
  const _RemoteConfigSimulator({required this.backend});

  final MockBackend backend;

  @override
  ConsumerState<_RemoteConfigSimulator> createState() =>
      _RemoteConfigSimulatorState();
}

class _RemoteConfigSimulatorState
    extends ConsumerState<_RemoteConfigSimulator> {
  @override
  Widget build(BuildContext context) {
    final key = ItemsConfig.createEnabled.name;
    return AppSwitch(
      label: context.l10n.settingsDevRemoteConfig,
      value: widget.backend.remoteConfig[key] == false,
      onChanged: (hide) {
        setState(() => widget.backend.remoteConfig[key] = !hide);
        unawaited(ref.read(remoteConfigProvider).refresh(force: true));
      },
    );
  }
}
```

- [ ] **Step 5: Run the tests to verify they pass**

Run: `flutter test --no-pub test/app/screens test/l10n_test.dart`
Expected: all pass (including the existing "dev switch makes the mock backend unreachable" test: with no overrides there is still only one `AppSwitch`).

- [ ] **Step 6: Large text check** — run the existing Settings large-text test (`textScale` in the `pump` helper) if there is one; otherwise add:

```dart
  testWidgets('the new rows fit at 2x text', (tester) async {
    await pump(
      tester,
      textScale: 2,
      backend: MockBackend(),
      extra: [
        analyticsProvider.overrideWithValue(RecordingAnalyticsService()),
        reviewPrompterProvider.overrideWithValue(RecordingReviewPrompter()),
        appStoreUrlProvider.overrideWithValue(Uri.parse('https://x.test/a')),
        remoteConfigProvider.overrideWithValue(_RecordingRemoteConfig()),
      ],
    );
    expect(tester.takeException(), isNull);
  });
```

Run: `flutter test --no-pub test/app/screens/settings_screen_test.dart`
Expected: all pass.

- [ ] **Step 7: Full suite, analyze, commit**

Run: `flutter test --no-pub`
Expected: 0 failures. Settings goldens unchanged (no service is registered in the golden harness).

Run: `flutter analyze --fatal-infos --fatal-warnings` and `dart run tool/check_architecture.dart`
Expected: both clean.

```bash
git add lib/app/screens/settings_screen.dart lib/l10n test/app/screens/settings_screen_test.dart
git -c core.hooksPath=.githooks commit -m "feat: add usage consent, Rate this app and the remote-config dev switch" -m "Co-Authored-By: Claude <model> <noreply@anthropic.com>"
```

---

### Task 11: Emulator flow for remote config

**Files:**
- Modify: `integration_test/bedrock_test.dart`
- Modify: `.github/workflows/ci.yml` (comment "seven" → "eight" only), `docs/testing.md`, `docs/ci-cd.md` (flow count)

**Interfaces:**
- Consumes: `launch` with `registerProductServices` (Task 7); the Settings rows (Task 10); `.env.dev` with all three services on (Task 1).
- Produces: an eighth flow, `'remote config hides New item until the dev switch is turned off'`; a `switchLabelled(String label)` finder used by the offline-banner flow and the new flow.

Background: `launch` loads `.env.dev`, which now turns analytics, remote config and review on, so Settings shows more than one `AppSwitch` ("Share usage data", the reachability switch, the remote-config switch). The offline-banner flow finds its switch with `find.byType(AppSwitch)` and would match several; it must find the switch by its label.

- [ ] **Step 1: Add the finder** — inside `main()` of `integration_test/bedrock_test.dart`, next to the `tap` helper:

```dart
  /// The [Switch] inside the [AppSwitch] labelled [label]. Tap the Switch
  /// itself: the centre of an AppSwitch row is its label.
  Finder switchLabelled(String label) => find.descendant(
    of: find.widgetWithText(AppSwitch, label),
    matching: find.byType(Switch),
  );
```

- [ ] **Step 2: Fix the offline-banner flow** — in `'an unreachable backend shows the offline banner'`, replace

```dart
    final simulate = find.descendant(
      of: find.byType(AppSwitch),
      matching: find.byType(Switch),
    );
```

with

```dart
    final simulate = switchLabelled('Dev: simulate unreachable backend');
```

- [ ] **Step 3: Add the flow** — at the end of `main()`:

```dart
  testWidgets('remote config hides New item until the dev switch is turned off', (
    tester,
  ) async {
    await launch(tester);
    await settleOn(tester, find.text('New item'));
    expect(find.text('New item'), findsOneWidget);

    final hide = switchLabelled('Dev: remote config hides New item');
    await tap(tester, find.text('Settings'));
    await tap(tester, hide);
    await tap(tester, find.text('Items'));
    await settleOn(tester, find.text('New item'), gone: true);
    expect(find.text('New item'), findsNothing);

    await tap(tester, find.text('Settings'));
    await tap(tester, hide);
    await tap(tester, find.text('Items'));
    await settleOn(tester, find.text('New item'));
    expect(find.text('New item'), findsOneWidget);
  });
```

`find.text('Items')` on the Settings page matches only the bottom-navigation label (the Items app bar title is offstage). If the analyzer or the run reports more than one match, use `find.text('Items').last`.

- [ ] **Step 4: Update the flow count** — "seven" → "eight" in `docs/testing.md` ("CI runs the same seven flows"), `docs/ci-cd.md` ("integration seven flows") and the comment in `.github/workflows/ci.yml` ("The seven integration flows"). Change nothing else in the workflow.

- [ ] **Step 5: Static checks**

Run: `flutter analyze --fatal-infos --fatal-warnings` and `dart format --output=none --set-exit-if-changed lib test tool integration_test test_driver`
Expected: both clean.

- [ ] **Step 6: Run the flows on the emulator** — controller-owned step (an implementer subagent reports "not run" instead of starting or touching an emulator).

```bash
"$LOCALAPPDATA/Android/Sdk/platform-tools/adb.exe" -s emulator-5554 shell settings put system screen_off_timeout 2147483647
"$LOCALAPPDATA/Android/Sdk/platform-tools/adb.exe" -s emulator-5554 shell pm clear com.example.flutterbedrock.dev
flutter test integration_test/bedrock_test.dart --flavor dev -d emulator-5554
```

Expected: 8/8 pass. Never touch `emulator-5556` (the owner's).

- [ ] **Step 7: Commit**

```bash
git add integration_test/bedrock_test.dart docs/testing.md docs/ci-cd.md .github/workflows/ci.yml
git -c core.hooksPath=.githooks commit -m "test: add an emulator flow for the remote-config demo" -m "Co-Authored-By: Claude <model> <noreply@anthropic.com>"
```

---

### Task 12: Docs, changelog and roadmap

**Files:**
- Create: `docs/product-services.md`
- Modify: `docs/optional-capabilities.md`, `docs/README.md`, `docs/react-bedrock-parity.md`, `CHANGELOG.md`, `docs/superpowers/2026-12-07-production-readiness-roadmap.md`

**Interfaces:**
- Consumes: every name introduced in Tasks 1-11 (the doc must match the code; check each identifier with `grep` before writing it down).
- Produces: documentation only.

- [ ] **Step 1: Write the guide** — `docs/product-services.md`:

````markdown
# Product services

Three opt-in services most production apps add sooner or later. Each is off by default behind its own flag, and nothing is built, stored or called while its flag is off ([Optional capabilities](optional-capabilities.md)). None ships an SDK: each has a factory slot in `lib/app/composition/product_services.dart` where your backend goes.

| Service | Flag | Read it with | Code |
| --- | --- | --- | --- |
| Analytics | `ENABLE_ANALYTICS` | `ref.read(analyticsProvider)` | `lib/core/analytics/` |
| Remote config | `ENABLE_REMOTE_CONFIG` | `ref.watchConfig(key)` | `lib/core/remote_config/` |
| In-app review | `ENABLE_IN_APP_REVIEW` | `ref.read(reviewPrompterProvider)` | `lib/core/review/` |

`.env.dev` turns all three on so the demo shows them; staging and prod leave them off. Items is the worked example: it logs `item_created`, reads `items_create_enabled`, and may ask for a review after a new item is saved.

## Analytics

### Logging an event

Declare a feature's events as named constructors in its own folder, so one file shows what the feature tracks:

```dart
// lib/features/items/analytics/items_events.dart
abstract final class ItemsEvents {
  static AnalyticsEvent created({required String status}) =>
      AnalyticsEvent('item_created', {'status': status});
}

// at the call site
ref.read(analyticsProvider).log(ItemsEvents.created(status: 'active'));
```

`log` returns at once and never throws. Names and param keys must match `^[a-z][a-z0-9_]{0,39}$` and must not start with `firebase_`, `google_` or `ga_`; an event may have 25 params, each a `String`, `num` or `bool`. An event that breaks a rule is dropped and logged as a warning.

Screen views are automatic: `ScreenViewTracker` (`lib/app/router/screen_view_tracker.dart`) reports each new page's route pattern (`/items/:id`), never the filled-in path or its query. A query change alone (the Items search box) is not a new view.

### Personal data

Before any sink sees an event, `AnalyticsScrubber` (`lib/core/analytics/analytics_scrubber.dart`):

1. drops a param whose key contains `email`, `phone`, `mobile`, `name`, `address`, `birth`, `dob`, `nric`, `passport`, `ssn` or `postcode`, or is exactly `ic`;
2. replaces a string that contains an email address, or that looks as a whole like a phone number (9 or more digits), with `[REDACTED]`;
3. runs `Redactor` over the remaining strings (tokens, Bearer credentials, JWTs);
4. cuts strings to 100 characters;
5. logs a warning naming the keys it changed, never their values.

What it cannot catch: personal data under an innocent key (`{'label': 'Aisyah binti Ahmad'}`), ids that identify a person, free text the user typed. Send categories and counts, not content. A long numeric id sent as a string is redacted as a phone number; send ids as numbers or not at all.

### Consent and the user id

Settings shows "Share usage data" while analytics is on. Before the user chooses, `ANALYTICS_CONSENT_DEFAULT` decides (default `false`: users opt in). While consent is off, nothing reaches a sink, and each sink gets `setCollectionEnabled(enabled: false)`.

With auth on, `AnalyticsUserBinding` sets the opaque `CurrentUser.id` on sign-in and clears it on sign-out. It never sends the email or display name, and it sends nothing while consent is off.

### Adding a backend: Firebase Analytics

Add `firebase_analytics` pinned to an exact version, add the Firebase files for each flavor ([Deployment](deployment.md)), then return a sink from `buildAnalyticsSinks`:

```dart
class FirebaseAnalyticsSink implements AnalyticsSink {
  FirebaseAnalyticsSink(this._analytics);

  final FirebaseAnalytics _analytics;

  @override
  Future<void> logEvent(String name, Map<String, Object> params) =>
      _analytics.logEvent(name: name, parameters: params);

  @override
  Future<void> logScreenView(String screenName) =>
      _analytics.logScreenView(screenName: screenName);

  @override
  Future<void> setUserId(String? id) => _analytics.setUserId(id: id);

  @override
  Future<void> setCollectionEnabled({required bool enabled}) =>
      _analytics.setAnalyticsCollectionEnabled(enabled);
}

Future<List<AnalyticsSink>> buildAnalyticsSinks(Env env) async {
  // bootstrap.dart already initialises Firebase when push is on.
  if (!env.capabilities.push) await Firebase.initializeApp();
  return [FirebaseAnalyticsSink(FirebaseAnalytics.instance)];
}
```

In dev and staging a `DebugAnalyticsSink` also writes each event to the app log, so you can see what would be sent.

## Remote config

### Reading a value

Declare keys in the feature that owns them, with a local default:

```dart
// lib/features/items/config/items_config.dart
abstract final class ItemsConfig {
  static const createEnabled = ConfigKey<bool>('items_create_enabled', true);
}

// in a widget
if (ref.watchConfig(ItemsConfig.createEnabled)) ...[ /* New item */ ]
```

Keys are `bool`, `int`, `double` or `String`, named in snake_case (64 characters at most). A fetched value of the wrong type reads the default and logs a warning; an `int` is accepted for a `double` key. A widget rebuilds only when its own key changes.

Remote config is for feature values. `AppCapabilities` flags stay build-time: they decide what starts before any value could be fetched.

### When values change

- **Startup:** the last fetched values are read synchronously, so the first frame uses them. After the first frame one fetch runs in the background.
- **Resume:** fetches again when `REMOTE_CONFIG_REFRESH_MINUTES` (default 720) have passed since the last success, or when the last fetch failed.
- **A fetch** times out after 10 seconds. On failure the cached values stay and the failure is logged. On success the cache is replaced as a whole: a key missing from the reply goes back to its default. A result from an older fetch that finishes after a newer one is dropped.

In mock mode the demo backend serves `GET /app/config`; Settings' "Dev: remote config hides New item" changes it and refreshes at once.

### Adding a backend: Firebase Remote Config

Add `firebase_remote_config` pinned, then return a source from `buildRemoteConfigSource`. Let this service own the refresh interval; set Firebase's own minimum to zero:

```dart
class FirebaseRemoteConfigSource implements RemoteConfigSource {
  FirebaseRemoteConfigSource(this._config);

  final FirebaseRemoteConfig _config;
  bool _configured = false;

  @override
  Future<Map<String, Object?>> fetch() async {
    if (!_configured) {
      await _config.setConfigSettings(
        RemoteConfigSettings(
          fetchTimeout: const Duration(seconds: 10),
          minimumFetchInterval: Duration.zero,
        ),
      );
      _configured = true;
    }
    await _config.fetchAndActivate();
    return {
      for (final MapEntry(:key, :value) in _config.getAll().entries)
        key: _typed(value.asString()),
    };
  }

  /// Firebase returns strings; turn them into the types `ConfigKey` reads.
  static Object _typed(String raw) =>
      switch (raw) { 'true' => true, 'false' => false, _ => null } ??
      int.tryParse(raw) ??
      double.tryParse(raw) ??
      raw;
}

RemoteConfigSource? buildRemoteConfigSource(Env env, BaseApi api) =>
    env.apiMode == ApiMode.mock
        ? MockRemoteConfigSource(api)
        : FirebaseRemoteConfigSource(FirebaseRemoteConfig.instance);
```

### App gates from remote config

App gates read `GET /app/version-policy` by default ([App gates](app-gates.md)). To drive them from remote config instead, implement `VersionPolicyRepository` over three keys and override `versionPolicyRepositoryProvider`:

```dart
class RemoteConfigVersionPolicyRepository implements VersionPolicyRepository {
  RemoteConfigVersionPolicyRepository(this._config);

  final RemoteConfig _config;

  static const minimum = ConfigKey<String>('app_minimum_version', '0.0.0');
  static const recommended =
      ConfigKey<String>('app_recommended_version', '0.0.0');
  static const maintenance = ConfigKey<bool>('app_maintenance', false);

  @override
  FutureResult<VersionPolicy> fetch() async {
    await _config.refresh(force: true);
    try {
      return Success(
        VersionPolicy.fromJson({
          'minimumVersion': _config.value(minimum),
          'recommendedVersion': _config.value(recommended),
          'maintenance': _config.value(maintenance),
        }),
      );
    } on FormatException catch (error) {
      return Failure(ServerException(error.message));
    }
  }
}
```

## In-app review

### Asking at the right moment

Call `recordSignificantEvent()` when the user finishes something worthwhile, then `maybeRequestReview()` at a happy point:

```dart
final review = ref.read(reviewPrompterProvider);
await review.recordSignificantEvent();
await review.maybeRequestReview();
```

It asks only when all of these hold:

- the app has been installed for `REVIEW_MIN_DAYS` (default 3; counted from the first launch with review on);
- `REVIEW_MIN_EVENTS` significant events (default 3) happened since the last ask;
- `REVIEW_COOLDOWN_DAYS` (default 90) passed since the last ask;
- it has not asked in this session, the app is in the foreground, and the platform says review is available.

Then the OS decides whether to show anything: Apple shows the prompt at most three times in 365 days, and Google applies an undisclosed quota. The OS never says whether the prompt showed, so the cooldown counts attempts.

Never call `maybeRequestReview()` from a button. For a permanent "Rate this app" entry, open the store listing, as Settings does: it uses `STORE_URL_ANDROID` / `STORE_URL_IOS` and shows only while review is on and the platform has a link.

### Testing the prompt

- **Android:** the prompt needs the Play Store and an app installed from Play: upload to internal app sharing or the internal test track. On an emulator without Play, `isAvailable()` is false and nothing happens.
- **iOS:** the prompt shows in development builds on a simulator or device (its Submit button is disabled) and never through TestFlight.

The template's tests cover the policy and the prompter with a fake platform; the real prompt is not verified in CI.
````

- [ ] **Step 2: Optional capabilities** — in `docs/optional-capabilities.md`, add three rows after the `Crash reporting` row:

```markdown
| Analytics | Pick a backend, add it pinned, return its sink from buildAnalyticsSinks; decide ANALYTICS_CONSENT_DEFAULT with your privacy policy ([guide](product-services.md#analytics)) | `lib/core/analytics/`, `ScreenViewTracker`, the Settings consent row, `analyticsProvider` call sites (Items), `ANALYTICS_*` keys |
| Remote config | Return a source from buildRemoteConfigSource for remote mode ([guide](product-services.md#remote-config)) | `lib/core/remote_config/`, `lib/demo/mock_remote_config_source.dart`, feature `config/` keys (Items) and their `watchConfig` calls, the Settings dev switch |
| In-app review | Store links (`STORE_URL_*`) and the thresholds; test on the Play internal track or an iOS device ([guide](product-services.md#in-app-review)) | `in_app_review`, `lib/core/review/`, the Settings "Rate this app" row, the Items call |
```

and change the second sentence of the first paragraph to: "Every optional capability defaults off, except app gates and the reachability check, which are core and default on."

(Check the current wording first; if the reachability check is already mentioned, leave that sentence as it is.)

- [ ] **Step 3: Index and parity** — in `docs/README.md`, add `- [Product services](product-services.md)` after the `Optional capabilities` line. In `docs/react-bedrock-parity.md`, change the Feature flags row to:

```markdown
| Feature flags | Build-time `AppCapabilities`; typed remote config (`ConfigKey`, opt-in `ENABLE_REMOTE_CONFIG`) for feature values ([guide](product-services.md#remote-config)) | 2, product services |
```

- [ ] **Step 4: Changelog** — get the time with `date '+%Y-%m-%d %H:%M'` (the machine is UTC+8; do not use `TZ=`, Git Bash ignores it). Add at the top of `CHANGELOG.md`, below the intro paragraph:

```markdown
## <YYYY-MM-DD HH:MM> — Product services

- Added: opt-in analytics (`ENABLE_ANALYTICS`): typed `AnalyticsEvent`s per feature, automatic screen views by route pattern, a privacy pass that drops personal-looking keys and values, a Settings "Share usage data" switch (`ANALYTICS_CONSENT_DEFAULT`), the opaque user id with auth on, and a factory slot for your backend; dev and staging log events (docs/product-services.md).
- Added: opt-in remote config (`ENABLE_REMOTE_CONFIG`): typed `ConfigKey`s read with `ref.watchConfig`, cached values at startup, a background fetch, refresh on resume after `REMOTE_CONFIG_REFRESH_MINUTES`; the demo backend serves `GET /app/config`, and Settings' "Dev: remote config hides New item" shows a live change.
- Added: opt-in in-app review (`ENABLE_IN_APP_REVIEW`, `in_app_review` 2.0.12) with a local policy (`REVIEW_MIN_DAYS`, `REVIEW_MIN_EVENTS`, `REVIEW_COOLDOWN_DAYS`) and a Settings "Rate this app" row that opens the store listing.
- Changed: Items logs `item_created` and may ask for a review after a new item is saved; its New item button follows `items_create_enabled`. `.env.dev` turns all three services on.
- Changed: `storeLauncherProvider` moved to `lib/core/store/store_launcher.dart`.
- Added: an eighth emulator flow for the remote-config demo.
```

- [ ] **Step 5: Roadmap** — in `docs/superpowers/2026-12-07-production-readiness-roadmap.md`:

1. Status line (line 3): add sub-project 5 to the done list as "5 (opt-in product services, PR #<n>)" and set "Next: sub-project 6, opt-in security." Use the PR number the controller gives you; if there is none yet, write `PR pending` and the controller fills it in.
2. Status log row 5: `| 5 | Opt-in product services | Done (PR #<n>) | [spec](specs/2026-12-08-product-services-design.md) | [plan](plans/2026-12-08-product-services.md) | 2026-12-08 |`.
3. Carry-forward notes: add after the sub-project 4 entry:

```markdown
- **Sub-project 5 (2026-12-08, PR #<n>):**
  - **What exists.** `lib/core/analytics` (`AnalyticsService`, `AnalyticsScrubber`, `DebugAnalyticsSink`, `AnalyticsUserBinding`), `lib/app/router/screen_view_tracker.dart`, `lib/core/remote_config` (`ConfigKey`, `CachedRemoteConfig`, `ref.watchConfig`), `lib/core/review` (`ReviewPolicy`, `PolicyReviewPrompter`), `lib/core/store/store_launcher.dart` (moved from app gates), and `lib/app/composition/product_services.dart` (`buildAnalyticsSinks`, `buildRemoteConfigSource`, `registerProductServices`, called by bootstrap and the integration `launch`). Guide: `docs/product-services.md`.
  - **Config.** `ENABLE_ANALYTICS`, `ENABLE_REMOTE_CONFIG`, `ENABLE_IN_APP_REVIEW` (default off; `.env.dev` on), `ANALYTICS_CONSENT_DEFAULT`, `REMOTE_CONFIG_REFRESH_MINUTES`, `REVIEW_MIN_DAYS`, `REVIEW_MIN_EVENTS`, `REVIEW_COOLDOWN_DAYS`. `KeyValueStore` gained `getInt`/`setInt`.
  - **Deviations from the spec.** (1) No assert in `ConfigKey`'s const constructor; `ConfigKey.isValidName` plus a test. (2) Typed reads go through `ConfigKey.cast`. (3) `watchConfig` is on `WidgetRef` only. (4) Each service has `isEnabled`. (5) `start()` always fetches; `onResume()` follows the interval. (6) Screen views de-duplicate by path without the query. (7) The user binding keeps the last id while signed in without a loaded user. (8) `appStoreUrlProvider` lives in core; the gates' `fallbackStoreUrlProvider` delegates to it. (9) The integration `launch` clears the product-service preferences.
  - **For sub-project 6.** Nothing in these services touches the network except the remote-config source; a pinned Dio adapter covers the mock source automatically (it uses `BaseApi`). A real SDK source (Firebase) does its own networking.
  - **For sub-project 7.** The debug drawer can add a recording `AnalyticsSink` (in `buildAnalyticsSinks`, dev/staging only) to show recent events, list `RemoteConfig` values by key, and show the review state (`PrefKeys.review*`).
  - **Deferred.** No real analytics or remote-config backend is exercised; the review prompt is untested on a device (needs the Play internal track or an iOS device).
```

Do not change the sub-project 9 section.

- [ ] **Step 6: Check and commit**

Run: `flutter test --no-pub test/tool` (the docs rulebook and link tests, if any, run there)
Expected: pass.

```bash
git add docs/product-services.md docs/optional-capabilities.md docs/README.md docs/react-bedrock-parity.md CHANGELOG.md docs/superpowers/2026-12-07-production-readiness-roadmap.md
git -c core.hooksPath=.githooks commit -m "docs: document the product services" -m "Co-Authored-By: Claude <model> <noreply@anthropic.com>"
```

---

## Final verification (controller)

- `flutter test --no-pub` — 0 failures.
- `flutter analyze --fatal-infos --fatal-warnings` — No issues found.
- `dart format --output=none --set-exit-if-changed lib test tool integration_test test_driver` — 0 changed.
- `dart run tool/check_architecture.dart`, `dart run tool/check_design_tokens.dart`, `dart run tool/check_native_config.dart` — pass.
- `flutter gen-l10n` then `git status` — no drift.
- Emulator: `flutter test integration_test/bedrock_test.dart --flavor dev -d emulator-5554` — 8/8.
- Whole-branch code review, then the PR; all CI checks green before merge.
