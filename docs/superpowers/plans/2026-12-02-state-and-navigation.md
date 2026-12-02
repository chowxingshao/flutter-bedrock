# State and Navigation Patterns Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** One tested list-state pattern (`PagedListController`) used by Items and generated features, list filters in the URL, an unsaved-changes guard, a route-policy table, and custom-scheme + https deep links.

**Architecture:** The URL is the single source of truth for list filters: routes decode `?q=&status=` into a typed query and the screen watches a Riverpod family keyed by that query. `PagedListController<T, Q>` (core) handles pages inside one query. Route protection moves from hard-coded regexes into a `routePolicies` table. Deep links go through the same router redirect.

**Tech Stack:** Flutter 3.44.6 / Dart 3.12 on CI (local SDK is 3.41.6), flutter_riverpod 3.2.1, go_router ^17.3.0, very_good_analysis, fake_async 1.3.3, mocktail.

**Spec:** `docs/superpowers/specs/2026-12-02-state-and-navigation-design.md` (read it with this plan).

## Global Constraints

- Branch `feat/state-navigation` (already created; the spec is committed on it). Never push, open a PR or merge without the owner's explicit go-ahead.
- **Local toolchain hazard:** never run `flutter analyze`, `flutter pub get`, or `flutter test` without `--no-pub`; they rewrite `pubspec.lock`. Use `flutter test --no-pub …` and `dart analyze --fatal-infos --fatal-warnings`. If `pubspec.lock` changes anyway: `git checkout pubspec.lock` then `touch .dart_tool/package_config.json .dart_tool/package_graph.json`.
- After every `flutter gen-l10n`, check `git status --short pubspec.lock` is clean.
- Format only the files you touched: `dart format <files>`. Never `dart format lib`, and never format `lib/core/config/flavor.dart` or `lib/core/notifications/push_notification_service.dart`.
- Never run `tool/verify_generators.dart` locally (it only passes on CI's 3.44.6).
- The only expected local analyzer finding is the known 3.41 `unnecessary_import` info in `app_page_transitions_theme.dart`; anything else is yours to fix.
- No new dependencies. No version changes.
- Every user-facing string goes in `lib/l10n/app_en.arb`, `app_ms.arb` and `app_zh.arb`, then `flutter gen-l10n`; generated l10n files are committed.
- Screens use shared widgets from `lib/shared/widgets` (no raw `ListTile`, `CircularProgressIndicator`, etc.) and spacing tokens (`AppSpacing`), or `test/tool/shared_widget_usage_test.dart` / `tool/check_design_tokens.dart` fail.
- `lib/core` must not import `features`, `demo` or `catalog`; run `dart run tool/check_architecture.dart`.
- Never delete or rename a `// bedrock:anchor` line.
- Classes overriding `==`/`hashCode` are annotated `@immutable` (`package:flutter/foundation.dart` show immutable) — very_good_analysis requires it.
- Top-level providers whose type is not obvious get an explicit type (`AsyncNotifierProviderFamily`, `FutureProviderFamily` from `package:flutter_riverpod/misc.dart`).
- Commit after each task with a conventional message ending in the `Co-Authored-By:` trailer of the model that wrote it.

---

## File map

| File | Task | Responsibility |
| --- | --- | --- |
| `lib/core/state/paged_list.dart` (new) | 1 | `PageSlice<T>`, `PagedList<T>` |
| `lib/core/state/cache_for.dart` (new) | 1 | keep-alive-for-a-duration helper |
| `lib/core/state/paged_list_controller.dart` (new) | 1 | base `AsyncNotifier` for paged lists |
| `lib/core/navigation/url_query.dart` (new) | 2 | `UrlQueryCodec<Q>`, `locationWith` |
| `lib/shared/widgets/app_search/app_search_bar.dart` | 2 | follows a changed `initialValue` |
| `lib/app/router/routes.dart` | 3 | Items route constants |
| `lib/app/router/route_policy.dart` (new) | 3 | policy table, `bedrockRedirect`, `safeReturnPath` |
| `lib/app/router/route_guards.dart` (deleted) | 3 | replaced by `route_policy.dart` |
| `lib/app/router/app_router.dart` | 3, 4, 6 | `authEnabledProvider`, routes, deep-link normalisation, `errorBuilder` |
| `lib/features/auth/presentation/screens/login_screen.dart` | 3 | return navigation by policy |
| `tool/generator/wiring.dart`, `tool/generate.dart` | 3, 7 | `route-policies` anchor, generated route + policy |
| `lib/features/items/**` | 4, 5 | migration to the standard; dirty guard |
| `test/support/pump_router.dart` (new) | 4 | pumps the real `App` + router |
| `lib/shared/widgets/forms/app_unsaved_changes_guard.dart` (new) | 5 | dirty-form leave confirmation |
| `lib/app/screens/route_not_found_screen.dart` (new) | 6 | unknown-route page |
| `android/app/src/main/AndroidManifest.xml`, `ios/Runner/Info.plist`, `tool/native_contract.json`, `tool/check_native_config.dart`, `tool/setup_project.dart` | 6 | deep links |
| `tool/templates/feature/**` | 7 | paged generator output |
| `docs/**`, `CHANGELOG.md` | 8 | docs, changelog, roadmap |

---

### Task 1: Paged list core

**Files:**
- Create: `lib/core/state/paged_list.dart`
- Create: `lib/core/state/cache_for.dart`
- Create: `lib/core/state/paged_list_controller.dart`
- Test: `test/core/state/paged_list_controller_test.dart`

**Interfaces:**
- Consumes: `onlineStatusProvider` (`StreamProvider<bool>`, `lib/core/di/providers.dart`), `Result`/`Success`/`Failure` (`lib/core/result/result.dart`), `FutureResult<T>` = `Future<Result<T>>` (`lib/core/utils/typedefs.dart`), `AppException` (`lib/core/error/app_exception.dart`).
- Produces:
  - `class PageSlice<T> { const PageSlice({required List<T> items, required int total}); }`
  - `class PagedList<T> { const PagedList({required List<T> items, required int total, required int page, bool isLoadingMore = false, AppException? loadMoreError}); bool get hasMore; }`
  - `void cacheFor(Ref ref, Duration duration)`
  - `abstract class PagedListController<T, Q> extends AsyncNotifier<PagedList<T>>` with constructor `PagedListController(this.query)`, `final Q query`, `int get pageSize` (20), `Duration get cacheDuration` (30 s), abstract `FutureResult<PageSlice<T>> fetchPage(Q query, int page, int pageSize)` and `Object idOf(T item)`, and `Future<void> loadMore()`, `Future<void> refresh()`.
  - Feature providers are declared as `AsyncNotifierProvider.autoDispose.family<C, PagedList<T>, Q>(C.new, retry: (_, _) => null)`.

- [ ] **Step 1: Write the failing tests**

Create `test/core/state/paged_list_controller_test.dart`:

```dart
import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/state/paged_list.dart';
import 'package:flutter_bedrock/core/state/paged_list_controller.dart';
import 'package:flutter_bedrock/core/utils/typedefs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show AsyncNotifierProviderFamily;
import 'package:flutter_test/flutter_test.dart';

class _Row {
  const _Row(this.id);
  final String id;
}

/// Records each fetch; the test completes it with [succeed] or [fail].
class _Fetcher {
  final calls = <(String, int)>[];
  final _pending = <Completer<Result<PageSlice<_Row>>>>[];

  FutureResult<PageSlice<_Row>> call(String query, int page) {
    calls.add((query, page));
    final completer = Completer<Result<PageSlice<_Row>>>();
    _pending.add(completer);
    return completer.future;
  }

  void succeed(int call, List<String> ids, {required int total}) =>
      _pending[call].complete(
        Success(PageSlice(items: [for (final id in ids) _Row(id)], total: total)),
      );

  void fail(int call) =>
      _pending[call].complete(const Failure(NetworkException('offline')));
}

final _fetcherProvider = Provider<_Fetcher>(
  (ref) => throw UnimplementedError('overridden in tests'),
);

class _Controller extends PagedListController<_Row, String> {
  _Controller(super.query);

  @override
  FutureResult<PageSlice<_Row>> fetchPage(
    String query,
    int page,
    int pageSize,
  ) => ref.read(_fetcherProvider).call(query, page);

  @override
  Object idOf(_Row item) => item.id;
}

final AsyncNotifierProviderFamily<_Controller, PagedList<_Row>, String> _rows =
    AsyncNotifierProvider.autoDispose
        .family<_Controller, PagedList<_Row>, String>(
          _Controller.new,
          retry: (_, _) => null,
        );

Future<void> _flush() => Future<void>.delayed(Duration.zero);

typedef _Harness = ({
  ProviderContainer container,
  _Fetcher fetcher,
  StreamController<bool> online,
});

_Harness _harness() {
  final fetcher = _Fetcher();
  final online = StreamController<bool>();
  final container = ProviderContainer(
    overrides: [
      _fetcherProvider.overrideWithValue(fetcher),
      onlineStatusProvider.overrideWith((ref) => online.stream),
    ],
  );
  addTearDown(container.dispose);
  addTearDown(online.close);
  // A listener keeps the auto-dispose instance alive for the whole test.
  container.listen(_rows('q'), (_, _) {});
  return (container: container, fetcher: fetcher, online: online);
}

List<String> _ids(_Harness t) =>
    t.container.read(_rows('q')).value!.items.map((row) => row.id).toList();

void main() {
  test('build loads the first page', () async {
    final t = _harness();
    t.fetcher.succeed(0, ['1', '2'], total: 5);
    final list = await t.container.read(_rows('q').future);
    expect(t.fetcher.calls, [('q', 1)]);
    expect(list.items.map((row) => row.id), ['1', '2']);
    expect(list.page, 1);
    expect(list.hasMore, isTrue);
  });

  test('a failed first page is the provider error', () async {
    final t = _harness();
    t.fetcher.fail(0);
    await expectLater(
      t.container.read(_rows('q').future),
      throwsA(isA<NetworkException>()),
    );
    expect(t.container.read(_rows('q')).hasError, isTrue);
  });

  test('loadMore appends the next page without duplicates', () async {
    final t = _harness();
    t.fetcher.succeed(0, ['1', '2'], total: 4);
    await t.container.read(_rows('q').future);
    final more = t.container.read(_rows('q').notifier).loadMore();
    expect(t.container.read(_rows('q')).value!.isLoadingMore, isTrue);
    t.fetcher.succeed(1, ['2', '3'], total: 4);
    await more;
    expect(t.fetcher.calls.last, ('q', 2));
    expect(_ids(t), ['1', '2', '3']);
    final list = t.container.read(_rows('q')).value!;
    expect(list.page, 2);
    expect(list.isLoadingMore, isFalse);
  });

  test('a failed loadMore keeps the rows; retrying fetches the same page', () async {
    final t = _harness();
    t.fetcher.succeed(0, ['1'], total: 3);
    await t.container.read(_rows('q').future);
    final notifier = t.container.read(_rows('q').notifier);
    final first = notifier.loadMore();
    t.fetcher.fail(1);
    await first;
    var list = t.container.read(_rows('q')).value!;
    expect(_ids(t), ['1']);
    expect(list.page, 1);
    expect(list.loadMoreError, isA<NetworkException>());

    final retry = notifier.loadMore();
    expect(t.fetcher.calls.last, ('q', 2));
    t.fetcher.succeed(2, ['2'], total: 3);
    await retry;
    list = t.container.read(_rows('q')).value!;
    expect(_ids(t), ['1', '2']);
    expect(list.loadMoreError, isNull);
  });

  test('loadMore does nothing while loading or once every row is loaded', () async {
    final t = _harness();
    t.fetcher.succeed(0, ['1'], total: 2);
    await t.container.read(_rows('q').future);
    final notifier = t.container.read(_rows('q').notifier);
    final first = notifier.loadMore();
    await notifier.loadMore();
    expect(t.fetcher.calls, hasLength(2));
    t.fetcher.succeed(1, ['2'], total: 2);
    await first;
    await notifier.loadMore();
    expect(t.fetcher.calls, hasLength(2));
  });

  test('a page that arrives after refresh is discarded', () async {
    final t = _harness();
    t.fetcher.succeed(0, ['1'], total: 3);
    await t.container.read(_rows('q').future);
    final notifier = t.container.read(_rows('q').notifier);
    final more = notifier.loadMore();
    final refresh = notifier.refresh();
    await _flush();
    expect(t.fetcher.calls, [('q', 1), ('q', 2), ('q', 1)]);
    t.fetcher.succeed(2, ['9'], total: 1);
    await refresh;
    t.fetcher.succeed(1, ['2'], total: 3);
    await more;
    await _flush();
    expect(_ids(t), ['9']);
  });

  test('refresh reports a failure through state instead of throwing', () async {
    final t = _harness();
    t.fetcher.succeed(0, ['1'], total: 1);
    await t.container.read(_rows('q').future);
    final refresh = t.container.read(_rows('q').notifier).refresh();
    await _flush();
    t.fetcher.fail(1);
    await expectLater(refresh, completes);
    expect(t.container.read(_rows('q')).hasError, isTrue);
  });

  test('coming back online retries a failed first load once', () async {
    final t = _harness();
    t.fetcher.fail(0);
    await expectLater(
      t.container.read(_rows('q').future),
      throwsA(isA<NetworkException>()),
    );
    t.online.add(false);
    await _flush();
    t.online.add(true);
    await _flush();
    expect(t.fetcher.calls, hasLength(2));
    // The retry is still loading, so a second reconnect does not stack another.
    t.online
      ..add(false)
      ..add(true);
    await _flush();
    expect(t.fetcher.calls, hasLength(2));
  });

  test('coming back online leaves loaded data alone', () async {
    final t = _harness();
    t.fetcher.succeed(0, ['1'], total: 1);
    await t.container.read(_rows('q').future);
    t.online
      ..add(false)
      ..add(true);
    await _flush();
    expect(t.fetcher.calls, hasLength(1));
  });

  test('an unwatched query stays cached for 30 seconds, then is disposed', () {
    fakeAsync((async) {
      final fetcher = _Fetcher();
      final container = ProviderContainer(
        overrides: [
          _fetcherProvider.overrideWithValue(fetcher),
          onlineStatusProvider.overrideWith(
            (ref) => const Stream<bool>.empty(),
          ),
        ],
      );
      final subscription = container.listen(_rows('q'), (_, _) {});
      fetcher.succeed(0, ['1'], total: 1);
      async.flushMicrotasks();
      subscription.close();
      async.elapse(const Duration(seconds: 29));
      expect(container.exists(_rows('q')), isTrue);
      async.elapse(const Duration(seconds: 2));
      expect(container.exists(_rows('q')), isFalse);
      container.dispose();
    });
  });
}
```

- [ ] **Step 2: Run the tests and see them fail**

Run: `flutter test --no-pub test/core/state/paged_list_controller_test.dart`
Expected: compilation errors (`paged_list.dart` / `paged_list_controller.dart` do not exist).

- [ ] **Step 3: Write `lib/core/state/paged_list.dart`**

```dart
import 'package:flutter_bedrock/core/error/app_exception.dart';

/// One page of a list as a repository returns it.
class PageSlice<T> {
  const PageSlice({required this.items, required this.total});

  final List<T> items;

  /// Rows matching the query across all pages.
  final int total;
}

/// State of a paged list held by a `PagedListController`.
class PagedList<T> {
  const PagedList({
    required this.items,
    required this.total,
    required this.page,
    this.isLoadingMore = false,
    this.loadMoreError,
  });

  /// Rows loaded so far, without duplicates, in server order.
  final List<T> items;

  final int total;

  /// The last page loaded (1-based).
  final int page;

  /// A next page is being fetched.
  final bool isLoadingMore;

  /// Why the last `loadMore` failed; the loaded rows stay visible. Cleared by
  /// the next `loadMore`.
  final AppException? loadMoreError;

  bool get hasMore => items.length < total;
}
```

- [ ] **Step 4: Write `lib/core/state/cache_for.dart`**

```dart
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Keeps an auto-dispose provider alive for [duration] after its last
/// listener leaves, so going Back to a recent screen or query does not
/// reload it. Call it from `build`.
void cacheFor(Ref ref, Duration duration) {
  final link = ref.keepAlive();
  Timer? timer;
  ref
    ..onCancel(() {
      timer?.cancel();
      timer = Timer(duration, link.close);
    })
    ..onResume(() => timer?.cancel())
    ..onDispose(() => timer?.cancel());
}
```

- [ ] **Step 5: Write `lib/core/state/paged_list_controller.dart`**

```dart
import 'dart:async';

import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/state/cache_for.dart';
import 'package:flutter_bedrock/core/state/paged_list.dart';
import 'package:flutter_bedrock/core/utils/typedefs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The standard controller for an async, paged, filtered list
/// (docs/state-and-navigation.md).
///
/// One instance per query: declare the provider as an auto-dispose family
/// keyed by [Q], so a response for an old filter can never reach the new one.
///
/// ```dart
/// final AsyncNotifierProviderFamily<OrdersController, PagedList<Order>, OrdersQuery>
/// ordersListProvider = AsyncNotifierProvider.autoDispose
///     .family<OrdersController, PagedList<Order>, OrdersQuery>(
///       OrdersController.new,
///       retry: (_, _) => null, // RetryInterceptor already retries requests
///     );
///
/// class OrdersController extends PagedListController<Order, OrdersQuery> {
///   OrdersController(super.query);
///   @override
///   FutureResult<PageSlice<Order>> fetchPage(OrdersQuery query, int page, int pageSize) =>
///       ref.read(ordersRepositoryProvider).list(query, page: page, pageSize: pageSize);
///   @override
///   Object idOf(Order item) => item.id;
/// }
/// ```
///
/// [Q] must implement `==` and `hashCode`.
abstract class PagedListController<T, Q> extends AsyncNotifier<PagedList<T>> {
  PagedListController(this.query);

  final Q query;

  int get pageSize => 20;

  /// How long an unwatched query stays cached.
  Duration get cacheDuration => const Duration(seconds: 30);

  FutureResult<PageSlice<T>> fetchPage(Q query, int page, int pageSize);

  /// Identity used to drop rows that shift between pages.
  Object idOf(T item);

  @override
  Future<PagedList<T>> build() async {
    cacheFor(ref, cacheDuration);
    ref.listen<AsyncValue<bool>>(onlineStatusProvider, (previous, next) {
      final reconnected = previous?.value == false && next.value == true;
      if (reconnected && state is AsyncError) unawaited(refresh());
    });
    final result = await fetchPage(query, 1, pageSize);
    return switch (result) {
      Success(:final value) => PagedList(
        items: _unique(value.items),
        total: value.total,
        page: 1,
      ),
      Failure(:final error) => throw error,
    };
  }

  /// Fetches and appends the next page. Does nothing while the list is
  /// loading or when every row is loaded. A failure keeps the rows and sets
  /// [PagedList.loadMoreError]; calling again retries the same page.
  Future<void> loadMore() async {
    final current = state.value;
    if (current == null ||
        state.isLoading ||
        current.isLoadingMore ||
        !current.hasMore) {
      return;
    }
    final loading = PagedList<T>(
      items: current.items,
      total: current.total,
      page: current.page,
      isLoadingMore: true,
    );
    state = AsyncData(loading);
    final result = await fetchPage(query, current.page + 1, pageSize);
    // A refresh or rebuild during the fetch replaced the state: drop the page.
    if (!ref.mounted || state.isLoading || !identical(state.value, loading)) {
      return;
    }
    state = AsyncData(switch (result) {
      Success(:final value) => PagedList(
        items: _unique([...current.items, ...value.items]),
        total: value.total,
        page: current.page + 1,
      ),
      Failure(:final error) => PagedList(
        items: current.items,
        total: current.total,
        page: current.page,
        loadMoreError: error,
      ),
    });
  }

  /// Reloads from the first page. A failure is shown through the provider's
  /// error state, so it is not rethrown to pull-to-refresh or retry buttons.
  Future<void> refresh() async {
    ref.invalidateSelf();
    try {
      await future;
    } on AppException {
      // Already surfaced as the provider's AsyncError.
    }
  }

  List<T> _unique(Iterable<T> items) {
    final seen = <Object>{};
    return [
      for (final item in items)
        if (seen.add(idOf(item))) item,
    ];
  }
}
```

- [ ] **Step 6: Run the tests and see them pass**

Run: `flutter test --no-pub test/core/state/paged_list_controller_test.dart`
Expected: all tests pass. If "a page that arrives after refresh is discarded" fails because the notifier is recreated on rebuild and `refresh()` on the old instance throws, keep the test and fix the controller (not the test): the late `loadMore` must leave the refreshed state untouched.

- [ ] **Step 7: Analyze, format, architecture**

Run: `dart format lib/core/state test/core/state` then `dart analyze --fatal-infos --fatal-warnings lib/core/state test/core/state` and `dart run tool/check_architecture.dart`.
Expected: no issues; architecture OK.

- [ ] **Step 8: Commit**

```bash
git add lib/core/state test/core/state
git commit -m "feat(state): PagedListController for async, paged, filtered lists"
```

---

### Task 2: URL query codec and search-bar sync

**Files:**
- Create: `lib/core/navigation/url_query.dart`
- Modify: `lib/shared/widgets/app_search/app_search_bar.dart` (add `didUpdateWidget` to `_AppSearchBarState`)
- Test: `test/core/navigation/url_query_test.dart`, `test/shared/widgets/app_search_bar_sync_test.dart`

**Interfaces:**
- Produces:
  - `abstract interface class UrlQueryCodec<Q> { Q decode(Map<String, String> params); Map<String, String> encode(Q query); }`
  - `String locationWith(String path, Map<String, String> params)`
  - `AppSearchBar` follows a changed `initialValue` when no debounced keystroke is pending.

- [ ] **Step 1: Write the failing tests**

`test/core/navigation/url_query_test.dart`:

```dart
import 'package:flutter_bedrock/core/navigation/url_query.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('locationWith gives the bare path for empty params', () {
    expect(locationWith('/home', const {}), '/home');
  });

  test('locationWith encodes params as a query string', () {
    expect(
      locationWith('/home', const {'q': 'desk lamp', 'status': 'active'}),
      '/home?q=desk+lamp&status=active',
    );
  });

  test('locationWith output parses back to the same params', () {
    final uri = Uri.parse(locationWith('/x', const {'q': 'a&b=c'}));
    expect(uri.queryParameters, {'q': 'a&b=c'});
  });
}
```

`test/shared/widgets/app_search_bar_sync_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/widgets/app_search/app_search_bar.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/pump_app.dart';

