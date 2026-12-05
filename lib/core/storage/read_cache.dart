import 'dart:async';

import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/state/paged_list.dart';
import 'package:flutter_bedrock/core/storage/cached.dart';
import 'package:flutter_bedrock/core/storage/freshness.dart';
import 'package:flutter_bedrock/core/utils/typedefs.dart';

/// A value as a local store keeps it.
typedef StoredRow<T> = ({T value, DateTime cachedAt});

/// The local storage a [ReadCache] reads and writes; a feature's DAO
/// implements it (docs/local-persistence.md).
abstract interface class ReadCacheStore<T> {
  Future<CachedPage<T>?> readFirstPage(String queryKey);

  /// Stores [slice] as the first page of [queryKey], replacing an earlier one.
  Future<void> saveFirstPage(String queryKey, PageSlice<T> slice, DateTime now);

  Future<StoredRow<T>?> readRow(String id);

  /// Emits the row now and after every change to it (`null` when absent).
  Stream<StoredRow<T>?> watchRow(String id);

  Future<void> saveRow(T value, DateTime now);

  /// Deletes the row; its places on cached pages go with it.
  Future<void> deleteRow(String id);

  /// Forgets every cached page (positions and totals changed); rows stay.
  Future<void> clearListOrders();
}

/// Stale-while-revalidate over a remote source: page 1 of each query and
/// every fetched row are kept in [store].
///
/// - A response is written only if [generation] is unchanged since its request
///   started, so a request from an earlier session never fills the next one.
/// - A store error never fails a request: it is logged with a fixed message
///   and the error type only (SQLite errors carry row contents).
class ReadCache<T> {
  ReadCache({
    required this.store,
    required this.freshness,
    required this.generation,
    required this.label,
    this.logger,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final ReadCacheStore<T> store;
  final FreshnessPolicy freshness;

  /// The session generation (`SessionManager.generation`, or a constant with
  /// auth off).
  final int Function() generation;

  /// Names the feature in log messages, e.g. `Items`.
  final String label;

  final AppLogger? logger;
  final DateTime Function() _now;

  /// URL parameters sorted by key, e.g. `q=lamp&status=active`.
  static String keyOf(Map<String, String> params) {
    final keys = params.keys.toList()..sort();
    return [
      for (final key in keys) '$key=${Uri.encodeQueryComponent(params[key]!)}',
    ].join('&');
  }

  /// The cached first page, or `null` when absent or unreadable.
  Future<CachedPage<T>?> readFirstPage(String key) async {
    try {
      return await store.readFirstPage(key);
    } on Object catch (error, stackTrace) {
      _logFailure('$label cache read failed', error, stackTrace);
      return null;
    }
  }

  Freshness freshnessOf(DateTime cachedAt) => freshness.of(cachedAt);

  /// Runs [fetch]; a successful page 1 is stored under [key].
  FutureResult<PageSlice<T>> list(
    String key, {
    required int page,
    required FutureResult<PageSlice<T>> Function() fetch,
  }) async {
    final started = generation();
    final result = await fetch();
    if (page == 1) {
      if (result case Success(:final value)) {
        await _write(started, () => store.saveFirstPage(key, value, _now()));
      }
    }
    return result;
  }

  /// Runs [fetch]; success stores the row, a 404 deletes it.
  FutureResult<T> get(
    String id, {
    required FutureResult<T> Function() fetch,
  }) async {
    final started = generation();
    final result = await fetch();
    switch (result) {
      case Success(:final value):
        await _write(started, () => store.saveRow(value, _now()));
      case Failure(:final error) when error is NotFoundException:
        await _write(started, () => store.deleteRow(id));
      case Failure():
        break;
    }
    return result;
  }

  /// Runs a create or update; success stores the row and forgets pages.
  FutureResult<T> saved(FutureResult<T> Function() write) async {
    final started = generation();
    final result = await write();
    if (result case Success(:final value)) {
      await _write(started, () async {
        await store.saveRow(value, _now());
        await store.clearListOrders();
      });
    }
    return result;
  }

  /// Runs a delete; success deletes the row and forgets pages.
  FutureResult<void> deleted(
    String id,
    FutureResult<void> Function() write,
  ) async {
    final started = generation();
    final result = await write();
    if (result.isSuccess) {
      await _write(started, () async {
        await store.deleteRow(id);
        await store.clearListOrders();
      });
    }
    return result;
  }

  /// The row from the store, fetched again unless fresh.
  ///
  /// A cached row that is not expired is emitted at once. A failed fetch is
  /// reported on the row ([Cached.revalidateError]) or, with no usable row,
  /// as the stream's one error, after which the stream ends. A 404 deletes
  /// the row.
  Stream<Cached<T>> watch(
    String id, {
    required FutureResult<T> Function() fetch,
  }) {
    final controller = StreamController<Cached<T>>();
    StreamSubscription<StoredRow<T>?>? rows;
    StoredRow<T>? row;
    var fetched = false;
    var done = false;
    AppException? failure;

    void finish() {
      if (done) return;
      done = true;
      unawaited(rows?.cancel());
      unawaited(controller.close());
    }

    void add(Cached<T> value) {
      if (!done) controller.add(value);
    }

    void emit() {
      if (done) return;
      final current = row;
      final error = failure;
      if (current != null &&
          freshness.of(current.cachedAt) != Freshness.expired) {
        add(
          Cached(
            current.value,
            cachedAt: current.cachedAt,
            revalidateError: error,
          ),
        );
      } else if (fetched && error != null) {
        controller.addError(error);
        finish();
      }
    }

    Future<void> refetch() async {
      final started = generation();
      final result = await fetch();
      if (done) return;
      fetched = true;
      switch (result) {
        case Success(:final value):
          failure = null;
          final at = _now();
          if (await _write(started, () => store.saveRow(value, at))) {
            row = (value: value, cachedAt: at);
            emit();
          } else {
            add(Cached(value));
          }
        case Failure(:final error):
          failure = error;
          if (error is NotFoundException) {
            await _write(started, () => store.deleteRow(id));
            row = null;
          }
          emit();
      }
    }

    controller
      ..onListen = () {
        rows = store.watchRow(id).listen((next) {
          row = next;
          emit();
        }, onError: controller.addError);
        unawaited(() async {
          try {
            final first = await store.readRow(id);
            // A usable row the watch has not reported yet still counts when
            // the fetch fails before its first event.
            if (first != null) row ??= first;
            if (first != null &&
                freshness.of(first.cachedAt) == Freshness.fresh) {
              return;
            }
          } on Object catch (error, stackTrace) {
            _logFailure('$label cache read failed', error, stackTrace);
          }
          await refetch();
        }());
      }
      ..onCancel = () {
        done = true;
        return rows?.cancel();
      };
    return controller.stream;
  }

  /// Logs a fixed message and the error's type only: a database error's text
  /// can carry the SQL parameters, which are cached content.
  void _logFailure(String message, Object error, StackTrace stackTrace) =>
      logger?.error(
        message,
        stackTrace: stackTrace,
        context: {'errorType': '${error.runtimeType}'},
      );

  /// Runs [write] if the session is still the one that started the request.
  /// A failing write is logged and never fails the request.
  Future<bool> _write(int started, Future<void> Function() write) async {
    if (generation() != started) return false;
    try {
      await write();
      return true;
    } on Object catch (error, stackTrace) {
      _logFailure('$label cache write failed', error, stackTrace);
      return false;
    }
  }
}
