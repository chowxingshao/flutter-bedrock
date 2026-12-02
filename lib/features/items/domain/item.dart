import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_bedrock/core/navigation/url_query.dart';
import 'package:flutter_bedrock/core/state/paged_list.dart';
import 'package:flutter_bedrock/core/utils/typedefs.dart';

class Item {
  const Item({
    required this.id,
    required this.name,
    required this.description,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
  });
  final String id;
  final String name;
  final String description;
  final String status;
  final DateTime createdAt;
  final DateTime updatedAt;
}

class ItemDraft {
  const ItemDraft({
    required this.name,
    this.description = '',
    this.status = 'active',
  });
  final String name;
  final String description;
  final String status;
}

/// The Items list filter. It lives in the URL (`/home?q=lamp&status=active`).
@immutable
class ItemQuery {
  const ItemQuery({this.search = '', this.status});

  final String search;

  /// `active`, `archived`, or `null` for all.
  final String? status;

  static const statuses = {'active', 'archived'};

  static const UrlQueryCodec<ItemQuery> codec = _ItemQueryCodec();

  Map<String, dynamic> toParameters({
    required int page,
    required int pageSize,
  }) => {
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

abstract interface class ItemRepository {
  FutureResult<PageSlice<Item>> list(
    ItemQuery query, {
    required int page,
    required int pageSize,
  });
  FutureResult<Item> get(String id);
  FutureResult<Item> create(ItemDraft draft);
  FutureResult<Item> update(String id, ItemDraft draft);
  FutureResult<void> delete(String id);
}
