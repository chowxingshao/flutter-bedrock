// lib/features/items/data/cached_item_repository.dart
import 'dart:async';

import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/state/paged_list.dart';
import 'package:flutter_bedrock/core/storage/cached.dart';
import 'package:flutter_bedrock/core/storage/freshness.dart';
import 'package:flutter_bedrock/core/utils/typedefs.dart';
import 'package:flutter_bedrock/features/items/data/local/items_dao.dart';
import 'package:flutter_bedrock/features/items/domain/item.dart';

/// Items through [remote], keeping page 1 of each query and every fetched
/// item in the local database (docs/local-persistence.md). Writes stay
/// online; a successful one updates the rows and forgets cached pages.
class CachedItemRepository implements ItemRepository {
  CachedItemRepository({
    required this.remote,
    required this.dao,
    required this.freshness,
    required this.generation,
    this.logger,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final ItemRepository remote;
  final ItemsDao dao;
  final FreshnessPolicy freshness;

  /// The session generation (`SessionManager.generation`, or a constant with
  /// auth off). A response is written only if it is unchanged, so a request
  /// from an earlier session never fills the next one's cache.
  final int Function() generation;

  final AppLogger? logger;
  final DateTime Function() _now;

  /// The query's URL parameters sorted by key, e.g. `q=lamp&status=active`.
  static String cacheKey(ItemQuery query) {
    final params = ItemQuery.codec.encode(query);
    final keys = params.keys.toList()..sort();
    return [
      for (final key in keys) '$key=${Uri.encodeQueryComponent(params[key]!)}',
    ].join('&');
  }

  /// A failing read is logged and returns null, so it never fails the list.
  Future<CachedPage<Item>?> readCachedFirstPage(ItemQuery query) async {
    try {
      return await dao.readFirstPage(cacheKey(query));
    } on Object catch (error, stackTrace) {
      _logFailure('Items cache read failed', error, stackTrace);
      return null;
    }
  }

  @override
  FutureResult<PageSlice<Item>> list(
    ItemQuery query, {
    required int page,
    required int pageSize,
  }) async {
    final started = generation();
    final result = await remote.list(query, page: page, pageSize: pageSize);
    if (page == 1) {
      if (result case Success(:final value)) {
        await _write(
          started,
          () => dao.saveFirstPage(cacheKey(query), value, _now()),
        );
      }
    }
    return result;
  }

  @override
  FutureResult<Item> get(String id) async {
    final started = generation();
    final result = await remote.get(id);
    switch (result) {
      case Success(:final value):
        await _write(started, () => dao.saveItem(value, _now()));
      case Failure(:final error) when error is NotFoundException:
        await _write(started, () => dao.deleteItem(id));
      case Failure():
        break;
    }
    return result;
  }

  @override
  FutureResult<Item> create(ItemDraft draft) =>
      _saveAfter(remote.create(draft));

  @override
  FutureResult<Item> update(String id, ItemDraft draft) =>
      _saveAfter(remote.update(id, draft));

  @override
  FutureResult<void> delete(String id) async {
    final started = generation();
    final result = await remote.delete(id);
    if (result.isSuccess) {
      await _write(started, () async {
        await dao.deleteItem(id);
        await dao.clearListOrders();
      });
    }
    return result;
  }

  FutureResult<Item> _saveAfter(FutureResult<Item> request) async {
    final started = generation();
    final result = await request;
    if (result case Success(:final value)) {
      await _write(started, () async {
        await dao.saveItem(value, _now());
        await dao.clearListOrders();
      });
    }
    return result;
  }

  /// The item from the database, fetched again unless fresh.
  ///
  /// A cached row that is not expired is emitted at once. A failed fetch is
  /// reported on the row ([Cached.revalidateError]) or, with no usable row,
  /// as the stream's one error, after which the stream ends. A 404 deletes
  /// the row.
  Stream<Cached<Item>> watch(String id) {
    final controller = StreamController<Cached<Item>>();
    StreamSubscription<CachedItem?>? rows;
    CachedItem? row;
    var fetched = false;
    var done = false;
    AppException? failure;

    void finish() {
      if (done) return;
      done = true;
      unawaited(rows?.cancel());
      unawaited(controller.close());
    }

    void add(Cached<Item> value) {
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
            current.item,
            cachedAt: current.cachedAt,
            revalidateError: error,
          ),
        );
      } else if (fetched && error != null) {
        controller.addError(error);
        finish();
      }
    }

    Future<void> fetch() async {
      final started = generation();
      final result = await remote.get(id);
      if (done) return;
      fetched = true;
      switch (result) {
        case Success(:final value):
          failure = null;
          final at = _now();
          if (await _write(started, () => dao.saveItem(value, at))) {
            row = (item: value, cachedAt: at);
            emit();
          } else {
            add(Cached(value));
          }
        case Failure(:final error):
          failure = error;
          if (error is NotFoundException) {
            await _write(started, () => dao.deleteItem(id));
            row = null;
          }
          emit();
      }
    }

    controller
      ..onListen = () {
        rows = dao.watchItem(id).listen((next) {
          row = next;
          emit();
        }, onError: controller.addError);
        unawaited(() async {
          try {
            final first = await dao.readItem(id);
            // A usable row the watch has not reported yet still counts when
            // the fetch fails before its first event.
            if (first != null) row ??= first;
            if (first != null &&
                freshness.of(first.cachedAt) == Freshness.fresh) {
              return;
            }
          } on Object catch (error, stackTrace) {
            _logFailure('Items cache read failed', error, stackTrace);
          }
          await fetch();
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
      _logFailure('Items cache write failed', error, stackTrace);
      return false;
    }
  }
}
