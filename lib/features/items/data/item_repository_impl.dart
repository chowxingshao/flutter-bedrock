import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/core/state/paged_list.dart';
import 'package:flutter_bedrock/core/utils/typedefs.dart';
import 'package:flutter_bedrock/features/items/domain/item.dart';

/// Hand-written API path; generated contract adapters can implement the same domain interface.
class ItemRepositoryImpl implements ItemRepository {
  ItemRepositoryImpl(this.api);
  final BaseApi api;
  Item _item(Json json) => Item(
    id: json['id']! as String,
    name: json['name']! as String,
    description: json['description']! as String,
    status: switch (json['status']) {
      'active' => 'active',
      'archived' => 'archived',
      _ => throw const FormatException('Unsupported item status'),
    },
    createdAt: DateTime.parse(json['createdAt']! as String),
    updatedAt: DateTime.parse(json['updatedAt']! as String),
  );
  Json _draft(ItemDraft draft) => {
    'name': draft.name,
    'description': draft.description,
    'status': draft.status,
  };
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
  @override
  FutureResult<Item> get(String id) =>
      api.get('/items/${Uri.encodeComponent(id)}', parser: _item);
  @override
  FutureResult<Item> create(ItemDraft draft) =>
      api.post('/items', data: _draft(draft), parser: _item);
  @override
  FutureResult<Item> update(String id, ItemDraft draft) => api.put(
    '/items/${Uri.encodeComponent(id)}',
    data: _draft(draft),
    parser: _item,
  );
  @override
  FutureResult<void> delete(String id) =>
      api.delete<void>('/items/${Uri.encodeComponent(id)}', parser: (_) {});
}
