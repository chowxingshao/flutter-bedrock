# State and navigation patterns — design

Sub-project 3 of the [React gap roadmap](../2026-12-01-react-gap-roadmap.md). Approved with the owner on 2026-12-02.

## Goal

Give every list feature one tested state pattern, put list filters in the URL, protect unsaved form edits, and make the app reachable by deep link:

1. Async, paged, filtered lists share one controller base class; Items and generated features use it.
2. List filters live in go_router query parameters, so they survive back navigation, tab switches and deep links.
3. Leaving a form with unsaved edits asks first.
4. A custom scheme and an https host open screens in the app, through the same guards as in-app navigation.
5. Route protection is declared once in a table instead of hard-coded regexes.

## Decisions

| Question | Decision |
| --- | --- |
| Scope | All four roadmap items (list standard, URL filters, dirty-form guard, native deep links) plus the route-guard cleanup they depend on. |
| List standard | A shared base class `PagedListController<T, Q>` in `lib/core/state/`, not a documented pattern only. |
| URL vs state | The URL is the single source of truth (approach A). The controller is a Riverpod family keyed by the decoded query; there is no URL↔state sync. |
| Client cache | No query-cache layer. Family instances are `autoDispose` with a 30 s keep-alive after the last listener; mutations call `ref.invalidate`. |
| Retry | No provider-level retry (`retry: (_, _) => null`); `RetryInterceptor` already retries safe HTTP requests. |
| Deep links | Custom scheme (works out of the box) plus https App Links on a placeholder host. iOS Universal Links are a documented opt-in. |
| Dirty-form guard | A shared `PopScope`-based widget. `context.go()` past a dirty form is a documented limit, not handled. |
| Generator | Emits the paged pattern with a search query, URL decoding and a route-policy entry. Still no forms. |

Out of scope: a TanStack-like cache, optimistic updates, `GoRoute.onExit`-based guarding, verifying https links on a real domain, push-notification tap routing, deep links into the settings tab beyond what the routes already allow.

## 1. List-state core

### `lib/core/state/paged_list.dart`

- `PageSlice<T>`: `items` (`List<T>`) and `total` (`int`). What a repository returns for one page.
- `PagedList<T>`: immutable state with `items`, `total`, `page` (last loaded page, 1-based), `isLoadingMore`, `loadMoreError` (`AppException?`) and a `hasMore` getter (`items.length < total`). The controller builds new instances directly; no `copyWith`.

### `lib/core/state/paged_list_controller.dart`

```dart
abstract class PagedListController<T, Q> extends AsyncNotifier<PagedList<T>> {
  PagedListController(this.query);
  final Q query;

  /// Page size requested from [fetchPage]. Override per feature if needed.
  int get pageSize => 20;

  FutureResult<PageSlice<T>> fetchPage(Q query, int page, int pageSize);
  Object idOf(T item);

  Future<void> loadMore();
  Future<void> refresh();
}
```

Behaviour:

- **`build()`** calls `fetchPage(query, 1, pageSize)`. `Success` returns `PagedList(page: 1, …)`; `Failure` throws its `AppException`, so the first-load error is the provider's `AsyncError` and `AppAsyncView` renders it with its retry.
- **`loadMore()`** returns immediately unless the state has data, `hasMore` is true and no load is running. It sets `isLoadingMore: true` and clears `loadMoreError`, fetches `page + 1`, then appends and removes duplicates by `idOf` (first occurrence wins, order kept). A failure keeps the loaded rows and stores the error in `loadMoreError`; calling `loadMore()` again retries that page.
- **Stale results inside one instance.** `loadMore()` remembers the `PagedList` it started from. When the response arrives, it is applied only if `ref.mounted` is still true and `state.value` is still that same `PagedList` with `isLoadingMore` set (identity check). A `refresh()` or rebuild during the load therefore discards the late page. Results for a different query can never cross over, because each query is its own family instance.
- **`refresh()`** calls `ref.invalidateSelf()` and awaits `future`, catching `AppException` (already surfaced as `AsyncError`), so pull-to-refresh and retry buttons never see a thrown error. The same shape as the sub-project 1 generator template.
- **Reconnect.** `build()` does `ref.listen(onlineStatusProvider, …)`. On a `false → true` transition, if the current state is `AsyncError`, it calls `refresh()` once. Data states and load-more errors are left alone (the user retries those explicitly).
- **Keep-alive.** `build()` calls a helper `cacheFor(ref, const Duration(seconds: 30))` (`lib/core/state/cache_for.dart`): `ref.keepAlive()` plus a timer started in `onCancel`, cancelled in `onResume` and `onDispose`. Returning to a recent query, or back from a detail screen, shows the list without a reload.