void main() {
  late StateSetter setOuter;
  var value = 'one';

  Future<void> pumpBar(WidgetTester tester) => pumpApp(
    tester,
    Scaffold(
      body: StatefulBuilder(
        builder: (context, setState) {
          setOuter = setState;
          return AppSearchBar(
            hintText: 'Search',
            initialValue: value,
            onChanged: (_) {},
          );
        },
      ),
    ),
  );

  setUp(() => value = 'one');

  testWidgets('follows a new initialValue when nothing is being typed', (
    tester,
  ) async {
    await pumpBar(tester);
    setOuter(() => value = 'two');
    await tester.pump();
    expect(find.text('two'), findsOneWidget);
  });

  testWidgets('keeps what the user is typing', (tester) async {
    await pumpBar(tester);
    await tester.enterText(find.byType(TextField), 'typed');
    setOuter(() => value = 'two');
    await tester.pump();
    expect(find.text('typed'), findsOneWidget);
    // Let the pending debounce fire before the test ends.
    await tester.pump(const Duration(milliseconds: 400));
  });
}
```

- [ ] **Step 2: Run and see them fail**

Run: `flutter test --no-pub test/core/navigation/url_query_test.dart test/shared/widgets/app_search_bar_sync_test.dart`
Expected: the codec test fails to compile; "follows a new initialValue" fails (text stays `one`).

- [ ] **Step 3: Write `lib/core/navigation/url_query.dart`**

```dart
/// Typed state in a route's query string (docs/state-and-navigation.md).
///
/// [encode] leaves out values equal to the default, so the default query is
/// the bare path. [decode] falls back to the default for a missing or
/// invalid value, so a hand-edited or stale link never breaks the screen.
abstract interface class UrlQueryCodec<Q> {
  Q decode(Map<String, String> params);

  Map<String, String> encode(Q query);
}

/// [path] with [params] as its query string; the bare path when empty.
String locationWith(String path, Map<String, String> params) =>
    params.isEmpty ? path : Uri(path: path, queryParameters: params).toString();
```

- [ ] **Step 4: Add the sync to `_AppSearchBarState`** (after `initState`)

```dart
  /// Follows a new [AppSearchBar.initialValue] — a deep link or Back to a
  /// different `?q=` — unless the user has a keystroke waiting to be sent,
  /// so the owner's echo of a half-typed term never overwrites the field.
  @override
  void didUpdateWidget(AppSearchBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = widget.initialValue ?? '';
    final pending = _debounce?.isActive ?? false;
    if (next != (oldWidget.initialValue ?? '') &&
        !pending &&
        next != _controller.text.trim()) {
      _controller.text = next;
    }
  }
```

- [ ] **Step 5: Run and see them pass**

Run: `flutter test --no-pub test/core/navigation/url_query_test.dart test/shared/widgets/app_search_bar_sync_test.dart test/shared`
Expected: PASS (all shared widget tests still green).

- [ ] **Step 6: Analyze, format**

Run: `dart format lib/core/navigation/url_query.dart lib/shared/widgets/app_search/app_search_bar.dart test/core/navigation test/shared/widgets/app_search_bar_sync_test.dart` then `dart analyze --fatal-infos --fatal-warnings lib/core lib/shared test/core test/shared`.

- [ ] **Step 7: Commit**

```bash
git add lib/core/navigation/url_query.dart lib/shared/widgets/app_search/app_search_bar.dart test/core/navigation test/shared/widgets/app_search_bar_sync_test.dart
git commit -m "feat(navigation): URL query codec; AppSearchBar follows its initial value"
```

---

### Task 3: Route constants and the route-policy table

**Files:**
- Modify: `lib/app/router/routes.dart`
- Create: `lib/app/router/route_policy.dart`
- Delete: `lib/app/router/route_guards.dart`, `test/app/router/route_guards_test.dart`
- Modify: `lib/app/router/app_router.dart`
- Modify: `lib/features/auth/presentation/screens/login_screen.dart:2,43-52`
- Modify: `tool/generator/wiring.dart` (anchor constants and `anchors` map)
- Modify: `tool/generate.dart:115-117` (`authTip`), `docs/generators.md:50`
- Test: `test/app/router/route_policy_test.dart`

**Interfaces:**
- Consumes: `Routes` constants.
- Produces:
  - `Routes.item = '/items/:id'`, `Routes.itemName = 'item'`, `Routes.itemNew = '/items/new'`, `Routes.itemNewName = 'item-new'`, `Routes.itemEdit = '/items/:id/edit'`, `Routes.itemEditName = 'item-edit'`, `static String itemPath(String id)`, `static String itemEditPath(String id)`.
  - `class RoutePolicy { const RoutePolicy(String pattern, {String? permission, bool signedIn = false, bool returnable = true, bool shellTab = false}); bool get requiresAuth; bool matches(String path); }`
  - `const List<RoutePolicy> routePolicies`, `RoutePolicy? policyFor(String path)`.
  - `String? bedrockRedirect({required Uri location, required bool authEnabled, required bool signedIn, required Set<String> permissions})`.
  - `String safeReturnPath(String? from)`.
  - `final authEnabledProvider = Provider<bool>(...)` in `app_router.dart`.
  - `const routePoliciesAnchor = '// bedrock:anchor route-policies'`, `const routePolicyFile = 'lib/app/router/route_policy.dart'` in `wiring.dart`.

- [ ] **Step 1: Write the failing tests** — `test/app/router/route_policy_test.dart` (replaces `route_guards_test.dart`; every old case is kept)

```dart
import 'package:flutter_bedrock/app/router/route_policy.dart';
import 'package:flutter_test/flutter_test.dart';

String? redirect(
  String location, {
  bool authEnabled = true,
  bool signedIn = false,
  Set<String> permissions = const {},
}) => bedrockRedirect(
  location: Uri.parse(location),
  authEnabled: authEnabled,
  signedIn: signedIn,
  permissions: permissions,
);

