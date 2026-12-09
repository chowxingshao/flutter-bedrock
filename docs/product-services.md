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

The key rule is a substring match, so legitimate keys such as `file_name`, `screen_name` or `microphone_on` are dropped too. Rename such params (`file_kind`, `screen`, `mic_on`).

What it cannot catch: personal data under an innocent key (`{'label': 'Aisyah binti Ahmad'}`), ids that identify a person, free text the user typed. Send categories and counts, not content. A long numeric id sent as a string is redacted as a phone number; send ids as numbers or not at all.

### Consent and the user id

Settings shows "Share usage data" while analytics is on. Before the user chooses, `ANALYTICS_CONSENT_DEFAULT` decides (default `false`: users opt in). Each sink is told the starting consent once at startup with `setCollectionEnabled`, and again on every change. While consent is off, nothing reaches a sink. `.env.dev` sets `ANALYTICS_CONSENT_DEFAULT=true` so the demo logs events without an opt-in.

With auth on, `AnalyticsUserBinding` sets the opaque `CurrentUser.id` on sign-in and clears it on sign-out. It never sends the email or display name, and it sends nothing while consent is off. When consent is granted, `SinkAnalyticsService.setConsent` re-sends the current user id (null included) to every sink, so a sign-out that happened while consent was off is not lost.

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

Set Firebase's native collection default to off, so nothing is collected before the sink applies the user's consent: on Android add `<meta-data android:name="firebase_analytics_collection_enabled" android:value="false" />` to AndroidManifest.xml, and on iOS set `FIREBASE_ANALYTICS_COLLECTION_ENABLED` to `NO` in Info.plist. Also turn off Firebase's automatic screen reporting (`google_analytics_automatic_screen_reporting_enabled` = `false` on Android, `FirebaseAutomaticScreenReportingEnabled` = `NO` on iOS), because `ScreenViewTracker` already reports route patterns.

In dev and staging a `DebugAnalyticsSink` also writes each event to the app log, so you can see what would be sent.

## Remote config

### Reading a value

Key names must be unique across the app: the value provider is keyed by name.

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

In mock mode the demo backend serves `GET /app/config`; the debug drawer's Actions tab has "Remote config hides New item", which changes it and refreshes at once. The Services tab shows the remote config values, the last 50 analytics events and the review state and eligibility ([debug drawer](debug-drawer.md#tabs)).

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

`_typed` turns numeric strings into numbers, so a `ConfigKey<String>` whose value looks like a number should be read through `asString()` per key instead.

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
