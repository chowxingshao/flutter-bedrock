import 'package:bedrock_api/bedrock_api.dart';
import 'package:dio/dio.dart';
import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_bedrock/demo/mock_dio_adapter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'generated client reuses shared transport without duplicate interceptors',
    () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://mock.bedrock.invalid'))
        ..httpClientAdapter = MockDioAdapter(MockBackend());
      final before = dio.interceptors.length;
      final client = BedrockApi(dio: dio, interceptors: []).getItemsApi();
      expect(dio.interceptors.length, before);
      final list = await client.listItems();
      expect(list.data!.total, 3);
      final created = await client.createItem(
        itemDraft: ItemDraft(name: 'Generated item'),
      );
      expect(created.data!.name, 'Generated item');
      final deleted = await client.deleteItem(id: created.data!.id);
      expect(deleted.statusCode, 204);
    },
  );
}