void main() {
  group('bedrockRedirect', () {
    test('reads stay public', () {
      expect(redirect('/home'), isNull);
      expect(redirect('/home?q=lamp'), isNull);
      expect(redirect('/items/1'), isNull);
    });

    test('writes require sign-in and carry the location', () {
      expect(
        redirect('/items/new'),
        '/login?from=${Uri.encodeComponent('/items/new')}',
      );
      expect(
        redirect('/items/1/edit'),
        '/login?from=${Uri.encodeComponent('/items/1/edit')}',
      );
    });

    test('writes require the permission', () {
      expect(
        redirect('/items/1/edit', signedIn: true, permissions: {'items.read'}),
        '/forbidden',
      );
      expect(
        redirect('/items/new', signedIn: true, permissions: {'items.write'}),
        isNull,
      );
    });

    test('nothing is protected while auth is off', () {
      expect(redirect('/items/new', authEnabled: false), isNull);
    });

    test('unknown paths are left to the router', () {
      expect(redirect('/nowhere'), isNull);
    });
  });

  test('requiresAuth follows signedIn and permission', () {
    expect(const RoutePolicy('/x').requiresAuth, isFalse);
    expect(const RoutePolicy('/x', signedIn: true).requiresAuth, isTrue);
    expect(const RoutePolicy('/x', permission: 'p').requiresAuth, isTrue);
  });

  test('policyFor: literals win by order, parameters match one segment', () {
    expect(policyFor('/items/new')?.permission, 'items.write');
    expect(policyFor('/items/42')?.pattern, '/items/:id');
    expect(policyFor('/items/42/edit')?.pattern, '/items/:id/edit');
    expect(policyFor('/home')?.shellTab, isTrue);
    expect(policyFor('/items/'), isNull);
    expect(policyFor('/items/1/edit/x'), isNull);
    expect(policyFor('/unknown'), isNull);
  });

  group('safeReturnPath', () {
    test('keeps known internal destinations and their query', () {
      expect(safeReturnPath('/items/1/edit'), '/items/1/edit');
      expect(safeReturnPath('/items/42'), '/items/42');
      expect(
        safeReturnPath('/home?q=lamp&status=active'),
        '/home?q=lamp&status=active',
      );
    });

    test('falls back to home for anything else', () {
      for (final from in [
        null,
        '',
        'https://evil.example',
        '//evil.example',
        'javascript:alert(1)',
        'items/1',
        '/unknown',
        '/items/1/edit/x',
      ]) {
        expect(safeReturnPath(from), '/home', reason: '$from');
      }
    });
  });
}
```

- [ ] **Step 2: Run and see it fail**

Run: `flutter test --no-pub test/app/router/route_policy_test.dart`
Expected: compile error (`route_policy.dart` missing).

- [ ] **Step 3: Add the route constants** — in `lib/app/router/routes.dart`, between the settings constants and the "Routes pushed over the shell" comment:

```dart
  // Items, pushed over the shell. `/items/new` must stay before `/items/:id`
  // in the router and in `routePolicies`.
  static const itemNew = '/items/new';
  static const itemNewName = 'item-new';

  static const item = '/items/:id';
  static const itemName = 'item';

  static const itemEdit = '/items/:id/edit';
  static const itemEditName = 'item-edit';

  static String itemPath(String id) => '/items/${Uri.encodeComponent(id)}';
  static String itemEditPath(String id) => '${itemPath(id)}/edit';
```

- [ ] **Step 4: Write `lib/app/router/route_policy.dart`**

```dart
import 'package:flutter_bedrock/app/router/routes.dart';

/// Who may open a route, and whether sign-in may return to it
/// (docs/state-and-navigation.md). One entry per route; the first match wins.
class RoutePolicy {
  const RoutePolicy(
    this.pattern, {
    this.permission,
    this.signedIn = false,
    this.returnable = true,
    this.shellTab = false,
  });

  /// A go_router path pattern; `:name` matches one non-empty segment.
  final String pattern;

  /// Permission required to open the route; implies sign-in.
  final String? permission;

  /// Requires sign-in without a specific permission.
  final bool signedIn;

  /// May be the `from` target that sign-in returns to.
  final bool returnable;

  /// A bottom-nav tab: opened with `go`. Other routes are pushed over Home.
  final bool shellTab;

  bool get requiresAuth => signedIn || permission != null;

  bool matches(String path) {
    final want = pattern.split('/');
    final got = path.split('/');
    if (want.length != got.length) return false;
    for (var i = 0; i < want.length; i++) {
      if (want[i].startsWith(':')) {
        if (got[i].isEmpty) return false;
      } else if (want[i] != got[i]) {
        return false;
      }
    }
    return true;
  }
}

/// Every route a user can be sent to. `tool/generate.dart feature` inserts
/// its entries above the `bedrock:anchor` line; keep it (docs/generators.md).
const routePolicies = <RoutePolicy>[
  RoutePolicy(Routes.home, shellTab: true),
  RoutePolicy(Routes.settings, shellTab: true),
  RoutePolicy(Routes.itemNew, permission: 'items.write'),
  RoutePolicy(Routes.itemEdit, permission: 'items.write'),
  RoutePolicy(Routes.item),
  // bedrock:anchor route-policies
];

RoutePolicy? policyFor(String path) {
  for (final policy in routePolicies) {
    if (policy.matches(path)) return policy;
  }
  return null;
}

/// Where the router sends [location] instead, or `null` to let it through.
String? bedrockRedirect({
  required Uri location,
  required bool authEnabled,
  required bool signedIn,
  required Set<String> permissions,
}) {
  final policy = policyFor(location.path);
  if (!authEnabled || policy == null || !policy.requiresAuth) return null;
  if (!signedIn) {
    return '${Routes.login}?from=${Uri.encodeComponent(location.toString())}';
  }
  final permission = policy.permission;
  return permission == null || permissions.contains(permission)
      ? null
      : '/forbidden';
}

/// Accepts a post-sign-in destination only when it is an internal path whose
/// route is returnable; its query is kept. Anything else goes home.
String safeReturnPath(String? from) {
  final uri = from == null || from.isEmpty ? null : Uri.tryParse(from);
  if (uri == null ||
      uri.hasScheme ||
      uri.hasAuthority ||
      !uri.path.startsWith('/') ||
      uri.path.startsWith('//')) {
    return Routes.home;
  }
  final policy = policyFor(uri.path);
  return policy != null && policy.returnable ? uri.toString() : Routes.home;
}
```

- [ ] **Step 5: Wire the router** — in `lib/app/router/app_router.dart`:
  - Replace `import 'package:flutter_bedrock/app/router/route_guards.dart';` with `import 'package:flutter_bedrock/app/router/route_policy.dart';`.
  - Add above `goRouterProvider`:

```dart
/// Whether sign-in is on. A provider so router tests can turn it on without
/// loading `Env`.
final authEnabledProvider = Provider<bool>(
  (ref) => Env.maybeInstance?.capabilities.auth ?? false,
);
```

  - Replace the `redirect:` argument with:

```dart
    redirect: (context, state) => bedrockRedirect(
      location: state.uri,
      authEnabled: ref.read(authEnabledProvider),
      signedIn: ref.read(sessionManagerProvider).isAuthenticated,
      permissions: ref.read(sessionManagerProvider).currentUser?.roles ?? {},
    ),
```

  - Replace `GoRoute(path: '/items/new', builder: (_, _) => const ItemFormScreen()),` with `GoRoute(path: Routes.itemNew, name: Routes.itemNewName, builder: (_, _) => const ItemFormScreen()),` and give the edit route `path: Routes.itemEdit, name: Routes.itemEditName,`.
  - In the login route's `redirect`, use `ref.read(authEnabledProvider)` instead of `Env.maybeInstance?.capabilities.auth ?? false`.

- [ ] **Step 6: Update the login screen** — `lib/features/auth/presentation/screens/login_screen.dart`: import `route_policy.dart` instead of `route_guards.dart` (and `routes.dart` if not imported), and replace the `/items/` branch:

```dart
      final returnPath = safeReturnPath(
        GoRouterState.of(context).uri.queryParameters['from'],
      );
      final router = GoRouter.of(context);
      // Tabs are opened directly; other routes are pushed over Home so Back
      // has somewhere to go.
      if (policyFor(Uri.parse(returnPath).path)?.shellTab ?? true) {
        router.go(returnPath);
      } else {
        router.go(Routes.home);
        await router.push<void>(returnPath);
      }
```

- [ ] **Step 7: Delete the old guard** — `git rm lib/app/router/route_guards.dart test/app/router/route_guards_test.dart`. Then `grep -rn "route_guards" lib test tool docs/generators.md` must print nothing; fix any hit.

- [ ] **Step 8: Register the anchor and update generator text**
  - `tool/generator/wiring.dart`: add

```dart
const routePoliciesAnchor = '// bedrock:anchor route-policies';
const routePolicyFile = 'lib/app/router/route_policy.dart';
```

    and add `routePolicyFile: routePoliciesAnchor,` to `anchors`.
  - `tool/generate.dart`: change `authTip` to `'With auth enabled, /$kebab is public like the Items list; to protect it, give its entry in lib/app/router/route_policy.dart a permission or signedIn: true.'`.
  - `docs/generators.md:50`: same change in prose ("…give its `RoutePolicy` in `lib/app/router/route_policy.dart` a `permission` or `signedIn: true`").

- [ ] **Step 9: Run the tests**

Run: `flutter test --no-pub test/app test/tool/generator_anchors_test.dart test/tool/generate_test.dart test/features/auth`
Expected: PASS. (The anchors test now also checks `route_policy.dart`.)

- [ ] **Step 10: Analyze, format, commit**

Run: `dart format lib/app/router lib/features/auth/presentation/screens/login_screen.dart tool/generator/wiring.dart tool/generate.dart test/app/router` and `dart analyze --fatal-infos --fatal-warnings`.

```bash
git add -A lib/app/router lib/features/auth test/app/router tool/generator/wiring.dart tool/generate.dart docs/generators.md
git commit -m "feat(router): route-policy table replaces hard-coded guards"
```

---

### Task 4: Migrate Items to the standard

**Files:**
- Modify: `lib/features/items/domain/item.dart` (`ItemQuery`, remove `ItemPage`, repository signature)
- Modify: `lib/features/items/data/item_repository_impl.dart`
- Rewrite: `lib/features/items/presentation/controllers/items_controller.dart`
- Rewrite: `lib/features/items/presentation/screens/items_screen.dart`
- Rewrite: `lib/features/items/presentation/screens/item_detail_screen.dart`
- Modify: `lib/features/items/presentation/screens/item_form_screen.dart` (save success, `ItemEditRoute`, remove `itemForEditProvider`)
- Modify: `lib/app/router/app_router.dart` (home builder, detail route)
- Create: `test/support/pump_router.dart`
- Test: `test/features/items/item_query_test.dart` (new), `test/features/items/items_controller_test.dart` (rewrite), `test/features/items/items_screen_test.dart` (update), `test/features/items/item_detail_test.dart` (update), `test/app/router/items_routing_test.dart` (new)

**Interfaces:**
- Consumes: Task 1 (`PagedListController`, `PagedList`, `PageSlice`), Task 2 (`UrlQueryCodec`, `locationWith`), Task 3 (`Routes.item*`, `authEnabledProvider`).
- Produces:
  - `@immutable class ItemQuery { const ItemQuery({String search = '', String? status}); static const UrlQueryCodec<ItemQuery> codec; Map<String, dynamic> toParameters({required int page, required int pageSize}); }` — URL keys `q` and `status` (`active`/`archived`).
  - `ItemRepository.list(ItemQuery query, {required int page, required int pageSize})` → `FutureResult<PageSlice<Item>>`.
  - `itemsListProvider` (`AsyncNotifierProviderFamily<ItemsController, PagedList<Item>, ItemQuery>`), `ItemsController extends PagedListController<Item, ItemQuery>`.
  - `itemProvider` (`FutureProviderFamily<Item, String>`), replacing `itemForEditProvider`.
  - `ItemsScreen({ItemQuery query = const ItemQuery()})`.
  - `pumpRouter(WidgetTester, String location, {ItemRepository? items, bool authEnabled = false})` → `Future<GoRouter>`; `currentLocation(GoRouter)` → `String`.

- [ ] **Step 1: Write the failing tests**

`test/features/items/item_query_test.dart`:

```dart
import 'package:flutter_bedrock/features/items/domain/item.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const codec = ItemQuery.codec;

  test('the default query encodes to no params', () {
    expect(codec.encode(const ItemQuery()), isEmpty);
  });

  test('round-trips search and status', () {
    const query = ItemQuery(search: 'desk lamp', status: 'archived');
    expect(codec.encode(query), {'q': 'desk lamp', 'status': 'archived'});
    expect(codec.decode(codec.encode(query)), query);
  });

  test('invalid and missing values fall back to defaults', () {
    expect(codec.decode(const {'status': 'bogus'}), const ItemQuery());
    expect(codec.decode(const {'q': '  lamp  '}), const ItemQuery(search: 'lamp'));
    expect(codec.decode(const {}), const ItemQuery());
  });

  test('queries are equal by value', () {
    expect(const ItemQuery(search: 'a'), const ItemQuery(search: 'a'));
    expect(const ItemQuery(search: 'a').hashCode, const ItemQuery(search: 'a').hashCode);
    expect(const ItemQuery(search: 'a'), isNot(const ItemQuery(search: 'b')));
  });

  test('toParameters adds paging', () {
    expect(
      const ItemQuery(search: 'x', status: 'active').toParameters(page: 2, pageSize: 20),
      {'search': 'x', 'status': 'active', 'page': 2, 'pageSize': 20},
    );
  });
}
```

`test/features/items/items_controller_test.dart` (replace the file):

```dart
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/state/paged_list.dart';
import 'package:flutter_bedrock/core/utils/typedefs.dart';
import 'package:flutter_bedrock/features/items/domain/item.dart';
import 'package:flutter_bedrock/features/items/presentation/controllers/items_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Item _item(String id) => Item(
  id: id,
  name: 'Item $id',
  description: '',
  status: 'active',
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

class _RecordingRepository implements ItemRepository {
  final calls = <(ItemQuery, int, int)>[];