Providers are declared per feature:

```dart
final itemsListProvider = AsyncNotifierProvider.autoDispose
    .family<ItemsController, PagedList<Item>, ItemQuery>(
      ItemsController.new,
      retry: (_, _) => null,
    );
```

The query type must implement `==` and `hashCode`.

### Items migration

- `ItemsController extends PagedListController<Item, ItemQuery>`: `fetchPage` maps to `ItemRepository.list(query, page: page, pageSize: pageSize)`, returning `PageSlice<Item>`; `idOf` is `item.id`. `_generation`, `_disposed`, `scheduleMicrotask` and `ItemsState` are deleted.
- `ItemQuery` drops `page` and `pageSize`, gains `==`/`hashCode` and the URL codec (section 2). `ItemPage` is replaced by `PageSlice<Item>`; the repository maps the API's page envelope to it.
- `ItemsScreen` takes the `ItemQuery` from the route and watches `itemsListProvider(query)`. The page stays one `RefreshIndicator` + `AppListView` (the large-text-plus-keyboard test needs the controls to scroll): the filter bar (new button, search, status) comes first, then an `AppAsyncView` whose `data` builder renders the empty state or the rows (no `emptyBuilder`, whose centred refreshable layout cannot sit inside a list) and a `loadingBuilder` of `AppProgressIndicator`. A footer shows "Load more" while `hasMore`, a loading indicator while `isLoadingMore`, and an `AppErrorView` with retry when `loadMoreError` is set.
- After create or edit: `ref.invalidate(itemsListProvider)` (all queries) and, for edit, `ref.invalidate(itemProvider(id))`. After delete: invalidate only the list; the item provider auto-disposes. Screens no longer chain `await push(); refresh()`.

### Generator

The feature template (`tool/templates/feature/`) emits:

- `{{Plural}}Query` with a `search` field, `==`/`hashCode` and the URL codec;
- a sample repository whose `list(query, page:, pageSize:)` pages and filters its seeded data;
- `{{Plural}}Controller extends PagedListController<{{Singular}}, {{Plural}}Query>` and its family provider;
- a screen with an `AppSearchBar` writing `?q=` and the same async/list/footer layout as Items;
- a route that decodes the query, and a route-policy entry (section 2);
- tests for the repository paging, the controller and the screen, including restoring `?q=` from the route.

`verify_generators` (CI only; it cannot run on the local 3.41 SDK) analyzes and tests the output.

## 2. Routes, URL filters and route policy

### Route constants (`lib/app/router/routes.dart`)

Add `item` (`/items/:id`, `itemName`), `itemNew` (`/items/new`, `itemNewName`) and `itemEdit` (`/items/:id/edit`, `itemEditName`), plus `Routes.itemPath(id)` and `Routes.itemEditPath(id)`. Every Items path in `app_router.dart` and the screens uses them; the string literals go.

### Detail route

- `GoRoute(path: Routes.items, …)` pushed over the shell, declared after `/items/new` so `new` is not read as an id.
- `ItemsScreen` opens detail with `context.pushNamed(Routes.itemName, pathParameters: {'id': id})`.
- `ItemDetailScreen` watches `itemProvider(id)` (an `autoDispose` family returning `Item`, throwing the `AppException` on failure, `retry: null`) through `AppAsyncView`. `itemProvider` replaces `itemForEditProvider`; `ItemEditRoute` uses it too.
- Delete pops with `context.pop()` and invalidates the list; `itemProvider(id)` auto-disposes with the screen (invalidating it first would refetch a deleted item and flash an error).

### URL codec (`lib/core/navigation/url_query.dart`)

```dart
abstract interface class UrlQueryCodec<Q> {
  Q decode(Map<String, String> params);
  Map<String, String> encode(Q query);
}
```

