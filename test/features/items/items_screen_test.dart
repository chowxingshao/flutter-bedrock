import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_bedrock/demo/mock_dio_adapter.dart';
import 'package:flutter_bedrock/features/items/data/item_repository_impl.dart';
import 'package:flutter_bedrock/features/items/presentation/controllers/items_controller.dart';
import 'package:flutter_bedrock/features/items/presentation/screens/items_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import '../../support/pump_app.dart';

void main() {
  testWidgets('large text and keyboard keep list controls scrollable', (
    tester,
  ) async {
    final dio = Dio(BaseOptions(baseUrl: 'https://mock.bedrock.invalid'))
      ..httpClientAdapter = MockDioAdapter(MockBackend());
    await pumpApp(
      tester,
      const MediaQuery(
        data: MediaQueryData(
          size: Size(360, 640),
          textScaler: TextScaler.linear(2),
          viewInsets: EdgeInsets.only(bottom: 300),
        ),
        child: ItemsScreen(),
      ),
      surfaceSize: const Size(360, 640),
      overrides: [
        itemsRepositoryProvider.overrideWithValue(
          ItemRepositoryImpl(BaseApi(dio)),
        ),
      ],
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('list loads and search renders empty state', (tester) async {
    final dio = Dio(BaseOptions(baseUrl: 'https://mock.bedrock.invalid'))
      ..httpClientAdapter = MockDioAdapter(MockBackend());
    await pumpApp(
      tester,
      const ItemsScreen(),
      overrides: [
        itemsRepositoryProvider.overrideWithValue(
          ItemRepositoryImpl(BaseApi(dio)),
        ),
      ],
    );
    expect(find.text('Desk lamp'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'not present');
    await tester.pumpAndSettle();
    expect(find.text('No items yet'), findsOneWidget);
  });
}