  @override
  FutureResult<PageSlice<Item>> list(
    ItemQuery query, {
    required int page,
    required int pageSize,
  }) async {
    calls.add((query, page, pageSize));
    return Success(PageSlice(items: [_item('$page')], total: 2));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('each query is its own list, paged through the repository', () async {
    final repo = _RecordingRepository();
    final container = ProviderContainer(
      overrides: [
        itemsRepositoryProvider.overrideWithValue(repo),
        onlineStatusProvider.overrideWith((ref) => const Stream<bool>.empty()),
      ],
    );
    addTearDown(container.dispose);
    const active = ItemQuery(status: 'active');
    container.listen(itemsListProvider(active), (_, _) {});
    await container.read(itemsListProvider(active).future);
    await container.read(itemsListProvider(active).notifier).loadMore();

    expect(repo.calls, [(active, 1, 20), (active, 2, 20)]);
    expect(
      container.read(itemsListProvider(active)).value!.items.map((i) => i.id),
      ['1', '2'],
    );
    expect(container.exists(itemsListProvider(const ItemQuery())), isFalse);
  });
}
```

`test/support/pump_router.dart`:

```dart
import 'package:dio/dio.dart';
import 'package:flutter_bedrock/app/app.dart';
import 'package:flutter_bedrock/app/router/app_router.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';
import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_bedrock/demo/mock_dio_adapter.dart';
import 'package:flutter_bedrock/features/items/data/item_repository_impl.dart';
import 'package:flutter_bedrock/features/items/domain/item.dart';
import 'package:flutter_bedrock/features/items/presentation/controllers/items_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockSecureStorage extends Mock implements SecureStorage {}

/// Pumps the real [App] and router, then goes to [location]. Items come from
/// the in-memory mock backend (Desk lamp, Notebook, Travel mug) unless
/// [items] is given. The session starts signed out.
Future<GoRouter> pumpRouter(
  WidgetTester tester,
  String location, {
  ItemRepository? items,
  bool authEnabled = false,
}) async {
  SharedPreferences.setMockInitialValues({});
  final store = await KeyValueStore.create();
  final dio = Dio(BaseOptions(baseUrl: 'https://mock.bedrock.invalid'))
    ..httpClientAdapter = MockDioAdapter(MockBackend());
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        keyValueStoreProvider.overrideWithValue(store),
        sessionManagerProvider.overrideWithValue(
          SessionManager(_MockSecureStorage()),
        ),
        authEnabledProvider.overrideWithValue(authEnabled),
        itemsRepositoryProvider.overrideWithValue(
          items ?? ItemRepositoryImpl(BaseApi(dio)),
        ),
      ],
      child: const App(),
    ),
  );
  final router = ProviderScope.containerOf(
    tester.element(find.byType(App)),
  ).read(goRouterProvider);
  router.go(location);
  await tester.pumpAndSettle();
  return router;
}

String currentLocation(GoRouter router) =>
    router.routerDelegate.currentConfiguration.uri.toString();
```

If `App` fails to pump because a provider reaches an unregistered GetIt service, override that provider here with a fake and note it in the task report.

`test/app/router/items_routing_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/state/paged_list.dart';
import 'package:flutter_bedrock/core/utils/typedefs.dart';
import 'package:flutter_bedrock/features/items/domain/item.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/pump_router.dart';

/// One item per page, three in total; page 2 fails the first time.
class _PagedItems implements ItemRepository {
  var _failedOnce = false;