- `encode` omits values equal to the default (empty search, status `all`), so the default query is a bare path.
- `decode` falls back to the default for any missing or invalid value (`?status=bogus` → all).
- A helper `String locationWith(String path, Map<String, String> params)` returns the path alone when `params` is empty.

`ItemQuery.codec` uses `q` for search and `status` for status (`active`/`archived`): `/home?q=pump&status=active`.

### Writing filters

- The `/home` route builder decodes `state.uri.queryParameters` with `ItemQuery.codec` and passes the result to `ItemsScreen`.
- Filter changes on a shell tab (Items on `/home`) call `context.go(locationWith(Routes.home, ItemQuery.codec.encode(next)))`: same page key, so the screen and the search field keep their state, and no history entry is added (React's `replace: true`).
- Filter changes on a route pushed over the shell (generated features) call `context.replace(...)`, which reuses the top page's key for the same effect; `go` there would drop the shell beneath.
- The write is skipped when `next == query`. `AppSearchBar` fires `onChanged` once on mount with its initial value and then debounces by 300 ms, so this check is what prevents a redundant navigation on mount.
- `AppSearchBar` gains a `didUpdateWidget` sync: when `initialValue` changes and no debounced keystroke is pending, the field text follows it. A deep link or Back to a different `?q=` then updates the visible term without overwriting what the user is typing.
- `StatefulShellRoute` keeps each branch's last location, so switching tabs and back keeps the filters.

### Route policy (`lib/app/router/route_policy.dart`)

```dart
class RoutePolicy {
  const RoutePolicy(this.pattern, {this.permission, this.signedIn = false, this.returnable = true, this.shellTab = false});
  final String pattern;          // go_router style, e.g. '/items/:id/edit'
  final String? permission;      // implies requiresAuth
  final bool signedIn;           // requires sign-in without a permission
  final bool returnable;         // allowed as a post-login `from` target
  final bool shellTab;           // a bottom-nav tab: `go` to it; otherwise push it over Home
  bool get requiresAuth => signedIn || permission != null;
}

const routePolicies = <RoutePolicy>[
  RoutePolicy(Routes.home, shellTab: true),
  RoutePolicy(Routes.settings, shellTab: true),
  RoutePolicy(Routes.itemNew, permission: 'items.write'),
  RoutePolicy(Routes.itemEdit, permission: 'items.write'),
  RoutePolicy(Routes.item),
  // bedrock:anchor route-policies
];
```

- A pattern matcher turns `:param` into one non-empty path segment (`[^/]+`), anchored at both ends. Literal segments win over parameters by list order (put `/items/new` before `/items/:id`).
- `bedrockRedirect` takes the location as a `Uri` and finds the first policy matching its path. No match, or no auth/permission requirement, or auth disabled → `null`. Otherwise not signed in → `/login?from=<encoded location with query>`; missing permission → `/forbidden`.
- `safeReturnPath` accepts a `from` only if it parses as a relative URI with no scheme, no authority, a path starting with a single `/`, and a path that matches a policy with `returnable: true`. The query string is kept. Anything else → `/home`.
- `LoginScreen` replaces its hard-coded `startsWith('/items/')` branch with the policy: a `shellTab` target is opened with `go`, anything else with `go(Routes.home)` then `push`.
- The router reads auth through a new `authEnabledProvider` (default `Env.maybeInstance?.capabilities.auth ?? false`) so router tests can turn auth on.
- `route_guards.dart` is deleted; its tests move to `test/app/router/route_policy_test.dart` with every existing case kept.
- The generator inserts `RoutePolicy(Routes.<plural>),` above the `route-policies` anchor (new entry in `anchors` in `tool/generator/wiring.dart`).

## 3. Unsaved-changes guard

### `lib/shared/widgets/forms/app_unsaved_changes_guard.dart`

```dart
class AppUnsavedChangesGuard extends StatelessWidget {
  const AppUnsavedChangesGuard({required this.dirty, required this.child, this.busy = false, super.key});
}
```

- Wraps `PopScope(canPop: !dirty && !busy)`.
- On a blocked pop (`didPop == false`): if `busy`, do nothing. If `dirty`, show `showAppConfirmDialog` (title `unsavedChangesTitle`, message `unsavedChangesMessage`, confirm `unsavedChangesDiscard`, `destructive: true`). On confirm, pop with `null`. Dismissing the dialog with its close button keeps editing (a barrier tap does not dismiss `AppConfirmDialog`); `AppConfirmDialog` has a single action and is not changed.
- Covers the app-bar back button, Android system back and iOS swipe-back (all go through `PopScope`).
- Doc comment: after a successful save, leave with `Navigator.pop` / `context.pop`, which close the route without consulting `PopScope`; only `maybePop` and system back are guarded.

### `ItemFormScreen`

- Records the initial values (trimmed name, description, status) as a record and computes `_isDirty` by comparing it with the current values, so editing and then undoing an edit is clean. Text controllers notify `setState` through listeners.
- `PopScope(canPop: !_saving)` becomes `AppUnsavedChangesGuard(dirty: _isDirty, busy: _saving)`. On success the screen invalidates the list and the item and calls `context.pop(true)`.

### l10n

`unsavedChangesTitle`, `unsavedChangesMessage`, `unsavedChangesDiscard` in en, ms and zh.

### Documented limit

`PopScope` does not see `context.go()` replacing the stack: an incoming deep link or a logout redirect while a form is dirty discards the edits without asking. Handling this needs `GoRoute.onExit` with the dirty state lifted into the route; deferred. In the template, forms are pushed over the shell, so in-app navigation cannot `go` past them.

## 4. Deep links

### Contract

`tool/native_contract.json` gains:

```json
"deepLinks": { "scheme": "bedrock", "httpsHost": "links.example.com" }
```

`check_native_config.dart` asserts each value against the files below, with its existing `file:line` / expected / found reporting. Its checks and evaluation move into public functions (`nativeChecks(contract)`, `evaluateNativeChecks(checks, read:)`) so tests can feed it fixture text; `main` keeps its output. A check can be `optional` (skipped when its file is absent).

### Android (`android/app/src/main/AndroidManifest.xml`, `MainActivity`, already `singleTop`)

- An intent filter with `VIEW`, `DEFAULT`, `BROWSABLE` and `<data android:scheme="bedrock" />`.
- An `android:autoVerify="true"` intent filter with the same action and categories and `<data android:scheme="https" android:host="links.example.com" />`. Unverified, it opens a chooser; it never breaks the build.
- `<meta-data android:name="flutter_deeplinking_enabled" android:value="true" />` on the activity, explicit rather than the Flutter default.

### iOS (`ios/Runner/Info.plist`)

- `CFBundleURLTypes` with one entry: `CFBundleURLName` = the bundle id, `CFBundleURLSchemes` = `[bedrock]`.
- `FlutterDeepLinkingEnabled` = `true`.
- No entitlements file ships. Associated Domains needs a paid team's provisioning and would break device builds for a free personal team. `docs/deep-links.md` gives the opt-in steps (add `Runner.entitlements` with `applinks:<host>`, set `CODE_SIGN_ENTITLEMENTS`, host `apple-app-site-association`). `check_native_config` checks the Universal Links host only when `ios/Runner/Runner.entitlements` exists and declares `applinks:` (an `optional` check is skipped when its file is absent or its pattern matches nothing; a different host still fails).

### Link format

- `bedrock://app/<path>?<query>` and `https://<httpsHost>/<path>?<query>`. Both route to go_router location `/<path>?<query>`.
- The fixed `app` host is required: with `bedrock://items/42` the platform treats `items` as the host and the router sees only `/42`.
- If go_router hands the router a location that still carries the scheme or host, the top-level `redirect` first rewrites it to `path?query`.
- Links go through `bedrockRedirect` and the route policy like any in-app navigation. A protected link redirects to `/login?from=…`; because the target is returnable, `LoginScreen` sends the user there after signing in.

### Not-found page

`GoRouter.errorBuilder` renders an `AppScaffold` with an `AppEmptyState` (`routeNotFoundTitle`) and a "Go home" `AppButton` (`routeNotFoundAction`) that calls `context.go(Routes.home)`. Two new ARB keys in en, ms and zh.

### `tool/setup_project.dart`

On rename, it rewrites the scheme in the manifest, `Info.plist` and `native_contract.json` to the new project name with underscores removed (URL schemes allow letters, digits, `+`, `-`, `.`), and prints a reminder to set `httpsHost`. `setup_project_test.dart` covers the rewrite.

## 5. Testing, docs and delivery

### Behaviour tests

- **`PagedListController`** (fake subclass, fake fetch): first page; `loadMore` appends and removes duplicates; a failed `loadMore` keeps rows and sets `loadMoreError`, and retry succeeds; `loadMore` does nothing while a load runs or without `hasMore`; a page that arrives after `refresh()` is discarded; `refresh()` does not throw; reconnect refreshes once after a first-load error and never after data; the keep-alive holds the instance for 30 s after the last listener (fake async) and then disposes it.
- **URL codec:** round-trip; defaults left out; invalid and missing values fall back to defaults; `withQuery` with empty params gives the bare path.
- **Items screen** (router-level): opening `/home?q=…&status=…` restores the search text, the status dropdown and the filtered results (the roadmap's "state restore from a route"); changing a filter updates the location without adding a history entry; Back from detail returns with the same filters; load more, load-more error and retry.
- **Route policy:** every case from `route_guards_test.dart`; plus `/items/42` returnable, query kept, `//evil.com`, `https://…`, `/unknown` and `/items/1/edit/x` rejected to `/home`.
- **Unsaved-changes guard:** clean pops; dirty prompts; dismissing the dialog with its close button stays; "Discard" pops with `null`; edit-then-undo is clean; no prompt after a successful save; no pop and no prompt while busy.
- **Deep links** (router-level widget tests sending `pushRouteInformation` on the `flutter/navigation` channel, as the engine does): `bedrock://app/items/1` shows the detail; `bedrock://app/home?q=Desk` restores the filter; with auth on, a protected link redirects to `/login?from=…`; an unknown path shows the not-found page. The return after sign-in is covered by the `safeReturnPath` unit tests and the login screen's policy branch.
- **`check_native_config`:** the deep-link assertions pass on the tree, and a drifted scheme or host fails with `file:line`.
- **Generator:** template and wiring tests for the paged output and the `route-policies` anchor; CI's `verify_generators` analyzes and tests the generated feature.
- `shared_widget_usage_test`, `check_architecture` (core must not import features or shared) and `check_design_tokens` stay green.

### Docs

- New `docs/state-and-navigation.md`: the list standard and when to use it, URL-backed filters, the route-policy table, the unsaved-changes guard and its `go()` limit.
- New `docs/deep-links.md`: link format, the `app` host, Android App Links verification (`assetlinks.json`), the iOS Universal Links opt-in, and manual on-device checks (`adb shell am start -W -a android.intent.action.VIEW -d "bedrock://app/items/1"`, `xcrun simctl openurl booted "bedrock://app/items/1"`).
- Cross-links from `docs/generators.md`; new rows in `docs/react-bedrock-parity.md` for TanStack Query, `useUrlState` and `useUnsavedChangesWarning`.
- `CHANGELOG.md` entry (Kuala Lumpur date/time) listing the breaking changes: `itemsControllerProvider` → `itemsListProvider(query)`; `ItemsState` removed; `ItemQuery` loses `page`/`pageSize`; `ItemPage` → `PageSlice<Item>`; `ItemRepository.list(query)` → `list(query, page:, pageSize:)`; `route_guards.dart` → `route_policy.dart`; `itemForEditProvider` → `itemProvider`; `bedrockRedirect` takes a `Uri`; `ItemsScreen` takes a `query`.
- Roadmap: status row and carry-forward notes.

### Delivery

- Branch `feat/state-navigation`, landed through a pull request so the Build iOS job runs. That covers this sub-project's `Info.plist` changes and the `connectivity_plus` 7.3.1 iOS build deferred from sub-project 2.
- No push without the owner's go-ahead.
- Local toolchain rules from `CLAUDE.md` and the roadmap apply: `--no-pub` on every `flutter` command, no whole-`lib` `dart format`, no local `verify_generators`.

### Done when

- Items and generated features use `PagedListController`.
- Filters are restored from the route, and the guard and deep-link routing have behaviour tests.
- `check_native_config` asserts the deep-link contract.
- CI is green on the PR, including Build iOS and the generator job.
