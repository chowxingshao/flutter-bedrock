import 'package:dio/dio.dart';
import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_bedrock/demo/mock_dio_adapter.dart';
import 'package:flutter_bedrock/features/items/data/item_repository_impl.dart';
import 'package:flutter_bedrock/features/items/domain/item.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('repository maps transport and CRUD without exposing DTOs', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://mock.bedrock.invalid'))
      ..httpClientAdapter = MockDioAdapter(MockBackend());
    final repository = ItemRepositoryImpl(BaseApi(dio));
    final list = await repository.list(
      const ItemQuery(),
      page: 1,
      pageSize: 20,
    );
    expect(list.valueOrNull!.total, 3);
    final created = await repository.create(const ItemDraft(name: 'New item'));
    expect(created.valueOrNull!.name, 'New item');
    final id = created.valueOrNull!.id;
    expect((await repository.delete(id)).isSuccess, isTrue);
    expect((await repository.get(id)).isFailure, isTrue);
  });
}
