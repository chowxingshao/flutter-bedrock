import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/app/router/routes.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_bedrock/demo/mock_dio_adapter.dart';
import 'package:flutter_bedrock/features/items/data/item_repository_impl.dart';
import 'package:flutter_bedrock/features/items/presentation/controllers/items_controller.dart';
import 'package:flutter_bedrock/features/items/presentation/screens/item_detail_screen.dart';
import 'package:flutter_bedrock/features/items/presentation/screens/item_form_screen.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  testWidgets('returning from edit reloads detail without async setState', (
    tester,
  ) async {
    final dio = Dio(BaseOptions(baseUrl: 'https://mock.bedrock.invalid'))
      ..httpClientAdapter = MockDioAdapter(MockBackend());
    final router = GoRouter(
      initialLocation: '/items/1',
      routes: [
        GoRoute(
          path: Routes.item,
          name: Routes.itemName,
          builder: (_, state) =>
              ItemDetailScreen(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: Routes.itemEdit,
          name: Routes.itemEditName,
          builder: (_, state) => ItemEditRoute(id: state.pathParameters['id']!),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          itemsRepositoryProvider.overrideWithValue(
            ItemRepositoryImpl(BaseApi(dio)),
          ),
          onlineStatusProvider.overrideWith(
            (ref) => const Stream<bool>.empty(),
          ),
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
    await tester.tap(find.text('Edit item'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Edited item');
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Edited item'), findsOneWidget);
  });
}
