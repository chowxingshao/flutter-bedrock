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

class ItemQuery {
  const ItemQuery({
    this.search = '',
    this.status,
    this.page = 1,
    this.pageSize = 20,
  });
  final String search;
  final String? status;
  final int page;
  final int pageSize;
  Map<String, dynamic> toParameters() => {
    'search': search,
    if (status != null) 'status': status,
    'page': page,
    'pageSize': pageSize,
  };
}

class ItemPage {
  const ItemPage({
    required this.items,
    required this.total,
    required this.page,
    required this.pageSize,
  });
  final List<Item> items;
  final int total;
  final int page;
  final int pageSize;
}

abstract interface class ItemRepository {
  FutureResult<ItemPage> list(ItemQuery query);
  FutureResult<Item> get(String id);
  FutureResult<Item> create(ItemDraft draft);
  FutureResult<Item> update(String id, ItemDraft draft);
  FutureResult<void> delete(String id);
}
