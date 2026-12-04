# State and navigation

How lists load, how filters live in the URL, who may open a route, and how a form asks before it is abandoned. Items (`lib/features/items`) is the reference; `dart run tool/generate.dart feature` emits the same shape.

## Lists

Use `PagedListController` (`lib/core/state/paged_list_controller.dart`) for any list that comes from a server. A small fixed list can be a plain `AsyncNotifier`.

Declare one auto-dispose provider family keyed by the query. A response for an old filter can then never reach the new one:

```dart
final AsyncNotifierProviderFamily<ItemsController, PagedList<Item>, ItemQuery>
itemsListProvider = AsyncNotifierProvider.autoDispose
    .family<ItemsController, PagedList<Item>, ItemQuery>(
      ItemsController.new,
      // RetryInterceptor already retries the request; the screen offers retry.
      retry: (_, _) => null,
    );

class ItemsController extends PagedListController<Item, ItemQuery> {
  ItemsController(super.query);

  @override
  FutureResult<PageSlice<Item>> fetchPage(
    ItemQuery query,
    int page,
    int pageSize,
  ) => ref
      .read(itemsRepositoryProvider)
      .list(query, page: page, pageSize: pageSize);

  @override
  Object idOf(Item item) => item.id;
}
```

The query type must implement `==` and `hashCode`. `fetchPage` returns a `PageSlice<T>` (`items` and `total`); `idOf` drops rows that shift between pages. The state is a `PagedList<T>`: `items`, `total`, `page`, `isLoadingMore`, `loadMoreError` and `hasMore`.

- `loadMore()` appends the next page. A failure keeps the rows and sets `loadMoreError`; calling it again retries the same page.
- `refresh()` reloads from page 1. A failure shows as the provider's error state, so pull-to-refresh does not throw.
- When the connection returns after a failed load, the controller refreshes itself.
- An unwatched query stays cached for 30 seconds (`cacheDuration`), so going Back to a recent screen does not reload it.
- After a write, invalidate the whole family: `ref.invalidate(itemsListProvider)`. After editing one item also invalidate `itemProvider(id)`.
- The provider's own retry is switched off (`retry: (_, _) => null`) because `RetryInterceptor` already retries requests; a second layer would hide the error behind a loading state.

The screen watches `itemsListProvider(query)` and renders it with `AppAsyncView`, a "Load more" footer, and `RefreshIndicator(onRefresh: controller.refresh)`.

### Cached lists

A list with a local cache overrides `readCachedFirstPage(query)` and `freshnessOf(page)`. A cached first page that is not expired is shown at once; unless it is fresh, the controller refreshes it in the background. `PagedList.cachedAt` says when the shown rows were saved (null for live data), and `PagedList.revalidateError` is set when that background refresh failed, so the screen can show the rows with a saved-data notice instead of an error. `refresh()` always goes to the network. See [local persistence](local-persistence.md#database-drift).

## Filters in the URL

A filter lives in the route's query string, not in provider state. Back, a deep link and a restart then restore it. A `UrlQueryCodec<Q>` (`lib/core/navigation/url_query.dart`) converts between the query object and the parameters. `encode` leaves out defaults, and `decode` falls back to defaults for missing or invalid values, so a hand-edited link never breaks the screen:

```dart
static const UrlQueryCodec<ItemQuery> codec = _ItemQueryCodec();
// /home?q=lamp&status=active  <->  ItemQuery(search: 'lamp', status: 'active')
```

The router decodes the URL and passes the query to the screen:

```dart
builder: (_, state) => ItemsScreen(
  query: ItemQuery.codec.decode(state.uri.queryParameters),
),
```

The screen writes a new filter with `locationWith(path, params)`:

```dart
void _setQuery(BuildContext context, ItemQuery next) {
  if (next == query) return;
  context.go(locationWith(Routes.home, ItemQuery.codec.encode(next)));
}
```

Which call to use depends on the route:

- A **shell tab** (Items on `/home`) uses `go`. It keeps the tab's page and the search field's focus, and adds no history entry, so Back does not step through keystrokes.
- A **pushed route** (a generated feature) uses `replace`. `go` would replace the whole stack and drop Home from beneath it.

The `next == query` check matters: `AppSearchBar` reports its initial value once when it mounts, and without the check that would rewrite the URL to itself.

## Route policy

`lib/app/router/route_policy.dart` holds one table of every route a user can be sent to. The first matching entry wins, so `/items/new` stays above `/items/:id`:

```dart
const routePolicies = <RoutePolicy>[
  RoutePolicy(Routes.home, shellTab: true),
  RoutePolicy(Routes.settings, shellTab: true),
  RoutePolicy(Routes.itemNew, permission: 'items.write'),
  RoutePolicy(Routes.itemEdit, permission: 'items.write'),
  RoutePolicy(Routes.item),
  // bedrock:anchor route-policies
];
```

| Field | Meaning |
| --- | --- |
| `permission` | Permission required to open the route; implies sign-in. Without it the user is sent to `/forbidden`. |
| `signedIn` | Requires sign-in, no specific permission. |
| `returnable` | May be the `from` target that sign-in returns to (default `true`). |
| `shellTab` | A bottom-nav tab, opened with `go`. Other routes are pushed over Home. |

Nothing is checked when auth is off (`authEnabledProvider`) or when no entry matches the path. Signed-out users are sent to `/login?from=<location>`.

When the session expired (a refused refresh or restore: `SessionManager.lastSignOutReason == SignOutReason.expired`), every page except `/login`, public pages included, redirects to `/login?from=<location>` until the login screen acknowledges the notice (`bedrockRedirect(sessionExpired: true)`). A manual sign-out redirects only from protected pages.

`safeReturnPath` decides where sign-in returns. It accepts only an internal path (no scheme, no host, no `//`) whose entry is `returnable`, and it keeps the query. Anything else goes Home.

The feature generator inserts its entry above the `bedrock:anchor route-policies` line. Keep that line ([Generators](generators.md)).

## Unsaved changes

Wrap a form in `AppUnsavedChangesGuard(dirty:, busy:)`. It covers the app-bar back button, Android back and the iOS swipe-back:

```dart
return AppUnsavedChangesGuard(
  dirty: _isDirty,
  busy: _saving,
  onDiscard: () => context.popOrGoHome(),
  child: AppScaffold(onBack: () => context.go(Routes.home), ...),
);
```

Compute `dirty` by comparing the current values with the initial ones, as the Items form does (`bool get _isDirty => _values != _initial;`), so editing and then undoing is clean. While `busy` (saving), leaving is blocked without a prompt.

When `dirty`, a leave attempt shows the confirm dialog (title, message and a destructive "Discard" button). Discard calls `onDiscard` (without it, the guard pops when a page is beneath); the dialog's close button keeps editing.

After a successful save, leave with `context.popOrGoHome()` (`lib/app/router/navigation.dart`). It pops when a page is beneath and goes Home when the form was opened by a deep link and stands alone; a pop closes the route without consulting the guard. `onBack` gives such a page an app-bar back button to Home ([Deep links](deep-links.md#what-a-deep-link-opens)).

Limit: a `context.go()` that replaces the whole stack (an incoming deep link, a sign-out redirect) is not intercepted. If a product needs that, `GoRoute.onExit` is the way to guard it.