  @override
  FutureResult<PageSlice<Item>> list(
    ItemQuery query, {
    required int page,
    required int pageSize,
  }) async {
    if (page == 2 && !_failedOnce) {
      _failedOnce = true;
      return const Failure(NetworkException('offline'));
    }
    return Success(
      PageSlice(
        items: [
          Item(
            id: '$page',
            name: 'Row $page',
            description: '',
            status: 'active',
            createdAt: DateTime(2026),
            updatedAt: DateTime(2026),
          ),
        ],
        total: 3,
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('filters are restored from the URL', (tester) async {
    await pumpRouter(tester, '/home?q=Desk&status=active');
    expect(find.text('Desk lamp'), findsOneWidget);
    expect(find.text('Notebook'), findsNothing);
    expect(
      find.descendant(of: find.byType(TextField), matching: find.text('Desk')),
      findsOneWidget,
    );
    expect(find.text('Active'), findsWidgets);
  });

  testWidgets('searching rewrites the URL without a history entry', (
    tester,
  ) async {
    final router = await pumpRouter(tester, '/home');
    await tester.enterText(find.byType(TextField).first, 'Note');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(currentLocation(router), '/home?q=Note');
    expect(router.canPop(), isFalse);
    expect(find.text('Notebook'), findsOneWidget);
    expect(find.text('Desk lamp'), findsNothing);
  });

  testWidgets('Back from detail keeps the filters', (tester) async {
    final router = await pumpRouter(tester, '/home?q=Desk');
    await tester.tap(find.text('Desk lamp'));
    await tester.pumpAndSettle();
    expect(currentLocation(router), '/items/1');
    router.pop();
    await tester.pumpAndSettle();
    expect(currentLocation(router), '/home?q=Desk');
    expect(find.text('Desk lamp'), findsOneWidget);
    expect(find.text('Notebook'), findsNothing);
  });

  testWidgets('load more appends, shows a failure, and retries', (
    tester,
  ) async {
    await pumpRouter(tester, '/home', items: _PagedItems());
    expect(find.text('Row 1'), findsOneWidget);
    await tester.ensureVisible(find.text('Load more'));
    await tester.tap(find.text('Load more'));
    await tester.pumpAndSettle();
    expect(find.text('Row 2'), findsNothing);
    await tester.ensureVisible(find.text('Retry'));
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Row 2'), findsOneWidget);
  });
}
```

Update `test/features/items/items_screen_test.dart`: keep the large-text test (now `const ItemsScreen()` still compiles); replace the second test, which typed into the search field without a router, with:

```dart
  testWidgets('list loads and an unmatched search shows the empty state', (
    tester,
  ) async {
    await pumpRouter(tester, '/home');
    expect(find.text('Desk lamp'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'not present');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('No items yet'), findsOneWidget);
  });
```

(add `import '../../support/pump_router.dart';`, drop now-unused imports).

Update `test/features/items/item_detail_test.dart`: `initialLocation: '/items/1'`, routes `GoRoute(path: Routes.item, name: Routes.itemName, builder: (_, state) => ItemDetailScreen(id: state.pathParameters['id']!))` and `GoRoute(path: Routes.itemEdit, name: Routes.itemEditName, builder: (_, state) => ItemEditRoute(id: state.pathParameters['id']!))`; also override `onlineStatusProvider.overrideWith((ref) => const Stream<bool>.empty())`. The assertions stay.

- [ ] **Step 2: Run and see them fail**

Run: `flutter test --no-pub test/features/items test/app/router/items_routing_test.dart`
Expected: compile errors (`ItemQuery.codec`, `PageSlice`, `itemsListProvider`, `pumpRouter` dependencies).

- [ ] **Step 3: Domain** — in `lib/features/items/domain/item.dart`: add imports `package:flutter/foundation.dart` (show immutable), `package:flutter_bedrock/core/navigation/url_query.dart`, `package:flutter_bedrock/core/state/paged_list.dart`; replace `ItemQuery` and delete `ItemPage`:

```dart
/// The Items list filter. It lives in the URL (`/home?q=lamp&status=active`).
@immutable
class ItemQuery {
  const ItemQuery({this.search = '', this.status});

  final String search;

  /// `active`, `archived`, or `null` for all.
  final String? status;

  static const statuses = {'active', 'archived'};

  static const UrlQueryCodec<ItemQuery> codec = _ItemQueryCodec();

  Map<String, dynamic> toParameters({required int page, required int pageSize}) => {
    'search': search,
    if (status != null) 'status': status,
    'page': page,
    'pageSize': pageSize,
  };

  @override
  bool operator ==(Object other) =>
      other is ItemQuery && other.search == search && other.status == status;

  @override
  int get hashCode => Object.hash(search, status);
}

class _ItemQueryCodec implements UrlQueryCodec<ItemQuery> {
  const _ItemQueryCodec();

  @override
  ItemQuery decode(Map<String, String> params) {
    final status = params['status'];
    return ItemQuery(
      search: (params['q'] ?? '').trim(),
      status: ItemQuery.statuses.contains(status) ? status : null,
    );
  }

  @override
  Map<String, String> encode(ItemQuery query) => {
    if (query.search.isNotEmpty) 'q': query.search,
    if (query.status != null) 'status': query.status!,
  };
}
```

and change the repository method to `FutureResult<PageSlice<Item>> list(ItemQuery query, {required int page, required int pageSize});`.

- [ ] **Step 4: Data** — in `item_repository_impl.dart` replace `list`:

```dart
  @override
  FutureResult<PageSlice<Item>> list(
    ItemQuery query, {
    required int page,
    required int pageSize,
  }) => api.get(
    '/items',
    queryParameters: query.toParameters(page: page, pageSize: pageSize),
    parser: (json) => PageSlice(
      items: (json['items']! as List<dynamic>)
          .map((entry) => _item(entry as Json))
          .toList(),
      total: json['total']! as int,
    ),
  );
```

(import `paged_list.dart`). Then `grep -rn "ItemPage" lib test integration_test` must print nothing.

- [ ] **Step 5: Controller** — replace `items_controller.dart`:

```dart
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/state/paged_list.dart';
import 'package:flutter_bedrock/core/state/paged_list_controller.dart';
import 'package:flutter_bedrock/core/utils/typedefs.dart';
import 'package:flutter_bedrock/features/items/data/item_repository_impl.dart';
import 'package:flutter_bedrock/features/items/domain/item.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart'
    show AsyncNotifierProviderFamily, FutureProviderFamily;

final itemsRepositoryProvider = Provider<ItemRepository>(
  (ref) => ItemRepositoryImpl(ref.watch(baseApiProvider)),
);

/// One Items list per [ItemQuery]. Invalidate the whole family after a write:
/// `ref.invalidate(itemsListProvider)`.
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

/// One item, shared by the detail and edit screens.
final FutureProviderFamily<Item, String> itemProvider = FutureProvider
    .autoDispose
    .family<Item, String>((ref, id) async {
      final result = await ref.watch(itemsRepositoryProvider).get(id);
      return switch (result) {
        Success(:final value) => value,
        Failure(:final error) => throw error,
      };
    }, retry: (_, _) => null);
```

- [ ] **Step 6: List screen** — replace `items_screen.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/app/router/routes.dart';
import 'package:flutter_bedrock/core/navigation/url_query.dart';
import 'package:flutter_bedrock/core/state/paged_list.dart';
import 'package:flutter_bedrock/features/items/domain/item.dart';
import 'package:flutter_bedrock/features/items/presentation/controllers/items_controller.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_card/app_card.dart';
import 'package:flutter_bedrock/shared/widgets/app_list_tile/app_list_tile.dart';
import 'package:flutter_bedrock/shared/widgets/app_search/app_search_bar.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/app_progress_indicator.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_dropdown_field.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_scaffold/app_scaffold.dart';
import 'package:flutter_bedrock/shared/widgets/lists/app_async_view.dart';
import 'package:flutter_bedrock/shared/widgets/lists/app_list_view.dart';
import 'package:flutter_bedrock/shared/widgets/states/app_empty_state.dart';
import 'package:flutter_bedrock/shared/widgets/states/app_error_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// The Items list. Its filter comes from the URL (`/home?q=…&status=…`);
/// changing a filter rewrites the URL, which rebuilds this screen with the
/// new [query].
class ItemsScreen extends ConsumerWidget {
  const ItemsScreen({this.query = const ItemQuery(), super.key});

  final ItemQuery query;

  /// `go` keeps this tab's page (and the search field's focus) and adds no
  /// history entry, so Back does not step through keystrokes.
  void _setQuery(BuildContext context, ItemQuery next) {
    if (next == query) return;
    context.go(locationWith(Routes.home, ItemQuery.codec.encode(next)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final provider = itemsListProvider(query);
    final controller = ref.read(provider.notifier);
    return AppScaffold(
      title: l.itemsTitle,
      // One scroll view, so the filters scroll with large text and the
      // keyboard open.
      body: RefreshIndicator(
        onRefresh: controller.refresh,
        child: AppListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            AppButton(
              label: l.itemsNew,
              onPressed: () => context.pushNamed(Routes.itemNewName),
            ),
            const SizedBox(height: AppSpacing.md),
            AppSearchBar(
              hintText: l.itemsSearch,
              initialValue: query.search,
              onChanged: (value) => _setQuery(
                context,
                ItemQuery(search: value, status: query.status),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            AppDropdownField<String>(
              value: query.status ?? 'all',
              label: l.itemsStatus,
              items: [
                AppDropdownItem(value: 'all', label: l.itemsAll),
                AppDropdownItem(value: 'active', label: l.itemsActive),
                AppDropdownItem(value: 'archived', label: l.itemsArchived),
              ],
              onChanged: (value) => _setQuery(
                context,
                ItemQuery(
                  search: query.search,
                  status: value == 'all' ? null : value,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            AppAsyncView<PagedList<Item>>(
              value: ref.watch(provider),
              onRetry: controller.refresh,
              loadingBuilder: (_) => const AppProgressIndicator(),
              data: (list) => list.items.isEmpty
                  ? AppEmptyState(title: l.itemsEmpty)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final item in list.items) _ItemRow(item: item),
                        _LoadMoreFooter(
                          list: list,
                          onLoadMore: controller.loadMore,
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({required this.item});

  final Item item;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        padding: EdgeInsets.zero,
        child: AppListTile(
          title: item.name,
          subtitle: item.status == 'active' ? l.itemsActive : l.itemsArchived,
          onTap: () => context.pushNamed(
            Routes.itemName,
            pathParameters: {'id': item.id},
          ),
        ),
      ),
    );
  }
}

class _LoadMoreFooter extends StatelessWidget {
  const _LoadMoreFooter({required this.list, required this.onLoadMore});

  final PagedList<Item> list;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    if (list.loadMoreError != null) {
      return AppErrorView(
        exception: list.loadMoreError,
        onRetry: onLoadMore,
        retryLabel: l.actionRetry,
      );
    }
    if (list.isLoadingMore) return const AppProgressIndicator();
    if (!list.hasMore) return const SizedBox.shrink();
    return AppButton(label: l.itemsMore, onPressed: onLoadMore);
  }
}
```

If the `Retry` label in the routing test does not match `AppErrorView`'s rendered text, assert on `l10n.actionRetry` (`'Retry'`) — it is the label passed here.

- [ ] **Step 7: Detail screen** — replace `item_detail_screen.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/app/router/routes.dart';
import 'package:flutter_bedrock/features/items/domain/item.dart';
import 'package:flutter_bedrock/features/items/presentation/controllers/items_controller.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/app_loading_indicator.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/app_snack_bar.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_scaffold/app_scaffold.dart';
import 'package:flutter_bedrock/shared/widgets/lists/app_async_view.dart';
import 'package:flutter_bedrock/shared/widgets/lists/app_list_view.dart';
import 'package:flutter_bedrock/shared/widgets/overlays/app_confirm_dialog.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class ItemDetailScreen extends ConsumerStatefulWidget {
  const ItemDetailScreen({required this.id, super.key});
  final String id;
  @override
  ConsumerState<ItemDetailScreen> createState() => _DetailState();
}

class _DetailState extends ConsumerState<ItemDetailScreen> {
  bool _deleting = false;

  Future<void> _delete() async {
    final l = context.l10n;
    final confirmed = await showAppConfirmDialog(
      context,
      title: l.itemsDeleteConfirm,
      message: l.itemsDeleteConfirm,
      confirmLabel: l.itemsDelete,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _deleting = true);
    final result = await ref.read(itemsRepositoryProvider).delete(widget.id);
    if (!mounted) return;
    if (result.isSuccess) {
      // itemProvider(id) auto-disposes with this screen; invalidating it would
      // refetch a deleted item and flash an error.
      ref.invalidate(itemsListProvider);
      context.pop();
    } else {
      setState(() => _deleting = false);
      showAppSnackBar(context, message: l.itemsError);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final provider = itemProvider(widget.id);
    return AppScaffold(
      title: l.itemsTitle,
      body: AppAsyncView<Item>(
        value: ref.watch(provider),
        onRetry: () => ref.invalidate(provider),
        loadingBuilder: (_) => const AppLoadingIndicator(),
        data: (item) => AppListView(
          children: [
            Text(item.name, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: AppSpacing.md),
            Text(item.description),
            const SizedBox(height: AppSpacing.md),
            Text(item.status == 'active' ? l.itemsActive : l.itemsArchived),
            const SizedBox(height: AppSpacing.lg),
            AppButton(
              label: l.itemsEdit,
              onPressed: _deleting
                  ? null
                  : () => context.pushNamed(
                      Routes.itemEditName,
                      pathParameters: {'id': item.id},
                    ),
            ),
            // token-ok: existing detail layout; not on the spacing scale
            const SizedBox(height: 12),
            AppButton(
              label: l.itemsDelete,
              isLoading: _deleting,
              onPressed: _delete,
            ),
          ],
        ),
      ),
    );
  }
}
```

- [ ] **Step 8: Form screen** — in `item_form_screen.dart`:
  - Replace the `Success()` branch of `_save` with:

```dart
      case Success():
        ref.invalidate(itemsListProvider);
        final item = widget.item;
        if (item != null) ref.invalidate(itemProvider(item.id));
        context.pop(true);
```

  - Delete `itemForEditProvider` and the `FutureProviderFamily` import, and replace `ItemEditRoute`:

```dart
/// Loads the item, then shows the form. Keeps the form on screen while
/// `itemProvider` refreshes after a save.
class ItemEditRoute extends ConsumerWidget {
  const ItemEditRoute({required this.id, super.key});
  final String id;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = itemProvider(id);
    final value = ref.watch(provider);
    final item = value.value;
    if (item != null) return ItemFormScreen(item: item);
    return AppScaffold(
      title: context.l10n.itemsEdit,
      body: AppAsyncView<Item>(
        value: value,
        onRetry: () => ref.invalidate(provider),
        loadingBuilder: (_) => const AppLoadingIndicator(),
        data: (_) => const SizedBox.shrink(),
      ),
    );
  }
}
```

  - Imports: add `go_router` and `app_async_view.dart`; remove ones the analyzer reports unused (`Result` stays for `Success`/`Failure`).

- [ ] **Step 9: Router** — in `app_router.dart`:
  - Home route: `builder: (_, state) => ItemsScreen(query: ItemQuery.codec.decode(state.uri.queryParameters)),` (import `features/items/domain/item.dart`).
  - After the `Routes.itemNew` route add `GoRoute(path: Routes.item, name: Routes.itemName, builder: (_, state) => ItemDetailScreen(id: state.pathParameters['id']!)),` (import `item_detail_screen.dart`). Keep `itemNew` before `item`.

- [ ] **Step 10: Run the tests**

Run: `flutter test --no-pub test/features test/app test/core`
Expected: PASS.

- [ ] **Step 11: Check the integration test still matches** — read `integration_test/bedrock_test.dart` lines 58-135. It taps "New item" → "Save" → the new row → "Edit item" → "Save" → "Delete". Confirm each step still exists with the same labels (they do if Steps 6-8 kept them). It cannot run locally without a device; say so in the task report.

- [ ] **Step 12: Guards, analyze, format, commit**

Run: `dart format` on every file touched in this task; `dart analyze --fatal-infos --fatal-warnings`; `dart run tool/check_architecture.dart`; `dart run tool/check_design_tokens.dart`; `flutter test --no-pub test/tool/shared_widget_usage_test.dart`.

```bash
git add -A lib/features/items lib/app/router test/features/items test/app/router test/support/pump_router.dart
git commit -m "refactor(items): PagedListController, URL-backed filters, routed detail"
```

---

### Task 5: Unsaved-changes guard

**Files:**
- Create: `lib/shared/widgets/forms/app_unsaved_changes_guard.dart`
- Modify: `lib/l10n/app_en.arb`, `app_ms.arb`, `app_zh.arb` (+ generated l10n)
- Modify: `lib/features/items/presentation/screens/item_form_screen.dart`
- Test: `test/shared/widgets/app_unsaved_changes_guard_test.dart`, `test/features/items/item_form_dirty_test.dart`

**Interfaces:**
- Consumes: `showAppConfirmDialog(context, {required String title, required String message, String? confirmLabel, bool destructive})` → `Future<bool>`.
- Produces: `AppUnsavedChangesGuard({required bool dirty, required Widget child, bool busy = false})`; l10n getters `unsavedChangesTitle`, `unsavedChangesMessage`, `unsavedChangesDiscard`.

- [ ] **Step 1: Add the strings** — append to each ARB (keep the file's existing formatting; add before the closing `}`):

| key | en | ms | zh |
| --- | --- | --- | --- |
| `unsavedChangesTitle` | `Discard changes?` | `Buang perubahan?` | `放弃更改？` |
| `unsavedChangesMessage` | `You have unsaved changes. If you leave now, they will be lost.` | `Anda mempunyai perubahan yang belum disimpan. Jika anda keluar sekarang, perubahan itu akan hilang.` | `你有未保存的更改。现在离开，这些更改将会丢失。` |
| `unsavedChangesDiscard` | `Discard` | `Buang` | `放弃` |

Run: `flutter gen-l10n`, then `git status --short pubspec.lock` (must be empty) and `flutter test --no-pub test/l10n_test.dart`.

- [ ] **Step 2: Write the failing guard tests** — `test/shared/widgets/app_unsaved_changes_guard_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_unsaved_changes_guard.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/pump_app.dart';

/// A home screen that pushes a guarded page and records its pop result.
class _Host extends StatefulWidget {
  const _Host({required this.dirty, this.busy = false});
  final bool dirty;
  final bool busy;
  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  Object? result = 'not popped';

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(
      children: [
        Text('result: $result'),
        TextButton(
          onPressed: () async {
            final value = await Navigator.of(context).push<Object?>(
              MaterialPageRoute(
                builder: (_) => AppUnsavedChangesGuard(
                  dirty: widget.dirty,
                  busy: widget.busy,
                  child: const Scaffold(body: Text('form')),
                ),
              ),
            );
            setState(() => result = value);
          },
          child: const Text('open'),
        ),
      ],
    ),
  );
}

Future<void> _open(WidgetTester tester, {required bool dirty, bool busy = false}) async {
  await pumpApp(tester, _Host(dirty: dirty, busy: busy));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

Future<void> _systemBack(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a clean form leaves without asking', (tester) async {
    await _open(tester, dirty: false);
    await _systemBack(tester);
    expect(find.text('form'), findsNothing);
    expect(find.text('Discard changes?'), findsNothing);
  });

  testWidgets('a dirty form asks; closing the dialog keeps editing', (
    tester,
  ) async {
    await _open(tester, dirty: true);
    await _systemBack(tester);
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tapAt(const Offset(5, 5)); // barrier
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsNothing);
    expect(find.text('form'), findsOneWidget);
  });

  testWidgets('Discard leaves with a null result', (tester) async {
    await _open(tester, dirty: true);
    await _systemBack(tester);
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.text('form'), findsNothing);
    expect(find.text('result: null'), findsOneWidget);
  });

  testWidgets('a busy form neither leaves nor asks', (tester) async {
    await _open(tester, dirty: true, busy: true);
    await _systemBack(tester);
    expect(find.text('form'), findsOneWidget);
    expect(find.text('Discard changes?'), findsNothing);
  });
}
```

If tapping the barrier does not dismiss `AppConfirmDialog`, close it with its corner close button instead (`find.byTooltip` / the close icon `AppDialogLayout` renders) — the behaviour under test is "dismissing keeps editing".

- [ ] **Step 3: Run and see them fail**

Run: `flutter test --no-pub test/shared/widgets/app_unsaved_changes_guard_test.dart`
Expected: compile error (widget missing).

- [ ] **Step 4: Write the guard**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/widgets/overlays/app_confirm_dialog.dart';

/// Asks before leaving a form with unsaved edits (app-bar back, Android back,
/// iOS swipe-back). While [busy] (saving), leaving is blocked without a
/// prompt.
///
/// After a successful save, leave with `context.pop()` / `Navigator.pop`:
/// those close the route without consulting this guard. A `context.go()`
/// that replaces the whole stack (an incoming deep link, a sign-out
/// redirect) is not intercepted (docs/state-and-navigation.md).
class AppUnsavedChangesGuard extends StatelessWidget {
  const AppUnsavedChangesGuard({
    required this.dirty,
    required this.child,
    this.busy = false,
    super.key,
  });

  final bool dirty;
  final bool busy;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: !dirty && !busy,
    onPopInvokedWithResult: (didPop, _) async {
      if (didPop || busy || !dirty) return;
      final l10n = context.l10n;
      final navigator = Navigator.of(context);
      final discard = await showAppConfirmDialog(
        context,
        title: l10n.unsavedChangesTitle,
        message: l10n.unsavedChangesMessage,
        confirmLabel: l10n.unsavedChangesDiscard,
        destructive: true,
      );
      if (discard && context.mounted) navigator.pop();
    },
    child: child,
  );
}
```

- [ ] **Step 5: Run the guard tests** — `flutter test --no-pub test/shared/widgets/app_unsaved_changes_guard_test.dart`. Expected: PASS.

- [ ] **Step 6: Write the failing form test** — `test/features/items/item_form_dirty_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/pump_router.dart';

void main() {
  Future<void> openEdit(WidgetTester tester) async {
    final router = await pumpRouter(tester, '/home');
    router.push('/items/1/edit');
    await tester.pumpAndSettle();
  }

  testWidgets('leaving an untouched form does not ask', (tester) async {
    await openEdit(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsNothing);
    expect(find.text('Edit item'), findsNothing);
  });

  testWidgets('an edit asks; undoing the edit does not', (tester) async {
    await openEdit(tester);
    final name = find.byType(TextFormField).first;
    await tester.enterText(name, 'Desk lamp 2');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    await tester.enterText(name, 'Desk lamp');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsNothing);
    expect(find.text('Edit item'), findsNothing);
  });

  testWidgets('saving leaves without asking', (tester) async {
    await openEdit(tester);
    await tester.enterText(find.byType(TextFormField).first, 'Desk lamp 2');
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsNothing);
    expect(find.text('Desk lamp 2'), findsOneWidget);
  });
}
```

(Use the same dialog-dismiss fallback as Step 2 if needed.) Run it; expected: the "asks" test fails.

- [ ] **Step 7: Make the form dirty-aware** — in `_ItemFormState`:

```dart
  late final ({String name, String description, String status}) _initial;

  ({String name, String description, String status}) get _values => (
    name: _name.text.trim(),
    description: _description.text,
    status: _status,
  );

  bool get _isDirty => _values != _initial;

  void _onEdit() => setState(() {});

  @override
  void initState() {
    super.initState();
    _initial = _values;
    _name.addListener(_onEdit);
    _description.addListener(_onEdit);
  }
```

and in `build` replace `PopScope(canPop: !_saving, child: …)` with `AppUnsavedChangesGuard(dirty: _isDirty, busy: _saving, child: …)` (import the guard).

- [ ] **Step 8: Run** — `flutter test --no-pub test/features/items test/shared`. Expected: PASS.

- [ ] **Step 9: Analyze, format, commit**

```bash
git add lib/shared/widgets/forms/app_unsaved_changes_guard.dart lib/l10n lib/features/items test/shared/widgets/app_unsaved_changes_guard_test.dart test/features/items/item_form_dirty_test.dart
git commit -m "feat(forms): ask before leaving a form with unsaved changes"
```

---

### Task 6: Deep links

**Files:**
- Modify: `tool/native_contract.json`, `tool/check_native_config.dart`
- Modify: `android/app/src/main/AndroidManifest.xml`, `ios/Runner/Info.plist`
- Create: `lib/app/screens/route_not_found_screen.dart`
- Modify: `lib/app/router/app_router.dart` (normalisation, `errorBuilder`)
- Modify: ARBs (`routeNotFoundTitle`, `routeNotFoundAction`) + generated l10n
- Modify: `tool/setup_project.dart`
- Test: `test/tool/native_config_test.dart` (new), `test/app/router/deep_link_test.dart` (new), `test/tool/setup_project_test.dart` (extend)

**Interfaces:**
- Produces:
  - `class NativeCheck { const NativeCheck({required String file, required String label, required RegExp pattern, required String expected, required String fix, bool optional = false}); }`
  - `class NativeFailure { NativeCheck check; String? actual; int line; }`
  - `class NativeReport { List<String> missingFiles; List<NativeFailure> failures; }`
  - `List<NativeCheck> nativeChecks(Map<String, dynamic> contract)`
  - `NativeReport evaluateNativeChecks(List<NativeCheck> checks, {required String? Function(String path) read})`
  - `RouteNotFoundScreen`

- [ ] **Step 1: Contract** — add to `tool/native_contract.json` after the `ios` object:

```json
  "deepLinks": {
    "scheme": "bedrock",
    "httpsHost": "links.example.com"
  }
```

- [ ] **Step 2: Write the failing native-config test** — `test/tool/native_config_test.dart`:

```dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/check_native_config.dart';

void main() {
  final contract =
      jsonDecode(File('tool/native_contract.json').readAsStringSync())
          as Map<String, dynamic>;
  final deepLinks = contract['deepLinks']! as Map<String, dynamic>;
  final scheme = deepLinks['scheme']! as String;
  final checks = nativeChecks(contract);
  const manifest = 'android/app/src/main/AndroidManifest.xml';
  const entitlements = 'ios/Runner/Runner.entitlements';

  String? readRepo(String path) {
    final file = File(path);
    return file.existsSync() ? file.readAsStringSync() : null;
  }

  test('the repository matches the contract', () {
    final report = evaluateNativeChecks(checks, read: readRepo);
    expect(report.missingFiles, isEmpty);
    expect(report.failures.map((f) => f.check.label), isEmpty);
  });

  test('a drifted deep-link scheme fails with its line', () {
    final report = evaluateNativeChecks(
      checks,
      read: (path) {
        final text = readRepo(path);
        return path == manifest
            ? text!.replaceFirst(
                'android:scheme="$scheme"',
                'android:scheme="other"',
              )
            : text;
      },
    );
    final failure = report.failures.single;
    expect(failure.check.label, 'Android deep-link scheme');
    expect(failure.actual, 'other');
    expect(failure.line, greaterThan(0));
  });

  test('Universal Links are checked only once Runner.entitlements exists', () {
    expect(
      evaluateNativeChecks(
        checks,
        read: (path) => path == entitlements ? null : readRepo(path),
      ).failures,
      isEmpty,
    );
    final report = evaluateNativeChecks(
      checks,
      read: (path) => path == entitlements
          ? '<array><string>applinks:wrong.example</string></array>'
          : readRepo(path),
    );
    expect(report.failures.single.actual, 'wrong.example');
  });
}
```

Run it: expected compile error.

- [ ] **Step 3: Refactor `tool/check_native_config.dart`** (behaviour and output unchanged for the existing checks)
  - Rename `_Check` → `NativeCheck` and add `this.optional = false` / `final bool optional; // skipped when the file is absent`.
  - Rename `_Failure` → `NativeFailure` (fields `check`, `actual`, `line`, public).
  - Move the `checks` list out of `main` into `List<NativeCheck> nativeChecks(Map<String, dynamic> contract)`. It starts with `final android = contract['android']! as Map<String, dynamic>; final ios = contract['ios']! as Map<String, dynamic>; final deepLinks = contract['deepLinks']! as Map<String, dynamic>;` and returns the existing entries plus:

```dart
    // --- Deep links (docs/deep-links.md) ------------------------------------
    NativeCheck(
      file: 'android/app/src/main/AndroidManifest.xml',
      label: 'Android deep-link scheme',
      pattern: RegExp(r'<data android:scheme="(?!https")([^"]+)"\s*/>'),
      expected: deepLinks['scheme'] as String,
      fix: 'tool/setup_project.dart rewrites the scheme on rename; keep the '
          'manifest, Info.plist and the contract in step.',
    ),
    NativeCheck(
      file: 'android/app/src/main/AndroidManifest.xml',
      label: 'Android App Links host',
      pattern: RegExp(
        r'<data android:scheme="https" android:host="([^"]+)"\s*/>',
      ),
      expected: deepLinks['httpsHost'] as String,
      fix: 'Change the host here and in tool/native_contract.json together, '
          'and host assetlinks.json on it.',
    ),
    NativeCheck(
      file: 'android/app/src/main/AndroidManifest.xml',
      label: 'flutter_deeplinking_enabled',
      pattern: RegExp(
        r'<meta-data android:name="flutter_deeplinking_enabled" '
        r'android:value="([^"]+)"',
      ),
      expected: 'true',
      fix: 'go_router receives links only through Flutter deep linking. Set '
          'it to false only when a links plugin takes over.',
    ),
    NativeCheck(
      file: 'ios/Runner/Info.plist',
      label: 'iOS URL scheme',
      pattern: RegExp(
        r'<key>CFBundleURLSchemes</key>\s*<array>\s*<string>([^<]+)</string>',
      ),
      expected: deepLinks['scheme'] as String,
      fix: 'Keep CFBundleURLSchemes, the Android scheme and the contract in '
          'step.',
    ),
    NativeCheck(
      file: 'ios/Runner/Info.plist',
      label: 'FlutterDeepLinkingEnabled',
      pattern: RegExp(r'<key>FlutterDeepLinkingEnabled</key>\s*<(true|false)/>'),
      expected: 'true',
      fix: 'go_router receives links only through Flutter deep linking.',
    ),
    NativeCheck(
      file: 'ios/Runner/Runner.entitlements',
      label: 'iOS Universal Links host',
      pattern: RegExp('<string>applinks:([^<]+)</string>'),
      expected: deepLinks['httpsHost'] as String,
      fix: 'Universal Links are opt-in (docs/deep-links.md); the host must '
          'match the Android App Links host.',
      optional: true,
    ),
```

  - Move the evaluation loop into:

```dart
/// What [checks] find in the files [read] returns (`null` = file absent).
NativeReport evaluateNativeChecks(
  List<NativeCheck> checks, {
  required String? Function(String path) read,
}) {
  final failures = <NativeFailure>[];
  final missingFiles = <String>[];
  final contents = <String, String?>{};
  for (final check in checks) {
    final text = contents.putIfAbsent(check.file, () => read(check.file));
    if (text == null) {
      if (!check.optional) missingFiles.add(check.file);
      continue;
    }
    final matches = check.pattern.allMatches(text).toList();
    if (matches.isEmpty) {
      failures.add(NativeFailure(check, null, 0));
      continue;
    }
    for (final match in matches) {
      final actual = match.group(1);
      if (actual != check.expected) {
        failures.add(NativeFailure(check, actual, _lineOf(text, match.start)));
      }
    }
  }
  return NativeReport(missingFiles.toSet().toList(), failures);
}

class NativeReport {
  const NativeReport(this.missingFiles, this.failures);
  final List<String> missingFiles;
  final List<NativeFailure> failures;
}
```

  - `main` becomes: load contract; `final checks = nativeChecks(contract); final report = evaluateNativeChecks(checks, read: (path) { final file = File(path); return file.existsSync() ? file.readAsStringSync() : null; });` then the existing printing, using `report.missingFiles` / `report.failures`; the OK line counts `checks.length`.
  - `_loadContract` also requires `deepLinks` to be an object: change the key list to `const ['android', 'ios', 'deepLinks']`.
  - Update the file's header comment list ("Checked:") with the manifest, `Info.plist` and optional `Runner.entitlements`.

- [ ] **Step 4: Native files**
  - `AndroidManifest.xml`, inside the `MainActivity` `<activity>`, after the launcher `</intent-filter>`:

```xml
            <!-- Deep links (docs/deep-links.md). Scheme and host are pinned in
                 tool/native_contract.json and checked by check_native_config. -->
            <meta-data
                android:name="flutter_deeplinking_enabled"
                android:value="true" />
            <intent-filter>
                <action android:name="android.intent.action.VIEW" />
                <category android:name="android.intent.category.DEFAULT" />
                <category android:name="android.intent.category.BROWSABLE" />
                <data android:scheme="bedrock" />
            </intent-filter>
            <intent-filter android:autoVerify="true">
                <action android:name="android.intent.action.VIEW" />
                <category android:name="android.intent.category.DEFAULT" />
                <category android:name="android.intent.category.BROWSABLE" />
                <data android:scheme="https" android:host="links.example.com" />
            </intent-filter>
```

    The `flutter_deeplinking_enabled` pattern expects `android:name=… android:value=…` on one line; write the `<meta-data>` element on a single line if the multi-line form above does not match (`<meta-data android:name="flutter_deeplinking_enabled" android:value="true" />`).
  - `ios/Runner/Info.plist`, before the final `</dict>` (tabs, as the file uses):

```xml
	<key>CFBundleURLTypes</key>
	<array>
		<dict>
			<key>CFBundleURLName</key>
			<string>$(PRODUCT_BUNDLE_IDENTIFIER)</string>
			<key>CFBundleURLSchemes</key>
			<array>
				<string>bedrock</string>
			</array>
		</dict>
	</array>
	<key>FlutterDeepLinkingEnabled</key>
	<true/>
```

Run: `flutter test --no-pub test/tool/native_config_test.dart` and `dart run tool/check_native_config.dart`. Expected: PASS / OK.

- [ ] **Step 5: Strings** — add to the three ARBs, then `flutter gen-l10n` (check `pubspec.lock` is clean):

| key | en | ms | zh |
| --- | --- | --- | --- |
| `routeNotFoundTitle` | `Page not found` | `Halaman tidak ditemui` | `找不到页面` |
| `routeNotFoundAction` | `Go home` | `Ke laman utama` | `返回首页` |

- [ ] **Step 6: Write the failing deep-link tests** — `test/app/router/deep_link_test.dart`:

```dart
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/pump_router.dart';

/// Delivers [link] the way the engine does when the OS opens the app.
Future<void> openLink(WidgetTester tester, String link) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    SystemChannels.navigation.name,
    SystemChannels.navigation.codec.encodeMethodCall(
      MethodCall('pushRouteInformation', {'location': link, 'state': null}),
    ),
    (_) {},
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a scheme link opens an item', (tester) async {
    final router = await pumpRouter(tester, '/home');
    await openLink(tester, 'bedrock://app/items/2');
    expect(currentLocation(router), '/items/2');
    expect(find.text('Notebook'), findsOneWidget);
  });

  testWidgets('an https link opens an item', (tester) async {
    final router = await pumpRouter(tester, '/home');
    await openLink(tester, 'https://links.example.com/items/1');
    expect(currentLocation(router), '/items/1');
    expect(find.text('Desk lamp'), findsOneWidget);
  });

  testWidgets('a link restores list filters', (tester) async {
    final router = await pumpRouter(tester, '/settings');
    await openLink(tester, 'bedrock://app/home?q=Desk');
    expect(currentLocation(router), '/home?q=Desk');
    expect(find.text('Desk lamp'), findsOneWidget);
    expect(find.text('Notebook'), findsNothing);
  });

  testWidgets('a protected link asks to sign in first', (tester) async {
    final router = await pumpRouter(tester, '/home', authEnabled: true);
    await openLink(tester, 'bedrock://app/items/1/edit');
    expect(
      currentLocation(router),
      '/login?from=${Uri.encodeComponent('/items/1/edit')}',
    );
  });

  testWidgets('an unknown link shows the not-found page', (tester) async {
    final router = await pumpRouter(tester, '/home');
    await openLink(tester, 'bedrock://app/nowhere');
    expect(find.text('Page not found'), findsWidgets);
    await tester.tap(find.text('Go home'));
    await tester.pumpAndSettle();
    expect(currentLocation(router), '/home');
  });
}
```

Run: expected failures (no not-found page; possibly scheme/host left in the location).

- [ ] **Step 7: Not-found screen** — `lib/app/screens/route_not_found_screen.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/app/router/routes.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_scaffold/app_scaffold.dart';
import 'package:flutter_bedrock/shared/widgets/states/app_empty_state.dart';
import 'package:go_router/go_router.dart';

/// Shown for a location no route matches, such as a stale deep link.
class RouteNotFoundScreen extends StatelessWidget {
  const RouteNotFoundScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AppScaffold(
      title: l10n.routeNotFoundTitle,
      body: AppEmptyState(
        title: l10n.routeNotFoundTitle,
        action: AppButton(
          label: l10n.routeNotFoundAction,
          onPressed: () => context.go(Routes.home),
        ),
      ),
    );
  }
}
```

- [ ] **Step 8: Router** — in `app_router.dart`, add `errorBuilder: (_, _) => const RouteNotFoundScreen(),` to the `GoRouter`, and change `redirect` to normalise links first:

```dart
    redirect: (context, state) {
      final uri = state.uri;
      // A deep link can arrive as `bedrock://app/items/1` or
      // `https://<host>/items/1`; route on its path and query only.
      if (uri.hasScheme || uri.hasAuthority) {
        return Uri(
          path: uri.path.isEmpty ? '/' : uri.path,
          query: uri.query.isEmpty ? null : uri.query,
        ).toString();
      }
      return bedrockRedirect(
        location: uri,
        authEnabled: ref.read(authEnabledProvider),
        signedIn: ref.read(sessionManagerProvider).isAuthenticated,
        permissions: ref.read(sessionManagerProvider).currentUser?.roles ?? {},
      );
    },
```

Run: `flutter test --no-pub test/app`. Expected: PASS. If go_router rejects a location with a scheme before `redirect` runs (the test fails with go_router's own error), report the exact error; do not paper over it in the test.

- [ ] **Step 9: Rename support** — in `tool/setup_project.dart`, in `planProjectRename` before `visit(root)`:

```dart
  final contractFile = File('${root.path}/tool/native_contract.json');
  final oldScheme = contractFile.existsSync()
      ? ((jsonDecode(contractFile.readAsStringSync())
                    as Map<String, dynamic>)['deepLinks']
                as Map<String, dynamic>?)?['scheme']
            as String?
      : null;
  // URL schemes allow letters, digits, `+`, `-` and `.`, not `_`.
  final newScheme = name.replaceAll('_', '');
```

  In `visit`, let `tool/native_contract.json` through the extension filter (`relative == 'tool/native_contract.json' ||`), and after the existing rewrites add:

```dart
      if (oldScheme != null && oldScheme != newScheme) {
        if (relative == 'android/app/src/main/AndroidManifest.xml') {
          after = after.replaceAll(
            'android:scheme="$oldScheme"',
            'android:scheme="$newScheme"',
          );
        }
        if (relative == 'ios/Runner/Info.plist') {
          after = after.replaceAll(
            '<string>$oldScheme</string>',
            '<string>$newScheme</string>',
          );
        }
        if (relative == 'tool/native_contract.json') {
          after = after.replaceAll(
            '"scheme": "$oldScheme"',
            '"scheme": "$newScheme"',
          );
        }
      }
```

  In `main`, after a successful `--apply`, also print: `'Deep links now use the scheme <newScheme>://app/…; set deepLinks.httpsHost in tool/native_contract.json and the Android manifest to your domain (docs/deep-links.md).'`.

  Extend `test/tool/setup_project_test.dart` with:

```dart
  test('rename rewrites the deep-link scheme everywhere it is pinned', () {
    final root = Directory.systemTemp.createTempSync('bedrock-scheme-test-');
    addTearDown(() => root.deleteSync(recursive: true));
    File('${root.path}/pubspec.yaml').writeAsStringSync('name: fixture_app\n');
    File('${root.path}/tool/native_contract.json')
      ..createSync(recursive: true)
      ..writeAsStringSync(
        '{"deepLinks": {"scheme": "bedrock", "httpsHost": "links.example.com"}}',
      );
    File('${root.path}/android/app/src/main/AndroidManifest.xml')
      ..createSync(recursive: true)
      ..writeAsStringSync('<data android:scheme="bedrock" />');
    File('${root.path}/ios/Runner/Info.plist')
      ..createSync(recursive: true)
      ..writeAsStringSync('<array><string>bedrock</string></array>');
    final edits = {
      for (final edit in planProjectRename(
        root,
        name: 'my_app',
        displayName: 'My App',
        androidId: 'com.example.myapp',
        iosId: 'com.example.myapp',
      ))
        edit.path: edit.content,
    };
    expect(
      edits['android/app/src/main/AndroidManifest.xml'],
      contains('android:scheme="myapp"'),
    );
    expect(edits['ios/Runner/Info.plist'], contains('<string>myapp</string>'));
    expect(edits['tool/native_contract.json'], contains('"scheme": "myapp"'));
  });
```

Run: `flutter test --no-pub test/tool/setup_project_test.dart`. Expected: PASS.

- [ ] **Step 10: Guards, analyze, format, commit**

Run: `dart run tool/check_native_config.dart`, `dart run tool/check_architecture.dart`, `dart analyze --fatal-infos --fatal-warnings`, `dart format` on touched Dart files.

```bash
git add tool/native_contract.json tool/check_native_config.dart tool/setup_project.dart android/app/src/main/AndroidManifest.xml ios/Runner/Info.plist lib/app lib/l10n test/tool test/app/router/deep_link_test.dart
git commit -m "feat(links): custom-scheme and https deep links with a not-found page"
```

---

### Task 7: Generator emits the paged pattern

**Files:**
- Create: `tool/templates/feature/lib/features/__plural__/domain/__plural___query.dart.tmpl`
- Modify: `tool/templates/feature/lib/features/__plural__/domain/__plural___repository.dart.tmpl`
- Modify: `tool/templates/feature/lib/features/__plural__/data/sample___plural___repository.dart.tmpl`
- Modify: `tool/templates/feature/lib/features/__plural__/presentation/__plural___controller.dart.tmpl`
- Modify: `tool/templates/feature/lib/features/__plural__/presentation/__plural___screen.dart.tmpl`
- Modify: `tool/templates/feature/test/features/__plural__/__plural___repository_test.dart.tmpl`
- Modify: `tool/templates/feature/test/features/__plural__/__plural___screen_test.dart.tmpl`
- Modify: `tool/generate.dart` (route snippet, query import, policy insertion)
- Test: `test/tool/generate_test.dart`

**Interfaces:**
- Consumes: Tasks 1-3 (`PagedListController`, `PageSlice`, `UrlQueryCodec`, `locationWith`, `routePoliciesAnchor`, `routePolicyFile`, `RoutePolicy`).
- Produces (generated, for `orders`/`order`): `OrdersQuery` (`?q=`), `OrdersRepository.list(query, page:, pageSize:)`, `ordersListProvider` family, `OrdersController`, `OrdersScreen({OrdersQuery query})`, a `GoRoute` decoding the query, and `RoutePolicy(Routes.orders),` above the policy anchor.

Template placeholders available: `{{package}}`, `{{plural}}`, `{{singular}}`, `{{Plural}}`, `{{Singular}}`, `{{pluralCamel}}`, `{{pluralKebab}}`, `{{pluralWords}}`, `{{singularWords}}`. `renderTemplates` sorts each file's import block, so import order inside templates does not matter.

- [ ] **Step 1: Update the generator tests first** — in `test/tool/generate_test.dart`:
  - In `fakeProject`, copy `routePolicyFile` too: `for (final path in [routesFile, routerFile, routePolicyFile, ...arbs])`.
  - Add `'lib/features/bedrock_probe_orders/domain/bedrock_probe_orders_query.dart',` to the expected created-file set.
  - Replace the `builder: (_, _) => const BedrockProbeOrdersScreen(),` assertion with (the snippet is indented by the anchor, so assert on content, not whitespace):

```dart
    expect(router, contains('builder: (_, state) => BedrockProbeOrdersScreen('));
    expect(router, contains('query: BedrockProbeOrdersQuery.codec.decode('));
    expect(router, contains('state.uri.queryParameters,'));
    expect(
      router,
      contains(
        "import 'package:my_app/features/bedrock_probe_orders/domain/bedrock_probe_orders_query.dart';",
      ),
    );
```

  - Add:

```dart
  test('feature registers a public, returnable route policy', () {
    final plan = generateFeature(
      fakeProject(),
      'bedrock_probe_orders',
      'bedrock_probe_order',
      templates: templates,
    );
    final policies = plan.modified[routePolicyFile]!;
    expect(policies, contains('RoutePolicy(Routes.bedrockProbeOrders),'));
    expect(
      policies.indexOf('RoutePolicy(Routes.bedrockProbeOrders)'),
      lessThan(policies.indexOf(routePoliciesAnchor)),
    );
  });

  test('generated code uses the paged list standard', () {
    final plan = generateFeature(
      fakeProject(),
      'bedrock_probe_orders',
      'bedrock_probe_order',
      templates: templates,
    );
    final controller = plan.created[
        'lib/features/bedrock_probe_orders/presentation/bedrock_probe_orders_controller.dart']!;
    expect(controller, contains('extends PagedListController<'));
    expect(controller, contains('AsyncNotifierProvider.autoDispose'));
    final screen = plan.created[
        'lib/features/bedrock_probe_orders/presentation/bedrock_probe_orders_screen.dart']!;
    expect(screen, contains('context.replace('));
  });
```

Run: `flutter test --no-pub test/tool/generate_test.dart`. Expected: the new/changed tests fail.

- [ ] **Step 2: Templates**

`domain/__plural___query.dart.tmpl` (new):

```dart
import 'package:flutter/foundation.dart' show immutable;
import 'package:{{package}}/core/navigation/url_query.dart';

/// The {{pluralWords}} list filter. It lives in the URL (`?q=`), so it
/// survives Back and deep links (docs/state-and-navigation.md).
@immutable
class {{Plural}}Query {
  const {{Plural}}Query({this.search = ''});

  final String search;

  static const UrlQueryCodec<{{Plural}}Query> codec = _{{Plural}}QueryCodec();

  @override
  bool operator ==(Object other) =>
      other is {{Plural}}Query && other.search == search;

  @override
  int get hashCode => search.hashCode;
}

class _{{Plural}}QueryCodec implements UrlQueryCodec<{{Plural}}Query> {
  const _{{Plural}}QueryCodec();

  @override
  {{Plural}}Query decode(Map<String, String> params) =>
      {{Plural}}Query(search: (params['q'] ?? '').trim());

  @override
  Map<String, String> encode({{Plural}}Query query) => {
    if (query.search.isNotEmpty) 'q': query.search,
  };
}
```

`domain/__plural___repository.dart.tmpl`:

```dart
import 'package:{{package}}/core/state/paged_list.dart';
import 'package:{{package}}/core/utils/typedefs.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{plural}}_query.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{singular}}.dart';

/// Data access for {{pluralWords}}. Implementations return a Result and never
/// throw.
abstract interface class {{Plural}}Repository {
  FutureResult<PageSlice<{{Singular}}>> list(
    {{Plural}}Query query, {
    required int page,
    required int pageSize,
  });

  FutureResult<{{Singular}}> getById(String id);
}
```

`data/sample___plural___repository.dart.tmpl`:

```dart
import 'package:{{package}}/core/error/app_exception.dart';
import 'package:{{package}}/core/result/result.dart';
import 'package:{{package}}/core/state/paged_list.dart';
import 'package:{{package}}/core/utils/typedefs.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{plural}}_query.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{plural}}_repository.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{singular}}.dart';

/// In-memory sample data so the screen works on first run: 25 rows, so the
/// list shows paging.
///
/// Replace it with a repository backed by `BaseApi` (see
/// `lib/features/items/data/item_repository_impl.dart`) and return that from
/// `{{pluralCamel}}RepositoryProvider`.
class Sample{{Plural}}Repository implements {{Plural}}Repository {
  static final _items = [
    for (var i = 1; i <= 25; i++)
      {{Singular}}(id: '$i', name: 'Sample {{singularWords}} $i'),
  ];

  @override
  FutureResult<PageSlice<{{Singular}}>> list(
    {{Plural}}Query query, {
    required int page,
    required int pageSize,
  }) async {
    final term = query.search.toLowerCase();
    final matching = [
      for (final item in _items)
        if (term.isEmpty || item.name.toLowerCase().contains(term)) item,
    ];
    return Success(
      PageSlice(
        items: matching.skip((page - 1) * pageSize).take(pageSize).toList(),
        total: matching.length,
      ),
    );
  }

  @override
  FutureResult<{{Singular}}> getById(String id) async {
    for (final item in _items) {
      if (item.id == id) return Success(item);
    }
    return Failure(NotFoundException('No {{singularWords}} with id $id'));
  }
}
```

`presentation/__plural___controller.dart.tmpl`:

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show AsyncNotifierProviderFamily;
import 'package:{{package}}/core/state/paged_list.dart';
import 'package:{{package}}/core/state/paged_list_controller.dart';
import 'package:{{package}}/core/utils/typedefs.dart';
import 'package:{{package}}/features/{{plural}}/data/sample_{{plural}}_repository.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{plural}}_query.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{plural}}_repository.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{singular}}.dart';

final {{pluralCamel}}RepositoryProvider = Provider<{{Plural}}Repository>(
  (ref) => Sample{{Plural}}Repository(),
);

/// One list per query (docs/state-and-navigation.md).
final AsyncNotifierProviderFamily<
  {{Plural}}Controller,
  PagedList<{{Singular}}>,
  {{Plural}}Query
>
{{pluralCamel}}ListProvider = AsyncNotifierProvider.autoDispose
    .family<{{Plural}}Controller, PagedList<{{Singular}}>, {{Plural}}Query>(
      {{Plural}}Controller.new,
      // The screen offers an explicit retry, and RetryInterceptor retries
      // requests; provider retry would hide the error behind loading.
      retry: (_, _) => null,
    );

class {{Plural}}Controller
    extends PagedListController<{{Singular}}, {{Plural}}Query> {
  {{Plural}}Controller(super.query);

  @override
  FutureResult<PageSlice<{{Singular}}>> fetchPage(
    {{Plural}}Query query,
    int page,
    int pageSize,
  ) => ref
      .read({{pluralCamel}}RepositoryProvider)
      .list(query, page: page, pageSize: pageSize);

  @override
  Object idOf({{Singular}} item) => item.id;
}
```

`presentation/__plural___screen.dart.tmpl`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:{{package}}/app/router/routes.dart';
import 'package:{{package}}/core/navigation/url_query.dart';
import 'package:{{package}}/core/state/paged_list.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{plural}}_query.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{singular}}.dart';
import 'package:{{package}}/features/{{plural}}/presentation/{{plural}}_controller.dart';
import 'package:{{package}}/shared/extensions/context_x.dart';
import 'package:{{package}}/shared/theme/resources/app_spacing.dart';
import 'package:{{package}}/shared/widgets/app_button/app_button.dart';
import 'package:{{package}}/shared/widgets/app_card/app_card.dart';
import 'package:{{package}}/shared/widgets/app_list_tile/app_list_tile.dart';
import 'package:{{package}}/shared/widgets/app_search/app_search_bar.dart';
import 'package:{{package}}/shared/widgets/feedback/app_progress_indicator.dart';
import 'package:{{package}}/shared/widgets/layouts/app_scaffold/app_scaffold.dart';
import 'package:{{package}}/shared/widgets/lists/app_async_view.dart';
import 'package:{{package}}/shared/widgets/lists/app_list_view.dart';
import 'package:{{package}}/shared/widgets/states/app_empty_state.dart';
import 'package:{{package}}/shared/widgets/states/app_error_view.dart';

class {{Plural}}Screen extends ConsumerWidget {
  const {{Plural}}Screen({this.query = const {{Plural}}Query(), super.key});

  final {{Plural}}Query query;

  /// This route is pushed over the shell, so `replace` (not `go`) rewrites
  /// the URL: it keeps this page and the search field's focus and adds no
  /// history entry.
  void _setQuery(BuildContext context, {{Plural}}Query next) {
    if (next == query) return;
    context.replace(
      locationWith(Routes.{{pluralCamel}}, {{Plural}}Query.codec.encode(next)),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final provider = {{pluralCamel}}ListProvider(query);
    final controller = ref.read(provider.notifier);
    return AppScaffold(
      title: l10n.{{pluralCamel}}Title,
      body: RefreshIndicator(
        onRefresh: controller.refresh,
        child: AppListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            AppSearchBar(
              hintText: l10n.{{pluralCamel}}Search,
              initialValue: query.search,
              onChanged: (value) =>
                  _setQuery(context, {{Plural}}Query(search: value)),
            ),
            const SizedBox(height: AppSpacing.sm),
            AppAsyncView<PagedList<{{Singular}}>>(
              value: ref.watch(provider),
              onRetry: controller.refresh,
              loadingBuilder: (_) => const AppProgressIndicator(),
              data: (list) => list.items.isEmpty
                  ? AppEmptyState(title: l10n.{{pluralCamel}}Empty)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final item in list.items)
                          Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.sm,
                            ),
                            child: AppCard(
                              padding: EdgeInsets.zero,
                              child: AppListTile(title: item.name),
                            ),
                          ),
                        if (list.loadMoreError != null)
                          AppErrorView(
                            exception: list.loadMoreError,
                            onRetry: controller.loadMore,
                            retryLabel: l10n.actionRetry,
                          )
                        else if (list.isLoadingMore)
                          const AppProgressIndicator()
                        else if (list.hasMore)
                          AppButton(
                            label: l10n.{{pluralCamel}}More,
                            onPressed: controller.loadMore,
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
```

This adds two ARB keys per feature: `{{pluralCamel}}Search` and `{{pluralCamel}}More`. In `tool/generate.dart` extend `entries`:

```dart
  final entries = {
    '${camel}Title': sentenceCase(pluralWords),
    '${camel}Empty': 'No $pluralWords yet',
    '${camel}Search': 'Search $pluralWords',
    '${camel}More': 'Load more',
  };
```

and update the ARB assertions in `generate_test.dart` (`decoded['bedrockProbeOrdersSearch'] == 'Search bedrock probe orders'`, `decoded['bedrockProbeOrdersMore'] == 'Load more'`).

`test/.../__plural___repository_test.dart.tmpl`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:{{package}}/core/error/app_exception.dart';
import 'package:{{package}}/core/result/result.dart';
import 'package:{{package}}/features/{{plural}}/data/sample_{{plural}}_repository.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{plural}}_query.dart';

void main() {
  final repository = Sample{{Plural}}Repository();

  test('list pages through the seeded sample data', () async {
    final first = (await repository.list(
      const {{Plural}}Query(),
      page: 1,
      pageSize: 20,
    )).valueOrNull!;
    final second = (await repository.list(
      const {{Plural}}Query(),
      page: 2,
      pageSize: 20,
    )).valueOrNull!;
    expect(first.items, hasLength(20));
    expect(first.total, 25);
    expect(second.items, hasLength(5));
  });

  test('list filters by search', () async {
    final page = (await repository.list(
      const {{Plural}}Query(search: '{{singularWords}} 25'),
      page: 1,
      pageSize: 20,
    )).valueOrNull!;
    expect(page.items.map((item) => item.id), ['25']);
  });

  test('the query round-trips through the URL', () {
    const query = {{Plural}}Query(search: 'abc');
    expect({{Plural}}Query.codec.decode({{Plural}}Query.codec.encode(query)), query);
    expect({{Plural}}Query.codec.encode(const {{Plural}}Query()), isEmpty);
  });

  test('getById returns a known {{singularWords}}', () async {
    expect((await repository.getById('1')).valueOrNull?.id, '1');
  });

  test('getById fails with NotFoundException for an unknown id', () async {
    expect(
      (await repository.getById('missing')).errorOrNull,
      isA<NotFoundException>(),
    );
  });
}
```

(`'{{singularWords}} 25'` matches only row 25 because names are `Sample <words> <n>`.)

`test/.../__plural___screen_test.dart.tmpl`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:{{package}}/app/router/routes.dart';
import 'package:{{package}}/core/di/providers.dart';
import 'package:{{package}}/core/error/app_exception.dart';
import 'package:{{package}}/core/result/result.dart';
import 'package:{{package}}/core/state/paged_list.dart';
import 'package:{{package}}/core/utils/typedefs.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{plural}}_query.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{plural}}_repository.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{singular}}.dart';
import 'package:{{package}}/features/{{plural}}/presentation/{{plural}}_controller.dart';
import 'package:{{package}}/features/{{plural}}/presentation/{{plural}}_screen.dart';
import 'package:{{package}}/l10n/generated/app_localizations.dart';
import 'package:{{package}}/shared/theme/app_theme.dart';
import 'package:{{package}}/shared/widgets/states/app_error_view.dart';

/// Returns [_responses] in order, repeating the last one, and records each
/// request.
class _Fake{{Plural}}Repository implements {{Plural}}Repository {
  _Fake{{Plural}}Repository(this._responses);

  final List<Result<PageSlice<{{Singular}}>>> _responses;
  final requests = <({{Plural}}Query, int)>[];

  @override
  FutureResult<PageSlice<{{Singular}}>> list(
    {{Plural}}Query query, {
    required int page,
    required int pageSize,
  }) async {
    requests.add((query, page));
    return _responses.length > 1 ? _responses.removeAt(0) : _responses.single;
  }

  @override
  FutureResult<{{Singular}}> getById(String id) async =>
      const Failure(NotFoundException('Not used by these tests'));
}

PageSlice<{{Singular}}> _page(List<String> names, {int? total}) => PageSlice(
  items: [for (final name in names) {{Singular}}(id: name, name: name)],
  total: total ?? names.length,
);

void main() {
  final l10n = lookupAppLocalizations(const Locale('en'));

  /// Pumps the screen at [location] behind a minimal router.
  Future<_Fake{{Plural}}Repository> pumpScreen(
    WidgetTester tester,
    List<Result<PageSlice<{{Singular}}>>> responses, {
    String location = Routes.{{pluralCamel}},
  }) async {
    final repository = _Fake{{Plural}}Repository(responses);
    final router = GoRouter(
      initialLocation: location,
      routes: [
        GoRoute(
          path: Routes.{{pluralCamel}},
          builder: (_, state) => {{Plural}}Screen(
            query: {{Plural}}Query.codec.decode(state.uri.queryParameters),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          {{pluralCamel}}RepositoryProvider.overrideWithValue(repository),
          onlineStatusProvider.overrideWith((ref) => const Stream<bool>.empty()),
        ],
        child: MaterialApp.router(
          theme: AppTheme.of(),
          routerConfig: router,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return repository;
  }

  testWidgets('shows each {{singularWords}}', (tester) async {
    await pumpScreen(tester, [Success(_page(['Alpha', 'Beta']))]);
    expect(find.text('Alpha'), findsOneWidget);
    expect(find.text('Beta'), findsOneWidget);
  });

  testWidgets('shows the empty state when there are no {{pluralWords}}', (
    tester,
  ) async {
    await pumpScreen(tester, [Success(_page([]))]);
    expect(find.text(l10n.{{pluralCamel}}Empty), findsOneWidget);
  });

  testWidgets('shows the error state and recovers on retry', (tester) async {
    await pumpScreen(tester, [
      const Failure(NetworkException('offline')),
      Success(_page(['Alpha'])),
    ]);
    expect(find.byType(AppErrorView), findsOneWidget);
    await tester.tap(find.text(l10n.actionRetry));
    await tester.pumpAndSettle();
    expect(find.text('Alpha'), findsOneWidget);
  });

  testWidgets('loads the next page', (tester) async {
    await pumpScreen(tester, [
      Success(_page(['Alpha'], total: 2)),
      Success(_page(['Beta'], total: 2)),
    ]);
    await tester.tap(find.text(l10n.{{pluralCamel}}More));
    await tester.pumpAndSettle();
    expect(find.text('Beta'), findsOneWidget);
  });

  testWidgets('restores the search from the URL', (tester) async {
    final repository = await pumpScreen(tester, [
      Success(_page(['Alpha'])),
    ], location: '${Routes.{{pluralCamel}}}?q=alp');
    expect(repository.requests.single.$1, const {{Plural}}Query(search: 'alp'));
    expect(
      find.descendant(of: find.byType(TextField), matching: find.text('alp')),
      findsOneWidget,
    );
  });
}
```

- [ ] **Step 3: Generator wiring** — in `tool/generate.dart` `generateFeature`:
  - Read the policy file: `final policies = _read(root, routePolicyFile);`.
  - Route snippet and imports:

```dart
    routerFile: addImport(
      addImport(
        insertAtAnchor(
          router,
          anchor: routesAnchor,
          file: routerFile,
          snippet:
              'GoRoute(\n'
              '  path: Routes.$camel,\n'
              '  name: Routes.${camel}Name,\n'
              '  builder: (_, state) => ${pascal}Screen(\n'
              '    query: ${pascal}Query.codec.decode(\n'
              '      state.uri.queryParameters,\n'
              '    ),\n'
              '  ),\n'
              '),',
        ),
        "import 'package:${values['package']}/features/$plural/presentation/${plural}_screen.dart';",
      ),
      "import 'package:${values['package']}/features/$plural/domain/${plural}_query.dart';",
    ),
    routePolicyFile: insertAtAnchor(
      policies,
      anchor: routePoliciesAnchor,
      file: routePolicyFile,
      snippet: 'RoutePolicy(Routes.$camel),',
    ),
```

  - `nextSteps`: keep the order; the auth tip from Task 3 already points at `route_policy.dart`.

- [ ] **Step 4: Run the generator tests** — `flutter test --no-pub test/tool`. Expected: PASS.

- [ ] **Step 5: Static check of the templates without `verify_generators`** — generate into a throwaway copy and analyze it, then delete it:

```bash
tmp=$(mktemp -d) && git worktree add "$tmp" HEAD -f --detach >/dev/null && cp -r tool/templates tool/generate.dart tool/generator "$tmp/tool/" && (cd "$tmp" && cp -r "$OLDPWD/.dart_tool" . && dart run tool/generate.dart feature bedrock_probe_orders bedrock_probe_order; dart analyze --fatal-infos --fatal-warnings lib/features/bedrock_probe_orders test/features/bedrock_probe_orders lib/app/router); git worktree remove --force "$tmp"
```

Expected: the generator prints `created`/`modified` lines; analyze reports no issues in the generated files (the generator's own `flutter gen-l10n` step may run there; it does not touch this checkout's `pubspec.lock`). If this is impractical on Windows, skip it and say so — CI's `generators` job (`verify_generators`) is the authority. Do **not** run `tool/verify_generators.dart`.

- [ ] **Step 6: Commit**

```bash
git add tool/templates tool/generate.dart test/tool/generate_test.dart
git commit -m "feat(generator): features use PagedListController, URL search and a route policy"
```

---

### Task 8: Docs, changelog, roadmap, full verification

**Files:**
- Create: `docs/state-and-navigation.md`, `docs/deep-links.md`
- Modify: `docs/generators.md`, `docs/react-bedrock-parity.md`, `docs/README.md` (index, if it lists pages), `docs/component-inventory.md` (add `AppUnsavedChangesGuard`), `CHANGELOG.md`, `docs/superpowers/2026-12-01-react-gap-roadmap.md`

- [ ] **Step 1: `docs/state-and-navigation.md`** — sections, each with a short code sample taken from the real code:
  1. *Lists*: when to use `PagedListController` (any server list; a fixed small list may use a plain `AsyncNotifier`); declaring the family provider; `fetchPage`/`idOf`; `loadMore`/`refresh`; reconnect refresh; 30 s cache; invalidate after writes (`ref.invalidate(itemsListProvider)`); no provider retry because `RetryInterceptor` retries requests.
  2. *Filters in the URL*: `UrlQueryCodec`, `locationWith`; `go` on shell tabs vs `replace` on pushed routes and why; the `next == query` check and `AppSearchBar`'s mount callback; deep links and Back restore filters.
  3. *Route policy*: the table, first match wins, `permission` / `signedIn` / `returnable` / `shellTab`; the generator's anchor; `safeReturnPath` rules.
  4. *Unsaved changes*: `AppUnsavedChangesGuard(dirty:, busy:)`; compute dirty by comparing to initial values; leave with `context.pop` after save; limit: `go()` replacing the stack is not intercepted (`GoRoute.onExit` is the path if a product needs it).
- [ ] **Step 2: `docs/deep-links.md`** — link format (`bedrock://app/<path>`, `https://<host>/<path>`, why the `app` host); where values live (`native_contract.json`, manifest, `Info.plist`) and that `check_native_config` enforces them; rename via `setup_project`; Android App Links verification (`https://<host>/.well-known/assetlinks.json` with the release signing SHA-256); iOS Universal Links opt-in (create `ios/Runner/Runner.entitlements` with `com.apple.developer.associated-domains` = `applinks:<host>`, set `CODE_SIGN_ENTITLEMENTS = Runner/Runner.entitlements` in all Runner configurations, needs a paid team; host `apple-app-site-association`); a deep link opens the target alone (no list beneath — nest routes if a product needs that); manual checks:
  - `adb shell am start -W -a android.intent.action.VIEW -d "bedrock://app/items/1" <applicationId>`
  - `xcrun simctl openurl booted "bedrock://app/items/1"`
- [ ] **Step 3: Cross-links** — `docs/generators.md`: generated features now use `PagedListController`, a `?q=` search, a route policy and four ARB keys (Title, Empty, Search, More); link to `state-and-navigation.md`. `docs/react-bedrock-parity.md`: rows "TanStack Query → `PagedListController` + Riverpod families (`docs/state-and-navigation.md`)", "`useUrlState` → `UrlQueryCodec` + go_router query params", "`useUnsavedChangesWarning` → `AppUnsavedChangesGuard`", "route guards → `route_policy.dart`". `docs/component-inventory.md`: add `AppUnsavedChangesGuard` under forms. `docs/README.md`: list the two new pages if it indexes docs.
- [ ] **Step 4: `CHANGELOG.md`** — new top entry `## 2026-12-02 — State and navigation patterns` (Kuala Lumpur date; use the actual date when you write it) covering: `PagedListController`; URL-backed Items filters and a routed detail page; route-policy table; unsaved-changes guard; deep links (scheme, https App Links, iOS Universal Links opt-in) and a not-found page; generator output; and a "Breaking for custom code" line: `itemsControllerProvider` → `itemsListProvider(query)`; `ItemsState` removed; `ItemQuery` loses `page`/`pageSize`; `ItemPage` → `PageSlice<Item>`; `ItemRepository.list(query)` → `list(query, page:, pageSize:)`; `route_guards.dart` → `route_policy.dart`; `bedrockRedirect` takes a `Uri`; `itemForEditProvider` → `itemProvider`; `ItemsScreen` takes a `query`.
- [ ] **Step 5: Roadmap** — in `docs/superpowers/2026-12-01-react-gap-roadmap.md`: header status "sub-projects 1-3 done"; status row 3 → Done with spec and plan links and the date; a "Sub-project 3" carry-forward entry: the list standard and where it lives; URL filters (`go` vs `replace`); route policy + anchor; guard and its `go()` limit; deep-link values and the iOS opt-in; `authEnabledProvider` and `test/support/pump_router.dart` for router tests; deferred: `GoRoute.onExit` guarding, a parent page beneath deep-linked detail, verifying links on a real domain/device, push-notification tap routing; the iOS build of `connectivity_plus` 7.3.1 and the new `Info.plist` keys are verified only by the PR's Build iOS job.
- [ ] **Step 6: Full verification** (report each result; do not claim what did not run)

```bash
flutter test --no-pub
dart analyze --fatal-infos --fatal-warnings
dart run tool/check_architecture.dart
dart run tool/check_native_config.dart
dart run tool/check_design_tokens.dart
dart run tool/check_material_icons.dart
git status --short pubspec.lock
```

Expected: all tests pass (previous baseline was 275; report the new count); only the known `app_page_transitions_theme.dart` info; every check OK; `pubspec.lock` unchanged. Not runnable here (say so): `tool/verify_generators.dart` (CI only), integration tests (device), iOS build (macOS; covered by the PR's Build iOS job), on-device deep links.

- [ ] **Step 7: Commit**

```bash
git add docs CHANGELOG.md
git commit -m "docs: state and navigation guide, deep links, changelog and roadmap"
```

- [ ] **Step 8: Stop.** Do not push or open a PR. Report the branch, commit list and verification results to the owner, and ask for the go-ahead to push `feat/state-navigation` and open a PR (the PR is what runs Build iOS and the generator job).
